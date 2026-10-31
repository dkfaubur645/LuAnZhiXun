package com.luan.controller;

import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.dto.IssueCreateDTO;
import com.luan.entity.RoadIssue;
import com.luan.entity.RiskAssessment;
import com.luan.service.IssueService;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/issues")
public class IssueController {

    private final IssueService issueService;

    @PostMapping
    public Result<RoadIssue> create(@Valid @RequestBody IssueCreateDTO dto) {
        return Result.ok(issueService.create(UserContext.userId(), dto));
    }

    @GetMapping
    public Result<?> page(@RequestParam(required = false) String status,
                          @RequestParam(required = false) String issueType,
                          @RequestParam(defaultValue = "1") long page,
                          @RequestParam(defaultValue = "10") long size) {
        return Result.ok(issueService.page(UserContext.role(), UserContext.userId(), status, issueType, page, size));
    }

    @GetMapping("/{id}")
    public Result<?> get(@PathVariable Long id) { return Result.ok(issueService.get(id)); }

    /** 风险评估: admin 或上报人 */
    @PostMapping("/{id}/assess")
    public Result<RiskAssessment> assess(@PathVariable Long id) {
        return Result.ok(issueService.assess(id));
    }

    /** 人工审核: 评估后管理员判断修/不修, 仅管理员。pass=true 可派单, false 标记无需维修 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/{id}/review")
    public Result<RoadIssue> review(@PathVariable Long id, @RequestBody java.util.Map<String, Object> body) {
        boolean pass = Boolean.parseBoolean(String.valueOf(body.get("pass")));
        String remark = body.get("remark") == null ? null : String.valueOf(body.get("remark"));
        return Result.ok(issueService.review(id, pass, remark));
    }

    /** 运维: 从历史检测记录归集问题(仅管理员), 用于新功能上线后补齐数据 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/backfill")
    public Result<?> backfill() {
        int n = issueService.backfill();
        return Result.ok(java.util.Map.of("created", n));
    }

    public IssueController(IssueService issueService) {
        this.issueService = issueService;
    }
}
