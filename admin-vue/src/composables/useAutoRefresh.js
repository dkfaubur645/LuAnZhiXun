import { onBeforeUnmount, onMounted } from 'vue'

/**
 * 页面可见时静默同步后端数据，切回标签页时立即执行一次。
 * task 内部应直接替换响应式数据，Vue 会自动更新关联组件。
 */
export function useAutoRefresh(task, interval = 5000) {
  let timer = null
  let running = false
  let stopped = false

  async function run() {
    if (stopped || running || document.visibilityState === 'hidden') return
    running = true
    try {
      await task()
    } catch (error) {
      console.warn('[auto-refresh]', error)
    } finally {
      running = false
    }
  }

  function onVisibilityChange() {
    if (document.visibilityState === 'visible') run()
  }

  onMounted(() => {
    timer = window.setInterval(run, interval)
    document.addEventListener('visibilitychange', onVisibilityChange)
  })

  onBeforeUnmount(() => {
    stopped = true
    if (timer) window.clearInterval(timer)
    document.removeEventListener('visibilitychange', onVisibilityChange)
  })

  return { refreshNow: run }
}
