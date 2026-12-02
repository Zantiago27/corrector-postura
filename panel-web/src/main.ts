// src/main.ts
import { createApp } from 'vue'

// Fuentes de la app, servidas desde el mismo sitio (sin Google Fonts).
import '@fontsource/sora/600.css'
import '@fontsource/sora/700.css'
import '@fontsource/manrope/400.css'
import '@fontsource/manrope/600.css'
import '@fontsource/manrope/700.css'
import '@fontsource/manrope/800.css'

import './estilos/tokens.css'
import './estilos/base.css'
import App from './App.vue'

createApp(App).mount('#app')
