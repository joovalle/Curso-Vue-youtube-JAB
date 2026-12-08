<script setup>
import { ref } from 'vue'
import { supabase } from '../supabase'

defineProps({ sinAcceso: Boolean })
const emit = defineEmits(['entro'])
const email = ref('')
const clave = ref('')
const error = ref('')
const cargando = ref(false)
let fallos = 0
let bloqueadoHasta = 0

async function entrar() {
  error.value = ''
  if (Date.now() < bloqueadoHasta) {
    error.value = 'Demasiados intentos. Espera unos segundos.'
    return
  }
  cargando.value = true
  const { data, error: e } = await supabase.auth.signInWithPassword({
    email: email.value.trim().toLowerCase(),
    password: clave.value,
  })
  cargando.value = false
  if (e) {
    fallos++
    if (fallos >= 5) { bloqueadoHasta = Date.now() + 30000; fallos = 0 }
    const msg = String(e.message || '').toLowerCase()
    if (msg.includes('not confirmed')) {
      error.value = 'Tu cuenta aún no está confirmada. Pide que la confirmen en Supabase (Authentication > Users).'
    } else if (e.status === 400 && msg.includes('invalid login')) {
      error.value = 'Correo o contraseña incorrectos.' // genérico a propósito
    } else {
      error.value = `No se pudo conectar con el servidor de acceso (${e.status ?? 'red'}). Revisa la configuración de Supabase en Vercel.`
    }
    return
  }
  clave.value = ''
  emit('entro', data.session)
}
</script>

<template>
  <form class="caja login" @submit.prevent="entrar" autocomplete="on">
    <h1>Ficha de Matrícula</h1>
    <p class="muted">Acceso restringido al equipo de matrícula.</p>
    <p v-if="sinAcceso" class="error">Tu cuenta no tiene permiso para usar esta aplicación.</p>
    <label>Correo
      <input v-model="email" type="email" autocomplete="username" required />
    </label>
    <label>Contraseña
      <input v-model="clave" type="password" autocomplete="current-password" required />
    </label>
    <p v-if="error" class="error">{{ error }}</p>
    <button class="btn" :disabled="cargando">{{ cargando ? 'Entrando…' : 'Entrar' }}</button>
  </form>
</template>
