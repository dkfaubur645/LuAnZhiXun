package com.luan.controller;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.luan.common.BizException;
import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.entity.Camera;
import com.luan.entity.DetectionRecord;
import com.luan.mapper.CameraMapper;
import com.luan.service.CameraService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/cameras")
public class CameraController {

    private final CameraMapper cameraMapper;
    private final CameraService cameraService;

    /** 注册/录入监控摄像头设备 (仅 admin) */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping
    public Result<Camera> register(@RequestBody Camera camera) {
        return Result.ok(cameraService.register(camera, UserContext.userId()));
    }

    /** 设备列表 (所有登录用户可见); 按最近上传时间动态判定在线状态(5分钟内为在线) */
    @GetMapping
    public Result<List<Camera>> list(@RequestParam(required = false) String status) {
        QueryWrapper<Camera> qw = new QueryWrapper<>();
        if (status != null) qw.eq("status", status);
        qw.orderByDesc("create_time");
        List<Camera> all = cameraMapper.selectList(qw);
        LocalDateTime threshold = LocalDateTime.now().minusMinutes(5);
        for (Camera c : all) {
            if (c.getLastUploadTime() != null && c.getLastUploadTime().isAfter(threshold))
                c.setStatus("online");
            else
                c.setStatus("offline");
        }
        return Result.ok(all);
    }

    @GetMapping("/{id}")
    public Result<Camera> get(@PathVariable Long id) {
        return Result.ok(cameraMapper.selectById(id));
    }

    /** 摄像头心跳 / 上传回执: 标记在线并刷新最近上传时间 */
    @PostMapping("/{id}/heartbeat")
    public Result<Camera> heartbeat(@PathVariable Long id) {
        Camera c = cameraMapper.selectById(id);
        if (c == null) throw new BizException("设备不存在");
        c.setStatus("online");
        c.setLastUploadTime(LocalDateTime.now());
        cameraMapper.updateById(c);
        return Result.ok(c);
    }

    /** 测试摄像头源地址是否可连接（需要摄像头网关服务）。 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/{id}/test")
    public Result<Map<String, Object>> test(@PathVariable Long id) {
        return Result.ok(cameraService.test(id));
    }

    /** 通知局域网摄像头网关开始拉取 RTSP/HTTP 视频流并推送检测帧。 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/{id}/start")
    public Result<Map<String, Object>> start(@PathVariable Long id) {
        return Result.ok(cameraService.start(id));
    }

    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/{id}/stop")
    public Result<Map<String, Object>> stop(@PathVariable Long id) {
        return Result.ok(cameraService.stop(id));
    }

    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/{id}/rotate-token")
    public Result<Camera> rotateToken(@PathVariable Long id) {
        return Result.ok(cameraService.rotateToken(id));
    }

    @PreAuthorize("hasRole('ADMIN')")
    @DeleteMapping("/{id}")
    public Result<?> delete(@PathVariable Long id) {
        cameraService.delete(id);
        return Result.ok(Map.of("deleted", true, "cameraId", String.valueOf(id)));
    }

    /**
     * 摄像头/网关设备入口。使用摄像头专属令牌，不依赖管理员 JWT。
     * multipart: file，Header: X-Camera-Token
     */
    @PostMapping("/{id}/frames")
    public Result<DetectionRecord> ingest(@PathVariable Long id,
                                          @RequestHeader("X-Camera-Token") String token,
                                          @RequestPart("file") MultipartFile file) throws Exception {
        return Result.ok(cameraService.ingest(id, token, file));
    }

    public CameraController(CameraMapper cameraMapper, CameraService cameraService) {
        this.cameraMapper = cameraMapper;
        this.cameraService = cameraService;
    }
}
