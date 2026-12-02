<!-- src/componentes/ListaTickets.vue — columna izquierda: un renglón por ticket. -->
<script setup lang="ts">
import BadgeEstado from './BadgeEstado.vue'
import { CATEGORIAS, haceCuanto, nombreEjercicio, type Ticket } from '../tipos'

defineProps<{ tickets: Ticket[]; seleccionado: string | null }>()
defineEmits<{ elegir: [id: string] }>()
</script>

<template>
  <ul class="lista" aria-label="Reportes">
    <li v-for="t in tickets" :key="t.id">
      <button
        type="button"
        class="fila"
        :class="{ activa: t.id === seleccionado }"
        :aria-current="t.id === seleccionado ? 'true' : undefined"
        :data-id="t.id"
        @click="$emit('elegir', t.id)"
      >
        <span class="arriba">
          <span class="categoria">{{ CATEGORIAS[t.categoria] }}</span>
          <BadgeEstado :estado="t.estado" />
        </span>
        <span class="descripcion">{{ t.descripcion }}</span>
        <span class="meta">
          <span class="correo">{{ t.correo ?? 'sin correo' }}</span>
          <span aria-hidden="true">·</span>
          <time :datetime="t.creado_en">{{ haceCuanto(t.creado_en) }}</time>
          <template v-if="t.ejercicio_id">
            <span aria-hidden="true">·</span>
            <span>{{ nombreEjercicio(t.ejercicio_id) }}</span>
          </template>
        </span>
      </button>
    </li>
  </ul>
</template>

<style scoped>
.lista {
  list-style: none;
  margin: 0;
  padding: 0;
}
.fila {
  display: flex;
  flex-direction: column;
  gap: 6px;
  width: 100%;
  text-align: left;
  padding: var(--e-3) var(--e-4);
  border: 0;
  border-bottom: 1px solid var(--borde);
  border-left: 3px solid transparent;
  background: transparent;
  cursor: pointer;
  transition: background var(--dur);
}
.fila:hover {
  background: var(--superficie-2);
}
.fila.activa {
  background: var(--primario-sutil);
  border-left-color: var(--primario);
}
.arriba {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: var(--e-2);
}
.categoria {
  font-weight: 800;
  font-size: var(--t-sm);
}
.descripcion {
  font-size: var(--t-sm);
  color: var(--texto-medio);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
  overflow-wrap: anywhere;
}
.meta {
  display: flex;
  gap: 6px;
  font-size: var(--t-xs);
  color: var(--texto-sutil);
  min-width: 0;
}
.correo {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  min-width: 0;
}
.meta > :not(.correo) {
  flex-shrink: 0;
}
</style>
