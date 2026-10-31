<template>
  <div class="page">
    <div class="card">
      <div class="bar">
        <div class="card-title">
          <span class="title-bar"></span>
          <span class="title-text">风险审核队列</span>
          <span class="title-sub">双检一致自动派单 · 单方检出转人工审核</span>
        </div>
        <el-button type="primary" :icon="Refresh" @click="load()" round>刷新</el-button>
      </div>

      <div class="seg">
        <button v-for="s in typeSegs" :key="s.key" class="seg-item" :class="{ on: type === s.key }"
                @click="switchType(s.key)">
          <i class="dot" :style="{ background: s.color }"></i>{{ s.text }}
        </button>
      </div>

      <el-table :data="list" v-loading="loading" style="width:100%">
        <el-table-column label="证据图" width="96">
          <template #default="{ row }">
            <div class="thumb-wrap" @click="showDetail(row)">
              <img v-if="row.imageUrl" :src="row.imageUrl" class="thumb" loading="lazy" />
              <div v-else class="thumb thumb-none">无图</div>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="问题" min-width="300">
          <template #default="{ row }">
            <div class="cell-issue">
              <span class="iss-title">{{ row.title }}</span>
              <span class="iss-loc"><el-icon><Location /></el-icon>{{ row.location || '-' }}</span>
              <span v-if="detectionNames(row).length" class="iss-detect">
                检出：<b>{{ detectionNames(row).join('、') }}</b>
                <em v-if="row.detectionCount > 1">共 {{ row.detectionCount }} 处</em>
              </span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="类型" width="210">
          <template #default="{ row }">
            <div class="chip-col">
              <span class="chip" :style="chipStyle(issueType(row.issueType).color)">
                {{ issueType(row.issueType).text }}
              </span>
              <span v-for="name in detectionNames(row)" :key="name" class="chip" :style="chipStyle('#64748b')">
                {{ name }}
              </span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="风险等级" width="120">
          <template #default="{ row }">
            <span class="risk" :style="{ color: riskMeta(row.severity).color }">
              ● {{ riskMeta(row.severity).text }}
            </span>
          </template>
        </el-table-column>
        <el-table-column label="双检" width="132">
          <template #default="{ row }">
            <div v-if="row.aiVerdict" class="dc-cell">
              <span class="dc-v" :style="aiChipStyle(row.aiVerdict)">{{ aiMeta(row.aiVerdict).short }}</span>
              <span v-if="row.aiRiskLevel && row.aiRiskLevel !== row.severity" class="dc-flag">分歧</span>
            </div>
            <span v-else class="dc-none">—</span>
          </template>
        </el-table-column>
        <el-table-column label="置信度" width="100">
          <template #default="{ row }">{{ pct(row.confidence) }}</template>
        </el-table-column>
        <el-table-column label="状态" width="120">
          <template #default="{ row }">
            <span class="status-pill" :style="pillStyle(issueStatus(row.status).color)">
              {{ issueStatus(row.status).text }}
            </span>
          </template>
        </el-table-column>
        <el-table-column label="发现时间" width="170">
          <template #default="{ row }">{{ fmtTime(row.createTime) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="220" fixed="right">
          <template #default="{ row }">
            <el-button size="small" :icon="View" @click="showDetail(row)">详情</el-button>
            <el-button size="small" type="primary"
                       v-if="row.status === 'open' || row.status === 'assessed'"
                       @click="openReview(row)">审核</el-button>
            <el-button size="small" type="success" v-if="row.status === 'repair'"
                       @click="openAssign(row)">派单</el-button>
          </template>
        </el-table-column>
        <template #empty>
          <el-empty description="暂无问题：双检结果确认病害后会进入对应处理流程" />
        </template>
      </el-table>

      <div class="pager">
        <el-pagination layout="prev, pager, next" :total="total" :page-size="size"
                       v-model:current-page="page" @current-change="load" />
      </div>
    </div>

    <!-- 问题详情 -->
    <el-dialog v-model="visible" width="min(1120px, 94vw)" top="4vh"
               class="iss-dialog" append-to-body :show-close="false">
      <template #header>
        <div class="ord-head">
          <div class="ord-icon warn"><el-icon><Warning /></el-icon></div>
          <div class="ord-titles">
            <div class="ord-t">问题 <b>#{{ current?.id }}</b></div>
            <div class="ord-s">{{ current?.title }} · {{ fmtTime(current?.createTime) }}</div>
          </div>
          <div class="ord-tags">
            <span class="status-pill" :style="pillStyle(issueStatus(current?.status).color)">
              {{ issueStatus(current?.status).text }}
            </span>
          </div>
          <button class="close-x" type="button" aria-label="关闭" @click="visible = false">✕</button>
        </div>
      </template>

      <div class="iss-body" v-if="current">
        <div class="left">
          <div class="cmp-h">巡检证据图<span class="cmp-h-sub">（检测框已按类别配色标注）</span></div>
          <div class="cmp-img" :class="{ empty: !current.imageUrl }">
            <div class="img-box" v-if="current.imageUrl">
              <img :src="current.imageUrl" alt="巡检证据图" draggable="false" />
              <div v-for="(d, i) in details" :key="i" class="bbox" :style="boxStyle(d)">
                <i class="corner tl"></i><i class="corner tr"></i>
                <i class="corner bl"></i><i class="corner br"></i>
                <span class="bbox-label">{{ classCn(d.className) }} · {{ pct(d.confidence) }}</span>
              </div>
            </div>
            <div v-else class="cmp-empty">无图片</div>
          </div>
          <div class="meta">
            <span><el-icon><Location /></el-icon>{{ current.location || '-' }}</span>
            <span><el-icon><Clock /></el-icon>{{ fmtTime(current.createTime) }}</span>
          </div>
        </div>
        <div class="right">
          <div class="sec-title">风险等级</div>
          <div class="risk-box" :style="{ borderColor: riskMeta(assessment?.level || current.severity).color }">
            <div class="rb-l" :style="{ color: riskMeta(assessment?.level || current.severity).color }">
              {{ riskMeta(assessment?.level || current.severity).text }}
            </div>
            <div class="rb-s" v-if="assessment">评分 {{ assessment.score }} · {{ assessment.evaluator }}</div>
            <div class="rb-s" v-else>尚未评估，人工审核时将自动完成规则评估</div>
          </div>

          <div class="sec-title">检出目标</div>
          <div class="targets">
            <div v-for="(d, i) in details" :key="i" class="tg">
              <span class="tg-c">{{ classCn(d.className) }}</span>
              <div class="tg-bar"><i :style="{ width: (d.confidence * 100) + '%' }"></i></div>
              <span class="tg-p">{{ pct(d.confidence) }}</span>
            </div>
            <el-empty v-if="!details.length" description="无检出目标" :image-size="50" />
          </div>

          <template v-if="current.aiSource || details.length">
            <div class="sec-title">双检研判</div>
            <DualCheck :record="current" :details="details" />
          </template>

          <template v-if="current.reviewTime">
            <div class="sec-title">人工审核</div>
            <div class="review-box" :class="current.status === 'ignored' ? 'no' : 'yes'">
              <div class="rv-l">{{ current.status === 'ignored' ? '✕ 无需维修' : '✓ 确认维修' }}</div>
              <div class="rv-s">{{ current.reviewRemark || '（未填写审核意见）' }}</div>
              <div class="rv-t">{{ fmtTime(current.reviewTime) }}</div>
            </div>
          </template>

          <div class="sec-title">处置说明</div>
          <div class="desc">{{ current.description || '-' }}</div>
        </div>
      </div>

      <template #footer>
        <div class="dlg-foot">
          <el-button @click="visible = false">关闭</el-button>
          <el-button type="primary"
                     v-if="current?.status === 'open' || current?.status === 'assessed'"
                     @click="openReview(current)">人工审核</el-button>
          <el-button type="success" v-if="current?.status === 'repair'" @click="openAssign(current)">派单</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 人工审核：评估后管理员判断修/不修 -->
    <el-dialog v-model="reviewVisible" width="520px" top="12vh" class="rv-dialog" append-to-body>
      <template #header>
        <div class="rv-head">
          <div class="rv-title">人工审核 · 是否达到维修标准</div>
          <div class="rv-sub">{{ current?.title }}</div>
        </div>
      </template>

      <div class="rv-body" v-if="current">
        <div class="rv-assess" v-if="assessment">
          <span class="rv-k">模型评估</span>
          <span class="rv-v" :style="{ color: riskMeta(assessment.level).color }">
            {{ riskMeta(assessment.level).text }}（{{ assessment.score }} 分）
          </span>
        </div>
        <div class="rv-basis" v-if="reviewBasis">
          <div class="rb-head">
            <span>评估依据</span>
            <small>{{ assessment?.evaluator || 'rule_v1' }}</small>
          </div>
          <div v-if="reviewBasis.items?.length" class="rb-items">
            <div v-for="(item, i) in reviewBasis.items" :key="i" class="rb-item">
              <span class="rb-name">{{ classCn(item.class) }}</span>
              <span class="rb-conf">置信度 {{ pct(item.conf) }}</span>
              <span class="rb-sev">严重度 {{ item.severity }}</span>
            </div>
          </div>
          <div v-else class="rb-none">{{ reviewBasis.note || '未检出目标，按低风险处理' }}</div>
          <div class="rb-summary" v-if="reviewBasis.items?.length">
            <span>最高类别 <b>{{ classCn(reviewBasis.maxClass) }}</b></span>
            <span>检出 <b>{{ reviewBasis.count }}</b> 处</span>
            <span>平均置信度 <b>{{ pct(reviewBasis.avgConf) }}</b></span>
          </div>
          <div class="rb-formula" v-if="reviewBasis.items?.length">
            计分方式：最高病害严重度 + 数量加成 + 置信度加成
          </div>
        </div>

        <div class="rv-choice">
          <div class="rv-opt" :class="{ on: reviewForm.pass === true, yes: true }" @click="reviewForm.pass = true">
            <div class="rv-opt-t">✓ 确认维修</div>
            <div class="rv-opt-s">达到维修标准，审核通过后可派单</div>
          </div>
          <div class="rv-opt" :class="{ on: reviewForm.pass === false, no: true }" @click="reviewForm.pass = false">
            <div class="rv-opt-t">✕ 无需维修</div>
            <div class="rv-opt-s">未达标准 / 误报，该问题终结不派单</div>
          </div>
        </div>

        <el-input v-model="reviewForm.remark" type="textarea" :rows="3"
                  placeholder="审核意见（如：坑洞面积较大需尽快处置 / 轻微裂缝暂不处理，持续观察）" />
      </div>

      <template #footer>
        <el-button @click="reviewVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submitReview">提交审核结论</el-button>
      </template>
    </el-dialog>

    <!-- 派单 -->
    <el-dialog v-model="assignVisible" title="派发工单" width="440px" append-to-body>
      <el-form label-width="100px">
        <el-form-item label="维修人员">
          <el-select v-model="assignForm.assigneeId" placeholder="选择维修人员" style="width:100%">
            <el-option v-for="u in repairers" :key="u.id" :label="u.nickname || u.username" :value="u.id" />
          </el-select>
        </el-form-item>
        <el-form-item label="完成时限">
          <el-tag type="warning" effect="light">系统固定 24 小时</el-tag>
        </el-form-item>
        <el-form-item label="问题">
          <div class="assign-tip">{{ current?.title }}</div>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="assignVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submitAssign">确认派单</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { Refresh, View, Warning, Location, Clock } from '@element-plus/icons-vue'
import api from '../api'
import { issueStatus, issueType, classCn, riskMeta, fmtTime, pct, boxStyle } from '../dict'
import DualCheck from '../components/DualCheck.vue'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const list = ref([])
const total = ref(0)
const page = ref(1)
const size = ref(20)
const loading = ref(false)
const type = ref('all')

const visible = ref(false)
const current = ref(null)
const assessment = ref(null)
const details = ref([])

const assignVisible = ref(false)
const assignForm = ref({ assigneeId: null })
const repairers = ref([])
const submitting = ref(false)

const reviewVisible = ref(false)
const reviewForm = ref({ pass: null, remark: '' })

const reviewBasis = computed(() => {
  const raw = assessment.value?.basis
  if (!raw) return null
  try {
    return typeof raw === 'string' ? JSON.parse(raw) : raw
  } catch {
    return { note: '评估依据暂时无法解析' }
  }
})

const typeSegs = [
  { key: 'all', text: '全部', color: '#64748b' },
  { key: 'damage', text: '病害监测', color: '#ef4444' }
]

const chipStyle = (c) => ({ color: c, background: c + '14', borderColor: c + '33' })
const pillStyle = (c) => ({ color: '#fff', background: c })

/** 双检第二检（大模型）结论的展示元信息 */
const AI_META = {
  confirm: { text: '✓ 大模型确认：属实，建议处置', short: '确认属实', cls: 'yes', color: '#16a34a' },
  reject: { text: '✕ 大模型判定：疑似误报，无需处置', short: '判定误报', cls: 'no', color: '#64748b' },
  uncertain: { text: '? 大模型存疑：信息不足，建议人工复核', short: '存疑待核', cls: 'un', color: '#f59e0b' }
}
const aiMeta = (v) => AI_META[v] || AI_META.uncertain
const aiChipStyle = (v) => {
  const c = aiMeta(v).color
  return { color: c, background: c + '14', borderColor: c + '40' }
}

/** 列表展示该检测帧实际检出的全部类别；AI 漏检场景使用明确文案。 */
function detectionNames(row) {
  const codes = row?.detectedClasses?.length
    ? row.detectedClasses
    : (row?.className ? [row.className] : [])
  const names = [...new Set(codes.map(classCn).filter(Boolean))]
  if (names.length) return names
  if (row?.aiVerdict === 'confirm' || row?.aiVerdict === 'uncertain') {
    return ['疑似漏检病害']
  }
  return []
}

/**
 * 人工审核准入：
 * AI 单方检出、AI 存疑、或 YOLO 有目标但 AI 判无风险时进入人工审核。
 * 双检一致确认的目标由后端直接自动派单。
 */
function isEligibleReview(row) {
  if (row?.status !== 'open' && row?.status !== 'assessed') return true
  const yoloPositive = (row?.detectionCount || 0) > 0 || !!row?.className
  if (row?.aiVerdict === 'confirm' || row?.aiVerdict === 'uncertain') return true
  return yoloPositive && row?.aiVerdict === 'reject'
}

function switchType(k) {
  type.value = k
  page.value = 1
  load()
}

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    const data = await api.issues({ page: page.value, size: size.value, issueType: type.value })
    const filtered = (data.records || []).filter(isEligibleReview)
    list.value = filtered
    total.value = Math.max(0, data.total - ((data.records || []).length - filtered.length))
    if (!repairers.value.length) {
      repairers.value = await api.users('repairer').catch(() => [])
    }
  } finally {
    if (!silent) loading.value = false
  }
}

async function refreshLive() {
  await load(true)
  if (!visible.value || !current.value?.id) return
  const d = await api.issueDetail(current.value.id)
  current.value = d.issue
  assessment.value = d.assessment
  details.value = d.details || []
}

async function showDetail(row) {
  const d = await api.issueDetail(row.id)
  current.value = d.issue
  assessment.value = d.assessment
  details.value = d.details || []
  visible.value = true
}

/** 打开人工审核：未评估的问题先自动完成规则评估，审核时直接看结果 */
async function openReview(row) {
  const id = row.id
  let d = await api.issueDetail(id)
  if (!d.assessment) {
    try { await api.assess(id) } catch (e) { /* 已评估过则忽略 */ }
    d = await api.issueDetail(id)
  }
  current.value = d.issue
  assessment.value = d.assessment
  details.value = d.details || []
  reviewForm.value = { pass: null, remark: '' }
  reviewVisible.value = true
}

async function submitReview() {
  if (reviewForm.value.pass === null) {
    ElMessage.warning('请先选择「确认维修」或「无需维修」')
    return
  }
  submitting.value = true
  try {
    const updated = await api.reviewIssue(current.value.id, reviewForm.value)
    ElMessage.success(reviewForm.value.pass ? '已确认维修，可以派单了' : '已标记无需维修，该问题终结')
    reviewVisible.value = false
    if (visible.value) {
      // 详情弹窗开着的话同步刷新
      const d = await api.issueDetail(updated.id)
      current.value = d.issue
      assessment.value = d.assessment
      details.value = d.details || []
    }
    load()
  } finally {
    submitting.value = false
  }
}

function openAssign(row) {
  current.value = row
  assignForm.value = { assigneeId: repairers.value[0]?.id || null }
  assignVisible.value = true
}

async function submitAssign() {
  if (!assignForm.value.assigneeId) {
    ElMessage.warning('请选择维修人员')
    return
  }
  submitting.value = true
  try {
    await api.assign(current.value.id, assignForm.value)
    ElMessage.success('已派单，处理时限固定为 24 小时')
    assignVisible.value = false
    visible.value = false
    load()
  } finally {
    submitting.value = false
  }
}

onMounted(load)
useAutoRefresh(refreshLive)
</script>

<style scoped>
.page { padding: 0; }
.card { position: relative; overflow: hidden; background: rgba(255,255,255,.9); border-radius: 18px;
  padding: 18px 20px; border: 1px solid rgba(170, 192, 214, .24);
  box-shadow: 0 16px 38px rgba(19,48,78,.065); backdrop-filter: blur(8px); }
.card::before { content: ''; position: absolute; left: 0; right: 0; top: 0; height: 2px;
  background: linear-gradient(90deg, #f59e0b, #ef5d6b, transparent 72%); }
.bar { display: flex; align-items: center; justify-content: space-between; margin-bottom: 14px; }
.card-title { display: flex; align-items: center; gap: 10px; }
.title-bar { width: 4px; height: 18px; border-radius: 3px;
  background: linear-gradient(180deg, #f59e0b, #ef4444); box-shadow: 0 0 10px rgba(245,158,11,.28); }
.title-text { font-size: 17px; font-weight: 800; color: #14283e; letter-spacing: -.02em; }
.title-sub { font-size: 11px; color: #8496aa; }

.seg { display: flex; gap: 8px; margin-bottom: 14px; }
.seg-item { display: inline-flex; align-items: center; gap: 6px; padding: 7px 15px;
  border: 1px solid rgba(176,195,216,.35); background: rgba(255,255,255,.72); border-radius: 20px; cursor: pointer;
  font-size: 12px; color: #52677d; transition: all .18s; }
.seg-item:hover { border-color: #f59e0b; color: #f59e0b; }
.seg-item.on { background: linear-gradient(135deg, #ef9b28, #ef5d6b); color: #fff; border-color: transparent;
  box-shadow: 0 7px 16px rgba(239,93,107,.22); }
.seg-item .dot { width: 7px; height: 7px; border-radius: 50%; }
.seg-item.on .dot { box-shadow: 0 0 0 2px rgba(255,255,255,.45); }

/* 隐藏 el-dialog 默认关闭按钮: 头部已有自定义关闭键, 避免两个叉 */
.iss-dialog :deep(.el-dialog__headerbtn) { display: none; }
.iss-dialog :deep(.el-dialog) { border-radius: 16px; overflow: hidden; }

.thumb-wrap { width: 72px; height: 50px; border-radius: 6px; overflow: hidden; cursor: zoom-in;
  border: 1px solid #e2e8f0; }
.thumb { width: 100%; height: 100%; object-fit: cover; display: block; transition: transform .2s; }
.thumb-wrap:hover .thumb { transform: scale(1.08); }
.thumb-none { display: flex; align-items: center; justify-content: center;
  font-size: 11px; color: #94a3b8; background: #f1f5f9; }

.cell-issue { display: flex; flex-direction: column; }
.iss-title { font-size: 13px; color: #1e293b; font-weight: 600; }
.iss-loc { font-size: 11px; color: #94a3b8; margin-top: 2px; display: flex; align-items: center; gap: 3px; }
.iss-detect { font-size: 11px; color: #475569; margin-top: 5px; line-height: 1.45; }
.iss-detect b { color: #0f766e; font-weight: 700; }
.iss-detect em { margin-left: 6px; color: #94a3b8; font-style: normal; }
.chip-col { display: flex; flex-wrap: wrap; gap: 4px; }
.chip { font-size: 11px; padding: 1px 8px; border-radius: 10px; border: 1px solid;
  white-space: nowrap; flex-shrink: 0; }
.risk { font-size: 12px; font-weight: 600; }
.status-pill { font-size: 12px; padding: 3px 10px; border-radius: 12px; font-weight: 600; }
.pager { margin-top: 14px; display: flex; justify-content: flex-end; }

.ord-head { display: flex; align-items: center; gap: 12px; padding: 14px 20px;
  background: linear-gradient(135deg, #1f2937, #7c2d12); margin: -20px -20px 0; }
.ord-icon { width: 38px; height: 38px; border-radius: 11px; display: flex; align-items: center;
  justify-content: center; background: linear-gradient(135deg, #f59e0b, #ef4444); color: #fff; font-size: 19px; }
.ord-titles { flex: 1; }
.ord-t { font-size: 15px; color: #e2e8f0; }
.ord-t b { color: #fff; }
.ord-s { font-size: 12px; color: #cbd5e1; margin-top: 2px; }
.close-x { width: 28px; height: 28px; border-radius: 8px; border: none; cursor: pointer;
  background: rgba(255,255,255,.12); color: #e2e8f0; font-size: 13px; }
.close-x:hover { background: #ef4444; color: #fff; }

.iss-body { display: grid; grid-template-columns: minmax(0, 1.08fr) minmax(340px, .92fr);
  align-items: start; gap: 22px; padding-top: 8px; }
.left { min-width: 0; }
.right { min-width: 0; max-height: 66vh; overflow-y: auto; padding-right: 4px; }
.cmp-h { font-size: 12px; color: #64748b; margin-bottom: 6px; font-weight: 600; }
.cmp-h-sub { font-weight: 400; color: #94a3b8; font-size: 11px; }
.cmp-img { border-radius: 12px; overflow: hidden; background: linear-gradient(145deg, #f8fafc, #eef2f7);
  border: 1px solid #e2e8f0; padding: 10px; display: flex; align-items: center; justify-content: center; }
.cmp-img.empty { min-height: 260px; }
.img-box { position: relative; display: inline-block; max-width: 100%; line-height: 0;
  border-radius: 9px; overflow: hidden; background: #0b1220; box-shadow: 0 8px 24px rgba(15,23,42,.18); }
.img-box img { display: block; max-width: 100%; max-height: 56vh; width: auto; height: auto;
  pointer-events: none; -webkit-user-drag: none; }
.cmp-empty { color: #64748b; font-size: 12px; }

/* 检测框: 与检测记录页一致的瞄准角标风格 */
.bbox { position: absolute; border: 1.5px solid var(--bc); box-sizing: border-box;
  box-shadow: 0 0 12px var(--bc); }
.corner { position: absolute; width: 13px; height: 13px; border: 2.5px solid var(--bc); }
.corner.tl { top: -3px; left: -3px; border-right: none; border-bottom: none; }
.corner.tr { top: -3px; right: -3px; border-left: none; border-bottom: none; }
.corner.bl { bottom: -3px; left: -3px; border-right: none; border-top: none; }
.corner.br { bottom: -3px; right: -3px; border-left: none; border-top: none; }
.bbox-label {
  position: absolute; top: -26px; left: -2px;
  font-size: 11px; line-height: 1; color: #fff; font-weight: 700;
  background: var(--bc); padding: 4px 8px; border-radius: 6px; white-space: nowrap;
  box-shadow: 0 3px 8px rgba(0,0,0,.35); letter-spacing: .3px;
}
.meta { display: flex; gap: 16px; margin-top: 10px; font-size: 12px; color: #64748b; }
.meta span { display: inline-flex; align-items: center; gap: 4px; }

.sec-title { font-size: 13px; font-weight: 700; color: #334155; margin: 12px 0 8px; }
.sec-title:first-child { margin-top: 0; }
.risk-box { border: 1px solid #e2e8f0; border-left-width: 4px; border-radius: 8px; padding: 10px 12px; }
.rb-l { font-size: 15px; font-weight: 700; }
.rb-s { font-size: 11px; color: #94a3b8; margin-top: 3px; }
.targets { display: flex; flex-direction: column; gap: 8px; }
.tg { display: flex; align-items: center; gap: 8px; }
.tg-c { font-size: 12px; color: #334155; width: 72px; }
.tg-bar { flex: 1; height: 6px; background: #eef2f7; border-radius: 4px; overflow: hidden; }
.tg-bar i { display: block; height: 100%; background: linear-gradient(90deg, #0ea5e9, #1e3a8a); }
.tg-p { font-size: 11px; color: #64748b; width: 44px; text-align: right; }
.desc { font-size: 12px; color: #475569; line-height: 1.7; background: #f8fafc;
  border-radius: 8px; padding: 10px 12px; }
.assign-tip { font-size: 12px; color: #475569; }
.dlg-foot { display: flex; justify-content: flex-end; gap: 10px; }

/* ===== 人工审核弹窗 ===== */
.rv-head { padding: 2px 0; }
.rv-title { font-size: 16px; font-weight: 700; color: #1e293b; }
.rv-sub { font-size: 12px; color: #94a3b8; margin-top: 3px; }
.rv-assess { display: flex; align-items: center; gap: 10px; margin-bottom: 6px; }
.rv-k { font-size: 12px; color: #64748b; }
.rv-v { font-size: 15px; font-weight: 700; }
.rv-basis {
  margin-bottom: 14px; padding: 12px;
  border: 1px solid #e6edf5; border-radius: 11px;
  background: linear-gradient(145deg, #f8fafc, #ffffff);
}
.rb-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 8px; }
.rb-head span { font-size: 12px; font-weight: 700; color: #334155; }
.rb-head small { font-size: 10px; color: #94a3b8; font-family: ui-monospace, Menlo, Consolas, monospace; }
.rb-items { display: flex; flex-direction: column; gap: 5px; }
.rb-item {
  display: grid; grid-template-columns: minmax(80px, 1fr) auto auto;
  align-items: center; gap: 8px; padding: 7px 9px;
  border: 1px solid #edf2f7; border-radius: 7px;
  background: #fff; font-size: 11px; color: #64748b;
}
.rb-name { font-weight: 700; color: #334155; }
.rb-conf { color: #475569; }
.rb-sev {
  min-width: 62px; text-align: center; padding: 1px 6px;
  border-radius: 9px; background: #f1f5f9; color: #64748b;
}
.rb-none { padding: 8px 2px; font-size: 11px; color: #94a3b8; }
.rb-summary {
  display: flex; flex-wrap: wrap; gap: 6px;
  margin-top: 9px; padding-top: 9px; border-top: 1px dashed #e2e8f0;
}
.rb-summary span {
  padding: 3px 8px; border-radius: 10px;
  background: #eef6ff; color: #64748b; font-size: 10px;
}
.rb-summary b { color: #1d4ed8; font-weight: 700; }
.rb-formula { margin-top: 7px; font-size: 10px; color: #94a3b8; }
.rv-choice { display: flex; gap: 12px; margin-bottom: 14px; }
.rv-opt { flex: 1; border: 2px solid #e2e8f0; border-radius: 12px; padding: 14px;
  cursor: pointer; transition: all .18s; }
.rv-opt:hover { border-color: #94a3b8; }
.rv-opt.on.yes { border-color: #16a34a; background: #f0fdf4; }
.rv-opt.on.no { border-color: #94a3b8; background: #f1f5f9; }
.rv-opt-t { font-size: 14px; font-weight: 700; color: #1e293b; }
.rv-opt.on.yes .rv-opt-t { color: #16a34a; }
.rv-opt-s { font-size: 11px; color: #94a3b8; margin-top: 4px; line-height: 1.5; }

/* ===== 列表里的双检标识 ===== */
.dc-cell { display: flex; align-items: center; gap: 5px; }
.dc-v { font-size: 11px; font-weight: 700; border: 1px solid; border-radius: 4px;
  padding: 1px 6px; white-space: nowrap; }
.dc-flag { font-size: 10px; font-weight: 700; color: #b45309; background: #fef3c7;
  border-radius: 4px; padding: 1px 5px; white-space: nowrap; }
.dc-none { color: #cbd5e1; }

/* ===== 详情里的双检研判卡片 ===== */
.ai-box { border: 1px solid #e2e8f0; border-left-width: 4px; border-radius: 8px; padding: 10px 12px; }
.ai-box.yes { border-left-color: #16a34a; background: #f0fdf4; }
.ai-box.no { border-left-color: #94a3b8; background: #f8fafc; }
.ai-box.un { border-left-color: #f59e0b; background: #fffbeb; }
.ai-l { font-size: 14px; font-weight: 700; color: #1e293b; }
.ai-box.yes .ai-l { color: #16a34a; }
.ai-box.un .ai-l { color: #b45309; }
.ai-risk { font-size: 12px; font-weight: 700; }
.ai-s { font-size: 12px; color: #475569; margin-top: 5px; line-height: 1.6; }
.ai-sg { font-size: 12px; color: #334155; margin-top: 5px; line-height: 1.6; }
.ai-ct { font-size: 11px; color: #64748b; margin-top: 5px; line-height: 1.6; }
.ai-k { display: inline-block; font-size: 11px; font-weight: 700; color: #64748b;
  background: #eef2f7; border-radius: 4px; padding: 1px 6px; margin-right: 6px; }
.ai-t { font-size: 11px; color: #94a3b8; margin-top: 6px; }

/* ===== 详情里的人工审核结论 ===== */
.review-box { border: 1px solid #e2e8f0; border-left-width: 4px; border-radius: 8px;
  padding: 10px 12px; }
.review-box.yes { border-left-color: #16a34a; background: #f0fdf4; }
.review-box.no { border-left-color: #94a3b8; background: #f8fafc; }
.rv-l { font-size: 14px; font-weight: 700; color: #1e293b; }
.review-box.yes .rv-l { color: #16a34a; }
.rv-s { font-size: 12px; color: #475569; margin-top: 4px; line-height: 1.6; }
.rv-t { font-size: 11px; color: #94a3b8; margin-top: 4px; }

@media (max-width: 900px) {
  .iss-body { grid-template-columns: 1fr; }
  .right { max-height: none; overflow: visible; padding-right: 0; }
}
</style>
