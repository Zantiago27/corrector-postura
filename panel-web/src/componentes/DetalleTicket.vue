<!-- src/componentes/DetalleTicket.vue — columna derecha: leer y resolver un ticket. -->
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import BadgeEstado from './BadgeEstado.vue'
import {
  CATEGORIAS,
  etiquetaDato,
  fecha,
  haceCuanto,
  nombreEjercicio,
  valorDato,
  type Estado,
  type Ticket,
} from '../tipos'

const props = defineProps<{
  ticket: Ticket
  admins: Record<string, string>
  guardando: boolean
}>()

const emit = defineEmits<{
  guardar: [cambios: { estado?: Estado; nota_admin: string | null }]
  volver: []
}>()

const MAX_NOTA = 1000
const nota = ref(props.ticket.nota_admin ?? '')
const copiado = ref(false)

// Al cambiar de ticket se descarta la nota escrita y se carga la guardada.
watch(
  () => props.ticket,
  (t) => {
    nota.value = t.nota_admin ?? ''
  },
)

const notaLimpia = computed(() => nota.value.trim() || null)
const notaCambiada = computed(() => notaLimpia.value !== (props.ticket.nota_admin ?? null))
const datos = computed(() => Object.entries(props.ticket.datos_tecnicos ?? {}))
const resueltoPor = computed(() =>
  props.ticket.resuelto_por ? (props.admins[props.ticket.resuelto_por] ?? 'un administrador') : null,
)

function marcarListo() {
  emit('guardar', { estado: 'listo', nota_admin: notaLimpia.value })
}
function reabrir() {
  emit('guardar', { estado: 'abierto', nota_admin: notaLimpia.value })
}
function guardarNota() {
  emit('guardar', { nota_admin: notaLimpia.value })
}

// Ctrl/Cmd + Enter dentro de la nota = acción principal.
function atajoNota(e: KeyboardEvent) {
  if (props.guardando) return
  if (props.ticket.estado === 'abierto') marcarListo()
  else if (notaCambiada.value) guardarNota()
  e.preventDefault()
}

async function copiarId() {
  try {
    await navigator.clipboard.writeText(props.ticket.id)
    copiado.value = true
    setTimeout(() => (copiado.value = false), 1500)
  } catch {
    /* sin permiso de portapapeles: no pasa nada */
  }
}
</script>

<template>
  <article class="detalle" aria-labelledby="titulo-detalle">
    <button type="button" class="btn btn-fantasma volver" @click="emit('volver')">
      ← Volver a la lista
    </button>

    <header class="cabecera">
      <div>
        <h2 id="titulo-detalle">{{ CATEGORIAS[ticket.categoria] }}</h2>
        <p class="sutil">
          Enviado <time :datetime="ticket.creado_en">{{ haceCuanto(ticket.creado_en) }}</time>
          · {{ fecha(ticket.creado_en) }}
        </p>
      </div>
      <BadgeEstado :estado="ticket.estado" />
    </header>

    <dl class="ficha">
      <div>
        <dt>Usuario</dt>
        <dd>
          <a v-if="ticket.correo" :href="`mailto:${ticket.correo}`">{{ ticket.correo }}</a>
          <span v-else class="sutil">Sin correo</span>
        </dd>
      </div>
      <div>
        <dt>Ejercicio</dt>
        <dd>{{ nombreEjercicio(ticket.ejercicio_id) ?? '—' }}</dd>
      </div>
      <div>
        <dt>ID</dt>
        <dd class="fila-id">
          <code>{{ ticket.id.slice(0, 8) }}</code>
          <button type="button" class="btn btn-fantasma mini" @click="copiarId">
            {{ copiado ? 'Copiado' : 'Copiar' }}
          </button>
        </dd>
      </div>
    </dl>

    <section>
      <h3>Descripción</h3>
      <p class="descripcion">{{ ticket.descripcion }}</p>
    </section>

    <section>
      <h3>Datos técnicos</h3>
      <dl v-if="datos.length" class="tecnicos">
        <div v-for="[clave, valor] in datos" :key="clave">
          <dt>{{ etiquetaDato(clave) }}</dt>
          <dd>{{ valorDato(valor) }}</dd>
        </div>
      </dl>
      <p v-else class="sutil">El usuario no incluyó datos técnicos.</p>
    </section>

    <section class="resolver">
      <h3>Resolución</h3>
      <p v-if="ticket.estado === 'listo' && ticket.resuelto_en" class="resuelto">
        Marcado como listo por <strong>{{ resueltoPor }}</strong>
        {{ haceCuanto(ticket.resuelto_en) }}.
      </p>

      <div class="campo">
        <label for="nota">Nota para el usuario <span class="sutil">(la verá en la app)</span></label>
        <textarea
          id="nota"
          v-model="nota"
          class="input"
          rows="4"
          :maxlength="MAX_NOTA"
          placeholder="Ej.: Corregido en la versión 1.0.1. ¡Gracias por avisar!"
          :disabled="guardando"
          @keydown.ctrl.enter="atajoNota"
          @keydown.meta.enter="atajoNota"
        ></textarea>
        <span class="contador sutil">{{ nota.length }}/{{ MAX_NOTA }}</span>
      </div>

      <div class="acciones">
        <template v-if="ticket.estado === 'abierto'">
          <button type="button" class="btn btn-primario" :disabled="guardando" @click="marcarListo">
            <span v-if="guardando" class="spinner" aria-hidden="true"></span>
            Marcar como listo
          </button>
          <button
            v-if="notaCambiada"
            type="button"
            class="btn btn-secundario"
            :disabled="guardando"
            @click="guardarNota"
          >
            Guardar nota
          </button>
          <span class="atajo sutil"><kbd>Ctrl</kbd> + <kbd>Enter</kbd> marca como listo</span>
        </template>
        <template v-else>
          <button
            type="button"
            class="btn btn-primario"
            :disabled="guardando || !notaCambiada"
            @click="guardarNota"
          >
            <span v-if="guardando" class="spinner" aria-hidden="true"></span>
            Guardar nota
          </button>
          <button type="button" class="btn btn-secundario" :disabled="guardando" @click="reabrir">
            Reabrir
          </button>
        </template>
      </div>
    </section>
  </article>
</template>

<style scoped>
.detalle {
  display: flex;
  flex-direction: column;
  gap: var(--e-5);
  padding: var(--e-5) var(--e-6) var(--e-7);
  max-width: 760px;
}
.volver {
  display: none;
  align-self: flex-start;
  margin-left: calc(-1 * var(--e-3));
}
.cabecera {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: var(--e-4);
}
h2 {
  font-size: var(--t-xl);
}
h3 {
  font-size: var(--t-xs);
  text-transform: uppercase;
  letter-spacing: 0.06em;
  color: var(--texto-sutil);
  font-family: var(--fuente-texto);
  font-weight: 800;
  margin-bottom: var(--e-2);
}
.sutil {
  color: var(--texto-sutil);
  margin: var(--e-1) 0 0;
  font-weight: 400;
}
.ficha {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
  gap: var(--e-4);
  margin: 0;
  padding: var(--e-4);
  background: var(--superficie);
  border: 1px solid var(--borde);
  border-radius: var(--r-md);
}
dt {
  font-size: var(--t-xs);
  color: var(--texto-sutil);
  font-weight: 700;
}
dd {
  margin: 2px 0 0;
  font-weight: 600;
  overflow-wrap: anywhere;
}
a {
  color: var(--primario);
}
.fila-id {
  display: flex;
  align-items: center;
  gap: var(--e-2);
}
code {
  font-family: var(--fuente-mono);
  font-size: var(--t-sm);
}
.mini {
  min-height: 28px;
  padding: 0 var(--e-2);
  font-size: var(--t-xs);
}
.descripcion {
  margin: 0;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
  font-size: var(--t-md);
  line-height: 1.6;
}
.tecnicos {
  display: grid;
  grid-template-columns: max-content 1fr;
  gap: var(--e-2) var(--e-5);
  margin: 0;
}
.tecnicos > div {
  display: contents;
}
.tecnicos dd {
  margin: 0;
  font-variant-numeric: tabular-nums;
}
.resolver {
  display: flex;
  flex-direction: column;
  gap: var(--e-3);
  padding: var(--e-4);
  background: var(--superficie);
  border: 1px solid var(--borde);
  border-radius: var(--r-md);
}
.resolver h3 {
  margin: 0;
}
.resuelto {
  margin: 0;
  padding: var(--e-2) var(--e-3);
  border-radius: var(--r-sm);
  background: var(--ok-sutil);
  color: var(--ok);
  font-size: var(--t-sm);
}
.contador {
  align-self: flex-end;
  font-size: var(--t-xs);
  font-variant-numeric: tabular-nums;
}
.acciones {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--e-2);
}
.atajo {
  font-size: var(--t-xs);
  margin: 0 0 0 var(--e-2);
}

@media (max-width: 1023px) {
  .detalle {
    padding: var(--e-4) var(--e-4) var(--e-7);
  }
  .volver {
    display: inline-flex;
  }
  .atajo {
    display: none;
  }
}
</style>
