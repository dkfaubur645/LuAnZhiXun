package com.luan.controller;

import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.entity.DetectionRecord;
import com.luan.service.DetectionService;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/detect")
public class DetectionController {

    private final DetectionService detectionService;

    /** 上传图片并检测; ai.mode=real 时走真实推理服务, sim 时返回标记 SIM-MOCK 的模拟结果 */
    @PostMapping
    public Result<DetectionRecord> detect(@RequestParam("file") MultipartFile file,
                                          @RequestParam(value = "cameraId", required = false) Long cameraId) throws Exception {
        return Result.ok(detectionService.create(UserContext.userId(), file, cameraId));
    }

    @GetMapping
    public Result<?> page(@RequestParam(defaultValue = "1") long page,
                          @RequestParam(defaultValue = "10") long size) {
        return Result.ok(detectionService.page(UserContext.userId(), UserContext.role(), page, size));
    }

    @GetMapping("/{id}")
    public Result<?> get(@PathVariable Long id) {
        return Result.ok(detectionService.get(UserContext.userId(), UserContext.role(), id));
    }

    public DetectionController(DetectionService detectionService) {
        this.detectionService = detectionService;
    }
}
