import { createRouter, createWebHashHistory } from 'vue-router'
import LoginView from './views/LoginView.vue'
import DashboardView from './views/DashboardView.vue'
import IssuesView from './views/IssuesView.vue'
import OrdersView from './views/OrdersView.vue'
import RecordsView from './views/RecordsView.vue'
import CamerasView from './views/CamerasView.vue'
import KnowledgeView from './views/KnowledgeView.vue'
import { getToken } from './api'

const routes = [
  { path: '/login', component: LoginView, meta: { public: true } },
  { path: '/', component: DashboardView },
  { path: '/issues', component: IssuesView },
  { path: '/orders', component: OrdersView },
  { path: '/records', component: RecordsView },
  { path: '/cameras', component: CamerasView },
  { path: '/knowledge', component: KnowledgeView }
]

const router = createRouter({ history: createWebHashHistory(), routes })

// Web 管理端仅管理员可用：非 admin 一律踢回登录页
router.beforeEach((to) => {
  if (to.meta.public) return true
  if (!getToken() || sessionStorage.getItem('luan_role') !== 'admin') return '/login'
  return true
})

export default router
