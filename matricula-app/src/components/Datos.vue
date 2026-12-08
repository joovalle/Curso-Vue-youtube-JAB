<script setup>
import { ref, computed, onMounted } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'
import { todosLosCampos } from '../campos'
import Icono from './Icono.vue'

const emit = defineEmits(['abrir'])
const filas = ref([])
const filtro = ref('')
const cargando = ref(true)
const error = ref('')

async function cargar() {
  cargando.value = true
  error.value = ''
  const out = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error: e } = await supabase
      .from('fichas').select('rut, datos, actualizado_en, actualizado_por')
      .order('rut').range(desde, desde + 999)
    if (e) { error.value = `${e.message}${e.code ? ` (${e.code})` : ''}`; break }
    out.push(...data)
    if (data.length < 1000) break
  }
  filas.value = out
  cargando.value = false
}
onMounted(cargar)

const lista = computed(() => {
  const f = filtro.value.trim().toLowerCase().replace(/[.]/g, '')
  if (!f) return filas.value
  return filas.value.filter((x) => (`${x.rut} ${Object.values(x.datos).join(' ')}`).toLowerCase().replace(/[.]/g, '').includes(f))
})

const fecha = (s) => new Date(s).toLocaleString('es-CL', { dateStyle: 'short', timeStyle: 'short' })

// Evita "inyección de fórmulas" al abrir el CSV en Excel
const celda = (v) => {
  let s = String(v ?? '')
  if (/^[=+\-@\t\r]/.test(s)) s = "'" + s
  return `"${s.replace(/"/g, '""')}"`
}

function descargar() {
  const campos = todosLosCampos()
  const cab = ['RUT', ...campos.map((c) => c.label), 'Última edición', 'Editado por']
  const rows = lista.value.map((f) => [
    formatearRut(f.rut), ...campos.map((c) => f.datos[c.k] ?? ''), fecha(f.actualizado_en), f.actualizado_por,
  ])
  const csv = [cab, ...rows].map((r) => r.map(celda).join(';')).join('\r\n')
  const blob = new Blob(['﻿' + csv], { type: 'text/csv;charset=utf-8' })
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = `fichas-matricula-${new Date().toISOString().slice(0, 10)}.csv`
  a.click()
  URL.revokeObjectURL(a.href)
}
</script>

<template>
  <main class="caja ancha">
    <div class="fila titulo-fila">
      <h2>Base de datos <span class="muted">({{ lista.length }} de {{ filas.length }})</span></h2>
      <span class="grow"></span>
      <button class="btn" :disabled="!lista.length" @click="descargar"><Icono n="descargar" :s="16" /> Descargar CSV</button>
    </div>
    <input v-model="filtro" placeholder="Filtrar por cualquier dato: nombre, RUT, curso, apoderado…" />
    <p v-if="error" class="error">No se pudieron leer las fichas: {{ error }}</p>
    <p class="muted">El CSV incluye todos los campos de la ficha y respeta el filtro aplicado. Contiene datos de menores: guárdalo en un lugar privado.</p>
    <div class="scroll-x">
      <table class="tabla">
        <thead><tr><th>RUT</th><th>Estudiante</th><th>Curso {{ '2027' }}</th><th>Especialidad</th><th>Apoderado titular</th><th>Tel. apoderado</th><th>N° mat.</th><th>Última edición</th></tr></thead>
        <tbody>
          <tr v-for="f in lista" :key="f.rut" @click="emit('abrir', f.rut)">
            <td>{{ formatearRut(f.rut) }}</td><td>{{ f.datos.nombre }}</td><td>{{ f.datos.curso_nuevo }}</td>
            <td>{{ f.datos.especialidad }}</td><td>{{ f.datos.apt_nombre }}</td><td>{{ f.datos.apt_telefono }}</td>
            <td>{{ f.datos.n_matricula }}</td><td>{{ fecha(f.actualizado_en) }}</td>
          </tr>
          <tr v-if="!cargando && !lista.length"><td colspan="8" class="muted">Sin resultados</td></tr>
          <tr v-if="cargando"><td colspan="8" class="muted">Cargando…</td></tr>
        </tbody>
      </table>
    </div>
  </main>
</template>
