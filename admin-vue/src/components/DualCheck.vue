<template>
  <div class="dual" :class="dupClass">
    <div class="dual-hd">
      <span class="dual-dot" :style="{ background: verdict.color }"></span>
      <span class="dual-t">双检研判</span>
      <span class="dual-sub">YOLO 定位 · {{ llmLabel }}复核</span>
      <span v-if="isVision" class="dual-vl">已读图</span>
      <span class="dual-src" :class="sourceClass">{{ sourceText }}</span>
    </div>

    <div class="dual-cmp">
      <div class="ch">
        <div class="ch-no">1</div>
        <div class="ch-hd">视觉识别</div>
        <div class="ch-src">YOLO</div>
        <div class="ch-big" :style="{ color: count ? '#1e293b' : '#94a3b8' }">{{ count }}</div>
        <div class="ch-unit">处目标</div>
        <div v-if="count" class="ch-ex">
          <span class="ch-k">最高置信度</span>{{ pct(topConf) }}
        </div>
        <div v-if="classList.length" class="ch-tags">
          <span v-for="c in classList" :key="c" class="ch-tag">{{ classCn(c) }}</span>
        </div>
        <div class="ch-mdl">{{ record.modelName || '-' }}</div>
      </div>

      <div class="dual-mid">
        <div class="dual-arw">→</div>
        <div class="dual-mid-t">二次复核</div>
      </div>

      <div class="ch ch-ai" :style="{ borderColor: verdict.color + '55' }">
        <div class="ch-no ch-no-ai" :style="{ background: verdict.color }">2</div>
        <div class="ch-hd">{{ isVision ? '视觉复核' : '语义复核' }}</div>
        <div class="ch-src">{{ llmName }}</div>
        <div class="ch-v" :class="{ 'is-pending': pending }" :style="{ color: verdict.color }">
          {{ verdict.label }}<span v-if="pending" class="dots"><i>.</i><i>.</i><i>.</i></span>
        </div>
        <div class="ch-unit">{{ pending ? '后台复核中，稍后刷新可见' : '复核结论' }}</div>
        <div v-if="record.aiRiskLevel" class="ch-ex">
          <span class="ch-k">AI 定级</span>
          <b :style="{ color: riskColor(record.aiRiskLevel) }">{{ riskText(record.aiRiskLevel) }}</b>
        </div>
        <div v-if="record.aiLatencyMs" class="ch-mdl">耗时 {{ record.aiLatencyMs }}ms</div>
      </div>
    </div>

    <div v-if="disagree" class="dual-flag">
      <span class="fl-ic" :style="{ background: '#f59e0b' }"></span>
      <span class="fl-t">双检分歧</span>
      <span class="fl-s">
        规则定级 <b>{{ riskText(record.riskLevel) }}</b> 与 AI 定级
        <b>{{ riskText(record.aiRiskLevel) }}</b> 不一致，建议人工复核后再派单
      </span>
    </div>

    <!-- 视觉通道留痕：大模型自己描述"它在图里看到了什么"，是可核查的读图证据 -->
    <div v-if="record.aiVisualDesc" class="dual-see">
      <div class="ds-hd">
        <span class="ds-ic" :style="{ background: isVision ? '#7c3aed' : '#94a3b8' }"></span>
        <span class="ds-t">{{ isVision ? '大模型读图所见' : '大模型研判' }}</span>
      </div>
      <div class="ds-txt">{{ record.aiVisualDesc }}</div>
    </div>

    <div v-if="record.aiReason || record.aiSuggestion || record.aiCitations" class="dual-more">
      <div v-if="record.aiReason" class="dm-row">
        <span class="dm-k">研判依据</span>
        <span class="dm-v">{{ record.aiReason }}</span>
      </div>
      <div v-if="record.aiSuggestion" class="dm-row">
        <span class="dm-k dm-k-g">处置建议</span>
        <span class="dm-v">{{ record.aiSuggestion }}</span>
      </div>
      <div v-if="record.aiCitations" class="dm-row">
        <span class="dm-k">规范依据</span>
        <span class="dm-v dm-v-c">{{ record.aiCitations }}</span>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  record: { type: Object, required: true },
  details: { type: Array, default: () => [] }
})

const CN = { D00: '纵向裂缝', D10: '横向裂缝', D20: '龟裂', D40: '坑槽' }
const classCn = (c) => CN[c] || c || '-'
const pct = (v) => (v == null ? '-' : (v * 100).toFixed(0) + '%')

const RISK_TEXT = { low: '无风险', medium: '中风险', high: '高风险', critical: '严重' }
const RISK_COLOR = { low: '#16a34a', medium: '#f59e0b', high: '#ea580c', critical: '#dc2626' }
const riskText = (l) => RISK_TEXT[l] || l || '-'
const riskColor = (l) => RISK_COLOR[l] || '#64748b'

const VERDICT = {
  confirm: { label: '确认属实', color: '#16a34a' },
  reject: { label: '判定误报', color: '#64748b' },
  uncertain: { label: '存疑待核', color: '#f59e0b' }
}
/** 异步复核尚未回写：记录已入库但 ai_* 全空 */
const pending = computed(() => !props.record?.aiSource)

/**
 * reject 有两种完全不同的语义，必须区分展示：
 * · 有检出 + reject → YOLO 报了、大模型看图否定 ——「判定误报」（拦下误检）
 * · 零检出 + reject → YOLO 没报、大模型独立查图也确认没有 ——「确认无异常」（双检一致）
 *   若也显示"误报"会造成满屏误报的错觉，且语义错误。
 */
const verdict = computed(() => {
  if (pending.value) return { label: '大模型研判中', color: '#94a3b8', pending: true }
  const v = props.record?.aiVerdict
  if (v === 'reject' && (props.details?.length || props.record?.detailCount || 0) === 0) {
    return { label: '确认无异常', color: '#16a34a' }
  }
  return VERDICT[v] || VERDICT.uncertain
})

const count = computed(() => props.details.length)
const topConf = computed(() =>
  props.details.reduce((m, d) => Math.max(m, d.confidence || 0), 0)
)
const classList = computed(() => [...new Set(props.details.map((d) => d.className).filter(Boolean))])

/** 规则定级与大模型定级不一致 */
const disagree = computed(() => {
  const a = props.record?.riskLevel
  const b = props.record?.aiRiskLevel
  return !!(a && b && a !== b)
})

const dupClass = computed(() => (disagree.value ? 'is-flag' : ''))

const llmName = computed(() => props.record?.aiModel || '视觉大模型')

const isFallback = computed(() => props.record?.aiSource === 'fallback')
const isVision = computed(() => props.record?.aiSource === 'dashscope-vl')
const llmLabel = computed(() => '视觉大模型')
const sourceClass = computed(() => (isFallback.value ? 'bad' : pending.value ? 'wait' : 'ok'))
const sourceText = computed(() =>
  pending.value ? '复核中' : isFallback.value ? '降级' : isVision.value ? '视觉调用' : '真实调用'
)
</script>

<style scoped>
.dual { border: 1px solid rgba(177,197,218,.32); border-radius: 12px; overflow: hidden;
  background: rgba(255,255,255,.94); box-shadow: 0 8px 22px rgba(18,46,76,.05); }
.dual.is-flag { border-color: #fbbf24; box-shadow: 0 0 0 2px #fef3c7; }

.dual-hd { display: flex; align-items: center; gap: 6px; padding: 8px 11px;
  background: linear-gradient(90deg, #0b2035, #173b5a); border-bottom: 1px solid rgba(89,146,179,.22); }
.dual-dot { width: 7px; height: 7px; border-radius: 50%; flex: none; }
.dual-t { font-size: 12px; font-weight: 800; color: #f1f9ff; letter-spacing: .04em; }
.dual-sub { font-size: 10px; color: #7d9bb4; margin-left: 2px; }
.dual-vl { font-size: 10px; font-weight: 700; color: #6d28d9; background: #ede9fe;
  border-radius: 9px; padding: 1px 6px; }
.dual-src { margin-left: auto; font-size: 10px; font-weight: 700; padding: 1px 6px; border-radius: 9px; }
.dual-src.ok { color: #68edc4; background: rgba(37,214,162,.12); }
.dual-src.bad { color: #ffc56b; background: rgba(244,166,42,.14); }
.dual-src.wait { color: #a9a0ff; background: rgba(124,58,237,.17); }

.dual-cmp { display: grid; grid-template-columns: 1fr auto 1fr; align-items: stretch; }
.ch { padding: 10px 10px 11px; text-align: center; position: relative; }
.ch-ai { background: #f8fbff; }

.ch-no { width: 16px; height: 16px; border-radius: 50%; background: #475569; color: #fff;
  font-size: 10px; font-weight: 700; line-height: 16px; margin: 0 auto 5px; }
.ch-no-ai { color: #fff; }
.ch-hd { font-size: 12px; font-weight: 700; color: #334155; }
.ch-src { font-size: 10px; color: #94a3b8; letter-spacing: .5px; margin-top: 1px; }
.ch-big { font-size: 30px; font-weight: 700; line-height: 1.05; margin-top: 5px;
  font-variant-numeric: tabular-nums; }
.ch-v { font-size: 21px; font-weight: 700; line-height: 1.15; margin-top: 9px; }
.ch-v.is-pending { font-size: 15px; margin-top: 16px; }
.dots i { font-style: normal; animation: blink 1.2s infinite; }
.dots i:nth-child(2) { animation-delay: .2s; }
.dots i:nth-child(3) { animation-delay: .4s; }
@keyframes blink { 0%, 60%, 100% { opacity: .25; } 30% { opacity: 1; } }
.ch-unit { font-size: 11px; color: #94a3b8; margin-top: 1px; }
.ch-ex { font-size: 11px; color: #64748b; margin-top: 6px; }
.ch-k { display: inline-block; color: #94a3b8; margin-right: 4px; }
.ch-tags { display: flex; flex-wrap: wrap; gap: 3px; justify-content: center; margin-top: 6px; }
.ch-tag { font-size: 10px; font-weight: 700; color: #475569; background: #eef2f7;
  border-radius: 3px; padding: 1px 5px; }
.ch-mdl { font-size: 10px; color: #cbd5e1; margin-top: 6px; font-family: ui-monospace, monospace; }

.dual-mid { display: flex; flex-direction: column; align-items: center; justify-content: center;
  padding: 0 6px; background: #f3f8fc; border-left: 1px dashed #d8e4ef; border-right: 1px dashed #d8e4ef; }
.dual-arw { font-size: 15px; color: #94a3b8; font-weight: 700; }
.dual-mid-t { font-size: 9px; color: #cbd5e1; margin-top: 3px; white-space: nowrap; }

.dual-flag { display: flex; align-items: flex-start; gap: 6px; padding: 7px 10px;
  background: #fffbeb; border-top: 1px solid #fde68a; }
.fl-ic { width: 6px; height: 6px; border-radius: 50%; flex: none; margin-top: 5px; }
.fl-t { font-size: 12px; font-weight: 700; color: #b45309; flex: none; }
.fl-s { font-size: 11px; color: #92400e; line-height: 1.55; }
.fl-s b { color: #7c2d12; }

.dual-see { padding: 8px 10px; background: #faf7ff; border-top: 1px solid #ede9fe; }
.ds-hd { display: flex; align-items: center; gap: 5px; margin-bottom: 4px; }
.ds-ic { width: 6px; height: 6px; border-radius: 50%; flex: none; }
.ds-t { font-size: 11px; font-weight: 700; color: #6d28d9; letter-spacing: .3px; }
.ds-txt { font-size: 11px; color: #4c1d95; line-height: 1.65; }

.dual-more { padding: 8px 10px 10px; border-top: 1px solid #eef2f7; }
.dm-row { display: flex; gap: 7px; margin-bottom: 5px; }
.dm-row:last-child { margin-bottom: 0; }
.dm-k { flex: none; font-size: 10px; font-weight: 700; color: #64748b; background: #eef2f7;
  border-radius: 3px; padding: 1px 5px; height: fit-content; margin-top: 1px; }
.dm-k-g { color: #15803d; background: #dcfce7; }
.dm-v { font-size: 11px; color: #475569; line-height: 1.6; }
.dm-v-c { color: #64748b; }
</style>
