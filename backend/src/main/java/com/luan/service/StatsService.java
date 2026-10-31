package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.luan.entity.*;
import com.luan.mapper.*;
import org.springframework.stereotype.Service;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@Service
public class StatsService {

    private final DetectionRecordMapper recordMapper;
    private final DetectionDetailMapper detailMapper;
    private final RoadIssueMapper issueMapper;
    private final WorkOrderMapper orderMapper;
    private final UserMapper userMapper;

    public Map<String, Object> overview() {
        Map<String, Object> m = new HashMap<>();
        m.put("totalRecords", recordMapper.selectCount(null));
        m.put("totalIssues", issueMapper.selectCount(null));
        m.put("totalOrders", orderMapper.selectCount(null));
        m.put("totalUsers", userMapper.selectCount(null));

        m.put("issuesByStatus", issueMapper.selectList(null).stream()
                .collect(Collectors.groupingBy(RoadIssue::getStatus, Collectors.counting())));
        m.put("recordsByRisk", recordMapper.selectList(null).stream()
                .collect(Collectors.groupingBy(r -> r.getRiskLevel() == null ? "unknown" : r.getRiskLevel(), Collectors.counting())));
        m.put("ordersByStatus", orderMapper.selectList(null).stream()
                .collect(Collectors.groupingBy(WorkOrder::getStatus, Collectors.counting())));

        List<DetectionDetail> details = detailMapper.selectList(null);
        m.put("boxesByClass", details.stream()
                .collect(Collectors.groupingBy(DetectionDetail::getClassName, Collectors.counting())));
        return m;
    }

    public StatsService(DetectionRecordMapper recordMapper, DetectionDetailMapper detailMapper, RoadIssueMapper issueMapper, WorkOrderMapper orderMapper, UserMapper userMapper) {
        this.recordMapper = recordMapper;
        this.detailMapper = detailMapper;
        this.issueMapper = issueMapper;
        this.orderMapper = orderMapper;
        this.userMapper = userMapper;
    }
}
