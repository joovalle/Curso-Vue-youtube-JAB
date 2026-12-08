<script setup>
import { ref, onMounted, computed } from 'vue'
import { supabase } from '../supabase'
import { normalizarRut, formatearRut } from '../rut'
import { claseEstado } from '../estado'

const emit = defineEmits(['abrir'])
const entrada = ref('')
const error = ref('')
const recientes = ref([])
const filtro = ref('')
const errorCarga = ref('')

async function cargar() {
  const { data, error: e } = await supabase
    .from('fichas')
    .select('rut, datos->nombre, datos->estado, datos->estado_fecha, actualizado_en, actualizado_por')
    .is('eliminada_en', null)
    .order('actualizado_en', { ascending: false })
    .limit(200)
  if (e) errorCarga.value = `${e.message}${e.code ? ` (${e.code})` : ''}`
  recientes.value = data ?? []
}
onMounted(cargar)

function abrir() {
  const r = normalizarRut(entrada.value)
  if (!r) { error.value = 'RUT inválido (revisa el dígito verificador).'; return }
  error.value = ''
  emit('abrir', r)
}

const lista = computed(() => {
  const f = filtro.value.trim().toLowerCase()
  if (!f) return recientes.value
  return recientes.value.filter(
    (x) => (x.nombre ?? '').toLowerCase().includes(f) || x.rut.replace('-', '').includes(f.replace(/[.\-]/g, '')),
  )
})
const fecha = (s) => new Date(s).toLocaleString('es-CL', { dateStyle: 'short', timeStyle: 'short' })
</script>

<template>
  <main class="caja ancha">
    <h2>Abrir o crear ficha por RUT</h2>
    <form class="fila" @submit.prevent="abrir">
      <input v-model="entrada" placeholder="RUT del estudiante, ej: 12.345.678-5" autofocus />
      <button class="btn">Abrir / Crear</button>
    </form>
    <p v-if="error" class="error">{{ error }}</p>
    <p v-if="errorCarga" class="error">No se pudieron leer las fichas: {{ errorCarga }}</p>

    <h3>Fichas guardadas ({{ recientes.length }})</h3>
    <input v-model="filtro" placeholder="Filtrar por nombre o RUT…" />
    <div class="scroll-x"><table class="tabla tabla-fichas">
      <thead><tr><th>RUT</th><th>Estudiante</th><th>Estado</th><th>Última edición</th><th>Por</th></tr></thead>
      <tbody>
        <tr v-for="f in lista" :key="f.rut" @click="emit('abrir', f.rut)">
          <td>{{ formatearRut(f.rut) }}</td>
          <td>{{ f.nombre }}<small class="solo-movil"><span class="badge" :class="claseEstado(f.estado)">{{ f.estado || 'Pendiente' }}</span></small></td>
          <td><span class="badge" :class="claseEstado(f.estado)">{{ f.estado || 'Pendiente' }}</span></td>
          <td>{{ fecha(f.actualizado_en) }}</td>
          <td>{{ f.actualizado_por }}</td>
        </tr>
        <tr v-if="!lista.length"><td colspan="5" class="muted">Sin resultados</td></tr>
      </tbody>
    </table></div>
  </main>
</template>
