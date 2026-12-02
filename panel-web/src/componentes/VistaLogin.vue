<!-- src/componentes/VistaLogin.vue — inicio de sesión (sin registro público). -->
<script setup lang="ts">
import { ref } from 'vue'
import { useSesion } from '../composables/useSesion'

const { entrar, avisoLogin } = useSesion()

const correo = ref('')
const clave = ref('')
const verClave = ref(false)
const enviando = ref(false)

async function enviar() {
  if (!correo.value.trim() || !clave.value || enviando.value) return
  enviando.value = true
  await entrar(correo.value, clave.value)
  enviando.value = false
}
</script>

<template>
  <main class="login">
    <section class="tarjeta caja" aria-labelledby="titulo-login">
      <div class="marca">
        <span class="logo" aria-hidden="true">S</span>
        <span>SmartForm <span class="sutil">· Soporte</span></span>
      </div>

      <h1 id="titulo-login">Entrar al panel</h1>
      <p class="sutil intro">Revisa y resuelve los reportes enviados desde la app.</p>

      <form novalidate @submit.prevent="enviar">
        <div class="campo">
          <label for="correo">Correo</label>
          <input
            id="correo"
            v-model="correo"
            class="input"
            type="email"
            autocomplete="username"
            required
            autofocus
          />
        </div>

        <div class="campo">
          <label for="clave">Contraseña</label>
          <div class="con-boton">
            <input
              id="clave"
              v-model="clave"
              class="input"
              :type="verClave ? 'text' : 'password'"
              autocomplete="current-password"
              required
            />
            <button
              type="button"
              class="btn btn-fantasma ver"
              :aria-pressed="verClave"
              @click="verClave = !verClave"
            >
              {{ verClave ? 'Ocultar' : 'Mostrar' }}
            </button>
          </div>
        </div>

        <p v-if="avisoLogin" class="error" role="alert">{{ avisoLogin }}</p>

        <button
          class="btn btn-primario entrar"
          type="submit"
          :disabled="enviando || !correo.trim() || !clave"
        >
          <span v-if="enviando" class="spinner" aria-hidden="true"></span>
          {{ enviando ? 'Entrando…' : 'Entrar' }}
        </button>
      </form>

      <p class="pie sutil">
        Solo para el equipo de SmartForm. Las cuentas las crea un administrador en Supabase.
      </p>
    </section>
  </main>
</template>

<style scoped>
.login {
  min-height: 100vh;
  display: grid;
  place-items: center;
  padding: var(--e-4);
}
.caja {
  width: 100%;
  max-width: 400px;
  padding: var(--e-6);
}
.marca {
  display: flex;
  align-items: center;
  gap: var(--e-2);
  font-family: var(--fuente-titulo);
  font-weight: 700;
  margin-bottom: var(--e-6);
}
.logo {
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  border-radius: var(--r-sm);
  background: var(--primario);
  color: var(--sobre-primario);
  font-weight: 800;
}
h1 {
  font-size: var(--t-xl);
}
.intro {
  margin: var(--e-2) 0 var(--e-5);
}
.sutil {
  color: var(--texto-sutil);
  font-weight: 400;
}
form {
  display: flex;
  flex-direction: column;
  gap: var(--e-4);
}
.con-boton {
  position: relative;
}
.con-boton .input {
  padding-right: 92px;
}
.ver {
  position: absolute;
  right: 4px;
  top: 50%;
  transform: translateY(-50%);
  min-height: 32px;
  padding: 0 var(--e-3);
}
.error {
  margin: 0;
  padding: var(--e-3);
  border-radius: var(--r-sm);
  background: var(--error-sutil);
  color: var(--error);
  font-size: var(--t-sm);
  font-weight: 600;
}
.entrar {
  width: 100%;
  min-height: 44px;
  font-size: var(--t-md);
}
.pie {
  margin: var(--e-5) 0 0;
  font-size: var(--t-xs);
}
</style>
