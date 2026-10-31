/**
 * 与云端 Spring Boot 接口一一对应的数据结构。
 * 字段名与后端实体/返回体保持一致，避免二次转换。
 */

export interface ApiResult<T> {
  code: number;
  msg: string;
  data: T;
}

export interface UserInfo {
  id: string;
  username: string;
  nickname: string;
  role: string;
  phone?: string;
}

export interface LoginData {
  token: string;
  userId: string;
  nickname: string;
  role: string;
}

export interface PageData<T> {
  records: T[];
  total: number;
  size: number;
  current: number;
}

export interface DetectionRecord {
  id: string;
  userId: string;
  imageUrl: string;
  taskType: string;
  modelName: string;
  modelVersion: string;
  status: string;
  riskLevel: string;
  requestId: string;
  simulated: boolean;
  aiVerdict?: string;
  aiRiskLevel?: string;
  aiReason?: string;
  aiSuggestion?: string;
  aiCitations?: string;
  aiModel?: string;
  aiLatencyMs?: number;
  aiSource?: string;
  aiVisualDesc?: string;
  detailCount?: number;
  createTime: string;
}

export interface DetectionDetail {
  id: string;
  recordId: string;
  className: string;
  classIndex: number;
  confidence: number;
  boxX1: number;
  boxY1: number;
  boxX2: number;
  boxY2: number;
  imageWidth: number;
  imageHeight: number;
}

export interface DetectDetailData {
  record: DetectionRecord;
  details: DetectionDetail[];
}

export interface RoadIssue {
  id: string;
  recordId: string;
  userId: string;
  cameraId?: string;
  title: string;
  description: string;
  location: string;
  imageUrl: string;
  status: string;
  issueType?: string;
  className?: string;
  confidence?: number;
  severity?: string;
  aiVerdict?: string;
  aiRiskLevel?: string;
  aiReason?: string;
  aiSuggestion?: string;
  aiCitations?: string;
  aiModel?: string;
  aiSource?: string;
  aiVisualDesc?: string;
  reviewRemark?: string;
  reviewTime?: string;
  detectedClasses?: string[];
  detectionCount?: number;
  createTime: string;
}

export interface RiskAssessment {
  id: string;
  issueId: string;
  level: string;
  score: number;
  basis: string;
  evaluator: string;
  createTime: string;
}

export interface IssueDetailData {
  issue: RoadIssue;
  assessment: RiskAssessment | null;
  record?: DetectionRecord | null;
  details?: DetectionDetail[];
}

export interface WorkOrder {
  id: string;
  issueId: string;
  assigneeId: string;
  status: string;
  deadline: string;
  createTime: string;
  // 维修证据
  repairImageUrl?: string;
  repairRemark?: string;
  repairTime?: string;
  // 模型审核
  aiStatus?: string;
  aiConfidence?: number;
  aiBasis?: string;
  aiTime?: string;
  // 人工复检
  manualStatus?: string;
  manualRemark?: string;
  manualReviewer?: string;
  manualTime?: string;
  finishTime?: string;
  // 关联展示信息
  issueTitle?: string;
  issueLocation?: string;
  issueType?: string;
  className?: string;
  issueImageUrl?: string;
  severity?: string;
  assigneeName?: string;
  reviewerName?: string;
}

export interface WorkOrderLog {
  id: string;
  workOrderId: string;
  action: string;
  fromStatus: string;
  toStatus: string;
  operatorId: string;
  remark: string;
  createTime: string;
}

export interface WorkOrderDetailData {
  order: WorkOrder;
  logs: WorkOrderLog[];
}

export interface CameraDevice {
  id: string;
  cameraCode: string;
  name: string;
  location: string;
  status: string;
  totalUploads?: number;
  lastUploadTime?: string;
  connectionType?: string;
  sourceUrl?: string;
  sourceUsername?: string;
  sourcePassword?: string;
  lastError?: string;
}

export interface StatsOverview {
  totalRecords: number;
  totalIssues: number;
  totalOrders: number;
  totalUsers: number;
  issuesByStatus: Record<string, number>;
  ordersByStatus: Record<string, number>;
  recordsByRisk: Record<string, number>;
  boxesByClass: Record<string, number>;
}

export interface KnowledgeDocument {
  id: string;
  title: string;
  filename: string;
  sourceType: string;
  status: string;
  chunkCount: number;
  errorMessage?: string;
  createTime: string;
}

export interface KnowledgeStats {
  documents: number;
  chunks: number;
  vectors: number;
  embeddingRemote: boolean;
  embeddingModel: string;
  cacheChunks: number;
  mode: string;
  topK: number;
}

export interface KnowledgeHit {
  chunkId: string;
  documentId: string;
  title: string;
  source: string;
  content: string;
  citation: string;
  score: number;
  vectorScore: number;
  lexicalScore: number;
  directScore: number;
}

/** 类别中文名映射：与 RDD2022 定义一致 */
export function classLabel(cls: string): string {
  if (cls === 'D00') return '纵向裂缝';
  if (cls === 'D10') return '横向裂缝';
  if (cls === 'D20') return '龟裂';
  if (cls === 'D40') return '坑洞';
  return cls;
}

export function riskLabel(level: string): string {
  if (level === 'critical') return '极高';
  if (level === 'high') return '高';
  if (level === 'medium') return '中';
  if (level === 'low') return '低';
  return '未评估';
}

export function riskColor(level: string): string {
  if (level === 'critical') return '#C62828';
  if (level === 'high') return '#E64A19';
  if (level === 'medium') return '#EF6C00';
  if (level === 'low') return '#2E7D32';
  return '#757575';
}

/** 工单状态机：派单 -> 维修 -> 模型审核 -> 人工复检 -> 终止 */
export function orderStatusLabel(status: string): string {
  if (status === 'assigned') return '待接单';
  if (status === 'processing') return '维修中';
  if (status === 'ai_passed') return '待人工复检';
  if (status === 'ai_rejected') return '模型驳回·需返工';
  if (status === 'closed') return '已终止';
  return status;
}

export function orderStatusColor(status: string): string {
  if (status === 'assigned') return '#1565C0';
  if (status === 'processing') return '#EF6C00';
  if (status === 'ai_passed') return '#00897B';
  if (status === 'ai_rejected') return '#C62828';
  if (status === 'closed') return '#2E7D32';
  return '#757575';
}

export function actionLabel(action: string): string {
  if (action === 'assign') return '管理员派单';
  if (action === 'auto_assign') return '双检一致自动派单';
  if (action === 'start') return '接单开始维修';
  if (action === 'rework') return '返工重新维修';
  if (action === 'submit_repair') return '提交维修结果';
  if (action === 'ai_pass') return '模型审核通过';
  if (action === 'ai_reject') return '模型审核驳回';
  if (action === 'manual_pass') return '人工复检通过';
  if (action === 'manual_reject') return '人工复检驳回';
  return action;
}

export function issueTypeLabel(t: string): string {
  if (t === 'damage') return '病害监测';
  return t;
}

export function issueStatusLabel(status: string): string {
  if (status === 'open') return '待评估';
  if (status === 'assessed') return '待人工审核';
  if (status === 'repair') return '待派单';
  if (status === 'ignored') return '无需维修';
  if (status === 'assigned') return '已派单';
  if (status === 'disposed') return '已处置';
  if (status === 'closed') return '已闭环';
  return status;
}
