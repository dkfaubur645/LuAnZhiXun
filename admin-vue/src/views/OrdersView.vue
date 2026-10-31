<template>
  <div class="page">
    <div class="card">
      <div class="bar">
        <div class="card-title">
          <span class="title-bar"></span>
          <span class="title-text">处置任务队列</span>
          <span class="title-sub">派单 · 维修 · 模型审核 · 人工复检</span>
        </div>
        <el-button type="primary" :icon="Refresh" @click="load()" round>刷新</el-button>
      </div>

      <div class="seg">
        <button v-for="s in segs" :key="s.key" class="seg-item" :class="{ on: status === s.key }"
                @click="switchSeg(s.key)">
          <i class="dot" :style="{ background: s.color }"></i>{{ s.text }}
        </button>
      </div>

      <el-table :data="list" v-loading="loading" style="width:100%">
        <el-table-column label="工单号" width="170">
          <template #default="{ row }"><span class="mono">#{{ row.id }}</span></template>
        </el-table-column>
        <el-table-column label="问题点位/类型" min-width="190">
          <template #default="{ row }">
            <div class="cell-issue">
              <span class="iss-title">{{ row.issueTitle || ('问题 #' + row.issueId) }}</span>
              <span class="iss-loc">{{ row.issueLocation || '-' }}</span>
            </div>
            <div class="chips">
              <span class="chip" :style="chipStyle(issueType(row.issueType).color)">
                {{ issueType(row.issueType).text }}
              </span>
              <span class="chip" :style="chipStyle('#64748b')">{{ classCn(row.className) }}</span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="维修人员" width="105">
          <template #default="{ row }">
            <span class="who">{{ row.assigneeName || '-' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="当前状态" width="115">
          <template #default="{ row }">
            <span class="status-pill" :style="pillStyle(orderStatus(row.status).color)">
              {{ orderStatus(row.status).text }}
            </span>
          </template>
        </el-table-column>
        <el-table-column label="模型审核" width="110">
          <template #default="{ row }">
            <span v-if="row.aiStatus === 'pass'" class="ai-pass">✓ 通过 {{ pct(row.aiConfidence) }}</span>
            <span v-else-if="row.aiStatus === 'reject'" class="ai-reject">✕ 未通过 {{ pct(row.aiConfidence) }}</span>
            <span v-else class="muted-text">未提交</span>
          </template>
        </el-table-column>
        <el-table-column label="人工复检" width="100">
          <template #default="{ row }">
            <span v-if="row.manualStatus === 'pass'" class="manual-pass">✓ 已通过</span>
            <span v-else-if="row.manualStatus === 'reject'" class="manual-reject">✕ 已驳回</span>
            <span v-else class="muted-text">待复检</span>
          </template>
        </el-table-column>
        <el-table-column label="创建时间" width="145">
          <template #default="{ row }">{{ fmtTime(row.createTime) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="175" fixed="right">
          <template #default="{ row }">
            <el-button size="small" :icon="View" @click="showDetail(row)">详情</el-button>
            <el-button size="small" type="success" v-if="row.status === 'ai_passed'"
                       @click="openReview(row)">人工复检</el-button>
          </template>
        </el-table-column>
        <template #empty>
          <el-empty description="暂无工单：问题经评估并派单后会生成工单" />
        </template>
      </el-table>

      <div class="pager">
        <el-pagination layout="prev, pager, next" :total="total" :page-size="size"
                       v-model:current-page="page" @current-change="load" />
      </div>
    </div>

    <!-- 工单详情 -->
    <el-dialog v-model="visible" width="min(1160px, 95vw)" class="ord-dialog"
               append-to-body align-center :show-close="false">
      <template #header>
        <div class="ord-head">
          <div class="ord-icon"><el-icon><Tickets /></el-icon></div>
          <div class="ord-titles">
            <div class="ord-t">工单 <b>#{{ current?.id }}</b></div>
            <div class="ord-s">{{ current?.issueTitle || '' }} · {{ fmtTime(current?.createTime) }}</div>
          </div>
          <div class="ord-tags">
            <span class="status-pill" :style="pillStyle(orderStatus(current?.status).color)">
              {{ orderStatus(current?.status).text }}
            </span>
            <span class="chip" :style="chipStyle(issueType(current?.issueType).color)">
              {{ issueType(current?.issueType).text }}
            </span>
          </div>
          <button class="close-x" type="button" aria-label="关闭" @click="visible = false">✕</button>
        </div>
      </template>

      <div class="ord-body" v-if="current">
        <!-- 流程进度 -->
        <div class="steps">
          <div v-for="(s, i) in stepList" :key="i" class="step" :class="stepCls(i)">
            <div class="step-dot">{{ i + 1 }}</div>
            <div class="step-t">{{ s }}</div>
          </div>
        </div>

        <div class="ord-layout">
          <div class="ord-left">
            <!-- 前后对比 -->
            <div class="compare">
              <div class="cmp">
                <div class="cmp-h"><span class="cmp-no">01</span>巡检原图 · 问题证据</div>
                <div class="cmp-img">
                  <img v-if="current.issueImageUrl" :src="current.issueImageUrl" draggable="false" />
                  <div v-else class="cmp-empty">暂无巡检图片</div>
                </div>
              </div>
              <div class="cmp-arrow"><el-icon><Right /></el-icon></div>
              <div class="cmp">
                <div class="cmp-h"><span class="cmp-no after">02</span>维修后现场照片</div>
                <div class="cmp-img">
                  <img v-if="current.repairImageUrl" :src="current.repairImageUrl" draggable="false" />
                  <div v-else class="cmp-empty">维修人员尚未上传</div>
                </div>
              </div>
            </div>

            <!-- 流转记录 -->
            <div class="logs">
              <div class="logs-h">流转记录</div>
              <el-timeline>
                <el-timeline-item v-for="l in logs" :key="l.id" :timestamp="fmtTime(l.createTime)"
                                  :type="l.toStatus === 'closed' ? 'success' : 'primary'">
                  <span class="log-act">{{ actionText(l.action) }}</span>
                  <span class="log-tr">{{ orderStatus(l.fromStatus).text }} → {{ orderStatus(l.toStatus).text }}</span>
                  <div class="log-rm" v-if="l.remark">{{ l.remark }}</div>
                </el-timeline-item>
              </el-timeline>
              <el-empty v-if="!logs.length" description="暂无流转记录" :image-size="50" />
            </div>
          </div>

          <aside class="ord-right">
            <div class="facts">
              <div class="fact">
                <span>维修人员</span>
                <b>{{ current.assigneeName || '待指派' }}</b>
              </div>
              <div class="fact">
                <span>完成时限</span>
                <b>{{ fmtTime(current.deadline) }}</b>
              </div>
              <div class="fact">
                <span>维修提交</span>
                <b>{{ current.repairTime ? fmtTime(current.repairTime) : '待提交' }}</b>
              </div>
            </div>

            <!-- 结论 -->
            <div class="verdicts">
              <div class="verdict" :class="aiClass">
                <div class="vd-h"><el-icon><Cpu /></el-icon>模型审核</div>
                <div class="vd-b">{{ current.aiBasis || '尚未提交维修结果，等待模型复核' }}</div>
                <div class="vd-f" v-if="current.aiTime">{{ fmtTime(current.aiTime) }}</div>
              </div>
              <div class="verdict" :class="manualClass">
                <div class="vd-h"><el-icon><CircleCheck /></el-icon>人工复检</div>
                <div class="vd-b">
                  {{ current.manualRemark || (current.manualStatus === 'pass' ? '管理员复检通过，工单终止' : '等待管理员复检') }}
                </div>
                <div class="vd-f" v-if="current.manualTime">
                  {{ current.reviewerName || '管理员' }} · {{ fmtTime(current.manualTime) }}
                </div>
              </div>
            </div>

            <div class="repair-remark" v-if="current.repairRemark">
              <span class="rk">维修说明</span>{{ current.repairRemark }}
            </div>
          </aside>
        </div>
      </div>

      <template #footer v-if="current?.status === 'ai_passed'">
        <div class="dlg-foot">
          <el-button @click="visible = false">关闭</el-button>
          <el-button type="danger" plain @click="doReview(false)">驳回返工</el-button>
          <el-button type="success" @click="doReview(true)">复检通过 · 终止工单</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 复检意见 -->
    <el-dialog v-model="reviewVisible" title="人工复检" width="440px" append-to-body>
      <el-form label-width="90px">
        <el-form-item label="复检结论">
          <el-radio-group v-model="reviewForm.pass">
            <el-radio :value="true">通过并终止工单</el-radio>
            <el-radio :value="false">驳回，要求返工</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="复检意见">
          <el-input v-model="reviewForm.remark" type="textarea" :rows="3" placeholder="如：现场已修复，路面无残留病害" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="reviewVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submitReview">提交</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Refresh, View, Tickets, Right, Cpu, CircleCheck } from '@element-plus/icons-vue'
import api from '../api'
import { orderStatus, issueType, classCn, actionText, fmtTime, pct } from '../dict'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const list = ref([])
const total = ref(0)
const page = ref(1)
const size = ref(20)
const loading = ref(false)
const status = ref('all')

const visible = ref(false)
const current = ref(null)
const logs = ref([])

const reviewVisible = ref(false)
const reviewForm = ref({ pass: true, remark: '' })
const submitting = ref(false)

const segs = [
  { key: 'all', text: '全部', color: '#64748b' },
  { key: 'assigned', text: '已派单', color: '#1565c0' },
  { key: 'processing', text: '维修中', color: '#ef6c00' },
  { key: 'ai_passed', text: '待复检', color: '#00897b' },
  { key: 'ai_rejected', text: '需返工', color: '#c62828' },
  { key: 'closed', text: '已终止', color: '#2e7d32' }
]

const stepList = ['派单', '维修', '模型审核', '人工复检', '终止']

const stepCls = (i) => {
  const s = orderStatus(current.value?.status)
  const cur = current.value?.status
  if (cur === 'closed') return 'done'
  if (cur === 'ai_rejected' && i === 2) return 'bad'
  if (s.step > i) return 'done'
  if (s.step === i + 1) return 'active'
  return ''
}
const aiClass = computed(() => {
  const v = current.value?.aiStatus
  return v === 'pass' ? 'ok' : v === 'reject' ? 'bad' : 'idle'
})
const manualClass = computed(() => {
  const v = current.value?.manualStatus
  return v === 'pass' ? 'ok' : v === 'reject' ? 'bad' : 'idle'
})

const chipStyle = (c) => ({ color: c, background: c + '14', borderColor: c + '33' })
const pillStyle = (c) => ({ color: '#fff', background: c })

function switchSeg(k) {
  status.value = k
  page.value = 1
  load()
}

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    const data = await api.orders({ page: page.value, size: size.value, status: status.value })
    list.value = data.records
    total.value = data.total
  } finally {
    if (!silent) loading.value = false
  }
}

async function refreshLive() {
  await load(true)
  if (!visible.value || !current.value?.id) return
  const d = await api.orderDetail(current.value.id)
  current.value = d.order
  logs.value = d.logs || []
}

async function showDetail(row) {
  const d = await api.orderDetail(row.id)
  current.value = d.order
  logs.value = d.logs || []
  visible.value = true
}

function openReview(row) {
  current.value = row
  reviewForm.value = { pass: true, remark: '' }
  reviewVisible.value = true
}

async function doReview(pass) {
  current.value = { ...current.value }
  reviewForm.value = { pass, remark: pass ? '现场已修复，复检通过' : '' }
  if (pass) {
    await submitReview()
  } else {
    reviewVisible.value = true
  }
}

async function submitReview() {
  submitting.value = true
  try {
    await api.manualReview(current.value.id, reviewForm.value)
    ElMessage.success(reviewForm.value.pass ? '复检通过，工单已终止' : '已驳回，工单退回维修')
    reviewVisible.value = false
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
  padding: 18px 20px; border: 1px solid rgba(170,192,214,.24);
  box-shadow: 0 16px 38px rgba(19,48,78,.065); backdrop-filter: blur(8px); }
.card::before { content: ''; position: absolute; left: 0; right: 0; top: 0; height: 2px;
  background: linear-gradient(90deg, #19c6e8, #3478f6, transparent 72%); }
.bar { display: flex; align-items: center; justify-content: space-between; margin-bottom: 14px; }
.card-title { display: flex; align-items: center; gap: 10px; }
.title-bar { width: 4px; height: 18px; border-radius: 3px;
  background: linear-gradient(180deg, #19c6e8, #3478f6); box-shadow: 0 0 10px rgba(25,198,232,.28); }
.title-text { font-size: 17px; font-weight: 800; color: #14283e; letter-spacing: -.02em; }
.title-sub { font-size: 11px; color: #8496aa; }

.seg { display: flex; gap: 8px; margin-bottom: 14px; flex-wrap: wrap; }
.seg-item { display: inline-flex; align-items: center; gap: 6px; padding: 7px 15px;
  border: 1px solid rgba(176,195,216,.35); background: rgba(255,255,255,.72); border-radius: 20px; cursor: pointer;
  font-size: 12px; color: #52677d; transition: all .18s; }
.seg-item:hover { border-color: #0ea5e9; color: #0ea5e9; }
.seg-item.on { background: linear-gradient(135deg, #159fe8, #3478f6); color: #fff; border-color: transparent;
  box-shadow: 0 7px 16px rgba(52,120,246,.22); }
.seg-item .dot { width: 7px; height: 7px; border-radius: 50%; }
.seg-item.on .dot { box-shadow: 0 0 0 2px rgba(255,255,255,.45); }

.mono { font-family: Consolas, monospace; font-size: 12px; color: #475569; }
.cell-issue { display: flex; flex-direction: column; }
.iss-title { font-size: 13px; color: #1e293b; font-weight: 600; }
.iss-loc { font-size: 11px; color: #94a3b8; margin-top: 2px; }
.chips { display: flex; gap: 6px; margin-top: 5px; }
.chip { font-size: 11px; padding: 1px 8px; border-radius: 10px; border: 1px solid; }
.who { font-size: 13px; color: #334155; }
.status-pill { font-size: 12px; padding: 3px 10px; border-radius: 12px; font-weight: 600; }
.ai-pass { color: #00897b; font-weight: 600; font-size: 12px; }
.ai-reject { color: #c62828; font-weight: 600; font-size: 12px; }
.manual-pass { color: #2e7d32; font-size: 12px; }
.manual-reject { color: #c62828; font-size: 12px; }
.muted-text { color: #cbd5e1; font-size: 12px; }
.pager { margin-top: 14px; display: flex; justify-content: flex-end; }

/* ===== 详情弹窗 ===== */
.ord-dialog :deep(.el-dialog) {
  display: flex; flex-direction: column;
  max-height: calc(100vh - 32px);
  border-radius: 18px; overflow: hidden;
  border: 1px solid #e7edf5;
  box-shadow: 0 24px 60px rgba(15,23,42,.22);
}
.ord-dialog :deep(.el-dialog__header) { padding: 0; margin: 0; }
.ord-dialog :deep(.el-dialog__body) { padding: 16px 20px; }
.ord-dialog :deep(.el-dialog__footer) { padding: 12px 20px 16px; border-top: 1px solid #eef2f7; }
.ord-head { display: flex; align-items: center; gap: 12px; padding: 14px 20px;
  background: linear-gradient(135deg, #0f172a, #1e3a8a); }
.ord-icon { width: 38px; height: 38px; border-radius: 11px; display: flex; align-items: center;
  justify-content: center; background: linear-gradient(135deg, #0ea5e9, #2563eb); color: #fff; font-size: 19px; }
.ord-titles { flex: 1; }
.ord-t { font-size: 15px; color: #e2e8f0; }
.ord-t b { color: #fff; }
.ord-s { font-size: 12px; color: #94a3b8; margin-top: 2px; }
.ord-tags { display: flex; gap: 8px; align-items: center; }
.close-x { width: 28px; height: 28px; border-radius: 8px; border: none; cursor: pointer;
  background: rgba(255,255,255,.12); color: #e2e8f0; font-size: 13px; }
.close-x:hover { background: #ef4444; color: #fff; }

.ord-body { padding: 0; }
.steps { display: flex; align-items: center; margin: 0 0 16px; padding: 12px 14px;
  border: 1px solid #e8eef6; border-radius: 12px; background: #f8fafc; }
.step { flex: 1; display: flex; flex-direction: column; align-items: center; position: relative; gap: 6px; }
.step::after { content: ''; position: absolute; top: 13px; left: 60%; width: 80%;
  height: 2px; background: #e2e8f0; }
.step:last-child::after { display: none; }
.step-dot { width: 26px; height: 26px; border-radius: 50%; background: #e2e8f0; color: #94a3b8;
  display: flex; align-items: center; justify-content: center; font-size: 12px; font-weight: 700; z-index: 1; }
.step-t { font-size: 12px; color: #94a3b8; }
.step.done .step-dot { background: #0ea5e9; color: #fff; }
.step.done .step-t { color: #0ea5e9; }
.step.active .step-dot { background: #f59e0b; color: #fff; box-shadow: 0 0 0 4px rgba(245,158,11,.18); }
.step.active .step-t { color: #f59e0b; font-weight: 600; }
.step.bad .step-dot { background: #ef4444; color: #fff; box-shadow: 0 0 0 4px rgba(239,68,68,.16); }
.step.bad .step-t { color: #ef4444; font-weight: 600; }

.ord-layout { display: grid; grid-template-columns: minmax(0, 1.25fr) minmax(360px, .75fr); gap: 16px; }
.ord-left, .ord-right { min-width: 0; }
.compare { display: flex; align-items: stretch; gap: 10px; }
.cmp { flex: 1; min-width: 0; }
.cmp-h { display: flex; align-items: center; gap: 6px; font-size: 12px; color: #64748b;
  margin-bottom: 7px; font-weight: 600; }
.cmp-no { display: inline-flex; align-items: center; justify-content: center; width: 20px; height: 18px;
  border-radius: 5px; background: #e0f2fe; color: #0284c7; font-size: 9px; font-weight: 700; }
.cmp-no.after { background: #dcfce7; color: #15803d; }
.cmp-img { height: 250px; border-radius: 11px; overflow: hidden; background: #f1f5f9;
  border: 1px solid #e6edf5; display: flex; align-items: center; justify-content: center; }
.cmp-img img { display: block; max-width: 100%; max-height: 100%; width: auto; height: auto;
  object-fit: contain; pointer-events: none; -webkit-user-drag: none; }
.cmp-empty { color: #94a3b8; font-size: 11px; }
.cmp-arrow { display: flex; align-items: center; color: #b8c4d2; font-size: 18px; }

.facts {
  display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 7px;
  margin-bottom: 10px; padding: 10px; border: 1px solid #e8eef6;
  border-radius: 10px; background: #f8fafc;
}
.fact { display: flex; flex-direction: column; gap: 3px; min-width: 0; }
.fact span { font-size: 10px; color: #94a3b8; }
.fact b { overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
  font-size: 11px; color: #334155; font-weight: 700; }

.verdicts { display: flex; flex-direction: column; gap: 9px; }
.verdict { border-radius: 10px; padding: 11px 13px; border: 1px solid #e2e8f0; background: #f8fafc; }
.verdict.ok { border-color: #a7f3d0; background: #ecfdf5; }
.verdict.bad { border-color: #fecaca; background: #fef2f2; }
.vd-h { font-size: 13px; font-weight: 700; color: #334155; display: flex; align-items: center; gap: 6px; }
.vd-b { font-size: 11px; color: #475569; margin-top: 5px; line-height: 1.55; }
.vd-f { font-size: 10px; color: #94a3b8; margin-top: 5px; }

.repair-remark { margin-top: 10px; font-size: 11px; color: #475569; background: #f8fafc;
  border-radius: 8px; padding: 10px 12px; }
.repair-remark .rk { display: inline-block; margin-right: 8px; font-weight: 700; color: #334155; }

.logs { margin-top: 12px; max-height: 185px; overflow: auto; padding: 10px 12px;
  border: 1px solid #e8eef6; border-radius: 10px; background: #fbfcff; }
.logs-h { font-size: 12px; font-weight: 700; color: #334155; margin-bottom: 10px; }
.log-act { font-size: 12px; font-weight: 600; color: #1e293b; }
.log-tr { font-size: 11px; color: #64748b; margin-left: 7px; }
.log-rm { font-size: 10px; color: #94a3b8; margin-top: 3px; }
.dlg-foot { display: flex; justify-content: flex-end; gap: 10px; }

@media (max-width: 980px) {
  .ord-layout { grid-template-columns: 1fr; }
  .ord-right { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
  .facts { grid-column: 1 / -1; margin-bottom: 0; }
  .verdicts { gap: 9px; }
  .repair-remark { margin-top: 0; }
}
</style>
