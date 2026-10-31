package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.luan.common.BizException;
import com.luan.entity.Camera;
import com.luan.entity.DetectionRecord;
import com.luan.entity.User;
import com.luan.mapper.CameraMapper;
import com.luan.mapper.UserMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestTemplate;
import org.springframework.web.multipart.MultipartFile;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

@Service
public class CameraService {

    private static final Set<String> CONNECTION_TYPES = Set.of("push", "rtsp", "http");

    private final CameraMapper cameraMapper;
    private final UserMapper userMapper;
    private final DetectionService detectionService;
    private final CameraCredentialCipher cipher;
    private final SecureRandom random = new SecureRandom();

    @Value("${luan.camera.gateway-url:http://localhost:8400}")
    private String gatewayUrl;

    @Value("${luan.camera.ingest-self-url:http://localhost:8081}")
    private String ingestSelfUrl;

    @Value("${luan.camera.frame-interval-seconds:3}")
    private int frameIntervalSeconds;

    public Camera register(Camera camera, Long ownerUserId) {
        validateAndNormalize(camera);
        camera.setId(null);
        camera.setOwnerUserId(ownerUserId);
        camera.setStatus("offline");
        camera.setTotalUploads(0L);
        camera.setLastError(null);
        camera.setLastCheckTime(null);
        camera.setCreateTime(LocalDateTime.now());
        camera.setSourcePasswordCipher(cipher.encrypt(camera.getSourcePassword()));
        issueIngestToken(camera);
        cameraMapper.insert(camera);
        return camera;
    }

    public Map<String, Object> test(Long id) {
        Camera camera = require(id);
        Map<String, Object> result = callGateway(HttpMethod.POST, "/sources/test", sourcePayload(camera));
        camera.setLastCheckTime(LocalDateTime.now());
        camera.setLastError(Boolean.TRUE.equals(result.get("connected")) ? null : String.valueOf(result.get("message")));
        cameraMapper.updateById(camera);
        return result;
    }

    public Map<String, Object> start(Long id) {
        Camera camera = require(id);
        if ("push".equals(camera.getConnectionType()))
            throw new BizException("主动推送设备无需远程启动，请使用设备令牌上传帧");
        if (camera.getSourceUrl() == null || camera.getSourceUrl().isBlank())
            throw new BizException("摄像头未配置视频源地址");

        issueIngestToken(camera);
        cameraMapper.updateById(camera);
        Map<String, Object> payload = sourcePayload(camera);
        payload.put("cameraId", String.valueOf(camera.getId()));
        payload.put("ingestUrl", ingestSelfUrl.replaceAll("/+$", "")
                + "/api/cameras/" + camera.getId() + "/frames");
        payload.put("ingestToken", camera.getIngestToken());
        payload.put("frameIntervalSeconds", frameIntervalSeconds);
        Map<String, Object> result = callGateway(HttpMethod.POST, "/sources/start", payload);
        camera.setLastCheckTime(LocalDateTime.now());
        camera.setLastError(null);
        cameraMapper.updateById(camera);
        return result;
    }

    public Map<String, Object> stop(Long id) {
        require(id);
        return callGateway(HttpMethod.DELETE, "/sources/" + id, null);
    }

    public void delete(Long id) {
        Camera camera = require(id);
        if (!"push".equals(camera.getConnectionType())) {
            try {
                callGateway(HttpMethod.DELETE, "/sources/" + id, null);
            } catch (Exception ignored) {
                // 网关可能已经离线，设备台账仍应允许管理员删除
            }
        }
        cameraMapper.deleteById(id);
    }

    public Camera rotateToken(Long id) {
        Camera camera = require(id);
        issueIngestToken(camera);
        cameraMapper.updateById(camera);
        return camera;
    }

    public DetectionRecord ingest(Long id, String token, MultipartFile file) throws Exception {
        Camera camera = require(id);
        if (token == null || camera.getIngestTokenHash() == null
                || !MessageDigest.isEqual(tokenHash(token).getBytes(StandardCharsets.UTF_8),
                camera.getIngestTokenHash().getBytes(StandardCharsets.UTF_8)))
            throw new BizException(401, "摄像头令牌无效");

        Long ownerId = camera.getOwnerUserId();
        if (ownerId == null) {
            User admin = userMapper.selectOne(new QueryWrapper<User>()
                    .eq("role", "admin").orderByAsc("id").last("limit 1"));
            if (admin == null) throw new BizException("系统缺少管理员账号，无法接收摄像头帧");
            ownerId = admin.getId();
        }
        return detectionService.create(ownerId, file, camera.getId());
    }

    public Camera require(Long id) {
        Camera camera = cameraMapper.selectById(id);
        if (camera == null) throw new BizException("摄像头设备不存在");
        return camera;
    }

    private void validateAndNormalize(Camera camera) {
        if (camera.getCameraCode() == null || camera.getCameraCode().isBlank()
                || camera.getName() == null || camera.getName().isBlank())
            throw new BizException("设备编号与名称不能为空");

        String type = camera.getConnectionType() == null ? "push"
                : camera.getConnectionType().trim().toLowerCase(Locale.ROOT);
        if (!CONNECTION_TYPES.contains(type)) throw new BizException("connectionType 仅支持 push / rtsp / http");
        camera.setConnectionType(type);

        camera.setDetectionType("damage");

        if (!"push".equals(type)) {
            String url = camera.getSourceUrl() == null ? "" : camera.getSourceUrl().trim();
            String lower = url.toLowerCase(Locale.ROOT);
            if (!lower.startsWith("rtsp://") && !lower.startsWith("rtsps://")
                    && !lower.startsWith("http://") && !lower.startsWith("https://"))
                throw new BizException("视频源地址必须以 rtsp://、rtsps://、http:// 或 https:// 开头");
            camera.setSourceUrl(url);
        } else {
            camera.setSourceUrl(null);
            camera.setSourceUsername(null);
            camera.setSourcePassword(null);
        }
    }

    private void issueIngestToken(Camera camera) {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        String token = "cam_" + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        camera.setIngestToken(token);
        camera.setIngestTokenHash(tokenHash(token));
    }

    private String tokenHash(String token) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(token.getBytes(StandardCharsets.UTF_8));
            return java.util.HexFormat.of().formatHex(digest);
        } catch (Exception e) {
            throw new IllegalStateException("生成设备令牌摘要失败", e);
        }
    }

    private Map<String, Object> sourcePayload(Camera camera) {
        Map<String, Object> body = new HashMap<>();
        body.put("cameraId", String.valueOf(camera.getId()));
        body.put("connectionType", camera.getConnectionType());
        body.put("sourceUrl", camera.getSourceUrl());
        body.put("username", camera.getSourceUsername());
        body.put("password", cipher.decrypt(camera.getSourcePasswordCipher()));
        return body;
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> callGateway(HttpMethod method, String path, Map<String, Object> payload) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(3000);
        factory.setReadTimeout(15000);
        RestTemplate rest = new RestTemplate(factory);
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        try {
            ResponseEntity<Map> response = rest.exchange(
                    gatewayUrl.replaceAll("/+$", "") + path,
                    method,
                    new HttpEntity<>(payload, headers),
                    Map.class);
            if (!response.getStatusCode().is2xxSuccessful() || response.getBody() == null)
                throw new BizException("摄像头网关响应异常: " + response.getStatusCode());
            return response.getBody();
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            throw new BizException("无法连接摄像头网关（" + gatewayUrl + "）: " + e.getMessage());
        }
    }

    public CameraService(CameraMapper cameraMapper, UserMapper userMapper,
                         DetectionService detectionService, CameraCredentialCipher cipher) {
        this.cameraMapper = cameraMapper;
        this.userMapper = userMapper;
        this.detectionService = detectionService;
        this.cipher = cipher;
    }
}
