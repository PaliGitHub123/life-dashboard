import { copyFileSync, existsSync } from 'node:fs'
import { fileURLToPath, URL } from 'node:url'
import { defineConfig, type Plugin } from 'vite'
import vue from '@vitejs/plugin-vue'

/** GitHub Pages serves SPA deep links via the 404.html fallback. */
function copyIndexAs404(): Plugin {
  return {
    name: 'copy-index-as-404',
    closeBundle() {
      const dist = fileURLToPath(new URL('./dist', import.meta.url))
      const index = `${dist}/index.html`
      if (existsSync(index)) {
        copyFileSync(index, `${dist}/404.html`)
      }
    },
  }
}

export default defineConfig({
  // Project site: https://paligithub123.github.io/life-dashboard/
  base: '/life-dashboard/',
  plugins: [vue(), copyIndexAs404()],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
      '@shared': fileURLToPath(new URL('../shared', import.meta.url)),
    },
  },
})
