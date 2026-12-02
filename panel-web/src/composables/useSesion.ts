// src/composables/useSesion.ts
//
// Estado de sesión compartido por toda la app (un solo listener de Supabase).
// Tras iniciar sesión se comprueba es_admin(); si no lo es, se cierra la
// sesión y se muestra "Esta cuenta no tiene acceso".

import { ref } from 'vue'
import type { AuthError, Session } from '@supabase/supabase-js'
import { supabase } from '../supabase'

export type EstadoSesion = 'cargando' | 'fuera' | 'dentro'

const estado = ref<EstadoSesion>('cargando')
const correo = ref('')
const nombre = ref('')
const avisoLogin = ref('')
let iniciado = false

function mensajeAuth(error: AuthError): string {
  if (error.code === 'invalid_credentials') return 'Correo o contraseña incorrectos.'
  if (error.code === 'email_not_confirmed')
    return 'Esta cuenta no tiene el correo confirmado. Márcala como confirmada en Supabase.'
  if (error.code === 'over_request_rate_limit')
    return 'Demasiados intentos. Espera un minuto y vuelve a probar.'
  if (/fetch|network/i.test(error.message))
    return 'No hay conexión con el servidor. Revisa tu internet.'
  return 'No se pudo iniciar sesión. Inténtalo de nuevo.'
}

async function verificar(session: Session | null): Promise<void> {
  if (!session) {
    estado.value = 'fuera'
    return
  }

  const { data: esAdmin, error } = await supabase.rpc('es_admin')
  if (error) {
    avisoLogin.value = 'No pudimos comprobar tu acceso. Revisa tu conexión y vuelve a entrar.'
    estado.value = 'fuera'
    return
  }
  if (!esAdmin) {
    await supabase.auth.signOut()
    avisoLogin.value = 'Esta cuenta no tiene acceso al panel. Pide a un administrador que te agregue.'
    estado.value = 'fuera'
    return
  }

  correo.value = session.user.email ?? ''
  const { data: fila } = await supabase
    .from('administradores')
    .select('nombre')
    .eq('user_id', session.user.id)
    .maybeSingle()
  nombre.value = fila?.nombre?.trim() || correo.value
  avisoLogin.value = ''
  estado.value = 'dentro'
}

export function useSesion() {
  if (!iniciado) {
    iniciado = true
    supabase.auth.getSession().then(({ data }) => verificar(data.session))
    // No llamar a Supabase dentro de este callback (puede bloquearse): solo estado.
    supabase.auth.onAuthStateChange((evento) => {
      if (evento === 'SIGNED_OUT') estado.value = 'fuera'
    })
  }

  async function entrar(email: string, clave: string): Promise<void> {
    avisoLogin.value = ''
    const { data, error } = await supabase.auth.signInWithPassword({
      email: email.trim(),
      password: clave,
    })
    if (error) {
      avisoLogin.value = mensajeAuth(error)
      return
    }
    await verificar(data.session)
  }

  async function salir(): Promise<void> {
    await supabase.auth.signOut()
  }

  return { estado, correo, nombre, avisoLogin, entrar, salir }
}
