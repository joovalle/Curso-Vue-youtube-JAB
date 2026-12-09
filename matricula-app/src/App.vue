<script setup>
import { ref, onMounted, onUnmounted } from 'vue'
import { supabase, configurado } from './supabase'
import Login from './components/Login.vue'
import Buscador from './components/Buscador.vue'
import Ficha from './components/Ficha.vue'
import Datos from './components/Datos.vue'
import Actividad from './components/Actividad.vue'
import Ayuda from './components/Ayuda.vue'
import Asistencia from './components/Asistencia.vue'
import Calificaciones from './components/Calificaciones.vue'
import Cursos from './components/Cursos.vue'
import Reportes from './components/Reportes.vue'
import Icono from './components/Icono.vue'

const sesion = ref(null)
const listo = ref(false)
const sinAcceso = ref(false)
const rutAbierto = ref(null)
const vista = ref('fichas')
const menuAbierto = ref(false)
const tema = ref(localStorage.getItem('tema') || (matchMedia('(prefers-color-scheme: dark)').matches ? 'oscuro' : 'claro'))
function aplicarTema() { document.documentElement.dataset.tema = tema.value === 'oscuro' ? 'dark' : 'light' }
function alternarTema() { tema.value = tema.value === 'oscuro' ? 'claro' : 'oscuro'; localStorage.setItem('tema', tema.value); aplicarTema() }
aplicarTema()
function ir(v) { rutAbierto.value = null; vista.value = v; menuAbierto.value = false }
function abrir(r) { rutAbierto.value = r; menuAbierto.value = false }
const NAV = [
  { grupo: 'Matrícula', items: [
    { v: 'fichas', t: 'Fichas', i: 'fichas' },
    { v: 'datos', t: 'Base de datos', i: 'datos' },
    { v: 'actividad', t: 'Actividad', i: 'actividad' },
  ] },
  { grupo: 'Asistencia y notas', items: [
    { v: 'asistencia', t: 'Asistencia', i: 'asistencia' },
    { v: 'notas', t: 'Calificaciones', i: 'notas' },
    { v: 'cursos', t: 'Cursos y estudiantes', i: 'cursos' },
    { v: 'reportes', t: 'Reportes', i: 'reportes' },
  ] },
  { grupo: 'Ayuda', items: [{ v: 'ayuda', t: 'Instructivo', i: 'ayuda' }] },
]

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
  <div v-else class="app">
    <div v-if="menuAbierto" class="velo no-print" @click="menuAbierto = false"></div>
    <aside class="lateral no-print" :class="{ abierto: menuAbierto }">
      <div class="marca-lat">
        <img src="/logo.png" alt="" />
        <div><strong>Liceo Industrial</strong><small>Juan Antonio Ríos</small></div>
      </div>
      <nav>
        <template v-for="g in NAV" :key="g.grupo">
          <div class="grupo-nav">{{ g.grupo }}</div>
          <button v-for="n in g.items" :key="n.v" :class="{ activo: !rutAbierto && vista === n.v }" @click="ir(n.v)">
            <Icono :n="n.i" /> {{ n.t }}
          </button>
        </template>
      </nav>
      <div class="grow"></div>
      <button class="tema" @click="alternarTema"><Icono :n="tema === 'oscuro' ? 'sol' : 'luna'" /> Modo {{ tema === 'oscuro' ? 'claro' : 'oscuro' }}</button>
      <div class="usuario-lat">{{ sesion.user.email }}</div>
      <button class="salir" @click="salir"><Icono n="salir" /> Salir</button>
    </aside>

    <div class="contenido">
      <header class="topmovil no-print">
        <button class="hamb" @click="menuAbierto = true" aria-label="Abrir menú"><Icono n="menu" /></button>
        <img src="/logo.png" alt="" /><strong>Liceo Industrial J. A. Ríos</strong>
      </header>
      <Ficha v-if="rutAbierto" :key="rutAbierto" :rut="rutAbierto" :email="sesion.user.email" @cerrar="rutAbierto = null" />
      <Buscador v-else-if="vista === 'fichas'" @abrir="abrir" />
      <Datos v-else-if="vista === 'datos'" @abrir="abrir" />
      <Actividad v-else-if="vista === 'actividad'" @abrir="abrir" />
      <Asistencia v-else-if="vista === 'asistencia'" @ir="ir" />
      <Calificaciones v-else-if="vista === 'notas'" @ir="ir" />
      <Cursos v-else-if="vista === 'cursos'" />
      <Reportes v-else-if="vista === 'reportes'" @ir="ir" />
      <Ayuda v-else />
    </div>
  </div>
</template>
