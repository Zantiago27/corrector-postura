<!-- src/componentes/BadgeEstado.vue — Abierto (ámbar) / Listo (verde). -->
<script setup lang="ts">
import type { Estado } from '../tipos'

defineProps<{ estado: Estado }>()
</script>

<template>
  <span class="badge" :class="estado">
    <span class="punto" aria-hidden="true"></span>
    {{ estado === 'listo' ? 'Listo' : 'Abierto' }}
  </span>
</template>

<style scoped>
.badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 2px 10px;
  border-radius: 999px;
  font-size: var(--t-xs);
  font-weight: 800;
  white-space: nowrap;
}
.punto {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: currentColor;
}
.abierto {
  background: var(--atencion-sutil);
  color: var(--atencion);
}
.listo {
  background: var(--ok-sutil);
  color: var(--ok);
}
</style>
