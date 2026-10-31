package com.luan.controller;

import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.service.KnowledgeBaseService;
import com.luan.service.KnowledgeRetriever;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/knowledge")
@PreAuthorize("hasRole('ADMIN')")
public class KnowledgeController {

    private final KnowledgeBaseService knowledgeBase;
    private final KnowledgeRetriever retriever;

    @GetMapping("/stats")
    public Result<Map<String, Object>> stats() {
        return Result.ok(retriever.stats());
    }

    @GetMapping("/documents")
    public Result<?> documents() {
        return Result.ok(knowledgeBase.documents());
    }

    @PostMapping("/documents")
    public Result<?> upload(@RequestPart("file") MultipartFile file,
                            @RequestParam(required = false) String title) throws Exception {
        return Result.ok(knowledgeBase.ingest(file, title, UserContext.userId()));
    }

    @DeleteMapping("/documents/{id}")
    public Result<?> delete(@PathVariable Long id) {
        knowledgeBase.delete(id);
        return Result.ok(Map.of("deleted", true));
    }

    @PostMapping("/reindex")
    public Result<?> reindex() {
        return Result.ok(Map.of("chunks", knowledgeBase.reindexAll()));
    }

    @PostMapping("/search")
    public Result<?> search(@RequestBody Map<String, Object> body) {
        String query = body.get("query") == null ? "" : String.valueOf(body.get("query"));
        int topK = body.get("topK") == null ? 5 : Math.max(1,
                Math.min(20, Integer.parseInt(String.valueOf(body.get("topK")))));
        List<KnowledgeRetriever.SearchHit> hits = retriever.search(query, topK);
        List<Map<String, Object>> rows = hits.stream().map(hit -> {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("chunkId", hit.chunk().chunkId);
            row.put("documentId", hit.chunk().documentId);
            row.put("title", hit.chunk().title);
            row.put("source", hit.chunk().source);
            row.put("content", hit.chunk().text);
            row.put("citation", hit.chunk().citation());
            row.put("score", Math.round(hit.score() * 10000) / 10000.0);
            row.put("vectorScore", Math.round(hit.vectorScore() * 10000) / 10000.0);
            row.put("lexicalScore", Math.round(hit.lexicalScore() * 10000) / 10000.0);
            row.put("directScore", Math.round(hit.directScore() * 10000) / 10000.0);
            return row;
        }).toList();
        return Result.ok(rows);
    }

    public KnowledgeController(KnowledgeBaseService knowledgeBase, KnowledgeRetriever retriever) {
        this.knowledgeBase = knowledgeBase;
        this.retriever = retriever;
    }
}
