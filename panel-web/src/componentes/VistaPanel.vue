<!-- src/componentes/VistaPanel.vue
     Escritorio (≥1024px): lista a la izquierda + detalle a la derecha.
     Móvil/tablet: lista, y al elegir un ticket el detalle ocupa la pantalla. -->
<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import ListaTickets from './ListaTickets.vue'
import DetalleTicket from './DetalleTicket.vue'
import { useSesion } from '../composables/useSesion'
import { useTickets } from '../composables/useTickets'
import { CATEGORIAS, diasDesde, haceCuanto, type Categoria, type Estado, type FiltroEstado } from '../tipos'

const { nombre, salir } = useSesion()
const {
  visibles,
  cargando,
  error,
  conteo,
  masAntiguoAbierto,
  admins,
  filtroEstado,
  filtroCategoria,
  busqueda,
  cargar,
  actualizar,
} = useTickets()

const seleccionadoId = ref<string | null>(null)
const guardando = ref(false)
const aviso = ref<{ texto: string; tipo: 'ok' | 'error' } | null>(null)
let temporizador: ReturnType<typeof setTimeout> | undefined

const seleccionado = computed(() => visibles.value.find((t) => t.id === seleccionadoId.value) ?? null)
const diasEspera = computed(() => (masAntiguoAbierto.value ? diasDesde(masAntiguoAbierto.value) : 0))

const filtrosEstado: { valor: FiltroEstado; texto: string }[] = [
  { valor: 'abierto', texto: 'Abiertos' },
  { valor: 'listo', texto: 'Listos' },
  { valor: 'todos', texto: 'Todos' },
]
const categorias = Object.entries(CATEGORIAS) as [Categoria, string][]

function mostrarAviso(texto: string, tipo: 'ok' | 'error' = 'ok') {
  aviso.value = { texto, tipo }
  clearTimeout(temporizador)
  temporizador = setTimeout(() => (aviso.value = null), 3500)
}

async function guardar(cambios: { estado?: Estado; nota_admin: string | null }) {
  if (!seleccionado.value) return
  guardando.value = true
  try {
    await actualizar(seleccionado.value.id, cambios)
    mostrarAviso(
      cambios.estado === 'listo'
        ? 'Marcado como listo. El usuario lo verá en "Mis reportes".'
        : cambios.estado === 'abierto'
          ? 'Reporte reabierto.'
          : 'Nota guardada.',
    )
  } catch (e) {
    mostrarAviso((e as Error).message, 'error')
  } finally {
    guardando.value = false
  }
}

// En escritorio se abre el primero automáticamente; en móvil no (taparía la lista).
const esEscritorio = () => window.matchMedia('(min-width: 1024px)').matches
watch(visibles, (lista) => {
  if (seleccionadoId.value && lista.some((t) => t.id === seleccionadoId.value)) return
  seleccionadoId.value = esEscritorio() && lista.length ? lista[0].id : null
})

// ↑/↓ (o j/k) recorren la lista cuando no se está escribiendo.
function teclado(e: KeyboardEvent) {
  const objetivo = e.target as HTMLElement
  if (objetivo.closest('input, textarea, select') || e.ctrlKey || e.metaKey || e.altKey) return
  const abajo = e.key === 'ArrowDown' || e.key === 'j'
  const arriba = e.key === 'ArrowUp' || e.key === 'k'
  if (!abajo && !arriba) return
  const lista = visibles.value
  if (!lista.length) return
  e.preventDefault()
  const i = lista.findIndex((t) => t.id === seleccionadoId.value)
  const siguiente = abajo ? Math.min(i + 1, lista.length - 1) : Math.max(i - 1, 0)
  seleccionadoId.value = lista[i === -1 ? 0 : siguiente].id
  nextTick(() =>
    document.querySelector(`[data-id="${seleccionadoId.value}"]`)?.scrollIntoView({ block: 'nearest' }),
  )
}

// Al volver a la pestaña, se recargan los datos (no hay tiempo real).
function alVolverPestana() {
  if (document.visibilityState === 'visible' && !guardando.value) void cargar()
}

onMounted(() => {
  void cargar()
  window.addEventListener('keydown', teclado)
  document.addEventListener('visibilitychange', alVolverPestana)
})
onBeforeUnmount(() => {
  window.removeEventListener('keydown', teclado)
  document.removeEventListener('visibilitychange', alVolverPestana)
  clearTimeout(temporizador)
})
</script>

<template>
  <div class="panel" :class="{ 'con-detalle': seleccionado }">
    <header class="barra">
      <div class="marca">
        <span class="logo" aria-hidden="true">S</span>
        <span>SmartForm <span class="sutil">· Soporte</span></span>
      </div>
      <div class="usuario">
        <span class="nombre">{{ nombre }}</span>
        <button type="button" class="btn btn-fantasma" @click="salir">Cerrar sesión</button>
      </div>
    </header>

    <section class="resumen" aria-label="Resumen">
      <div class="kpi">
        <span class="kpi-num" :class="{ atencion: conteo.abiertos > 0 }">{{ conteo.abiertos }}</span>
        <span class="kpi-txt">Abiertos</span>
      </div>
      <div class="kpi">
        <span class="kpi-num">{{ conteo.listos }}</span>
        <span class="kpi-txt">Listos</span>
      </div>
      <div class="kpi">
        <span class="kpi-num" :class="{ alerta: diasEspera >= 3 }">
          {{ masAntiguoAbierto ? haceCuanto(masAntiguoAbierto) : '—' }}
        </span>
        <span class="kpi-txt">
          {{ masAntiguoAbierto ? 'El abierto más antiguo' : 'Nadie esperando' }}
        </span>
      </div>
    </section>

    <div class="cuerpo">
      <aside class="columna-lista">
        <div class="herramientas">
          <div class="segmentos" role="radiogroup" aria-label="Estado">
            <button
              v-for="f in filtrosEstado"
              :key="f.valor"
              type="button"
              role="radio"
              :aria-checked="filtroEstado === f.valor"
              :class="{ activo: filtroEstado === f.valor }"
              @click="filtroEstado = f.valor"
            >
              {{ f.texto }}
            </button>
          </div>
          <div class="fila-filtros">
            <label class="sr-only" for="buscar">Buscar</label>
            <input
              id="buscar"
              v-model="busqueda"
              class="input"
              type="search"
              placeholder="Buscar…"
            />
            <label class="sr-only" for="categoria">Categoría</label>
            <select id="categoria" v-model="filtroCategoria" class="input">
              <option value="todas">Todas</option>
              <option v-for="[valor, texto] in categorias" :key="valor" :value="valor">{{ texto }}</option>
            </select>
            <button
              type="button"
              class="btn btn-secundario icono"
              :disabled="cargando"
              title="Actualizar"
              aria-label="Actualizar"
              @click="cargar"
            >
              <span v-if="cargando" class="spinner" aria-hidden="true"></span>
              <span v-else aria-hidden="true">↻</span>
            </button>
          </div>
        </div>

        <div class="contenido-lista" :aria-busy="cargando">
          <p v-if="error" class="estado-vacio error" role="alert">
            {{ error }}
            <button type="button" class="btn btn-secundario" @click="cargar">Reintentar</button>
          </p>
          <div v-else-if="cargando && !visibles.length" class="esqueleto" aria-hidden="true">
            <div v-for="n in 6" :key="n" class="hueso"></div>
          </div>
          <p v-else-if="!visibles.length" class="estado-vacio">
            <template v-if="busqueda">Ningún reporte coincide con “{{ busqueda }}”.</template>
            <template v-else-if="filtroEstado === 'abierto'">
              <strong>No hay reportes abiertos.</strong><br />Todo al día.
            </template>
            <template v-else>No hay reportes con estos filtros.</template>
          </p>
          <ListaTickets
            v-else
            :tickets="visibles"
            :seleccionado="seleccionadoId"
            @elegir="seleccionadoId = $event"
          />
        </div>
      </aside>

      <section class="columna-detalle" aria-live="polite">
        <DetalleTicket
          v-if="seleccionado"
          :key="seleccionado.id"
          :ticket="seleccionado"
          :admins="admins"
          :guardando="guardando"
          @guardar="guardar"
          @volver="seleccionadoId = null"
        />
        <p v-else-if="!cargando && visibles.length" class="estado-vacio">
          Elige un reporte de la lista.<br />
          <span class="sutil">Usa <kbd>↑</kbd> <kbd>↓</kbd> para moverte.</span>
        </p>
      </section>
    </div>

    <div
      v-if="aviso"
      class="toast"
      :class="aviso.tipo"
      :role="aviso.tipo === 'error' ? 'alert' : 'status'"
    >
      {{ aviso.texto }}
    </div>
  </div>
</template>

<style scoped>
.panel {
  height: 100vh;
  display: grid;
  grid-template-rows: auto auto 1fr;
}
.barra {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: var(--e-3) var(--e-5);
  background: var(--superficie);
  border-bottom: 1px solid var(--borde);
}
.marca {
  display: flex;
  align-items: center;
  gap: var(--e-2);
  font-family: var(--fuente-titulo);
  font-weight: 700;
}
.logo {
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  border-radius: var(--r-sm);
  background: var(--primario);
  color: var(--sobre-primario);
  font-weight: 800;
  font-size: var(--t-sm);
}
.sutil {
  color: var(--texto-sutil);
  font-weight: 400;
}
.usuario {
  display: flex;
  align-items: center;
  gap: var(--e-2);
}
.nombre {
  font-weight: 700;
  font-size: var(--t-sm);
}

/* KPIs */
.resumen {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 1px;
  background: var(--borde);
  border-bottom: 1px solid var(--borde);
}
.kpi {
  display: flex;
  flex-direction: column;
  padding: var(--e-3) var(--e-5);
  background: var(--fondo);
}
.kpi-num {
  font-family: var(--fuente-titulo);
  font-size: var(--t-xl);
  font-weight: 700;
  font-variant-numeric: tabular-nums;
  line-height: 1.2;
}
.kpi-num.atencion {
  color: var(--atencion);
}
.kpi-num.alerta {
  color: var(--error);
}
.kpi-txt {
  font-size: var(--t-xs);
  font-weight: 700;
  color: var(--texto-sutil);
}

/* Cuerpo maestro-detalle */
.cuerpo {
  display: grid;
  grid-template-columns: minmax(340px, 420px) 1fr;
  min-height: 0;
}
.columna-lista {
  display: flex;
  flex-direction: column;
  min-height: 0;
  background: var(--superficie);
  border-right: 1px solid var(--borde);
}
.herramientas {
  display: flex;
  flex-direction: column;
  gap: var(--e-2);
  padding: var(--e-3) var(--e-4);
  border-bottom: 1px solid var(--borde);
}
.segmentos {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  padding: 3px;
  background: var(--superficie-2);
  border-radius: var(--r-sm);
}
.segmentos button {
  min-height: 32px;
  border: 0;
  border-radius: 6px;
  background: transparent;
  font-weight: 700;
  font-size: var(--t-sm);
  color: var(--texto-medio);
  cursor: pointer;
}
.segmentos button.activo {
  background: var(--superficie);
  color: var(--texto);
  box-shadow: var(--sombra-1);
}
.fila-filtros {
  display: grid;
  grid-template-columns: 1fr auto auto;
  gap: var(--e-2);
}
.fila-filtros select {
  width: auto;
}
.icono {
  width: var(--alto-control);
  padding: 0;
  font-size: var(--t-lg);
}
.contenido-lista {
  flex: 1;
  overflow-y: auto;
}
.columna-detalle {
  overflow-y: auto;
  min-height: 0;
}
.estado-vacio {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--e-3);
  margin: 0;
  padding: var(--e-7) var(--e-5);
  text-align: center;
  color: var(--texto-medio);
}
.estado-vacio.error {
  color: var(--error);
}
.esqueleto {
  padding: var(--e-3) var(--e-4);
}
.hueso {
  height: 64px;
  margin-bottom: var(--e-2);
  border-radius: var(--r-sm);
  background: linear-gradient(90deg, var(--superficie-2), var(--fondo), var(--superficie-2));
  background-size: 200% 100%;
  animation: brillo 1.2s ease-in-out infinite;
}
@keyframes brillo {
  to {
    background-position: -200% 0;
  }
}

.toast {
  position: fixed;
  bottom: var(--e-5);
  left: 50%;
  transform: translateX(-50%);
  max-width: calc(100vw - 2 * var(--e-4));
  padding: var(--e-3) var(--e-4);
  border-radius: var(--r-md);
  box-shadow: var(--sombra-2);
  font-weight: 700;
  font-size: var(--t-sm);
  background: var(--texto);
  color: var(--superficie);
}
.toast.error {
  background: var(--error);
}

/* Móvil y tablet: una sola columna */
@media (max-width: 1023px) {
  .cuerpo {
    grid-template-columns: 1fr;
  }
  .columna-lista {
    border-right: 0;
  }
  .columna-detalle {
    display: none;
  }
  .con-detalle .columna-lista,
  .con-detalle .resumen {
    display: none;
  }
  .con-detalle .columna-detalle {
    display: block;
  }
}
@media (max-width: 600px) {
  .barra {
    padding: var(--e-3) var(--e-4);
  }
  .nombre {
    display: none;
  }
  .kpi {
    padding: var(--e-3);
  }
  .kpi-num {
    font-size: var(--t-lg);
  }
  .fila-filtros {
    grid-template-columns: 1fr auto;
  }
  .fila-filtros select {
    grid-column: 1;
    grid-row: 2;
    width: 100%;
  }
}
</style>
