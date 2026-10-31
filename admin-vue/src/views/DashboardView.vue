<template>
  <div>
    <div class="page-head">
      <div class="card-title">
        <span class="title-bar"></span>
        <span class="title-text">全域运行态势</span>
        <span class="title-sub">监测、研判与治理链路实时汇总</span>
      </div>
      <div class="head-actions">
        <span class="live"><i></i>实时数据</span>
        <el-button :icon="Refresh" round :loading="loading" @click="load()">刷新</el-button>
      </div>
    </div>

    <div class="cards">
      <div v-for="c in cards" :key="c.label" class="stat-card" :style="{ '--accent': c.color }">
        <div class="sc-top">
          <span class="sc-label">{{ c.label }}</span>
          <span class="sc-ic" :style="{ background: c.bg, color: c.color }">
            <el-icon :size="17"><component :is="c.icon" /></el-icon>
          </span>
        </div>
        <div class="sc-value">{{ c.value }}<small>{{ c.unit }}</small></div>
        <div class="sc-meta">
          <i></i>{{ c.meta }}
        </div>
      </div>
    </div>

    <div class="chart-grid">
      <article v-for="p in panels" :key="p.title" class="panel">
        <div class="panel-head">
          <div class="ph-main">
            <span class="ph-icon" :style="{ color: p.color, background: p.color + '14' }">
              <el-icon :size="16"><component :is="p.icon" /></el-icon>
            </span>
            <div>
              <div class="ph-title">{{ p.title }}</div>
              <div class="ph-sub">{{ p.sub }}</div>
            </div>
          </div>
          <span class="ph-total">{{ p.total }}<small>项</small></span>
        </div>

        <div v-if="p.rows.length" class="panel-body">
          <div class="donut" :style="donutStyle(p)">
            <div class="donut-inner">
              <strong>{{ p.total }}</strong>
              <span>总计</span>
            </div>
          </div>
          <div class="dist">
            <div v-for="r in p.rows" :key="r.key" class="dist-row">
              <div class="dist-top">
                <span class="dist-name"><i class="d-dot" :style="{ background: r.color }"></i>{{ r.name }}</span>
                <span class="dist-val">{{ r.value }}<small>{{ r.pct }}%</small></span>
              </div>
              <div class="dist-bar"><i :style="{ width: r.pct + '%', background: r.color }"></i></div>
            </div>
          </div>
        </div>
        <div v-else class="empty">
          <span class="empty-dot"></span>暂无统计数据
        </div>
      </article>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { Refresh, Files, WarningFilled, Tickets, User, DataAnalysis, PieChart } from '@element-plus/icons-vue'
import api from '../api'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const loading = ref(false)
const stats = ref({ totalRecords: 0, totalIssues: 0, totalOrders: 0, totalUsers: 0,
  issuesByStatus: {}, ordersByStatus: {}, recordsByRisk: {}, boxesByClass: {} })

const STATUS_TEXT = {
  open: '待审核', assessed: '待审核', repair: '待派单', ignored: '无需维修',
  assigned: '已派单', processing: '维修中', ai_passed: '待人工复检',
  ai_rejected: '需返工', disposed: '已处置', closed: '已终止'
}
const STATUS_COLOR = {
  open: '#f59e0b', assessed: '#8b5cf6', repair: '#2563eb', ignored: '#94a3b8',
  assigned: '#3b82f6', processing: '#f97316', ai_passed: '#0d9488',
  ai_rejected: '#dc2626', disposed: '#10b981', closed: '#16a34a'
}
const RISK_TEXT = { low: '无风险', medium: '中风险', high: '高风险', critical: '严重' }
const RISK_COLOR = { low: '#22c55e', medium: '#f59e0b', high: '#ef4444', critical: '#b91c1c' }
const CLASS_TEXT = { D00: '纵向裂缝', D10: '横向裂缝', D20: '龟裂', D40: '坑洞' }
const CLASS_COLOR = { D00: '#f59e0b', D10: '#ef4444', D20: '#f97316', D40: '#ec4899' }

const sumValues = (obj) => Object.values(obj || {}).reduce((a, v) => a + Number(v || 0), 0)
const sumKeys = (obj, keys) => keys.reduce((a, k) => a + Number(obj?.[k] || 0), 0)

const cards = computed(() => {
  const targetCount = sumValues(stats.value.boxesByClass)
  const pendingIssues = sumKeys(stats.value.issuesByStatus, ['open', 'assessed'])
  const activeOrders = sumKeys(stats.value.ordersByStatus, ['assigned', 'processing', 'ai_rejected', 'ai_passed'])
  return [
    { label: '检测记录', value: stats.value.totalRecords, unit: '条', meta: `识别到 ${targetCount} 个目标`, icon: Files, color: '#2563eb', bg: '#dbeafe' },
    { label: '病害问题', value: stats.value.totalIssues, unit: '条', meta: `${pendingIssues} 项待人工审核`, icon: WarningFilled, color: '#d97706', bg: '#fef3c7' },
    { label: '流转工单', value: stats.value.totalOrders, unit: '个', meta: `${activeOrders} 个处理中`, icon: Tickets, color: '#7c3aed', bg: '#ede9fe' },
    { label: '系统用户', value: stats.value.totalUsers, unit: '人', meta: '管理员与维修人员', icon: User, color: '#059669', bg: '#d1fae5' },
  ]
})

function buildDist(obj, textMap, colorMap) {
  const entries = Object.entries(obj || {})
  const total = entries.reduce((a, [, v]) => a + v, 0)
  const rows = entries.map(([k, v]) => ({
    key: k, name: textMap[k] || k, value: v,
    color: colorMap[k] || '#94a3b8',
    pct: total ? Math.round((v / total) * 100) : 0,
  })).sort((a, b) => b.value - a.value)
  return { rows, total }
}

const panels = computed(() => [
  { title: '问题审核态势', sub: '问题进入治理流程后的状态', icon: WarningFilled, color: '#f59e0b',
    ...buildDist(stats.value.issuesByStatus, STATUS_TEXT, STATUS_COLOR) },
  { title: '工单处置进度', sub: '派单、维修与复检流转', icon: Tickets, color: '#8b5cf6',
    ...buildDist(stats.value.ordersByStatus, STATUS_TEXT, STATUS_COLOR) },
  { title: '检测风险构成', sub: '按检测帧的规则风险等级统计', icon: DataAnalysis, color: '#dc2626',
    ...buildDist(stats.value.recordsByRisk, RISK_TEXT, RISK_COLOR) },
  { title: '病害识别构成', sub: '按目标类别统计识别次数', icon: PieChart, color: '#0ea5e9',
    ...buildDist(stats.value.boxesByClass, CLASS_TEXT, CLASS_COLOR) },
])

function donutStyle(p) {
  if (!p.rows.length || !p.total) return { background: '#eef2f7' }
  let cursor = 0
  const stops = p.rows.map((r) => {
    const start = cursor
    cursor += (r.value / p.total) * 100
    return `${r.color} ${start}% ${cursor}%`
  })
  return { background: `conic-gradient(${stops.join(',')})` }
}

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    stats.value = await api.stats()
  } finally {
    if (!silent) loading.value = false
  }
}
onMounted(load)
useAutoRefresh(() => load(true))
</script>

<style scoped>
.page-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 16px; }
.card-title { display: flex; align-items: baseline; gap: 10px; }
.title-bar { width: 4px; height: 20px; border-radius: 3px; background: linear-gradient(180deg, #19c6e8, #3478f6); align-self: center; box-shadow: 0 0 12px rgba(25,198,232,.3); }
.title-text { font-size: 17px; font-weight: 800; color: #14283e; letter-spacing: -.02em; }
.title-sub { font-size: 11px; color: #8496aa; }
.head-actions { display: flex; align-items: center; gap: 10px; }
.live { display: inline-flex; align-items: center; gap: 6px; padding: 4px 9px; border-radius: 14px;
  background: #ecfdf5; color: #047857; font-size: 11px; font-weight: 700; }
.live i { width: 6px; height: 6px; border-radius: 50%; background: #10b981;
  box-shadow: 0 0 0 3px rgba(16,185,129,.13); }

.cards { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px; margin-bottom: 16px; }
.stat-card {
  position: relative; min-width: 0; padding: 15px 16px 14px;
  background:
    radial-gradient(circle at 100% 0%, color-mix(in srgb, var(--accent) 8%, transparent), transparent 42%),
    linear-gradient(145deg, rgba(255,255,255,.96) 0%, rgba(248,251,255,.9) 100%);
  border-radius: 15px; border: 1px solid rgba(176, 195, 216, .26);
  box-shadow: 0 10px 28px rgba(19,48,78,.055); overflow: hidden;
  transition: transform .2s ease, box-shadow .2s ease;
}
.stat-card:hover { transform: translateY(-2px); box-shadow: 0 16px 34px rgba(19,48,78,.09); }
.stat-card::before { content: ''; position: absolute; left: 0; top: 14px; bottom: 14px;
  width: 3px; border-radius: 0 3px 3px 0; background: var(--accent); }
.sc-top { display: flex; align-items: center; justify-content: space-between; }
.sc-ic { width: 33px; height: 33px; border-radius: 9px; display: flex; align-items: center; justify-content: center; }
.sc-label { font-size: 12px; color: #64748b; font-weight: 600; }
.sc-value { font-size: 29px; font-weight: 800; color: #0f172a; line-height: 1.05;
  margin-top: 7px; font-variant-numeric: tabular-nums; }
.sc-value small { font-size: 12px; color: #94a3b8; margin-left: 4px; font-weight: 500; }
.sc-meta { display: flex; align-items: center; gap: 6px; margin-top: 8px;
  color: #94a3b8; font-size: 10px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sc-meta i { width: 5px; height: 5px; border-radius: 50%; background: var(--accent); flex: none; }

.chart-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; }
.panel { min-width: 0; background: rgba(255,255,255,.88); border-radius: 16px; padding: 15px 17px;
  border: 1px solid rgba(173, 194, 216, .24); box-shadow: 0 12px 30px rgba(19,48,78,.055);
  backdrop-filter: blur(8px); transition: box-shadow .2s ease, transform .2s ease; }
.panel:hover { transform: translateY(-1px); box-shadow: 0 16px 36px rgba(19,48,78,.08); }
.panel-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px; }
.ph-main { display: flex; align-items: center; gap: 9px; min-width: 0; }
.ph-icon { width: 32px; height: 32px; border-radius: 9px; display: flex; align-items: center; justify-content: center; flex: none; }
.ph-title { font-size: 13px; font-weight: 700; color: #1f2937; }
.ph-sub { font-size: 10px; color: #94a3b8; margin-top: 2px; }
.ph-total { flex: none; color: #94a3b8; font-size: 10px; }
.ph-total small { margin-left: 2px; }

.panel-body { display: grid; grid-template-columns: 104px minmax(0, 1fr); align-items: center; gap: 16px; }
.donut { position: relative; width: 104px; height: 104px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center; }
.donut::after { content: ''; position: absolute; inset: 11px; border-radius: 50%;
  background: #fff; box-shadow: inset 0 0 0 1px #f1f5f9; }
.donut-inner { position: relative; z-index: 1; display: flex; flex-direction: column;
  align-items: center; line-height: 1; }
.donut-inner strong { font-size: 24px; color: #1e293b; font-variant-numeric: tabular-nums; }
.donut-inner span { color: #94a3b8; font-size: 9px; margin-top: 5px; }

.dist { display: flex; flex-direction: column; gap: 9px; min-width: 0; }
.dist-row { min-width: 0; }
.dist-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.dist-name { display: inline-flex; align-items: center; gap: 6px; min-width: 0;
  font-size: 11px; color: #475569; font-weight: 600; }
.d-dot { width: 9px; height: 9px; border-radius: 50%; flex-shrink: 0; }
.dist-val { display: inline-flex; align-items: baseline; gap: 4px; flex: none;
  font-size: 11px; font-weight: 700; color: #334155; font-variant-numeric: tabular-nums; }
.dist-val small { font-size: 9px; color: #94a3b8; font-weight: 500; }
.dist-bar { height: 3px; margin-top: 4px; background: #f1f5f9; border-radius: 3px; overflow: hidden; }
.dist-bar i { display: block; height: 100%; border-radius: 3px; min-width: 2px; }

.empty { height: 112px; display: flex; align-items: center; justify-content: center; gap: 7px;
  color: #94a3b8; font-size: 11px; }
.empty-dot { width: 6px; height: 6px; border-radius: 50%; background: #cbd5e1; }

@media (max-width: 1100px) {
  .cards { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 760px) {
  .chart-grid { grid-template-columns: 1fr; }
}
</style>
