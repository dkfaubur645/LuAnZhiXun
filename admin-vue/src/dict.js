/** 全局字典：类别中文、模型中文、工单状态、问题状态、风险等级 */

/** 与 RDD2022 数据集定义一致 */
export const CLASS_CN = {
  D00: '纵向裂缝',
  D10: '横向裂缝',
  D20: '龟裂',
  D40: '坑洞'
}

export const MODEL_CN = {
  'best_m512.pt': '路安·病害识别模型 V1',
}

export const RISK_META = {
  low: { text: '无风险', type: 'success', color: '#16a34a' },
  medium: { text: '中风险', type: 'warning', color: '#f59e0b' },
  high: { text: '高风险', type: 'danger', color: '#ef4444' },
  critical: { text: '严重风险', type: 'danger', color: '#b91c1c' }
}

/** 工单状态机：派单 -> 维修 -> 模型审核 -> 人工复检 -> 终止 */
export const ORDER_STATUS = {
  assigned: { text: '已派单', type: 'primary', color: '#1565c0', step: 1 },
  processing: { text: '维修中', type: 'warning', color: '#ef6c00', step: 2 },
  ai_passed: { text: '待人工复检', type: 'success', color: '#00897b', step: 3 },
  ai_rejected: { text: '模型驳回·需返工', type: 'danger', color: '#c62828', step: 2 },
  closed: { text: '已终止', type: 'info', color: '#2e7d32', step: 5 }
}

/** 问题状态机：检出 -> 人工审核(修/不修, 自动完成规则评估) -> 派单 -> 闭环 */
/** 检测框配色：按病害类别区分 */
export const CLASS_COLOR = {
  D00: '#f59e0b',
  D10: '#ef4444',
  D20: '#f97316',
  D40: '#ec4899'
}

/** 检测框样式：按原图尺寸换算成百分比定位 */
export const boxStyle = (b) => {
  const w = b.imageWidth, h = b.imageHeight
  if (!w || !h) return {}
  return {
    left: (b.boxX1 / w * 100) + '%',
    top: (b.boxY1 / h * 100) + '%',
    width: ((b.boxX2 - b.boxX1) / w * 100) + '%',
    height: ((b.boxY2 - b.boxY1) / h * 100) + '%',
    '--bc': CLASS_COLOR[b.className] || '#ff4d4f'
  }
}

export const ISSUE_STATUS = {
  open: { text: '待审核', type: 'warning', color: '#f59e0b' },
  assessed: { text: '待审核', type: 'primary', color: '#8b5cf6' },
  repair: { text: '待派单', type: 'primary', color: '#1565c0' },
  ignored: { text: '无需维修', type: 'info', color: '#64748b' },
  assigned: { text: '已派单', type: 'primary', color: '#1565c0' },
  disposed: { text: '已处置', type: 'success', color: '#00897b' },
  closed: { text: '已闭环', type: 'info', color: '#2e7d32' }
}

export const ISSUE_TYPE = {
  damage: { text: '病害监测', color: '#ef4444' }
}

export const ACTION_TEXT = {
  assign: '管理员派单',
  auto_assign: '双检一致自动派单',
  start: '维修人员接单',
  rework: '返工重新维修',
  submit_repair: '提交维修结果',
  ai_pass: '模型审核通过',
  ai_reject: '模型审核驳回',
  manual_pass: '人工复检通过',
  manual_reject: '人工复检驳回'
}

export const classCn = (c) => CLASS_CN[c] || c || '-'
export const modelCn = (m) => MODEL_CN[m] || m || '-'
export const orderStatus = (s) => ORDER_STATUS[s] || { text: s || '-', type: 'info', color: '#64748b', step: 0 }
export const issueStatus = (s) => ISSUE_STATUS[s] || { text: s || '-', type: 'info', color: '#64748b' }
export const riskMeta = (l) => RISK_META[l] || { text: '未评估', type: 'info', color: '#94a3b8' }
export const issueType = (t) => ISSUE_TYPE[t] || { text: t || '-', color: '#64748b' }
export const actionText = (a) => ACTION_TEXT[a] || a
export const fmtTime = (t) => (t ? String(t).replace('T', ' ').slice(0, 19) : '-')
export const pct = (v) => (v == null ? '-' : (v * 100).toFixed(1) + '%')
