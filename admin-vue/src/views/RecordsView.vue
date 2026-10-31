<template>
  <div class="panel">
    <div class="bar">
      <div class="card-title">
        <span class="title-bar"></span>
        <span class="title-text">视觉证据流</span>
        <span class="title-sub">实时帧 · 识别框 · 双检留痕</span>
      </div>
      <el-button type="primary" :icon="Refresh" @click="load()" round>刷新</el-button>
    </div>

    <el-table :data="list" v-loading="loading" border size="small" class="rec-table" :row-style="{ height: '64px' }">
      <el-table-column label="画面" width="96">
        <template #default="{ row }">
          <div class="thumb-wrap" @click="showDetail(row.id)" title="点击查看">
            <el-image :src="img(row.imageUrl)" fit="cover" class="thumb" />
            <span class="thumb-mask"><el-icon><ZoomIn /></el-icon></span>
          </div>
        </template>
      </el-table-column>
      <el-table-column prop="id" label="记录ID" width="170" show-overflow-tooltip />
      <el-table-column label="模型" width="140" show-overflow-tooltip>
        <template #default="{ row }">{{ modelCn(row.modelName) }}</template>
      </el-table-column>
      <el-table-column label="数据" width="75">
        <template #default="{ row }">
          <el-tag size="small" :type="row.simulated ? 'warning' : 'success'" effect="light">
            {{ row.simulated ? '模拟' : '真实' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column label="风险" width="95">
        <template #default="{ row }">
          <span class="risk-dot" :class="'dot-' + (row.riskLevel || 'none')"></span>
          <el-tag size="small" :type="riskType(row.riskLevel)" effect="dark">
            {{ riskText(row.riskLevel) }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column label="双检" width="128">
        <template #default="{ row }">
          <div v-if="row.aiVerdict" class="dc-cell">
            <span class="dc-v" :style="aiChipStyle(row.aiVerdict, row)">{{ aiMeta(row.aiVerdict, row).short }}</span>
          </div>
          <span v-else class="dc-none">—</span>
        </template>
      </el-table-column>
      <el-table-column prop="createTime" label="时间" width="150" />
      <el-table-column label="操作" width="96" fixed="right" align="center">
        <template #default="{ row }">
          <el-button size="small" type="primary" plain @click="showDetail(row.id)">查看</el-button>
        </template>
      </el-table-column>
    </el-table>

    <div class="pager">
      <el-pagination layout="prev, pager, next" :total="total" :page-size="size"
                     v-model:current-page="page" @current-change="load" background />
    </div>

    <!-- 查看弹窗：居中弹窗，不是整页 -->
    <el-dialog v-model="visible" width="min(1160px, 94vw)"
               class="rec-dialog" append-to-body align-center :show-close="false">
      <template #header>
        <div class="rec-head">
          <div class="head-left">
            <div class="head-ic"><el-icon><VideoCamera /></el-icon></div>
            <div class="head-txt">
              <div class="rec-id">检测记录 <b>#{{ currentId }}</b></div>
              <div class="head-sub" v-if="detail.record">
                <el-icon><Clock /></el-icon>{{ fmtTime(detail.record.createTime) }} · {{ detail.record.simulated ? '模拟推流' : '真实采集' }}
              </div>
            </div>
          </div>
          <div class="head-right" v-if="detail.record">
            <el-tag :type="riskType(detail.record.riskLevel)" effect="dark">
              {{ riskText(detail.record.riskLevel) }}
            </el-tag>
            <el-tag :type="detail.record.simulated ? 'warning' : 'success'" effect="plain">
              {{ detail.record.simulated ? '模拟' : '真实' }}
            </el-tag>
            <button class="head-close" type="button" @click="visible = false" aria-label="关闭">
              <el-icon><Close /></el-icon>
            </button>
          </div>
        </div>
      </template>

      <div class="rec-body" v-if="detail.record">
        <div class="rec-img-wrap" :class="{ grabbed: dragging, pannable: zoom > 1 }"
             @wheel.prevent="onWheel"
             @pointerdown="onPointerDown"
             @pointermove="onPointerMove"
             @pointerup="onPointerUp"
             @pointercancel="onPointerUp"
             @dragstart.prevent>

          <div class="img-info" @pointerdown.stop>
            <span class="info-chip"><el-icon><Cpu /></el-icon>{{ modelCn(detail.record.modelName) }}</span>
            <span class="info-chip"><el-icon><Clock /></el-icon>{{ fmtTime(detail.record.createTime) }}</span>
          </div>

          <div class="img-box" :style="imgStyle">
            <img :src="img(detail.record.imageUrl)" class="big" draggable="false" @dragstart.prevent />
            <div v-for="(b, i) in (detail.details || [])" :key="i" class="bbox" :style="boxStyle(b)">
              <i class="corner tl"></i><i class="corner tr"></i>
              <i class="corner bl"></i><i class="corner br"></i>
              <span class="bbox-label">{{ classNameCn(b.className) }} · {{ (b.confidence * 100).toFixed(0) }}%</span>
            </div>
          </div>

          <div class="zoom-ctrl" @pointerdown.stop>
            <el-button circle size="small" :icon="ZoomOut" @click="stepZoom(-0.2)" />
            <span class="zoom-val">{{ Math.round(zoom * 100) }}%</span>
            <el-button circle size="small" :icon="ZoomIn" @click="stepZoom(0.2)" />
          </div>
          <div class="zoom-hint" @pointerdown.stop>滚轮缩放 · 拖拽平移</div>
        </div>

        <div class="rec-data">
          <section class="rec-detections">
            <div class="side-title">
              检出目标
              <span class="side-count">{{ (detail.details || []).length }}</span>
            </div>

            <div v-if="(detail.details || []).length" class="det-list">
              <div v-for="(b, i) in detail.details" :key="i" class="det-item" :style="{ '--bc': CLASS_COLOR[b.className] || '#ff4d4f' }">
                <div class="det-top">
                  <span class="det-cls"><i class="det-dot"></i>{{ classNameCn(b.className) }}</span>
                  <span class="det-conf">{{ (b.confidence * 100).toFixed(1) }}%</span>
                </div>
                <div class="det-meta">
                  <span class="det-coord">x{{ b.boxX1 }} · y{{ b.boxY1 }}</span>
                  <span class="det-size">{{ b.boxX2 - b.boxX1 }}×{{ b.boxY2 - b.boxY1 }}</span>
                </div>
                <div class="conf-bar"><i :style="{ width: (b.confidence * 100) + '%', background: CLASS_COLOR[b.className] || '#ff4d4f' }"></i></div>
              </div>
            </div>

            <div v-else class="rec-empty">
              <div class="empty-mark" aria-hidden="true"><i></i></div>
              <div class="empty-copy">
                <div class="empty-head">
                  <strong>本帧未检出异常</strong>
                  <span>检测完成</span>
                </div>
                <p>未发现道路病害，可继续巡检。</p>
              </div>
            </div>
          </section>

          <section class="rec-review">
            <template v-if="detail.record && (detail.record.aiSource || (detail.details || []).length)">
              <DualCheck :record="detail.record" :details="detail.details || []" />
            </template>
            <div v-else class="review-empty">
              <strong>视觉大模型复核中</strong>
              <span>结果返回后将在此处自动更新</span>
            </div>
          </section>
        </div>
      </div>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { Refresh, ZoomIn, ZoomOut, Cpu, Clock, VideoCamera, Close } from '@element-plus/icons-vue'
import api from '../api'
import DualCheck from '../components/DualCheck.vue'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const list = ref([])
const total = ref(0)
const page = ref(1)
const size = ref(20)
const loading = ref(false)
const visible = ref(false)
const detail = ref({})
const currentId = ref(null)

// 图片缩放 / 平移
const zoom = ref(1)
const panX = ref(0)
const panY = ref(0)
const dragging = ref(false)
const imgStyle = ref({ transform: 'translate(0px, 0px) scale(1)' })
let startX = 0, startY = 0
let dragPointerId = null
function applyStyle() {
  imgStyle.value = { transform: `translate(${panX.value}px, ${panY.value}px) scale(${zoom.value})` }
}
function setZoom(z) {
  z = Math.min(5, Math.max(0.4, Math.round(z * 100) / 100))
  if (z === 1) { panX.value = 0; panY.value = 0 }
  zoom.value = z
  applyStyle()
}
function stepZoom(d) { setZoom(zoom.value + d) }
function onWheel(e) {
  setZoom(zoom.value + (e.deltaY > 0 ? -0.15 : 0.15))
}
function onPointerDown(e) {
  if (e.button !== 0 || zoom.value <= 1) return
  e.preventDefault()
  dragPointerId = e.pointerId
  dragging.value = true
  startX = e.clientX - panX.value
  startY = e.clientY - panY.value
  e.currentTarget.setPointerCapture?.(e.pointerId)
}
function onPointerMove(e) {
  if (!dragging.value || e.pointerId !== dragPointerId) return
  e.preventDefault()
  panX.value = e.clientX - startX
  panY.value = e.clientY - startY
  applyStyle()
}
function onPointerUp(e) {
  if (e.pointerId !== dragPointerId) return
  if (e.currentTarget.hasPointerCapture?.(e.pointerId)) {
    e.currentTarget.releasePointerCapture(e.pointerId)
  }
  dragging.value = false
  dragPointerId = null
}

// 模型中文名（后端返回的是文件名，如 best.pt / best_m512.pt，需要展示成产品名）
const MODEL_CN = {
  'best_m512.pt': '路安·病害识别模型 V1',
}
const modelCn = (n) => {
  if (!n) return '-'
  if (MODEL_CN[n]) return MODEL_CN[n]
  if (/m512|damage/i.test(n)) return '路安·病害识别模型 V1'
  return n
}
const fmtTime = (t) => (t ? String(t).replace('T', ' ').slice(0, 19) : '-')

// 病害类别中文映射
const CLASS_CN = {
  D00: '纵向裂缝',
  D10: '横向裂缝',
  D20: '龟裂',
  D40: '坑洞',
}
const CLASS_COLOR = {
  D00: '#f59e0b',
  D10: '#ef4444',
  D20: '#f97316',
  D40: '#ec4899',
}
const classNameCn = (c) => CLASS_CN[c] || c

const riskText = (l) => ({ low: '无风险', medium: '中风险', high: '高风险', critical: '严重' }[l] || (l || '-'))

/** 双检第二检（大模型）结论的展示元信息 */
const AI_META = {
  confirm: { text: '✓ 大模型确认：属实，建议处置', short: '确认属实', cls: 'yes', color: '#16a34a' },
  reject: { text: '✕ 大模型判定：疑似误报，无需处置', short: '判定误报', cls: 'no', color: '#64748b' },
  uncertain: { text: '? 大模型存疑：信息不足，建议人工复核', short: '存疑待核', cls: 'un', color: '#f59e0b' }
}
/** 零检出帧的 reject = 大模型独立查图后确认路面无异常（双检一致），不是误报 */
const AI_META_CLEAN = {
  text: '✓ 双检一致：大模型查图确认无异常', short: '确认无异常', cls: 'yes', color: '#16a34a'
}
const aiMeta = (v, row) =>
  v === 'reject' && (row?.detailCount ?? row?.detail_count ?? 1) === 0 ? AI_META_CLEAN : (AI_META[v] || AI_META.uncertain)
const aiChipStyle = (v, row) => {
  const c = aiMeta(v, row).color
  return { color: c, background: c + '14', borderColor: c + '40' }
}
const riskType = (l) => ({ low: 'success', medium: 'warning', high: 'danger', critical: 'danger' }[l] || 'info')
// 后端返回的是 /uploads/xxx.jpg，Vite 已代理到后端
const img = (u) => (u ? u : '')

// 依据绝对像素坐标 + 原图尺寸，换算成相对百分比，叠加到展示图上（并带上该类别的主题色）
const boxStyle = (b) => {
  const w = b.imageWidth, h = b.imageHeight
  if (!w || !h) return {}
  return {
    left: (b.boxX1 / w * 100) + '%',
    top: (b.boxY1 / h * 100) + '%',
    width: ((b.boxX2 - b.boxX1) / w * 100) + '%',
    height: ((b.boxY2 - b.boxY1) / h * 100) + '%',
    '--bc': CLASS_COLOR[b.className] || '#ff4d4f',
  }
}

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    const data = await api.records({ page: page.value, size: size.value })
    list.value = data.records
    total.value = data.total
  } finally {
    if (!silent) loading.value = false
  }
}

async function refreshLive() {
  await load(true)
  if (!visible.value || !currentId.value) return
  detail.value = await api.recordDetail(currentId.value)
}

async function showDetail(id) {
  currentId.value = id
  detail.value = await api.recordDetail(id)
  // 重置缩放/平移
  zoom.value = 1; panX.value = 0; panY.value = 0
  dragging.value = false; dragPointerId = null
  applyStyle()
  visible.value = true
}

onMounted(load)
useAutoRefresh(refreshLive)
</script>

<style scoped>
.panel {
  position: relative; overflow: hidden;
  background: rgba(255,255,255,.9);
  border-radius: 18px;
  padding: 22px 24px 18px;
  box-shadow: 0 16px 38px rgba(19,48,78,.065);
  border: 1px solid rgba(170,192,214,.24);
  backdrop-filter: blur(8px);
}
.panel::before { content: ''; position: absolute; left: 0; right: 0; top: 0; height: 2px;
  background: linear-gradient(90deg, #19c6e8, #3478f6, transparent 72%); }
.bar { display: flex; align-items: center; justify-content: space-between; margin-bottom: 18px; }
.card-title { display: flex; align-items: baseline; gap: 10px; }
.title-bar { width: 4px; height: 20px; border-radius: 3px; background: linear-gradient(180deg, #3b82f6, #22d3ee); align-self: center; }
.title-text { font-size: 17px; font-weight: 800; color: #14283e; letter-spacing: -.02em; }
.title-sub { font-size: 11px; color: #8496aa; }

.tabs { display: flex; gap: 10px; margin-bottom: 16px; }
.tab {
  display: inline-flex; align-items: center; gap: 7px;
  padding: 8px 16px; border-radius: 22px; border: 1px solid rgba(176,195,216,.35);
  background: rgba(255,255,255,.72); color: #60758b; font-size: 12px; font-weight: 600;
  cursor: pointer; transition: .18s;
}
.tab:hover { border-color: #cbd5e1; color: #334155; }
.tab.active {
  background: linear-gradient(135deg, #10233a, #1e3b5a);
  color: #fff; border-color: transparent;
  box-shadow: 0 7px 16px rgba(15, 35, 58, .18);
}
.tab-dot { width: 8px; height: 8px; border-radius: 50%; }

/* ===== AI 研判（双检第二检） ===== */
.ai-box { border: 1px solid #e2e8f0; border-left-width: 4px; border-radius: 8px; padding: 10px 12px; }
.ai-box.yes { border-left-color: #16a34a; background: #f0fdf4; }
.ai-box.no { border-left-color: #94a3b8; background: #f8fafc; }
.ai-box.un { border-left-color: #f59e0b; background: #fffbeb; }
.ai-l { font-size: 13px; font-weight: 700; color: #1e293b; }
.ai-box.yes .ai-l { color: #16a34a; }
.ai-box.un .ai-l { color: #b45309; }
.ai-risk { font-weight: 700; }
.ai-s { font-size: 12px; color: #475569; margin-top: 5px; line-height: 1.6; }
.ai-sg { font-size: 12px; color: #334155; margin-top: 5px; line-height: 1.6; }
.ai-ct { font-size: 11px; color: #64748b; margin-top: 5px; line-height: 1.6; }
.ai-k { display: inline-block; font-size: 11px; font-weight: 700; color: #64748b;
  background: #eef2f7; border-radius: 4px; padding: 1px 6px; margin-right: 6px; }
.ai-t { font-size: 11px; color: #94a3b8; margin-top: 6px; }

/* ===== 列表里的双检标识 ===== */
.dc-cell { display: flex; align-items: center; gap: 5px; }
.dc-v { font-size: 11px; font-weight: 700; border: 1px solid; border-radius: 4px;
  padding: 1px 6px; white-space: nowrap; }
.dc-none { color: #cbd5e1; }

.rec-table { border-radius: 12px; overflow: hidden; }
.rec-table :deep(.el-table__header th) {
  background: linear-gradient(180deg, #f8fafc, #f1f5f9);
  color: #475569; font-weight: 600;
}
.rec-table :deep(.el-table__row:hover) { background: #f0f9ff; }

.thumb-wrap { position: relative; width: 60px; height: 44px; cursor: pointer; border-radius: 8px; overflow: hidden; }
.thumb { width: 60px; height: 44px; border-radius: 8px; display: block; }
.thumb-mask {
  position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
  background: rgba(15, 23, 42, 0.45); color: #fff; opacity: 0; transition: .2s; border-radius: 8px;
}
.thumb-wrap:hover .thumb-mask { opacity: 1; }

.risk-dot { display: inline-block; width: 7px; height: 7px; border-radius: 50%; margin-right: 6px; vertical-align: middle; }
.dot-low { background: #22c55e; }
.dot-medium { background: #f59e0b; }
.dot-high { background: #ef4444; }
.dot-critical { background: #b91c1c; }
.dot-none { background: #cbd5e1; }

.pager { margin-top: 16px; display: flex; justify-content: flex-end; }

/* ===== 弹窗 ===== */
.rec-dialog :deep(.el-dialog) {
  display: flex; flex-direction: column;
  max-height: calc(100vh - 32px);
  border-radius: 18px; overflow: hidden;
  box-shadow: 0 24px 60px rgba(15,23,42,.22); border: 1px solid #e7edf5;
}
.rec-dialog :deep(.el-dialog__header) { padding: 0; margin: 0; }
.rec-dialog :deep(.el-dialog__body) { padding: 0; }

.rec-head {
  display: flex; align-items: center; justify-content: space-between;
  padding: 15px 16px 15px 18px;
  background: linear-gradient(135deg, #0f172a 0%, #1e293b 55%, #334155 100%);
  color: #fff;
}
.head-left { display: flex; align-items: center; gap: 12px; }
.head-ic {
  width: 38px; height: 38px; border-radius: 11px;
  display: flex; align-items: center; justify-content: center;
  background: linear-gradient(135deg, #3b82f6, #22d3ee); color: #fff; font-size: 19px;
  box-shadow: 0 4px 12px rgba(59,130,246,.4);
}
.head-txt { display: flex; flex-direction: column; gap: 3px; }
.rec-id { font-size: 15px; color: #e2e8f0; }
.rec-id b { color: #fff; font-weight: 700; letter-spacing: .3px; }
.head-sub { display: flex; align-items: center; gap: 5px; font-size: 12px; color: #94a3b8; }
.head-right { display: flex; align-items: center; gap: 8px; }
.head-close {
  width: 32px; height: 32px; border: none; border-radius: 9px;
  background: rgba(255,255,255,.1); color: #cbd5e1; cursor: pointer;
  display: flex; align-items: center; justify-content: center; font-size: 16px; transition: .2s;
}
.head-close:hover { background: rgba(239,68,68,.9); color: #fff; }

.rec-body {
  display: grid;
  grid-template-columns: minmax(0, 1.12fr) minmax(510px, .88fr);
  align-items: stretch;
}
.rec-img-wrap {
  position: relative; min-width: 0; min-height: 430px; padding: 20px;
  background: linear-gradient(145deg, #f8fafc, #eef3f8);
  display: flex; flex-direction: column; align-items: center; justify-content: center;
  overflow: hidden; cursor: default; user-select: none; touch-action: none;
}
.rec-img-wrap.pannable { cursor: grab; }
.rec-img-wrap.grabbed { cursor: grabbing; }
.img-box { position: relative; display: inline-block; max-width: 100%; line-height: 0; border-radius: 10px; overflow: hidden; transform-origin: center center; will-change: transform; box-shadow: 0 10px 40px rgba(0,0,0,.45); }
.big { display: block; max-width: 100%; max-height: min(62vh, 560px); width: auto; height: auto; border-radius: 10px; pointer-events: none; -webkit-user-drag: none; }

.img-info { position: absolute; top: 14px; left: 14px; z-index: 3; display: flex; gap: 8px; flex-wrap: wrap; }
.info-chip {
  display: inline-flex; align-items: center; gap: 5px; font-size: 11px; color: #475569;
  background: rgba(255,255,255,.88); padding: 5px 10px; border-radius: 20px;
  backdrop-filter: blur(6px); border: 1px solid #dde5ef;
}
.info-chip .el-icon { color: #0284c7; }

.zoom-ctrl { position: absolute; right: 14px; bottom: 14px; display: flex; align-items: center; gap: 8px; background: rgba(15,23,42,.55); padding: 5px 10px; border-radius: 22px; backdrop-filter: blur(4px); border: 1px solid rgba(255,255,255,.06); z-index: 3; }
.zoom-ctrl .zoom-val { color: #e2e8f0; font-size: 12px; min-width: 44px; text-align: center; font-variant-numeric: tabular-nums; }
.zoom-hint { position: absolute; left: 16px; bottom: 18px; color: #94a3b8; font-size: 10px; z-index: 3; letter-spacing: .3px; }

.bbox { position: absolute; border: 1.5px solid var(--bc); box-sizing: border-box; box-shadow: 0 0 12px var(--bc); }
.corner { position: absolute; width: 13px; height: 13px; border: 2.5px solid var(--bc); }
.corner.tl { top: -3px; left: -3px; border-right: none; border-bottom: none; }
.corner.tr { top: -3px; right: -3px; border-left: none; border-bottom: none; }
.corner.bl { bottom: -3px; left: -3px; border-right: none; border-top: none; }
.corner.br { bottom: -3px; right: -3px; border-left: none; border-top: none; }
.bbox-label {
  position: absolute; top: -28px; left: -2px;
  font-size: 12px; line-height: 1; color: #fff; font-weight: 700;
  background: var(--bc); padding: 4px 9px; border-radius: 7px; white-space: nowrap;
  box-shadow: 0 3px 8px rgba(0,0,0,.35); letter-spacing: .3px;
}

.rec-data { min-width: 0; background: #fff; border-left: 1px solid #e8eef5; }
.rec-detections { min-width: 0; padding: 16px 18px 14px; background: #fbfcff; }
.rec-review { min-width: 0; padding: 14px 18px 18px; background: #fff; border-top: 1px solid #eef1f6; }
.side-title { font-size: 13px; font-weight: 700; color: #334155; margin-bottom: 10px; display: flex; align-items: center; gap: 7px; }
.side-count {
  background: #e0f2fe; color: #0284c7; font-size: 12px; font-weight: 700;
  border-radius: 20px; padding: 1px 9px;
}
.det-list { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px; }
.det-item { min-width: 0; padding: 8px 9px 9px; background: #fff; border: 1px solid #e8eef6; border-radius: 9px; }
.det-top { display: flex; align-items: center; justify-content: space-between; }
.det-cls { display: inline-flex; align-items: center; gap: 5px; min-width: 0; font-weight: 700; color: #1f2937; font-size: 12px; white-space: nowrap; }
.det-dot { width: 7px; height: 7px; border-radius: 50%; background: var(--bc); flex: none; }
.det-conf { flex: none; font-weight: 700; color: var(--bc); font-size: 12px; }
.det-meta { display: flex; align-items: center; justify-content: space-between; gap: 5px; margin-top: 3px; }
.conf-bar { height: 3px; border-radius: 3px; background: #eef1f6; margin-top: 5px; overflow: hidden; }
.conf-bar i { display: block; height: 100%; border-radius: 6px; }
.det-coord, .det-size { font-size: 9px; color: #94a3b8; font-family: ui-monospace, Menlo, Consolas, monospace; white-space: nowrap; }
.det-size { flex: none; }
.review-empty {
  display: flex; flex-direction: column; gap: 5px; padding: 16px;
  border: 1px dashed #dbe4ef; border-radius: 10px; background: #f8fafc;
}
.review-empty strong { font-size: 13px; color: #475569; }
.review-empty span { font-size: 11px; color: #94a3b8; }

.rec-empty {
  display: flex; align-items: center; gap: 12px;
  padding: 15px; border: 1px solid #e2e8f0; border-radius: 12px;
  background: linear-gradient(135deg, #f8fafc 0%, #ffffff 100%);
  text-align: left;
}
.empty-mark {
  position: relative; width: 42px; height: 42px; flex: none;
  border-radius: 12px; overflow: hidden;
  background: linear-gradient(145deg, #eff6ff, #f8fafc);
  border: 1px solid #dbeafe;
}
.empty-mark::before {
  content: ''; position: absolute; inset: 9px; border-radius: 50%;
  border: 1px solid #93c5fd;
  box-shadow: 0 0 0 5px rgba(191,219,254,.22);
}
.empty-mark::after {
  content: ''; position: absolute; left: 9px; right: 9px; top: 50%;
  height: 1px; background: rgba(147,197,253,.45);
  box-shadow: 0 -9px 0 rgba(219,234,254,.55), 0 9px 0 rgba(219,234,254,.55);
}
.empty-mark i {
  position: absolute; left: 50%; top: 50%; width: 7px; height: 7px;
  border-radius: 50%; background: #10b981; transform: translate(-50%, -50%);
  box-shadow: 0 0 0 4px rgba(16,185,129,.13);
}
.empty-copy { min-width: 0; }
.empty-head { display: flex; align-items: center; gap: 8px; }
.empty-head strong { font-size: 13px; color: #334155; font-weight: 700; }
.empty-head span {
  padding: 1px 7px; border-radius: 10px; color: #15803d;
  background: #dcfce7; font-size: 10px; font-weight: 700;
}
.rec-empty p { margin: 4px 0 0; font-size: 11px; line-height: 1.55; color: #94a3b8; }
</style>
