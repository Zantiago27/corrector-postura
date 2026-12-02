<!-- src/App.vue — decide qué se ve: aviso de configuración, login o panel. -->
<script setup lang="ts">
import { configFaltante } from './supabase'
import { useSesion } from './composables/useSesion'
import VistaLogin from './componentes/VistaLogin.vue'
import VistaPanel from './componentes/VistaPanel.vue'

const { estado } = useSesion()
</script>

<template>
  <main v-if="configFaltante" class="centro">
    <div class="tarjeta aviso">
      <h1>Falta configurar el panel</h1>
      <p>
        Define <code>VITE_SUPABASE_URL</code> y <code>VITE_SUPABASE_PUBLISHABLE_KEY</code>
        (en <code>.env</code> para desarrollo o en las variables de Railway) y vuelve a
        construir el sitio.
      </p>
    </div>
  </main>

  <main v-else-if="estado === 'cargando'" class="centro" aria-busy="true">
    <span class="spinner" role="status" aria-label="Cargando"></span>
  </main>

  <VistaLogin v-else-if="estado === 'fuera'" />
  <VistaPanel v-else />
</template>

<style scoped>
.centro {
  min-height: 100vh;
  display: grid;
  place-items: center;
  padding: var(--e-5);
  color: var(--primario);
}
.aviso {
  max-width: 480px;
  padding: var(--e-6);
  color: var(--texto);
}
.aviso h1 {
  font-size: var(--t-lg);
  margin-bottom: var(--e-3);
}
.aviso p {
  margin: 0;
  color: var(--texto-medio);
}
code {
  font-family: var(--fuente-mono);
  font-size: var(--t-sm);
  background: var(--superficie-2);
  padding: 1px 5px;
  border-radius: 4px;
}
</style>
