import axios from 'axios'
import { ElMessage } from 'element-plus'

const http = axios.create({ baseURL: '/api', timeout: 30000 })

// 请求拦截：统一携带 JWT
http.interceptors.request.use((cfg) => {
  const token = sessionStorage.getItem('luan_token')
  if (token) cfg.headers.Authorization = 'Bearer ' + token
  return cfg
})

// 响应拦截：拆 Result 包装，统一提示错误
http.interceptors.response.use(
  (res) => {
    const body = res.data
    if (body && typeof body === 'object' && 'code' in body) {
      if (body.code === 0) return body.data
      ElMessage.error(body.msg || '请求失败')
      return Promise.reject(new Error(body.msg || '请求失败'))
    }
    return body
  },
  (err) => {
    const status = err.response?.status
    const msg = err.response?.data?.msg || err.message || '网络错误'
    if (status === 401) {
      ElMessage.error('登录已失效，请重新登录')
      sessionStorage.removeItem('luan_token')
      location.href = '/#/login'
      location.reload()
    } else {
      ElMessage.error(msg)
    }
    return Promise.reject(err)
  }
)

export function setToken(t) { sessionStorage.setItem('luan_token', t) }
export function getToken() { return sessionStorage.getItem('luan_token') }
export function clearToken() { sessionStorage.removeItem('luan_token') }
export function logout() { clearToken(); location.href = '/#/login'; location.reload() }

export default {
  login: (data) => http.post('/auth/login', data),
  me: () => http.get('/auth/me'),
  stats: () => http.get('/stats/overview'),
  issues: (params) => http.get('/issues', { params }),
  issueDetail: (id) => http.get(`/issues/${id}`),
  assess: (id) => http.post(`/issues/${id}/assess`),
  reviewIssue: (id, data) => http.post(`/issues/${id}/review`, data),
  assign: (id, data) => http.post(`/issues/${id}/order`, data),
  orders: (params) => http.get('/orders', { params }),
  orderDetail: (id) => http.get(`/orders/${id}`),
  orderAction: (id, action, data) => http.post(`/orders/${id}/${action}`, data || {}),
  submitRepair: (id, form) => http.post(`/orders/${id}/submit-repair`, form,
    { headers: { 'Content-Type': 'multipart/form-data' } }),
  manualReview: (id, data) => http.post(`/orders/${id}/manual-review`, data),
  records: (params) => http.get('/detect', { params }),
  recordDetail: (id) => http.get(`/detect/${id}`),
  cameras: () => http.get('/cameras'),
  registerCamera: (data) => http.post('/cameras', data),
  cameraHeartbeat: (id) => http.post(`/cameras/${id}/heartbeat`),
  cameraTest: (id) => http.post(`/cameras/${id}/test`),
  cameraStart: (id) => http.post(`/cameras/${id}/start`),
  cameraStop: (id) => http.post(`/cameras/${id}/stop`),
  cameraRotateToken: (id) => http.post(`/cameras/${id}/rotate-token`),
  deleteCamera: (id) => http.delete(`/cameras/${id}`),
  knowledgeStats: () => http.get('/knowledge/stats'),
  knowledgeDocuments: () => http.get('/knowledge/documents'),
  uploadKnowledge: (form) => http.post('/knowledge/documents', form,
    { headers: { 'Content-Type': 'multipart/form-data' }, timeout: 120000 }),
  deleteKnowledge: (id) => http.delete(`/knowledge/documents/${id}`),
  reindexKnowledge: () => http.post('/knowledge/reindex', {}, { timeout: 120000 }),
  searchKnowledge: (data) => http.post('/knowledge/search', data),
  users: (role) => http.get('/users', { params: { role } })
}
