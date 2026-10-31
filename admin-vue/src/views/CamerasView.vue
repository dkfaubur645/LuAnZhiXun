<template>
  <div class="panel">
    <div class="bar">
      <div class="card-title">
        <span class="title-bar"></span>
        <span class="title-text">边缘设备矩阵</span>
        <span class="title-sub">摄像头接入、在线状态与取帧管理</span>
      </div>
      <div>
        <el-button type="primary" :icon="Plus" @click="openAdd">录入设备</el-button>
        <el-button :icon="Refresh" @click="load()">刷新</el-button>
      </div>
    </div>

    <div class="device-overview">
      <div class="overview-item">
        <span class="ov-icon blue"><el-icon><VideoCamera /></el-icon></span>
        <div><small>接入设备</small><strong>{{ list.length }}</strong></div>
      </div>
      <div class="overview-item">
        <span class="ov-icon green"><el-icon><Connection /></el-icon></span>
        <div><small>当前在线</small><strong>{{ onlineCount }}</strong></div>
      </div>
      <div class="overview-item">
        <span class="ov-icon cyan"><el-icon><DataLine /></el-icon></span>
        <div><small>累计取帧</small><strong>{{ totalFrames }}</strong></div>
      </div>
    </div>

    <el-table :data="list" v-loading="loading" border size="small">
      <el-table-column prop="cameraCode" label="设备编号" width="125" />
      <el-table-column prop="name" label="名称" min-width="120" />
      <el-table-column prop="location" label="位置" min-width="120" />
      <el-table-column label="接入方式" width="95">
        <template #default="{ row }">
          <span class="conn-badge" :class="row.connectionType">
            {{ connectionLabel(row.connectionType) }}
          </span>
        </template>
      </el-table-column>
      <el-table-column label="状态" width="75">
        <template #default="{ row }">
          <el-tag size="small" :type="row.status === 'online' ? 'success' : 'info'">
            {{ row.status === 'online' ? '在线' : '离线' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="totalUploads" label="帧数" width="60" />
      <el-table-column prop="lastUploadTime" label="最近取帧" width="135" />
      <el-table-column label="操作" width="210" fixed="right">
        <template #default="{ row }">
          <template v-if="row.connectionType !== 'push'">
            <el-button size="small" @click="testCamera(row)" :loading="busyId === row.id">测试</el-button>
            <el-button size="small" type="primary" @click="connectCamera(row)" :loading="busyId === row.id">连接</el-button>
            <el-button size="small" type="danger" plain @click="stopCamera(row)">停止</el-button>
          </template>
          <el-button size="small" type="danger" text @click="deleteCamera(row)">删除</el-button>
        </template>
      </el-table-column>
    </el-table>

    <el-dialog v-model="visible" title="接入监控摄像头" width="560px" append-to-body>
      <el-form :model="form" label-width="90px">
        <el-form-item label="设备编号"><el-input v-model="form.cameraCode" placeholder="CAM-001" /></el-form-item>
        <el-form-item label="名称"><el-input v-model="form.name" placeholder="示例路K12监控" /></el-form-item>
        <el-form-item label="位置"><el-input v-model="form.location" placeholder="示例路 K12+300" /></el-form-item>
        <el-form-item label="接入方式">
          <el-select v-model="form.connectionType" style="width:100%">
            <el-option value="push" label="模拟摄像头 · 脚本推流（当前）" />
            <el-option value="rtsp" label="真实网络摄像头 · RTSP 视频流" />
            <el-option value="http" label="真实摄像头 · HTTP 图片/视频流" />
          </el-select>
        </el-form-item>
        <template v-if="form.connectionType !== 'push'">
          <el-form-item label="视频源地址">
            <el-input v-model="form.sourceUrl"
              :placeholder="form.connectionType === 'rtsp' ? 'rtsp://192.168.1.10:554/stream1' : 'http://192.168.1.10/snapshot.jpg'" />
          </el-form-item>
          <el-form-item label="用户名"><el-input v-model="form.sourceUsername" placeholder="摄像头登录账号" /></el-form-item>
          <el-form-item label="密码">
            <el-input v-model="form.sourcePassword" type="password" show-password placeholder="摄像头登录密码" />
          </el-form-item>
          <el-alert type="info" :closable="false" show-icon
            title="RTSP 地址一般可在摄像头厂商管理页面或 ONVIF 客户端中查看" />
        </template>
      </el-form>
      <template #footer>
        <el-button @click="visible = false">取消</el-button>
        <el-button type="primary" @click="add">确定</el-button>
      </template>
    </el-dialog>

  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { Plus, Refresh } from '@element-plus/icons-vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import api from '../api'
import { useAutoRefresh } from '../composables/useAutoRefresh'

const list = ref([])
const loading = ref(false)
const visible = ref(false)
const busyId = ref(null)
const emptyForm = () => ({
  cameraCode: '', name: '', location: '',
  connectionType: 'push',
  sourceUrl: '', sourceUsername: '', sourcePassword: ''
})
const form = ref(emptyForm())
const onlineCount = computed(() => list.value.filter(c => c.status === 'online').length)
const totalFrames = computed(() => list.value.reduce((sum, c) => sum + Number(c.totalUploads || 0), 0))
const connectionLabel = (v) => ({ rtsp: 'RTSP', http: 'HTTP', push: '模拟推流' }[v] || '模拟推流')

async function load(silent = false) {
  if (!silent) loading.value = true
  try {
    list.value = await api.cameras()
  } finally {
    if (!silent) loading.value = false
  }
}
function openAdd() { form.value = emptyForm(); visible.value = true }
async function add() {
  if (!form.value.cameraCode || !form.value.name) return ElMessage.warning('设备编号和名称为必填')
  if (form.value.connectionType !== 'push' && !form.value.sourceUrl)
    return ElMessage.warning('请填写摄像头视频源地址')
  await api.registerCamera(form.value)
  ElMessage.success('已录入')
  visible.value = false
  load()
}
async function testCamera(row) {
  busyId.value = row.id
  try {
    const result = await api.cameraTest(row.id)
    ElMessage.success(`连接成功 · ${result.width}×${result.height}`)
  } finally {
    busyId.value = null
    load(true)
  }
}
async function connectCamera(row) {
  busyId.value = row.id
  try {
    await api.cameraStart(row.id)
    ElMessage.success('已通知摄像头网关开始采集')
  } finally {
    busyId.value = null
    load(true)
  }
}
async function stopCamera(row) {
  busyId.value = row.id
  try {
    await api.cameraStop(row.id)
    ElMessage.success('已停止采集')
  } finally {
    busyId.value = null
    load(true)
  }
}
async function deleteCamera(row) {
  try {
    await ElMessageBox.confirm(
      `确定删除设备“${row.name}”吗？历史检测记录和图片会保留。`,
      '删除摄像头',
      { type: 'warning', confirmButtonText: '确认删除', cancelButtonText: '取消' }
    )
  } catch {
    return
  }
  await api.deleteCamera(row.id)
  ElMessage.success('摄像头设备已删除')
  load(true)
}
onMounted(load)
useAutoRefresh(() => load(true))
</script>

<style scoped>
.panel { position: relative; overflow: hidden; padding: 20px 22px 18px; border-radius: 18px;
  background: rgba(255,255,255,.9); border: 1px solid rgba(170,192,214,.24);
  box-shadow: 0 16px 38px rgba(19,48,78,.065); backdrop-filter: blur(8px); }
.panel::before { content: ''; position: absolute; left: 0; right: 0; top: 0; height: 2px;
  background: linear-gradient(90deg, #19c6e8, #3478f6, transparent 72%); }
.bar { display: flex; align-items: center; justify-content: space-between; margin-bottom: 14px; }
.card-title { display: flex; align-items: center; gap: 9px; }
.title-bar { width: 4px; height: 18px; border-radius: 3px;
  background: linear-gradient(180deg, #19c6e8, #3478f6); box-shadow: 0 0 10px rgba(25,198,232,.28); }
.title-text { color: #14283e; font-size: 17px; font-weight: 800; letter-spacing: -.02em; }
.title-sub { color: #8496aa; font-size: 11px; }
.device-overview { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px;
  margin-bottom: 14px; }
.overview-item { display: flex; align-items: center; gap: 10px; padding: 11px 13px;
  border-radius: 12px; background: linear-gradient(145deg, #f8fbfe, #f1f6fb);
  border: 1px solid rgba(174,195,216,.22); }
.ov-icon { width: 34px; height: 34px; border-radius: 9px; display: flex; align-items: center; justify-content: center; }
.ov-icon.blue { color: #2563eb; background: #e7efff; }
.ov-icon.green { color: #059669; background: #e6faf3; }
.ov-icon.cyan { color: #0891b2; background: #e6f9fc; }
.ov-icon.violet { color: #7c3aed; background: #f0eafe; }
.overview-item div { display: flex; flex-direction: column; gap: 1px; }
.overview-item small { color: #8a9caf; font-size: 9px; }
.overview-item strong { color: #21374c; font-size: 18px; line-height: 1; font-variant-numeric: tabular-nums; }
.conn-badge { display: inline-flex; padding: 2px 8px; border-radius: 10px; font-size: 11px;
  font-weight: 700; color: #2563eb; background: #eff6ff; border: 1px solid #bfdbfe; }
.conn-badge.rtsp { color: #7c3aed; background: #f5f3ff; border-color: #ddd6fe; }
.conn-badge.push { color: #0f766e; background: #f0fdfa; border-color: #99f6e4; }
@media (max-width: 980px) {
  .device-overview { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .title-sub { display: none; }
}
</style>
