<template>
  <div class="login-bg">
    <div class="grid-overlay"></div>
    <div class="glow glow-a"></div>
    <div class="glow glow-b"></div>

    <div class="login-shell">
      <section class="visual-panel">
        <div class="visual-brand">
          <div class="visual-mark"><span></span><i></i></div>
          <div>
            <strong>路安智巡</strong>
            <span>ROAD INTELLIGENCE SYSTEM</span>
          </div>
        </div>

        <div class="visual-copy">
          <span class="visual-kicker"><i></i>AI + HARMONYOS · ROAD GOVERNANCE</span>
          <h1>让每一段道路<br><em>可感知，可研判，可闭环。</em></h1>
          <p>融合 YOLO 视觉识别、视觉大模型复核与工单治理，构建端、云、智一体化道路安全平台。</p>
        </div>

        <div class="radar">
          <div class="radar-ring r1"></div>
          <div class="radar-ring r2"></div>
          <div class="radar-ring r3"></div>
          <span class="radar-line"></span>
          <span class="radar-core"></span>
          <span class="radar-point p1"></span>
          <span class="radar-point p2"></span>
          <span class="radar-point p3"></span>
        </div>

        <div class="feature-row">
          <span>01 · 视觉识别</span>
          <span>02 · 双检研判</span>
          <span>03 · 治理闭环</span>
        </div>
      </section>

      <section class="form-panel">
        <div class="form-top">
          <span class="form-code">ADMIN ACCESS / 2026</span>
          <span class="secure"><i></i>安全接入</span>
        </div>
        <div class="form-head">
          <h2>进入控制中心</h2>
          <p>管理道路风险、检测结果与处置工单</p>
        </div>
        <el-form :model="form" label-width="0" size="large" @keyup.enter="onLogin">
          <div class="field-label">管理员账号</div>
          <el-form-item>
            <el-input v-model="form.username" placeholder="请输入账号" :prefix-icon="User" />
          </el-form-item>
          <div class="field-label">访问密码</div>
          <el-form-item>
            <el-input v-model="form.password" type="password" placeholder="请输入密码"
                      :prefix-icon="Lock" show-password />
          </el-form-item>
          <el-button type="primary" class="btn" :loading="loading" @click="onLogin">
            登录控制中心 <el-icon><Right /></el-icon>
          </el-button>
        </el-form>
        <div class="login-note">
          <span class="note-line"></span>
          管理后台仅供管理员使用，维修人员请通过鸿蒙端处理工单
        </div>
        <div class="system-state">
          <span><i></i>AI 引擎在线</span>
          <span>V1.0 / 2026</span>
        </div>
      </section>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { User, Lock, Right } from '@element-plus/icons-vue'
import api, { setToken } from '../api'

const router = useRouter()
const form = ref({ username: 'admin', password: '' })
const loading = ref(false)

async function onLogin() {
  if (!form.value.username || !form.value.password) {
    ElMessage.warning('请输入用户名和密码')
    return
  }
  loading.value = true
  try {
    const data = await api.login(form.value)
    if (data.role !== 'admin') {
      ElMessage.error('该账号不是管理员（当前角色：' + data.role + '）')
      return
    }
    setToken(data.token)
    sessionStorage.setItem('luan_nickname', data.nickname)
    sessionStorage.setItem('luan_role', data.role)
    ElMessage.success('欢迎，' + data.nickname)
    router.push('/')
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.login-bg {
  position: relative; height: 100%; min-height: 650px; padding: 32px;
  display: flex; align-items: center; justify-content: center; overflow: hidden;
  background:
    radial-gradient(circle at 18% 12%, rgba(25,198,232,.12), transparent 28%),
    radial-gradient(circle at 90% 90%, rgba(52,120,246,.13), transparent 30%),
    linear-gradient(140deg, #06101c 0%, #081728 52%, #071422 100%);
}
.grid-overlay {
  position: absolute; inset: 0; opacity: .3;
  background-image:
    linear-gradient(rgba(85, 143, 183, .1) 1px, transparent 1px),
    linear-gradient(90deg, rgba(85, 143, 183, .1) 1px, transparent 1px);
  background-size: 46px 46px;
  mask-image: linear-gradient(120deg, #000 0%, transparent 72%);
}
.glow { position: absolute; border-radius: 50%; pointer-events: none; }
.glow-a { width: 360px; height: 360px; left: -150px; bottom: -150px;
  border: 1px solid rgba(33, 190, 221, .16); box-shadow: 0 0 100px rgba(33,190,221,.1) inset; }
.glow-b { width: 280px; height: 280px; right: -120px; top: -130px;
  border: 1px solid rgba(52,120,246,.16); }
.login-shell {
  position: relative; z-index: 1; width: min(1060px, 100%); min-height: 620px;
  display: grid; grid-template-columns: 1.16fr .84fr;
  border-radius: 24px; overflow: hidden;
  border: 1px solid rgba(105, 168, 207, .2);
  box-shadow: 0 38px 100px rgba(0, 8, 20, .55);
}
.visual-panel {
  position: relative; overflow: hidden; padding: 38px 42px;
  background:
    linear-gradient(180deg, rgba(12,33,55,.78), rgba(6,19,34,.94)),
    radial-gradient(circle at 65% 40%, rgba(35,203,230,.12), transparent 38%);
}
.visual-panel::after {
  content: ''; position: absolute; inset: 0; pointer-events: none;
  background: linear-gradient(130deg, transparent 55%, rgba(54, 199, 230, .04));
}
.visual-brand { display: flex; align-items: center; gap: 13px; }
.visual-mark { position: relative; width: 44px; height: 44px; border-radius: 13px;
  background: linear-gradient(145deg, rgba(34,211,238,.18), rgba(52,120,246,.14));
  border: 1px solid rgba(77, 207, 233, .35); }
.visual-mark::before { content: ''; position: absolute; inset: 9px; border: 1px solid #4ed9ea; border-radius: 50%; }
.visual-mark::after { content: ''; position: absolute; inset: 16px; border-radius: 50%; background: #59e7f1; box-shadow: 0 0 14px #59e7f1; }
.visual-mark span { position: absolute; left: 8px; right: 8px; top: 50%; height: 1px; background: rgba(94,224,238,.65); transform: rotate(-36deg); }
.visual-mark i { position: absolute; width: 4px; height: 4px; right: 7px; top: 7px; border-radius: 50%; background: #fff; }
.visual-brand > div:last-child { display: flex; flex-direction: column; }
.visual-brand strong { color: #f1fbff; font-size: 20px; letter-spacing: .1em; }
.visual-brand span { color: #5a7891; font-size: 8px; letter-spacing: .22em; margin-top: 4px; }
.visual-copy { position: relative; z-index: 2; margin-top: 84px; max-width: 530px; }
.visual-kicker { display: inline-flex; align-items: center; gap: 8px; color: #5e99ad; font-size: 9px;
  letter-spacing: .16em; font-weight: 700; }
.visual-kicker i { width: 18px; height: 1px; background: #35d9e9; box-shadow: 0 0 8px #35d9e9; }
.visual-copy h1 { margin: 18px 0 17px; color: #f4fbff; font-size: 37px; line-height: 1.28; letter-spacing: -.035em; }
.visual-copy h1 em { color: #5de1ec; font-style: normal; font-weight: 500; }
.visual-copy p { margin: 0; max-width: 470px; color: #7892a7; font-size: 12px; line-height: 1.9; }
.radar { position: absolute; right: -72px; bottom: 74px; width: 330px; height: 330px; opacity: .62; }
.radar-ring { position: absolute; border: 1px solid rgba(61, 194, 220, .18); border-radius: 50%; }
.radar-ring.r1 { inset: 0; }
.radar-ring.r2 { inset: 56px; }
.radar-ring.r3 { inset: 112px; }
.radar-line { position: absolute; left: 50%; top: 50%; width: 48%; height: 1px; transform-origin: left center;
  background: linear-gradient(90deg, rgba(41,212,230,.7), transparent); animation: spin 8s linear infinite; }
.radar-line::after { content: ''; position: absolute; left: 0; top: -82px; width: 1px; height: 165px;
  background: linear-gradient(to top, rgba(58,210,232,.3), transparent); transform: rotate(36deg); }
.radar-core { position: absolute; left: 50%; top: 50%; width: 9px; height: 9px; transform: translate(-50%,-50%);
  border-radius: 50%; background: #42e5ed; box-shadow: 0 0 20px #42e5ed; }
.radar-point { position: absolute; width: 6px; height: 6px; border-radius: 50%; background: #f1ae3a; box-shadow: 0 0 10px #f1ae3a; }
.radar-point.p1 { left: 25%; top: 31%; }
.radar-point.p2 { right: 20%; top: 48%; background: #3ce0b4; box-shadow: 0 0 10px #3ce0b4; }
.radar-point.p3 { left: 44%; bottom: 18%; background: #ef5d6b; box-shadow: 0 0 10px #ef5d6b; }
@keyframes spin { to { transform: rotate(360deg); } }
.feature-row { position: absolute; z-index: 2; left: 42px; right: 42px; bottom: 34px;
  display: flex; gap: 28px; color: #516f85; font-size: 9px; letter-spacing: .08em; }
.form-panel {
  display: flex; flex-direction: column; padding: 34px 38px 28px; position: relative;
  background:
    radial-gradient(circle at 100% 0%, rgba(31,165,220,.07), transparent 34%),
    rgba(248, 251, 254, .97);
}
.form-top { display: flex; justify-content: space-between; align-items: center; }
.form-code { color: #96a6b7; font-size: 8px; letter-spacing: .14em; font-weight: 700; }
.secure { display: inline-flex; align-items: center; gap: 5px; color: #16805f; font-size: 9px; font-weight: 700; }
.secure i { width: 6px; height: 6px; border-radius: 50%; background: #25d6a2; box-shadow: 0 0 0 4px rgba(37,214,162,.1); }
.form-head { margin-top: 74px; }
.form-head h2 { margin: 0; color: #10233a; font-size: 27px; letter-spacing: -.03em; }
.form-head p { margin: 8px 0 30px; color: #8b9bad; font-size: 11px; }
.field-label { margin: 0 0 7px 2px; color: #63758a; font-size: 10px; font-weight: 700; }
.form-panel :deep(.el-form-item) { margin-bottom: 19px; }
.form-panel :deep(.el-input__wrapper) { min-height: 46px; background: #fff; border-radius: 10px; }
.btn { width: 100%; height: 47px; margin-top: 5px; gap: 8px; border-radius: 10px; font-size: 13px; letter-spacing: .03em; }
.login-note { margin-top: 24px; display: flex; gap: 9px; color: #8b9cac; font-size: 9px; line-height: 1.7; }
.note-line { width: 2px; flex: none; border-radius: 2px; background: linear-gradient(#2dc7df, transparent); }
.system-state { margin-top: auto; padding-top: 24px; display: flex; justify-content: space-between;
  border-top: 1px solid rgba(128,151,178,.15); color: #9baaba; font-size: 8px; letter-spacing: .08em; }
.system-state span:first-child { display: inline-flex; align-items: center; gap: 6px; color: #477463; }
.system-state i { width: 5px; height: 5px; border-radius: 50%; background: #25d6a2; }
@media (max-width: 820px) {
  .login-bg { padding: 16px; min-height: 100%; }
  .login-shell { grid-template-columns: 1fr; min-height: 0; }
  .visual-panel { min-height: 230px; padding: 28px; }
  .visual-copy { margin-top: 44px; }
  .visual-copy h1 { font-size: 28px; }
  .visual-copy p, .radar, .feature-row { display: none; }
  .form-panel { min-height: 500px; padding: 28px; }
  .form-head { margin-top: 45px; }
}
</style>
