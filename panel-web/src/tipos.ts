// src/tipos.ts — modelo de datos y textos compartidos (mismos ids que la app).

export type Estado = 'abierto' | 'listo'
export type Categoria = 'conteo' | 'camara' | 'voz' | 'cierre' | 'cuenta' | 'otro'
export type FiltroEstado = Estado | 'todos'

export interface Ticket {
  id: string
  user_id: string
  correo: string | null
  categoria: Categoria
  descripcion: string
  ejercicio_id: string | null
  datos_tecnicos: Record<string, unknown>
  estado: Estado
  nota_admin: string | null
  creado_en: string
  actualizado_en: string
  resuelto_en: string | null
  resuelto_por: string | null
}

export const CATEGORIAS: Record<Categoria, string> = {
  conteo: 'Conteo de reps',
  camara: 'Cámara',
  voz: 'Voz o sonido',
  cierre: 'La app se cierra',
  cuenta: 'Cuenta o login',
  otro: 'Otro',
}

export const EJERCICIOS: Record<string, string> = {
  squat: 'Sentadilla',
  curl: 'Curl de bíceps',
  plank: 'Plancha',
  pushup: 'Flexiones',
  jumping_jack: 'Jumping jacks',
}

const ETIQUETAS_DATOS: Record<string, string> = {
  app: 'Versión de la app',
  dispositivo: 'Teléfono',
  android: 'Android',
  ios: 'iOS',
  sdk: 'Nivel de API',
  modo_rendimiento: 'Modo rendimiento',
  modo_diagnostico: 'Modo diagnóstico',
}

export function etiquetaDato(clave: string): string {
  return ETIQUETAS_DATOS[clave] ?? clave
}

export function valorDato(v: unknown): string {
  if (typeof v === 'boolean') return v ? 'Activado' : 'Desactivado'
  if (v === null || v === undefined || v === '') return '—'
  return typeof v === 'object' ? JSON.stringify(v) : String(v)
}

export function nombreEjercicio(id: string | null): string | null {
  if (!id) return null
  return EJERCICIOS[id] ?? id
}

const formatoFecha = new Intl.DateTimeFormat('es-PE', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
})

/** "02 dic 2026, 14:07" en la hora del navegador. */
export function fecha(iso: string): string {
  return formatoFecha.format(new Date(iso))
}

const relativo = new Intl.RelativeTimeFormat('es', { numeric: 'auto' })

/** "hace 5 min", "ayer", "hace 3 días". */
export function haceCuanto(iso: string, ahora = Date.now()): string {
  const seg = Math.round((new Date(iso).getTime() - ahora) / 1000)
  const abs = Math.abs(seg)
  if (abs < 60) return 'justo ahora'
  if (abs < 3600) return relativo.format(Math.round(seg / 60), 'minute')
  if (abs < 86400) return relativo.format(Math.round(seg / 3600), 'hour')
  if (abs < 86400 * 30) return relativo.format(Math.round(seg / 86400), 'day')
  return fecha(iso)
}

/** Días completos transcurridos (para avisar de tickets que esperan mucho). */
export function diasDesde(iso: string, ahora = Date.now()): number {
  return Math.floor((ahora - new Date(iso).getTime()) / 86_400_000)
}
