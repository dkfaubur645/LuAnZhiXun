<template>
  <div class="knowledge-page">
    <div class="kpi-row">
      <div class="kpi-card cyan">
        <span class="kpi-icon"><el-icon><Collection /></el-icon></span>
        <div><small>知识文档</small><strong>{{ stats.documents || 0 }}</strong></div>
      </div>
      <div class="kpi-card blue">
        <span class="kpi-icon"><el-icon><Files /></el-icon></span>
        <div><small>知识分块</small><strong>{{ stats.chunks || 0 }}</strong></div>
      </div>
      <div class="kpi-card green">
        <span class="kpi-icon"><el-icon><Connection /></el-icon></span>
        <div><small>已向量化</small><strong>{{ stats.vectors || 0 }}</strong></div>
      </div>
      <div class="kpi-card violet">
        <span class="kpi-icon"><el-icon><Cpu /></el-icon></span>
        <div><small>嵌入模型</small><strong class="model">{{ stats.embeddingModel || '-' }}</strong></div>
      </div>
    </div>

    <div class="knowledge-grid">
      <section class="panel import-panel">
        <div class="panel-head">
          <div>
            <div class="section-title">导入知识文档</div>
            <div class="section-sub">支持 PDF、Word、Markdown 和 TXT，导入后自动分块与向量化</div>
          </div>
          <span class="engine-state" :class="{ off: stats.embeddingRemote === false }">
            <i></i>{{ stats.embeddingRemote ? '远程向量在线' : '本地向量回退' }}
          </span>
        </div>
        <label class="drop-zone" :class="{ selected: selectedFile }">
          <input ref="fileInput" type="file" accept=".md,.markdown,.txt,.pdf,.docx" @change="pickFile" />
          <span class="drop-icon"><el-icon><UploadFilled /></el-icon></span>
          <strong>{{ selectedFile ? selectedFile.name : '点击选择规范文档' }}</strong>
          <small>{{ selectedFile ? formatSize(selectedFile.size) : '单文件不超过 20MB' }}</small>
        </label>
        <div class="import-row">
          <el-input v-model="uploadTitle" placeholder="文档标题（可选，默认使用文件名）" />
          <el-button type="primary" :loading="uploading" :disabled="!selectedFile" @click="upload">
            导入并建立索引
          </el-button>
        </div>
      </section>

      <section class="panel search-panel">
        <div class="panel-head">
          <div>
            <div class="section-title">混合检索测试</div>
            <div class="section-sub">BM25 关键词召回 + 向量相似度 + 领域关键词重排</div>
          </div>
          <span class="method-tag">HYBRID RAG</span>
        </div>
        <div class="search-box">
          <el-input v-model="query" size="large" placeholder="例如：行车道坑槽如何处置，响应时限是多少？"
                    @keyup.enter="search" />
          <el-button type="primary" :loading="searching" @click="search">检索</el-button>
        </div>
        <div v-if="results.length" class="search-results">
          <article v-for="(hit, i) in results" :key="hit.chunkId" class="hit">
            <div class="hit-top">
              <span class="hit-rank">0{{ i + 1 }}</span>
              <div>
                <strong>{{ hit.title }}</strong>
                <small>{{ hit.source }}</small>
              </div>
              <span class="score">{{ (hit.score * 100).toFixed(1) }}%</span>
            </div>
            <p>{{ hit.content }}</p>
            <div class="score-row">
              <span>向量 {{ pctScore(hit.vectorScore) }}</span>
              <span>BM25 {{ pctScore(hit.lexicalScore) }}</span>
              <span>关键词 {{ pctScore(hit.directScore) }}</span>
            </div>
          </article>
        </div>
        <div v-else class="search-empty">
          <span class="scan-dot"></span>
          <span>{{ searched ? '没有命中相关知识条文' : '输入道路病害、养护工艺或风险问题测试检索效果' }}</span>
        </div>
      </section>
    </div>

    <section class="panel doc-panel">
      <div class="panel-head">
        <div>
          <div class="section-title">知识文档索引</div>
          <div class="section-sub">删除文档会同步删除对应分块与向量；历史检测引用不会受影响</div>
        </div>
        <div class="head-buttons">
          <el-button :icon="Refresh" @click="load()">刷新</el-button>
          <el-button :loading="reindexing" @click="reindex">重建全部索引</el-button>
        </div>
      </div>
      <el-table :data="documents" v-loading="loading">
        <el-table-column label="文档" min-width="240">
          <template #default="{ row }">
            <div class="doc-cell">
              <span class="doc-type">{{ (row.sourceType || 'doc').toUpperCase() }}</span>
              <div><strong>{{ row.title }}</strong><small>{{ row.filename }}</small></div>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="分块" width="80">
          <template #default="{ row }">{{ row.chunkCount || 0 }}</template>
        </el-table-column>
        <el-table-column label="状态" width="105">
          <template #default="{ row }">
            <el-tag :type="row.status === 'ready' ? 'success' : row.status === 'failed' ? 'danger' : 'warning'">
              {{ statusText(row.status) }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="createTime" label="导入时间" width="175">
          <template #default="{ row }">{{ fmtTime(row.createTime) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="90" align="center">
          <template #default="{ row }">
            <el-button type="danger" text size="small" @click="removeDocument(row)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
    </section>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Collection, Files, Connection, Cpu, UploadFilled, Refresh } from '@element-plus/icons-vue'
import api from '../api'
import { fmtTime } from '../dict'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const stats = ref({})
const documents = ref([])
const results = ref([])
const query = ref('')
const searched = ref(false)
const loading = ref(false)
const searching = ref(false)
const uploading = ref(false)
const reindexing = ref(false)
const selectedFile = ref(null)
const fileInput = ref(null)
const uploadTitle = ref('')

const pctScore = (v) => `${(Math.max(0, Number(v || 0)) * 100).toFixed(1)}%`
const formatSize = (bytes) => bytes > 1024 * 1024
  ? `${(bytes / 1024 / 1024).toFixed(1)} MB`
  : `${Math.max(1, Math.round(bytes / 1024))} KB`
const statusText = (status) => ({ ready: '已就绪', indexing: '索引中', failed: '失败' }[status] || status)

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    const [s, docs] = await Promise.all([api.knowledgeStats(), api.knowledgeDocuments()])
    stats.value = s
    documents.value = docs
  } finally {
    if (!silent) loading.value = false
  }
}

function pickFile(event) {
  selectedFile.value = event.target.files?.[0] || null
}

async function upload() {
  if (!selectedFile.value) return
  uploading.value = true
  try {
    const form = new FormData()
    form.append('file', selectedFile.value)
    if (uploadTitle.value.trim()) form.append('title', uploadTitle.value.trim())
    await api.uploadKnowledge(form)
    ElMessage.success('知识文档已导入并建立索引')
    selectedFile.value = null
    uploadTitle.value = ''
    if (fileInput.value) fileInput.value.value = ''
    await load(true)
  } finally {
    uploading.value = false
  }
}

async function search() {
  if (!query.value.trim()) return ElMessage.warning('请输入检索问题')
  searching.value = true
  try {
    results.value = await api.searchKnowledge({ query: query.value.trim(), topK: 5 })
    searched.value = true
  } finally {
    searching.value = false
  }
}

async function reindex() {
  reindexing.value = true
  try {
    const result = await api.reindexKnowledge()
    ElMessage.success(`索引重建完成，共 ${result.chunks} 个分块`)
    await load(true)
  } finally {
    reindexing.value = false
  }
}

async function removeDocument(row) {
  try {
    await ElMessageBox.confirm(`确定删除知识文档“${row.title}”及其索引吗？`, '删除知识文档',
      { type: 'warning', confirmButtonText: '删除', cancelButtonText: '取消' })
  } catch {
    return
  }
  await api.deleteKnowledge(row.id)
  ElMessage.success('知识文档已删除')
  await load(true)
}

onMounted(load)
useAutoRefresh(() => load(true), 8000)
</script>

<style scoped>
.knowledge-page { display: flex; flex-direction: column; gap: 14px; }
.kpi-row { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px; }
.kpi-card { display: flex; align-items: center; gap: 11px; padding: 13px 15px; border-radius: 14px;
  background: rgba(255,255,255,.88); border: 1px solid rgba(171,192,214,.24);
  box-shadow: 0 10px 26px rgba(19,48,78,.055); }
.kpi-icon { width: 36px; height: 36px; display: flex; align-items: center; justify-content: center; border-radius: 10px; }
.kpi-card.cyan .kpi-icon { color: #0891b2; background: #e5f9fc; }
.kpi-card.blue .kpi-icon { color: #2563eb; background: #e8f0ff; }
.kpi-card.green .kpi-icon { color: #059669; background: #e7faf3; }
.kpi-card.violet .kpi-icon { color: #7c3aed; background: #f1eafe; }
.kpi-card div { display: flex; flex-direction: column; min-width: 0; }
.kpi-card small { color: #8a9caf; font-size: 9px; }
.kpi-card strong { color: #173047; font-size: 21px; line-height: 1.25; font-variant-numeric: tabular-nums; }
.kpi-card strong.model { font-size: 12px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.knowledge-grid { display: grid; grid-template-columns: minmax(330px,.72fr) minmax(0,1.28fr); gap: 14px; }
.panel { padding: 17px 18px; border-radius: 16px; background: rgba(255,255,255,.9);
  border: 1px solid rgba(171,192,214,.24); box-shadow: 0 12px 30px rgba(19,48,78,.055); }
.panel-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; margin-bottom: 13px; }
.section-title { color: #152b42; font-size: 14px; font-weight: 800; }
.section-sub { color: #8b9daf; font-size: 9px; margin-top: 3px; }
.engine-state, .method-tag { display: inline-flex; align-items: center; gap: 5px; flex: none; padding: 3px 8px;
  border-radius: 10px; background: #ecfdf5; color: #087e5a; font-size: 9px; font-weight: 700; }
.engine-state i { width: 5px; height: 5px; border-radius: 50%; background: #20c997; box-shadow: 0 0 7px #20c997; }
.engine-state.off { background: #fff7ed; color: #b45309; }
.method-tag { color: #1678b2; background: #ecf8ff; letter-spacing: .08em; }
.drop-zone { min-height: 124px; display: flex; flex-direction: column; align-items: center; justify-content: center;
  gap: 6px; border: 1px dashed #b9d3e8; border-radius: 12px; cursor: pointer;
  background: linear-gradient(145deg,#f8fcff,#f1f7fc); transition: .2s; }
.drop-zone:hover, .drop-zone.selected { border-color: #21bcd9; background: #f1fbff; }
.drop-zone input { display: none; }
.drop-icon { width: 35px; height: 35px; display: flex; align-items: center; justify-content: center;
  border-radius: 10px; color: #168fe8; background: #e4f5ff; font-size: 19px; }
.drop-zone strong { color: #314a62; font-size: 11px; }
.drop-zone small { color: #91a2b4; font-size: 9px; }
.import-row { display: flex; gap: 8px; margin-top: 10px; }
.import-row :deep(.el-button) { flex: none; }
.search-box { display: flex; gap: 8px; }
.search-box :deep(.el-input) { flex: 1; }
.search-results { display: flex; gap: 8px; overflow-x: auto; padding: 2px 1px 7px; margin-top: 11px; }
.hit { flex: 0 0 290px; padding: 11px; border-radius: 11px; background: #f8fbfe;
  border: 1px solid #e5edf6; }
.hit-top { display: flex; align-items: center; gap: 8px; }
.hit-rank { color: #1ab4d2; font-size: 9px; font-weight: 800; font-family: ui-monospace,monospace; }
.hit-top div { display: flex; flex-direction: column; min-width: 0; }
.hit-top strong { color: #29445d; font-size: 10px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.hit-top small { color: #94a5b6; font-size: 8px; margin-top: 2px; }
.score { margin-left: auto; color: #0c8fb9; font-size: 10px; font-weight: 800; }
.hit p { height: 54px; overflow: hidden; margin: 8px 0; color: #607488; font-size: 9px; line-height: 1.6; }
.score-row { display: flex; gap: 5px; }
.score-row span { padding: 2px 5px; border-radius: 5px; background: #eaf5fb; color: #7790a4; font-size: 8px; }
.search-empty { height: 157px; display: flex; align-items: center; justify-content: center; gap: 8px;
  color: #9aabba; font-size: 10px; }
.scan-dot { width: 7px; height: 7px; border-radius: 50%; background: #22c7df; box-shadow: 0 0 0 5px rgba(34,199,223,.09); }
.doc-panel { min-width: 0; }
.head-buttons { display: flex; gap: 8px; }
.doc-cell { display: flex; align-items: center; gap: 9px; }
.doc-type { width: 36px; height: 29px; display: flex; align-items: center; justify-content: center;
  border-radius: 7px; color: #147fba; background: #eaf7ff; font-size: 8px; font-weight: 800; }
.doc-cell div { display: flex; flex-direction: column; min-width: 0; }
.doc-cell strong { color: #2c435a; font-size: 11px; }
.doc-cell small { color: #96a6b5; font-size: 8px; margin-top: 2px; }
@media (max-width: 1050px) {
  .knowledge-grid { grid-template-columns: 1fr; }
  .kpi-row { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
</style>
