package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.luan.common.BizException;
import com.luan.entity.KnowledgeChunk;
import com.luan.entity.KnowledgeDocument;
import com.luan.mapper.KnowledgeChunkMapper;
import com.luan.mapper.KnowledgeDocumentMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.core.io.Resource;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Service
public class KnowledgeBaseService {

    private static final Logger log = LoggerFactory.getLogger(KnowledgeBaseService.class);
    private static final Set<String> ALLOWED = Set.of("md", "markdown", "txt", "pdf", "docx");

    private final KnowledgeDocumentMapper documentMapper;
    private final KnowledgeChunkMapper chunkMapper;
    private final KnowledgeDocumentParser parser;
    private final EmbeddingClient embeddingClient;
    private final ObjectMapper objectMapper;

    @Value("${luan.rag.max-file-mb:20}")
    private int maxFileMb;

    private volatile List<CachedChunk> cache = List.of();

    public record CachedChunk(Long chunkId, Long documentId, String title, String source,
                              List<String> keywords, String content, float[] embedding,
                              String embeddingModel) {}

    public KnowledgeDocument ingest(MultipartFile file, String title, Long userId) throws Exception {
        if (file == null || file.isEmpty()) throw new BizException("请选择知识文档");
        if (file.getSize() > maxFileMb * 1024L * 1024L)
            throw new BizException("知识文档不能超过 " + maxFileMb + "MB");
        String filename = file.getOriginalFilename() == null ? "document.txt" : file.getOriginalFilename();
        String ext = parser.extension(filename);
        if (!ALLOWED.contains(ext)) throw new BizException("仅支持 md / txt / pdf / docx");
        byte[] bytes = file.getBytes();
        String sha = sha256(bytes);
        if (documentMapper.selectCount(new QueryWrapper<KnowledgeDocument>().eq("sha256", sha)) > 0)
            throw new BizException("该知识文档已经导入");
        String raw = parser.extract(filename, bytes);
        String docTitle = title == null || title.isBlank() ? stripExtension(filename) : title.trim();
        return indexDocument(docTitle, filename, ext, sha, raw, userId);
    }

    public List<KnowledgeDocument> documents() {
        return documentMapper.selectList(new QueryWrapper<KnowledgeDocument>().orderByDesc("create_time"));
    }

    public void delete(Long id) {
        if (documentMapper.deleteById(id) == 0) throw new BizException("知识文档不存在");
        chunkMapper.delete(new QueryWrapper<KnowledgeChunk>().eq("document_id", id));
        refreshCache();
    }

    public int reindexAll() {
        List<KnowledgeDocument> docs = documentMapper.selectList(
                new QueryWrapper<KnowledgeDocument>().orderByAsc("id"));
        int chunks = 0;
        for (KnowledgeDocument doc : docs) {
            try {
                chunks += indexContent(doc, doc.getRawContent());
            } catch (Exception e) {
                doc.setStatus("failed");
                doc.setErrorMessage(e.getMessage());
                doc.setUpdateTime(LocalDateTime.now());
                documentMapper.updateById(doc);
            }
        }
        refreshCache();
        return chunks;
    }

    public Map<String, Object> stats() {
        Map<String, Object> out = new LinkedHashMap<>();
        long documents = documentMapper.selectCount(null);
        long chunks = chunkMapper.selectCount(null);
        long vectors = cache.stream().filter(c -> c.embedding() != null).count();
        out.put("documents", documents);
        out.put("chunks", chunks);
        out.put("vectors", vectors);
        out.put("embeddingRemote", embeddingClient.remoteEnabled());
        out.put("embeddingModel", embeddingClient.configuredModel());
        out.put("cacheChunks", cache.size());
        return out;
    }

    public List<CachedChunk> snapshot() {
        return cache;
    }

    public void refreshCache() {
        List<KnowledgeDocument> docs = documentMapper.selectList(null);
        Map<Long, String> sources = new HashMap<>();
        for (KnowledgeDocument d : docs) sources.put(d.getId(), d.getFilename());
        List<KnowledgeChunk> rows = chunkMapper.selectList(null);
        List<CachedChunk> loaded = new ArrayList<>();
        for (KnowledgeChunk c : rows) {
            List<String> keywords = c.getKeywords() == null || c.getKeywords().isBlank()
                    ? List.of() : Arrays.stream(c.getKeywords().split("[,，]")).map(String::trim).toList();
            loaded.add(new CachedChunk(c.getId(), c.getDocumentId(), c.getTitle(),
                    sources.getOrDefault(c.getDocumentId(), "knowledge"), keywords,
                    c.getContent(), decodeVector(c.getEmbedding()), c.getEmbeddingModel()));
        }
        cache = List.copyOf(loaded);
        log.info("RAG 索引缓存刷新: {} 个分块, {} 个向量", loaded.size(),
                loaded.stream().filter(c -> c.embedding() != null).count());
    }

    @EventListener(ApplicationReadyEvent.class)
    public void initialize() {
        try {
            if (documentMapper.selectCount(null) == 0) seedBundledKnowledge();
            refreshCache();
        } catch (Exception e) {
            log.error("初始化 RAG 知识库失败", e);
        }
    }

    private KnowledgeDocument indexDocument(String title, String filename, String sourceType,
                                            String sha, String raw, Long userId) {
        KnowledgeDocument doc = new KnowledgeDocument();
        doc.setTitle(title);
        doc.setFilename(filename);
        doc.setSourceType(sourceType);
        doc.setSha256(sha);
        doc.setRawContent(raw);
        doc.setStatus("indexing");
        doc.setChunkCount(0);
        doc.setCreatedBy(userId);
        doc.setCreateTime(LocalDateTime.now());
        doc.setUpdateTime(LocalDateTime.now());
        documentMapper.insert(doc);
        try {
            int count = indexContent(doc, raw);
            doc.setChunkCount(count);
            doc.setStatus("ready");
            doc.setErrorMessage(null);
            doc.setUpdateTime(LocalDateTime.now());
            documentMapper.updateById(doc);
            refreshCache();
            return doc;
        } catch (Exception e) {
            doc.setStatus("failed");
            doc.setErrorMessage(e.getMessage());
            doc.setUpdateTime(LocalDateTime.now());
            documentMapper.updateById(doc);
            throw new BizException("知识索引失败: " + e.getMessage());
        }
    }

    private int indexContent(KnowledgeDocument doc, String raw) {
        List<KnowledgeDocumentParser.ParsedChunk> parsed = parser.parse(doc.getTitle(), raw);
        if (parsed.isEmpty()) throw new BizException("文档没有可索引内容");
        chunkMapper.delete(new QueryWrapper<KnowledgeChunk>().eq("document_id", doc.getId()));
        List<String> texts = parsed.stream()
                .map(c -> c.title() + "\n关键词：" + String.join("、", c.keywords()) + "\n" + c.content())
                .toList();
        EmbeddingClient.Batch batch = embeddingClient.embed(texts);
        for (int i = 0; i < parsed.size(); i++) {
            KnowledgeDocumentParser.ParsedChunk item = parsed.get(i);
            KnowledgeChunk chunk = new KnowledgeChunk();
            chunk.setDocumentId(doc.getId());
            chunk.setChunkIndex(i);
            chunk.setTitle(item.title());
            chunk.setKeywords(String.join(",", item.keywords()));
            chunk.setContent(item.content());
            chunk.setEmbedding(encodeVector(batch.vectors().get(i)));
            chunk.setEmbeddingModel(batch.model());
            chunk.setEmbeddingDim(batch.dimensions());
            chunk.setCreateTime(LocalDateTime.now());
            chunkMapper.insert(chunk);
        }
        doc.setStatus("ready");
        doc.setChunkCount(parsed.size());
        doc.setErrorMessage(null);
        doc.setUpdateTime(LocalDateTime.now());
        documentMapper.updateById(doc);
        return parsed.size();
    }

    private void seedBundledKnowledge() throws Exception {
        Resource[] resources = new PathMatchingResourcePatternResolver()
                .getResources("classpath:knowledge/*.md");
        Arrays.sort(resources, (a, b) -> {
            try {
                return a.getFilename().compareTo(b.getFilename());
            } catch (Exception e) {
                return 0;
            }
        });
        for (Resource resource : resources) {
            String filename = resource.getFilename();
            byte[] data = resource.getInputStream().readAllBytes();
            String raw = new String(data, StandardCharsets.UTF_8);
            String title = firstMarkdownTitle(raw, stripExtension(filename));
            indexDocument(title, filename, "md", sha256(data), raw, null);
        }
    }

    private String firstMarkdownTitle(String raw, String fallback) {
        for (String line : raw.split("\\R")) {
            if (line.startsWith("# ")) return line.substring(2).trim();
        }
        return fallback;
    }

    private String stripExtension(String filename) {
        int pos = filename.lastIndexOf('.');
        return pos > 0 ? filename.substring(0, pos) : filename;
    }

    private String sha256(byte[] data) {
        try {
            return java.util.HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(data));
        } catch (Exception e) {
            throw new IllegalStateException("计算文档摘要失败", e);
        }
    }

    private String encodeVector(float[] vector) {
        try {
            return objectMapper.writeValueAsString(vector);
        } catch (Exception e) {
            throw new IllegalStateException("向量序列化失败", e);
        }
    }

    private float[] decodeVector(String json) {
        if (json == null || json.isBlank()) return null;
        try {
            float[] result = objectMapper.readValue(json, float[].class);
            return EmbeddingClient.normalize(result);
        } catch (Exception e) {
            return null;
        }
    }

    public KnowledgeBaseService(KnowledgeDocumentMapper documentMapper,
                                KnowledgeChunkMapper chunkMapper,
                                KnowledgeDocumentParser parser,
                                EmbeddingClient embeddingClient,
                                ObjectMapper objectMapper) {
        this.documentMapper = documentMapper;
        this.chunkMapper = chunkMapper;
        this.parser = parser;
        this.embeddingClient = embeddingClient;
        this.objectMapper = objectMapper;
    }
}
