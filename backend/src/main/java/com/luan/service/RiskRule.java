package com.luan.service;

import com.luan.entity.DetectionDetail;

import java.util.List;
import java.util.Map;

/**
 * 风险规则引擎 v1 —— 可解释的业务规则, 不是模型置信度本身。
 * score = 最高类别严重度 + 目标数量加成 + 置信度加成, 详见 basis JSON。
 */
public class RiskRule {

    private static final Map<String, Integer> SEVERITY = Map.of(
            "D40", 85, "D20", 80, "D00", 60, "D10", 55);

    public static int severity(String cls) { return SEVERITY.getOrDefault(cls, 40); }

    public static String[] evaluate(List<DetectionDetail> details) {
        if (details == null || details.isEmpty())
            return new String[]{"low", "20", "{\"rule\":\"v1\",\"note\":\"未检出目标, 按低风险处理\"}"};
        int maxSev = 0; String maxCls = "";
        double confSum = 0;
        StringBuilder sb = new StringBuilder("{\"rule\":\"v1\",\"items\":[");
        for (DetectionDetail d : details) {
            int s = severity(d.getClassName());
            confSum += d.getConfidence();
            if (s > maxSev) { maxSev = s; maxCls = d.getClassName(); }
            sb.append("{\"class\":\"").append(d.getClassName())
              .append("\",\"conf\":").append(d.getConfidence())
              .append(",\"severity\":").append(s).append("},");
        }
        int n = details.size();
        double avg = confSum / n;
        int score = maxSev + Math.min(10, (n - 1) * 3) + (avg >= 0.7 ? 5 : 0);
        String level = score >= 80 ? "critical" : score >= 65 ? "high" : score >= 45 ? "medium" : "low";
        sb.setLength(sb.length() - 1);
        sb.append("],\"maxClass\":\"").append(maxCls)
          .append("\",\"count\":").append(n)
          .append(",\"avgConf\":").append(String.format("%.2f", avg))
          .append(",\"formula\":\"score=severity+countBonus+confBonus\"}");
        return new String[]{level, String.valueOf(Math.min(100, score)), sb.toString()};
    }
}
