import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
export default defineConfig({
  plugins: [vue()],
  server: {host: process.env.DEV_HOST || '127.0.0.1', port: 5173, strictPort: true,
    proxy: {'/api': 'http://127.0.0.1:'+ (process.env.SERVER_PORT || '8080')}}
})
