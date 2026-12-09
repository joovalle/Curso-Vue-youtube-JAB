<script setup>
import { onMounted } from 'vue'
import { cursos, cursosDelAnio, curso, cursoId, anio, anios, conteos, cargandoCursos, errorCursos, elegirCurso, elegirAnio, cargarCursos } from '../cursoActual'
import { LIMITE_CURSO } from '../cursos.js'

const emit = defineEmits(['crear'])
onMounted(() => { if (!cursos.value.length) cargarCursos() })
</script>

<template>
  <div class="selector-curso no-print">
    <p v-if="errorCursos" class="error">No se pudieron cargar los cursos: {{ errorCursos }}</p>
    <p v-else-if="cargandoCursos && !cursos.length" class="muted">Cargando cursos…</p>
    <template v-else>
      <div class="fila selector-fila">
        <label v-if="anios.length > 1" class="anio-sel">Año
          <select :value="anio" @change="elegirAnio($event.target.value)">
            <option v-for="a in anios" :key="a" :value="a">{{ a }}</option>
          </select>
        </label>
        <div v-if="cursosDelAnio.length" class="chips" role="tablist" aria-label="Curso">
          <button v-for="c in cursosDelAnio" :key="c.id" class="chip curso" :class="{ on: c.id === cursoId }" role="tab"
            :aria-selected="c.id === cursoId" @click="elegirCurso(c.id)">
            {{ c.nombre }} <b>{{ conteos[c.id] || 0 }}</b>
          </button>
        </div>
        <span v-else class="muted">No hay cursos en {{ anio }}.</span>
        <button class="btn sec" @click="emit('crear')">+ Curso</button>
      </div>
      <p v-if="curso" class="muted cupo">Curso <b>{{ curso.nombre }}</b> · {{ conteos[curso.id] || 0 }} de {{ LIMITE_CURSO }} estudiantes activos</p>
    </template>
  </div>
</template>
