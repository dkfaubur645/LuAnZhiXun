import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// 后端地址：开发时用 Vite 代理转发，避免浏览器跨域问题
// 如需直连其他机器，改 BACKEND 环境变量即可：set BACKEND=http://192.168.1.20:8081
const backend = process.env.BACKEND || 'http://localhost:8081'

export default defineConfig({
  plugins: [vue()],
  server: {
    port: 8090,
    host: '127.0.0.1',
    proxy: {
      '/api': { target: backend, changeOrigin: true },
      '/uploads': { target: backend, changeOrigin: true }
    }
  },
  build: { outDir: 'dist', chunkSizeWarningLimit: 1500 }
})
