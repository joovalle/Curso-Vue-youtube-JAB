<script setup>
import { ref, onMounted, onUnmounted } from 'vue'
import { supabase, configurado } from './supabase'
import Login from './components/Login.vue'
import Buscador from './components/Buscador.vue'
import Ficha from './components/Ficha.vue'

const sesion = ref(null)
const listo = ref(false)
const sinAcceso = ref(false)
const rutAbierto = ref(null)

const INACTIVIDAD_MS = 30 * 60 * 1000
let timer
function reiniciarTimer() {
  clearTimeout(timer)
  if (sesion.value) timer = setTimeout(salir, INACTIVIDAD_MS)
}

async function verificar(s) {
  if (!s) { sesion.value = null; return }
  const { data, error } = await supabase.rpc('es_autorizado')
  if (error || data !== true) {
    sinAcceso.value = true
    await supabase.auth.signOut()
    sesion.value = null
    return
  }
  sinAcceso.value = false
  sesion.value = s
  reiniciarTimer()
}

async function salir() {
  rutAbierto.value = null
  await supabase.auth.signOut()
  sesion.value = null
}

let sub
onMounted(async () => {
  if (!configurado) { listo.value = true; return }
  const { data } = await supabase.auth.getSession()
  await verificar(data.session)
  listo.value = true
  sub = supabase.auth.onAuthStateChange((ev, s) => {
    if (ev === 'SIGNED_OUT') sesion.value = null
    else if (ev === 'SIGNED_IN' && !sesion.value) setTimeout(() => verificar(s), 0)
  }).data.subscription
  for (const e of ['click', 'keydown', 'mousemove']) window.addEventListener(e, reiniciarTimer, { passive: true })
})
onUnmounted(() => {
  sub?.unsubscribe()
  clearTimeout(timer)
  for (const e of ['click', 'keydown', 'mousemove']) window.removeEventListener(e, reiniciarTimer)
})
</script>

<template>
  <div v-if="!configurado" class="caja aviso">
    Falta configurar <code>VITE_SUPABASE_URL</code> y <code>VITE_SUPABASE_KEY</code> (ver README).
  </div>
  <div v-else-if="!listo" class="caja">Cargando…</div>
  <Login v-else-if="!sesion" :sin-acceso="sinAcceso" @entro="verificar" />
  <template v-else>
    <header class="barra no-print">
      <img src="/logo.png" alt="" class="logo-barra" /><strong>Ficha de Matrícula</strong>
      <span class="grow"></span>
      <span class="usuario">{{ sesion.user.email }}</span>
      <button class="btn sec" @click="salir">Salir</button>
    </header>
    <Ficha v-if="rutAbierto" :key="rutAbierto" :rut="rutAbierto" :email="sesion.user.email" @cerrar="rutAbierto = null" />
    <Buscador v-else @abrir="(r) => (rutAbierto = r)" />
  </template>
</template>
