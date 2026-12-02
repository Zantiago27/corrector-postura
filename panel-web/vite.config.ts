import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// Railpack (Railway) detecta este archivo y sirve /dist como sitio estático.
export default defineConfig({
  plugins: [vue()],
})
