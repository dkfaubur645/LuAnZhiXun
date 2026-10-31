package com.luan.service;

import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 数据库知识库的混合检索：BM25 关键词召回 + Embedding 余弦相似度 + 领域关键词重排。
 * 远程向量不可用时自动退化为 BM25，检索链路不中断。
 */
@Component
public class KnowledgeRetriever {

    private static final Map<String, String> CLASS_CN = Map.of(
            "D00", "纵向裂缝",
            "D10", "横向裂缝",
            "D20", "龟裂",
            "D40", "坑槽",
            "object", "路面障碍物"
    );

    public static final class Chunk {
        public final Long chunkId;
        public final Long documentId;
        public final String title;
        public final List<String> keywords;
        public final String text;
        public final String source;

        Chunk(KnowledgeBaseService.CachedChunk c) {
            this.chunkId = c.chunkId();
            this.documentId = c.documentId();
            this.title = c.title();
            this.keywords = c.keywords();
            this.text = c.content();
            this.source = c.source();
        }

        public String citation() {
            return "[" + source + "] " + title;
        }
    }

    public record SearchHit(Chunk chunk, double score, double vectorScore,
                            double lexicalScore, double directScore) {}

    private final KnowledgeBaseService knowledgeBase;
    private final EmbeddingClient embeddingClient;

    public KnowledgeRetriever(KnowledgeBaseService knowledgeBase, EmbeddingClient embeddingClient) {
        this.knowledgeBase = knowledgeBase;
        this.embeddingClient = embeddingClient;
    }

    public List<Chunk> retrieve(Collection<String> classNames, int topK) {
        return search(buildQuery(classNames), topK).stream().map(SearchHit::chunk).toList();
    }

    public List<SearchHit> search(String text, int topK) {
        Set<String> terms = new LinkedHashSet<>();
        if (text != null && !text.isBlank()) terms.add(text.trim());
        return search(terms, topK);
    }

    private List<SearchHit> search(Set<String> terms, int topK) {
        List<KnowledgeBaseService.CachedChunk> corpus = knowledgeBase.snapshot();
        if (corpus.isEmpty() || terms.isEmpty()) return List.of();
        String queryText = String.join(" ", terms);
        List<String> queryTokens = tokens(queryText);
        if (queryTokens.isEmpty()) return List.of();

        List<List<String>> docs = corpus.stream()
                .map(c -> tokens(c.title() + " " + String.join(" ", c.keywords()) + " " + c.content()))
                .toList();
        Map<String, Integer> docFrequency = new HashMap<>();
        double avgLength = docs.stream().mapToInt(List::size).average().orElse(1);
        for (List<String> doc : docs) {
            for (String token : new HashSet<>(doc)) docFrequency.merge(token, 1, Integer::sum);
        }

        EmbeddingClient.Batch batch = embeddingClient.embed(List.of(queryText));
        float[] queryVector = batch.vectors().isEmpty() ? null : batch.vectors().get(0);

        List<RawScore> raw = new ArrayList<>();
        for (int i = 0; i < corpus.size(); i++) {
            KnowledgeBaseService.CachedChunk chunk = corpus.get(i);
            double lexical = bm25(queryTokens, docs.get(i), docFrequency, corpus.size(), avgLength);
            double direct = directBoost(terms, chunk);
            double vector = queryVector == null || chunk.embedding() == null
                    || chunk.embedding().length != queryVector.length
                    ? 0 : Math.max(0, cosine(queryVector, chunk.embedding()));
            raw.add(new RawScore(chunk, lexical, direct, vector));
        }

        double maxLexical = raw.stream().mapToDouble(RawScore::lexical).max().orElse(1);
        double maxDirect = raw.stream().mapToDouble(RawScore::direct).max().orElse(1);
        List<SearchHit> hits = new ArrayList<>();
        for (RawScore score : raw) {
            double lexical = maxLexical > 0 ? score.lexical / maxLexical : 0;
            double direct = maxDirect > 0 ? score.direct / maxDirect : 0;
            double hybrid = score.vector > 0
                    ? score.vector * 0.52 + lexical * 0.33 + direct * 0.15
                    : lexical * 0.75 + direct * 0.25;
            if (hybrid >= 0.06) {
                hits.add(new SearchHit(new Chunk(score.chunk), hybrid,
                        score.vector, lexical, direct));
            }
        }
        hits.sort(Comparator.comparingDouble(SearchHit::score).reversed()
                .thenComparing(h -> h.chunk().title));
        return hits.stream().limit(Math.max(1, topK)).toList();
    }

    private Set<String> buildQuery(Collection<String> classNames) {
        Set<String> terms = new LinkedHashSet<>();
        terms.addAll(List.of("道路病害", "裂缝", "坑槽", "风险", "养护", "处置"));
        if (classNames != null) {
            for (String code : classNames) {
                if (code == null) continue;
                terms.add(code);
                if (CLASS_CN.containsKey(code)) terms.add(CLASS_CN.get(code));
            }
        }
        return terms;
    }

    private double bm25(List<String> query, List<String> doc,
                        Map<String, Integer> df, int n, double avgLength) {
        if (doc.isEmpty()) return 0;
        Map<String, Integer> tf = doc.stream().collect(Collectors.groupingBy(
                t -> t, Collectors.summingInt(t -> 1)));
        double score = 0;
        double k1 = 1.4;
        double b = 0.75;
        for (String term : query) {
            int frequency = tf.getOrDefault(term, 0);
            if (frequency == 0) continue;
            int docsWithTerm = df.getOrDefault(term, 0);
            double idf = Math.log(1 + (n - docsWithTerm + 0.5) / (docsWithTerm + 0.5));
            double denominator = frequency + k1 * (1 - b + b * doc.size() / Math.max(1, avgLength));
            score += idf * frequency * (k1 + 1) / denominator;
        }
        return score;
    }

    private double directBoost(Set<String> terms, KnowledgeBaseService.CachedChunk chunk) {
        String keywordText = String.join(" ", chunk.keywords());
        String title = chunk.title();
        String content = chunk.content();
        double score = 0;
        for (String term : terms) {
            if (term == null || term.isBlank()) continue;
            String t = term.toLowerCase(Locale.ROOT);
            if (keywordText.toLowerCase(Locale.ROOT).contains(t)) score += 3;
            else if (title.toLowerCase(Locale.ROOT).contains(t)) score += 2;
            else if (content.toLowerCase(Locale.ROOT).contains(t)) score += 0.6;
        }
        return score;
    }

    private List<String> tokens(String text) {
        String normalized = text == null ? "" : text.toLowerCase(Locale.ROOT);
        List<String> result = new ArrayList<>();
        StringBuilder cjk = new StringBuilder();
        StringBuilder latin = new StringBuilder();
        for (int offset = 0; offset < normalized.length(); ) {
            int cp = normalized.codePointAt(offset);
            offset += Character.charCount(cp);
            if (Character.UnicodeScript.of(cp) == Character.UnicodeScript.HAN) {
                flushLatin(latin, result);
                cjk.appendCodePoint(cp);
            } else if (Character.isLetterOrDigit(cp) || cp == '_') {
                flushCjk(cjk, result);
                latin.appendCodePoint(cp);
            } else {
                flushLatin(latin, result);
                flushCjk(cjk, result);
            }
        }
        flushLatin(latin, result);
        flushCjk(cjk, result);
        return result;
    }

    private void flushCjk(StringBuilder value, List<String> out) {
        if (value.isEmpty()) return;
        int[] points = value.toString().codePoints().toArray();
        for (int i = 0; i < points.length; i++) {
            out.add(new String(points, i, 1));
            if (i + 1 < points.length) out.add(new String(points, i, 2));
        }
        value.setLength(0);
    }

    private void flushLatin(StringBuilder value, List<String> out) {
        if (!value.isEmpty()) {
            out.add(value.toString());
            value.setLength(0);
        }
    }

    private double cosine(float[] a, float[] b) {
        double value = 0;
        for (int i = 0; i < a.length; i++) value += a[i] * b[i];
        return value;
    }

    public Map<String, Object> stats() {
        Map<String, Object> stats = new LinkedHashMap<>(knowledgeBase.stats());
        stats.put("mode", embeddingClient.remoteEnabled() ? "hybrid-bm25-vector" : "hybrid-bm25-local-vector");
        stats.put("topK", 3);
        return stats;
    }

    public static String classCn(String cls) {
        return CLASS_CN.getOrDefault(cls, cls);
    }

    private record RawScore(KnowledgeBaseService.CachedChunk chunk,
                            double lexical, double direct, double vector) {}
}
