import { defineConfig } from 'vite'

export default defineConfig(({ mode }) => ({
  define: { __NETWORK__: JSON.stringify(mode === 'development' ? 'single' : mode) },
  build: {
    lib: { entry: 'src/main.ts', formats: ['iife'], name: 'Playable' },
    target: 'es2019',
    minify: true,
    cssCodeSplit: false,
    write: false
  }
}))
