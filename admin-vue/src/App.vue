<template>
  <router-view v-if="isLoginPage" />
  <el-container v-else class="layout">
    <el-aside width="244px" class="aside">
      <div class="brand">
        <div class="brand-mark"><span></span><i></i></div>
        <div>
          <div class="logo">路安智巡</div>
          <div class="sub">ROAD INTELLIGENCE</div>
        </div>
      </div>
      <div class="nav-caption"><span>巡检与治理</span><b>01 / 06</b></div>
      <el-menu :default-active="active" router background-color="#1f2937" text-color="#cbd5e1"
               active-text-color="#ffd04b" unique-opened>
        <el-menu-item index="/"><span class="nav-icon"><el-icon><DataLine /></el-icon></span><span>运行总览</span><small>OVERVIEW</small></el-menu-item>
        <el-menu-item index="/issues"><span class="nav-icon"><el-icon><Warning /></el-icon></span><span>问题与风险评估</span><small>RISK</small></el-menu-item>
        <el-menu-item index="/orders"><span class="nav-icon"><el-icon><Tickets /></el-icon></span><span>工单流转</span><small>WORKFLOW</small></el-menu-item>
        <el-menu-item index="/records"><span class="nav-icon"><el-icon><Picture /></el-icon></span><span>检测记录</span><small>VISION</small></el-menu-item>
        <el-menu-item index="/cameras"><span class="nav-icon"><el-icon><VideoCamera /></el-icon></span><span>监控设备</span><small>EDGE</small></el-menu-item>
        <el-menu-item index="/knowledge"><span class="nav-icon"><el-icon><Collection /></el-icon></span><span>知识库</span><small>RAG</small></el-menu-item>
      </el-menu>
      <div class="aside-foot">
        <span class="engine-icon"><el-icon><Cpu /></el-icon></span>
        <div>
          <strong>AI 双检引擎</strong>
          <small>视觉识别 · 大模型复核</small>
        </div>
        <i class="engine-live"></i>
      </div>
    </el-aside>
    <el-container class="workspace">
      <el-header class="header">
        <div class="page-identity">
          <span class="eyebrow">COMMAND CENTER · {{ routeCode }}</span>
          <div class="page-line">
            <h1>{{ pageTitle }}</h1>
            <p>{{ pageSubtitle }}</p>
          </div>
        </div>
        <div class="right">
          <div class="clock">
            <strong>{{ timeText }}</strong>
            <span>{{ dateText }}</span>
          </div>
          <div class="divider"></div>
          <div class="user-chip">
            <span class="user-avatar">{{ avatarText }}</span>
            <div>
              <strong>{{ nickname }}</strong>
              <span>系统管理员</span>
            </div>
          </div>
          <el-button circle :icon="SwitchButton" title="退出登录" @click="onLogout" />
        </div>
      </el-header>
      <el-main class="main">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessageBox } from 'element-plus'
import { SwitchButton } from '@element-plus/icons-vue'
import { logout } from './api'

const route = useRoute()
const router = useRouter()
const isLoginPage = computed(() => route.path === '/login')
const active = computed(() => route.path)
const nickname = sessionStorage.getItem('luan_nickname') || 'admin'
const avatarText = nickname.slice(0, 1).toUpperCase()
const now = ref(new Date())
let clockTimer = null

const PAGE_META = {
  '/': ['运行总览', '全域监测态势与治理进度', '01'],
  '/issues': ['问题与风险评估', '双检研判 · 人工审核 · 风险分级', '02'],
  '/orders': ['工单流转', '派单 · 维修 · 模型审核 · 人工复检', '03'],
  '/records': ['检测记录', 'YOLO 视觉识别与证据追溯', '04'],
  '/cameras': ['监控设备', '边缘摄像头接入与运行管理', '05'],
  '/knowledge': ['知识库中心', '文档索引 · 混合检索 · 可溯源引用', '06']
}
const pageMeta = computed(() => PAGE_META[route.path] || ['管理控制台', '路安智巡智慧巡检平台', '00'])
const pageTitle = computed(() => pageMeta.value[0])
const pageSubtitle = computed(() => pageMeta.value[1])
const routeCode = computed(() => pageMeta.value[2])
const dateText = computed(() => new Intl.DateTimeFormat('zh-CN', {
  month: '2-digit', day: '2-digit', weekday: 'short'
}).format(now.value))
const timeText = computed(() => new Intl.DateTimeFormat('zh-CN', {
  hour: '2-digit', minute: '2-digit', hour12: false
}).format(now.value))

onMounted(() => {
  clockTimer = window.setInterval(() => { now.value = new Date() }, 30000)
})
onBeforeUnmount(() => {
  if (clockTimer) window.clearInterval(clockTimer)
})

async function onLogout() {
  try {
    await ElMessageBox.confirm('确定退出登录？', '提示', { type: 'warning' })
  } catch {
    return
  }
  logout()
  router.push('/login')
}
</script>

<style>
.layout { height: 100%; background: transparent; }
.aside {
  position: relative; overflow: hidden;
  background:
    radial-gradient(circle at 15% 3%, rgba(25,198,232,.18), transparent 24%),
    linear-gradient(180deg, #081426 0%, #07111f 58%, #050c16 100%);
  border-right: 1px solid rgba(118, 165, 208, .12);
  box-shadow: 14px 0 42px rgba(4, 16, 32, .16);
}
.aside::after {
  content: ''; position: absolute; inset: 0; pointer-events: none; opacity: .18;
  background-image:
    linear-gradient(rgba(82, 146, 193, .12) 1px, transparent 1px),
    linear-gradient(90deg, rgba(82, 146, 193, .12) 1px, transparent 1px);
  background-size: 26px 26px;
  mask-image: linear-gradient(to bottom, #000, transparent 70%);
}
.brand {
  position: relative; z-index: 1;
  display: flex; align-items: center; gap: 12px;
  padding: 25px 22px 22px;
}
.brand-mark {
  position: relative; width: 42px; height: 42px; flex: none;
  border-radius: 13px;
  background: linear-gradient(145deg, rgba(25,198,232,.22), rgba(52,120,246,.16));
  border: 1px solid rgba(83, 206, 236, .35);
  box-shadow: 0 0 30px rgba(25,198,232,.15) inset;
}
.brand-mark::before, .brand-mark::after {
  content: ''; position: absolute; border-radius: 50%;
}
.brand-mark::before { inset: 9px; border: 1px solid rgba(104, 225, 243, .72); }
.brand-mark::after { inset: 15px; background: #35d7e9; box-shadow: 0 0 12px #35d7e9; }
.brand-mark span {
  position: absolute; left: 7px; right: 7px; top: 50%; height: 1px;
  background: rgba(99, 226, 241, .52); transform: rotate(-38deg);
}
.brand-mark i {
  position: absolute; width: 4px; height: 4px; border-radius: 50%;
  top: 7px; right: 7px; background: #fff; box-shadow: 0 0 8px #fff;
}
.logo { color: #f6fbff; font-size: 20px; line-height: 1.1; font-weight: 800; letter-spacing: .08em; }
.sub { margin-top: 5px; color: #54708d; font-size: 8px; letter-spacing: .2em; font-weight: 700; }
.nav-caption {
  position: relative; z-index: 1;
  display: flex; justify-content: space-between; align-items: center;
  padding: 8px 22px 9px; color: #526a84; font-size: 9px;
  letter-spacing: .12em; text-transform: uppercase;
}
.nav-caption b { color: #2b465f; font-weight: 600; }
.el-menu {
  position: relative; z-index: 1;
  border-right: none; padding: 0 12px; background: transparent !important;
}
.el-menu-item {
  position: relative;
  height: 52px !important; line-height: 52px !important;
  margin: 5px 0; padding: 0 12px !important;
  border: 1px solid transparent;
  border-radius: 11px;
  color: #8fa2b6 !important;
  transition: all .2s ease;
}
.el-menu-item:hover {
  color: #e8f7ff !important;
  background: rgba(84, 157, 204, .09) !important;
  border-color: rgba(93, 175, 222, .12);
}
.el-menu-item.is-active {
  color: #dffaff !important;
  background: linear-gradient(90deg, rgba(25,198,232,.16), rgba(52,120,246,.06)) !important;
  border-color: rgba(65, 200, 230, .2);
  box-shadow: 0 8px 24px rgba(2, 14, 29, .2);
}
.el-menu-item.is-active::before {
  content: ''; position: absolute; left: -13px; top: 14px; bottom: 14px;
  width: 3px; border-radius: 0 4px 4px 0;
  background: #31d7ea; box-shadow: 0 0 12px rgba(49,215,234,.8);
}
.nav-icon {
  width: 29px; height: 29px; display: inline-flex; align-items: center;
  justify-content: center; margin-right: 8px; border-radius: 8px;
  background: rgba(255,255,255,.025);
}
.is-active .nav-icon { color: #4be0ee; background: rgba(52, 211, 235, .10); }
.el-menu-item small {
  margin-left: auto; color: #3e5a73; font-size: 7px; letter-spacing: .12em;
}
.el-menu-item.is-active small { color: #56a9bb; }
.aside-foot {
  position: absolute; z-index: 1; left: 16px; right: 16px; bottom: 18px;
  display: flex; align-items: center; gap: 10px; padding: 12px;
  border: 1px solid rgba(89, 153, 195, .13); border-radius: 12px;
  background: rgba(11, 30, 51, .66); backdrop-filter: blur(8px);
}
.engine-icon {
  width: 30px; height: 30px; display: flex; align-items: center; justify-content: center;
  border-radius: 8px; background: rgba(37,214,162,.1); color: #45e2b5;
}
.aside-foot div { display: flex; flex-direction: column; min-width: 0; }
.aside-foot strong { color: #c8dae8; font-size: 11px; }
.aside-foot small { color: #59728a; font-size: 8px; margin-top: 2px; }
.engine-live {
  margin-left: auto; width: 6px; height: 6px; border-radius: 50%;
  background: #2ee0aa; box-shadow: 0 0 0 4px rgba(46,224,170,.1), 0 0 10px #2ee0aa;
}
.workspace { min-width: 0; background: transparent; }
.header {
  height: 82px;
  display: flex; align-items: center; justify-content: space-between;
  padding: 0 28px;
  background: rgba(246, 250, 253, .86);
  border-bottom: 1px solid rgba(124, 155, 184, .14);
  backdrop-filter: blur(16px);
}
.page-identity { min-width: 0; }
.eyebrow {
  color: #8194a8; font-size: 8px; font-weight: 800; letter-spacing: .18em;
}
.page-line { display: flex; align-items: baseline; gap: 12px; margin-top: 3px; }
.page-line h1 { margin: 0; color: #0d2033; font-size: 22px; line-height: 1.2; letter-spacing: -.03em; }
.page-line p { margin: 0; color: #8a9bad; font-size: 11px; }
.header .right { display: flex; align-items: center; gap: 14px; }
.clock { display: flex; flex-direction: column; align-items: flex-end; line-height: 1.2; }
.clock strong { color: #25394d; font-size: 15px; font-variant-numeric: tabular-nums; }
.clock span { color: #8da0b2; font-size: 9px; margin-top: 2px; }
.divider { width: 1px; height: 28px; background: rgba(123, 151, 180, .18); }
.user-chip { display: flex; align-items: center; gap: 9px; }
.user-avatar {
  width: 34px; height: 34px; display: flex; align-items: center; justify-content: center;
  border-radius: 10px; color: #0876a3; font-size: 13px; font-weight: 800;
  background: linear-gradient(145deg, #d8f5fb, #e4eeff);
  border: 1px solid #c8e9f3;
}
.user-chip div { display: flex; flex-direction: column; line-height: 1.25; }
.user-chip strong { color: #263b50; font-size: 11px; }
.user-chip span { color: #91a2b3; font-size: 9px; margin-top: 2px; }
.main {
  padding: 22px 26px 26px;
  overflow-y: auto;
  background:
    radial-gradient(circle at 94% 1%, rgba(30, 178, 222, .08), transparent 26%),
    linear-gradient(135deg, rgba(255,255,255,.12), rgba(237,243,249,.22));
}
.main > * { animation: la-fade-up .36s ease both; }
.muted { color: #94a3b8; font-size: 12px; }

@media (max-width: 980px) {
  .aside { width: 78px !important; }
  .brand { justify-content: center; padding-inline: 10px; }
  .brand > div:last-child, .nav-caption, .el-menu-item span:not(.nav-icon), .el-menu-item small, .aside-foot div, .aside-foot .engine-live { display: none; }
  .el-menu { padding-inline: 9px; }
  .el-menu-item { justify-content: center; padding: 0 !important; }
  .nav-icon { margin: 0; }
  .aside-foot { left: 12px; right: 12px; justify-content: center; padding: 9px; }
  .page-line p, .clock, .divider, .user-chip div { display: none; }
  .header { padding-inline: 18px; }
  .main { padding: 16px; }
}
</style>
