// src/composables/useTickets.ts
//
// Carga, filtra y actualiza tickets. Estado y categoría se filtran en la base;
// la búsqueda de texto se hace en el navegador sobre lo ya cargado
// (hasta LIMITE tickets: de sobra para este proyecto).

import { computed, ref, watch } from 'vue'
import { supabase } from '../supabase'
import type { Categoria, Estado, FiltroEstado, Ticket } from '../tipos'

const LIMITE = 500

export function useTickets() {
  const tickets = ref<Ticket[]>([])
  const cargando = ref(true)
  const error = ref('')
  const conteo = ref({ abiertos: 0, listos: 0 })
  const masAntiguoAbierto = ref<string | null>(null)
  const admins = ref<Record<string, string>>({})

  const filtroEstado = ref<FiltroEstado>('abierto')
  const filtroCategoria = ref<Categoria | 'todas'>('todas')
  const busqueda = ref('')

  const visibles = computed(() => {
    const q = busqueda.value.trim().toLowerCase()
    if (!q) return tickets.value
    return tickets.value.filter((t) =>
      [t.descripcion, t.correo, t.nota_admin, t.id]
        .some((campo) => campo?.toLowerCase().includes(q)),
    )
  })

  async function cargarResumen(): Promise<void> {
    const contar = (estado: Estado) =>
      supabase.from('tickets').select('id', { count: 'exact', head: true }).eq('estado', estado)

    const [ab, li, viejo] = await Promise.all([
      contar('abierto'),
      contar('listo'),
      supabase
        .from('tickets')
        .select('creado_en')
        .eq('estado', 'abierto')
        .order('creado_en', { ascending: true })
        .limit(1)
        .maybeSingle(),
    ])
    conteo.value = { abiertos: ab.count ?? 0, listos: li.count ?? 0 }
    masAntiguoAbierto.value = viejo.data?.creado_en ?? null
  }

  async function cargarAdmins(): Promise<void> {
    const { data } = await supabase.from('administradores').select('user_id, nombre')
    admins.value = Object.fromEntries((data ?? []).map((a) => [a.user_id, a.nombre || 'Admin']))
  }

  async function cargar(): Promise<void> {
    cargando.value = true
    error.value = ''

    let consulta = supabase
      .from('tickets')
      .select('*')
      .order('creado_en', { ascending: false })
      .limit(LIMITE)
    if (filtroEstado.value !== 'todos') consulta = consulta.eq('estado', filtroEstado.value)
    if (filtroCategoria.value !== 'todas') consulta = consulta.eq('categoria', filtroCategoria.value)

    const [res] = await Promise.all([consulta, cargarResumen(), cargarAdmins()])
    if (res.error) {
      error.value = 'No pudimos cargar los reportes. Revisa tu conexión y vuelve a intentarlo.'
    } else {
      tickets.value = (res.data ?? []) as Ticket[]
    }
    cargando.value = false
  }

  /**
   * Cambia estado y/o nota. El ticket se queda en la lista aunque ya no
   * coincida con el filtro, para que veas el resultado; desaparece al recargar.
   */
  async function actualizar(
    id: string,
    cambios: { estado?: Estado; nota_admin?: string | null },
  ): Promise<Ticket> {
    const { data, error: err } = await supabase
      .from('tickets')
      .update(cambios)
      .eq('id', id)
      .select('*')
      .single()
    if (err || !data) throw new Error('No se pudo guardar. Revisa tu conexión.')
    const nuevo = data as Ticket
    tickets.value = tickets.value.map((t) => (t.id === id ? nuevo : t))
    void cargarResumen()
    return nuevo
  }

  watch([filtroEstado, filtroCategoria], cargar)

  return {
    tickets,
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
  }
}
