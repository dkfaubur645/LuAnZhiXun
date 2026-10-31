package com.luan.controller;

import com.luan.common.Result;
import com.luan.service.StatsService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/stats")
public class StatsController {

    private final StatsService statsService;

    /** 后台统计: 全部来自数据库实时查询 */
    @GetMapping("/overview")
    public Result<?> overview() { return Result.ok(statsService.overview()); }

    public StatsController(StatsService statsService) {
        this.statsService = statsService;
    }
}
