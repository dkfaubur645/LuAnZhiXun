package com.luan.controller;

import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.dto.ActionDTO;
import com.luan.dto.AssignDTO;
import com.luan.entity.WorkOrder;
import com.luan.service.WorkOrderService;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api")
public class WorkOrderController {

    private final WorkOrderService workOrderService;

    /** 派单: 仅管理员 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/issues/{id}/order")
    public Result<WorkOrder> assign(@PathVariable Long id, @Valid @RequestBody AssignDTO dto) {
        return Result.ok(workOrderService.assign(id, dto));
    }

    /** 接单/开始维修: 管理员或处置人员（具体「是不是你的工单」由 Service 层判定） */
    @PreAuthorize("hasAnyRole('ADMIN','REPAIRER')")
    @PostMapping("/orders/{id}/start")
    public Result<WorkOrder> start(@PathVariable Long id) {
        return Result.ok(workOrderService.start(id));
    }

    /** 维修完成: 上传维修后现场照片 + 说明, 立即交给模型复核 */
    @PreAuthorize("hasAnyRole('ADMIN','REPAIRER')")
    @PostMapping("/orders/{id}/submit-repair")
    public Result<WorkOrder> submitRepair(@PathVariable Long id,
                                          @RequestParam("file") MultipartFile file,
                                          @RequestParam("remark") String remark) throws Exception {
        return Result.ok(workOrderService.submitRepair(id, file, remark));
    }

    /** 人工复检(管理员): 通过 -> 工单终止; 驳回 -> 退回重修 */
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/orders/{id}/manual-review")
    public Result<WorkOrder> manualReview(@PathVariable Long id, @RequestBody ActionDTO dto) {
        return Result.ok(workOrderService.manualReview(id, dto));
    }

    @GetMapping("/orders")
    public Result<?> page(@RequestParam(defaultValue = "1") long page,
                          @RequestParam(defaultValue = "10") long size,
                          @RequestParam(required = false) String status,
                          @RequestParam(required = false) String issueType) {
        return Result.ok(workOrderService.page(UserContext.role(), UserContext.userId(), status, issueType, page, size));
    }

    @GetMapping("/orders/{id}")
    public Result<?> get(@PathVariable Long id) { return Result.ok(workOrderService.get(id)); }

    public WorkOrderController(WorkOrderService workOrderService) {
        this.workOrderService = workOrderService;
    }
}
