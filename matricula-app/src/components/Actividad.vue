<script setup>
import { ref, onMounted } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'

const emit = defineEmits(['abrir'])
const items = ref([])
const error = ref('')
const cargando = ref(true)

onMounted(async () => {
  const { data, error: e } = await supabase
    .from('fichas_historial').select('id, rut, cambiado_por, cambiado_en, accion')
    .order('cambiado_en', { ascending: false }).limit(100)
  if (e) error.value = `${e.message}${e.code ? ` (${e.code})` : ''}`
  items.value = data ?? []
  cargando.value = false
})
const fecha = (s) => new Date(s).toLocaleString('es-CL', { dateStyle: 'medium', timeStyle: 'short' })
</script>

<template>
  <main class="caja ancha">
    <h2>Actividad reciente</h2>
    <p class="muted">Últimas modificaciones, eliminaciones y restauraciones de fichas (quién y cuándo). El historial nunca se borra.</p>
    <p v-if="error" class="error">No se pudo leer el historial: {{ error }}</p>
    <ul class="actividad">
      <li v-for="i in items" :key="i.id" @click="emit('abrir', i.rut)">
        <b>{{ i.cambiado_por }}</b> {{ { 'eliminación': 'eliminó', 'restauración': 'restauró' }[i.accion] || 'modificó' }} la ficha <b>{{ formatearRut(i.rut) }}</b>
        <span class="muted"> · {{ fecha(i.cambiado_en) }}</span>
      </li>
      <li v-if="!cargando && !items.length" class="muted">Aún no hay modificaciones registradas.</li>
    </ul>
  </main>
</template>
