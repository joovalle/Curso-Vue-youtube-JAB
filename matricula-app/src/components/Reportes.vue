<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'
import { curso, cargarCursos } from '../cursoActual'
import { resumenAsistencia, promedio, formatearNota, esNotaBaja, porNombre, hoyISO, ASISTENCIA_MINIMA } from '../cursos.js'
import { leerTodo, textoError } from '../leer.js'
import Icono from './Icono.vue'
import SelectorCurso from './SelectorCurso.vue'

const emit = defineEmits(['ir'])
const alumnos = ref([])
const registros = ref([])      // asistencia del año
const evaluaciones = ref([])
const notas = ref([])
const cargando = ref(false)
const error = ref('')
const generando = ref(false)

async function cargar() {
  error.value = ''
  alumnos.value = []; registros.value = []; evaluaciones.value = []; notas.value = []
  if (!curso.value) return
  cargando.value = true
  const c = curso.value
  try {
    const [al, ev] = await Promise.all([
      leerTodo((d, h) => supabase.from('estudiantes').select('id, rut, nombre').eq('curso_id', c.id).eq('activo', true).order('id').range(d, h)),
      leerTodo((d, h) => supabase.from('evaluaciones').select('id, asignatura').eq('curso_id', c.id).order('id').range(d, h)),
    ])
    const ids = al.map((a) => a.id), eids = ev.map((e) => e.id)
    const [as, ns] = await Promise.all([
      ids.length ? leerTodo((d, h) => supabase.from('asistencia').select('estudiante_id, fecha, estado').in('estudiante_id', ids)
        .order('fecha').range(d, h)) : [],
      eids.length ? leerTodo((d, h) => supabase.from('notas').select('evaluacion_id, estudiante_id, nota').in('evaluacion_id', eids).order('evaluacion_id').range(d, h)) : [],
    ])
    if (c.id !== curso.value?.id) return
    alumnos.value = al.sort(porNombre); evaluaciones.value = ev; registros.value = as; notas.value = ns
  } catch (e) { error.value = textoError(e) } finally { cargando.value = false }
}
onMounted(async () => { if (!curso.value) await cargarCursos(); cargar() })
watch(() => curso.value?.id, cargar)

const asigDe = computed(() => Object.fromEntries(evaluaciones.value.map((e) => [e.id, e.asignatura])))
const filas = computed(() => alumnos.value.map((a) => {
  const as = resumenAsistencia(registros.value.filter((r) => r.estudiante_id === a.id).map((r) => r.estado))
  const porAsig = {}
  for (const n of notas.value) if (n.estudiante_id === a.id && n.nota != null) (porAsig[asigDe.value[n.evaluacion_id]] ??= []).push(Number(n.nota))
  const proms = Object.values(porAsig).map((v) => promedio(v))
  return { ...a, as, promedio: promedio(proms), asignaturas: proms.length }
}))
const diasConRegistro = computed(() => new Set(registros.value.filter((r) => r.estado).map((r) => r.fecha)).size)
const totales = computed(() => ({
  pct: resumenAsistencia(registros.value.map((r) => r.estado)).pct,
  promedio: promedio(filas.value.map((f) => f.promedio)),
  riesgo: filas.value.filter((f) => f.as.pct != null && f.as.pct < ASISTENCIA_MINIMA).length,
}))
const pct = (x) => (x == null ? '–' : `${String(x).replace('.', ',')}%`)

async function descargar() {
  generando.value = true
  try {
    const { descargarExcel } = await import('../exportar.js')
    const cabeceras = ['N°', 'RUT', 'Estudiante', 'Días con registro', 'Presente', 'Atraso', 'Justificado', 'Ausente', '% asistencia', 'Asignaturas con notas', 'Promedio general']
    const porc = (x) => (x == null ? '' : { numero: x, formato: '0.0"%"' })
    const nt = (x) => (x == null ? '' : { numero: x, formato: '0.0' })
    const datos = filas.value.map((f, i) => [i + 1, formatearRut(f.rut), f.nombre, f.as.dias, f.as.P, f.as.T, f.as.J, f.as.A, porc(f.as.pct), f.asignaturas, nt(f.promedio)])
    datos.push(['', '', 'CURSO', diasConRegistro.value, '', '', '', '', porc(totales.value.pct), '', nt(totales.value.promedio)])
    await descargarExcel({ hoja: `Curso ${curso.value.nombre}`, cabeceras, filas: datos }, `reporte-${curso.value.nombre}-${hoyISO()}.xlsx`.replace(/[^\w.-]+/g, '_'))
  } catch (e) { error.value = `No se pudo generar el Excel: ${e.message}` } finally { generando.value = false }
}
</script>

<template>
  <main class="caja ancha">
    <div class="fila titulo-fila"><h2>Reportes</h2><span class="grow"></span>
      <button class="btn" :disabled="!filas.length || generando" @click="descargar"><Icono n="descargar" :s="16" /> {{ generando ? 'Generando…' : 'Descargar Excel' }}</button>
    </div>
    <SelectorCurso @crear="emit('ir', 'cursos')" />

    <template v-if="curso">
      <div class="resumen-as">
        <span class="badge b-s">Días con registro {{ diasConRegistro }}</span>
        <span class="badge" :class="totales.pct == null ? 'b-s' : totales.pct < ASISTENCIA_MINIMA ? 'b-a' : 'b-p'">Asistencia del curso {{ pct(totales.pct) }}</span>
        <span class="badge" :class="totales.promedio == null ? 'b-s' : esNotaBaja(totales.promedio) ? 'b-a' : 'b-j'">Promedio del curso {{ formatearNota(totales.promedio) || '–' }}</span>
        <span class="badge" :class="totales.riesgo ? 'b-t' : 'b-s'">Bajo {{ ASISTENCIA_MINIMA }}% de asistencia: {{ totales.riesgo }}</span>
      </div>
      <p v-if="error" class="error">{{ error }}</p>
      <div class="scroll-x">
        <table class="tabla tabla-modulo">
          <thead><tr>
            <th class="num">N°</th><th>Estudiante</th><th class="ocultar-movil">Días</th><th class="ocultar-movil">P</th><th class="ocultar-movil">T</th><th class="ocultar-movil">J</th><th class="ocultar-movil">A</th>
            <th>% asist.</th><th>Promedio</th>
          </tr></thead>
          <tbody>
            <tr v-for="(f, i) in filas" :key="f.id">
              <td class="num">{{ i + 1 }}</td><td class="nombre">{{ f.nombre }}</td>
              <td class="ocultar-movil">{{ f.as.dias }}</td><td class="ocultar-movil">{{ f.as.P }}</td><td class="ocultar-movil">{{ f.as.T }}</td><td class="ocultar-movil">{{ f.as.J }}</td><td class="ocultar-movil">{{ f.as.A }}</td>
              <td :class="{ 'pct-baja': f.as.pct != null && f.as.pct < ASISTENCIA_MINIMA }">{{ pct(f.as.pct) }}</td>
              <td class="prom" :class="{ baja: esNotaBaja(f.promedio) }">{{ formatearNota(f.promedio) || '–' }}</td>
            </tr>
            <tr v-if="!cargando && !filas.length"><td colspan="9" class="muted">Este curso no tiene estudiantes activos.</td></tr>
            <tr v-if="cargando"><td colspan="9" class="muted">Cargando…</td></tr>
          </tbody>
        </table>
      </div>
      <p class="muted">
        <b>% asistencia</b> = (presentes + atrasos) ÷ días con registro, de este curso; las ausencias justificadas no suman. En rojo si baja de {{ ASISTENCIA_MINIMA }}%.
        <b>Promedio</b> = promedio simple de los promedios de cada asignatura (solo cuenta asignaturas con notas).
      </p>
    </template>
    <p v-else class="vacio">Primero crea un curso en <a href="#" @click.prevent="emit('ir', 'cursos')">Cursos y estudiantes</a>.</p>
  </main>
</template>
