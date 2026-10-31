package com.luan.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestTemplate;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** 远程 Embedding + 无网络时的确定性本地哈希向量回退。 */
@Service
public class EmbeddingClient {

    private static final Logger log = LoggerFactory.getLogger(EmbeddingClient.class);
    private static final int LOCAL_DIM = 384;

    private final ObjectMapper objectMapper;
    private final String apiKey;
    private final String baseUrl;
    private final String model;
    private final int dimensions;
    private final RestTemplate rest;

    public record Batch(List<float[]> vectors, String model, int dimensions, boolean remote) {}

    public EmbeddingClient(ObjectMapper objectMapper,
                           @Value("${spring.ai.openai.api-key:}") String apiKey,
                           @Value("${spring.ai.openai.base-url:https://dashscope.aliyuncs.com/compatible-mode}") String baseUrl,
                           @Value("${luan.rag.embedding-model:text-embedding-v4}") String model,
                           @Value("${luan.rag.embedding-dimensions:1024}") int dimensions) {
        this.objectMapper = objectMapper;
        this.apiKey = apiKey;
        this.baseUrl = baseUrl.replaceAll("/+$", "");
        this.model = model;
        this.dimensions = dimensions;
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(5000);
        factory.setReadTimeout(30000);
        this.rest = new RestTemplate(factory);
    }

    public boolean remoteEnabled() {
        return apiKey != null && !apiKey.isBlank();
    }

    public String configuredModel() {
        return model;
    }

    public Batch embed(List<String> texts) {
        if (texts == null || texts.isEmpty()) return new Batch(List.of(), model, dimensions, false);
        if (remoteEnabled()) {
            try {
                List<float[]> result = new ArrayList<>(texts.size());
                for (int from = 0; from < texts.size(); from += 10) {
                    result.addAll(embedRemote(texts.subList(from, Math.min(from + 10, texts.size()))));
                }
                return new Batch(result, model, dimensions, true);
            } catch (Exception e) {
                log.warn("远程 Embedding 调用失败，使用本地哈希向量回退: {}", e.toString());
            }
        }
        List<float[]> result = texts.stream().map(this::hashEmbedding).toList();
        return new Batch(result, "local-hash-v1", LOCAL_DIM, false);
    }

    private List<float[]> embedRemote(List<String> texts) throws Exception {
        Map<String, Object> body = new HashMap<>();
        body.put("model", model);
        body.put("input", texts);
        body.put("dimensions", dimensions);
        body.put("encoding_format", "float");
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.setBearerAuth(apiKey);
        String url = baseUrl.endsWith("/v1") ? baseUrl + "/embeddings" : baseUrl + "/v1/embeddings";
        ResponseEntity<String> response = rest.postForEntity(url, new HttpEntity<>(body, headers), String.class);
        if (!response.getStatusCode().is2xxSuccessful() || response.getBody() == null)
            throw new IllegalStateException("embedding HTTP " + response.getStatusCode());
        JsonNode data = objectMapper.readTree(response.getBody()).path("data");
        if (!data.isArray() || data.size() != texts.size())
            throw new IllegalStateException("embedding response size mismatch");
        float[][] ordered = new float[texts.size()][];
        for (JsonNode item : data) {
            int index = item.path("index").asInt();
            JsonNode vector = item.path("embedding");
            float[] values = new float[vector.size()];
            for (int i = 0; i < vector.size(); i++) values[i] = (float) vector.get(i).asDouble();
            if (index >= 0 && index < ordered.length) ordered[index] = normalize(values);
        }
        List<float[]> result = new ArrayList<>();
        for (float[] vector : ordered) {
            if (vector == null) throw new IllegalStateException("embedding response missing index");
            result.add(vector);
        }
        return result;
    }

    private float[] hashEmbedding(String text) {
        float[] vector = new float[LOCAL_DIM];
        String normalized = text == null ? "" : text.toLowerCase(Locale.ROOT);
        int[] points = normalized.codePoints().toArray();
        for (int i = 0; i < points.length; i++) {
            add(vector, new String(points, i, 1), 1.0f);
            if (i + 1 < points.length) add(vector, new String(points, i, 2), 1.4f);
        }
        return normalize(vector);
    }

    private void add(float[] vector, String token, float weight) {
        int hash = token.hashCode();
        int index = Math.floorMod(hash, vector.length);
        vector[index] += (hash & 1) == 0 ? weight : -weight;
    }

    public static float[] normalize(float[] values) {
        double norm = 0;
        for (float value : values) norm += value * value;
        norm = Math.sqrt(norm);
        if (norm == 0) return values;
        for (int i = 0; i < values.length; i++) values[i] /= (float) norm;
        return values;
    }
}
