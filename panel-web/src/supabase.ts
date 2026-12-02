// src/supabase.ts
//
// Cliente de Supabase con la clave PÚBLICA (la misma que la app).
// La seguridad la ponen las políticas RLS de fase_n_tickets.sql:
// sin ser administrador, esta clave no devuelve ningún ticket ajeno.
// NUNCA uses aquí la clave service_role / secret: quedaría visible en el navegador.

import { createClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined
const clave = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string | undefined

/** true si faltan las variables de entorno (se muestra un aviso en pantalla). */
export const configFaltante = !url || !clave

export const supabase = createClient(
  url || 'http://localhost',
  clave || 'falta-configurar',
)
