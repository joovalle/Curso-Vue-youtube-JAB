<script setup>
import { ref, computed, watch, onMounted, onUnmounted, nextTick } from 'vue'
import { supabase } from '../supabase'
import { curso, cargarCursos } from '../cursoActual'
import { parseNota, formatearNota, esNotaBaja, promedio, porNombre, hoyISO } from '../cursos.js'
import { leerTodo, textoError } from '../leer.js'
import Icono from './Icono.vue'
import SelectorCurso from './SelectorCurso.vue'

const emit = defineEmits(['ir'])
const alumnos = ref([])
const evaluaciones = ref([])
const notas = ref({})                 // `${evaluacion}:${estudiante}` -> nota
const malas = ref({})                 // celdas con texto inválido
const errores = ref({})               // celdas que no se pudieron guardar
const asig = ref('')
const cargando = ref(false)
const error = ref('')
const mostrarNueva = ref(false)
const formAsig = ref('')
const formNombre = ref('')
const formFecha = ref(hoyISO())
const trabajando = ref(false)
const generando = ref(false)
let canal

const asignaturas = computed(() => [...new Set(evaluaciones.value.map((e) => e.asignatura))].sort((a, b) => a.localeCompare(b, 'es-CL')))
const columnas = computed(() => evaluaciones.value.filter((e) => e.asignatura === asig.value)
  .sort((a, b) => ((a.fecha || '9') > (b.fecha || '9') ? 1 : (a.fecha || '9') < (b.fecha || '9') ? -1 : a.id - b.id)))
const clave = (ev, al) => `${ev}:${al}`
const nota = (ev, al) => notas.value[clave(ev, al)] ?? null
const promedioAlumno = (al) => promedio(columnas.value.map((c) => nota(c.id, al)))
const promedioColumna = (ev) => promedio(alumnos.value.map((a) => nota(ev, a.id)))
const promedioCurso = computed(() => promedio(alumnos.value.map((a) => promedioAlumno(a.id))))

async function cargar() {
  error.value = ''
  alumnos.value = []; evaluaciones.value = []; notas.value = {}; malas.value = {}; errores.value = {}
  if (!curso.value) return
  cargando.value = true
  const id = curso.value.id
  try {
    const [al, ev] = await Promise.all([
      leerTodo((d, h) => supabase.from('estudiantes').select('id, nombre').eq('curso_id', id).eq('activo', true).order('id').range(d, h)),
      leerTodo((d, h) => supabase.from('evaluaciones').select('id, asignatura, nombre, fecha').eq('curso_id', id).order('id').range(d, h)),
    ])
    const ids = ev.map((e) => e.id)
    const ns = ids.length ? await leerTodo((d, h) => supabase.from('notas').select('evaluacion_id, estudiante_id, nota').in('evaluacion_id', ids).order('evaluacion_id').range(d, h)) : []
    if (id !== curso.value?.id) return
    alumnos.value = al.sort(porNombre)
    evaluaciones.value = ev
    notas.value = Object.fromEntries(ns.filter((n) => n.nota != null).map((n) => [clave(n.evaluacion_id, n.estudiante_id), Number(n.nota)]))
    if (!asignaturas.value.includes(asig.value)) asig.value = asignaturas.value[0] ?? ''
  } catch (e) { error.value = textoError(e) } finally { cargando.value = false }
  suscribir()
}

function suscribir() {
  if (canal) { supabase.removeChannel(canal); canal = null }
  if (!curso.value) return
  canal = supabase.channel(`notas:${curso.value.id}`)
    .on('postgres_changes', { event: '*', schema: 'public', table: 'notas' }, (p) => {
      const r = p.new
      if (!r || !evaluaciones.value.some((e) => e.id === r.evaluacion_id)) return
      const k = clave(r.evaluacion_id, r.estudiante_id)
      if (errores.value[k] === 'guardando') return
      const { [k]: _, ...resto } = notas.value
      notas.value = r.nota != null ? { ...resto, [k]: Number(r.nota) } : resto
    })
    .subscribe()
}
onMounted(async () => { if (!curso.value) await cargarCursos(); cargar() })
onUnmounted(() => { if (canal) supabase.removeChannel(canal) })
watch(() => curso.value?.id, cargar)

async function guardarNota(ev, al, input) {
  const k = clave(ev.id, al.id)
  const v = parseNota(input.value)
  if (v === undefined) {
    malas.value = { ...malas.value, [k]: true }
    error.value = 'La nota debe estar entre 1.0 y 7.0 (por ejemplo 5,5 o 55).'
    return
  }
  error.value = ''
  const { [k]: _m, ...restoMalas } = malas.value; malas.value = restoMalas
  const previa = nota(ev.id, al.id)
  if (v === previa) { input.value = formatearNota(v); return }
  const poner = (x) => { const { [k]: _, ...r } = notas.value; notas.value = x != null ? { ...r, [k]: x } : r }
  poner(v)
  input.value = formatearNota(v)
  errores.value = { ...errores.value, [k]: 'guardando' }
  const { error: e } = await supabase.rpc('poner_nota', { p_evaluacion: ev.id, p_estudiante: al.id, p_nota: v })
  if (e) {
    poner(previa); input.value = formatearNota(previa)
    errores.value = { ...errores.value, [k]: textoError(e) }
    error.value = `No se guardó la nota de ${al.nombre}: ${textoError(e)}`
  } else { const { [k]: _, ...r } = errores.value; errores.value = r }
}
function siguienteFila(e, ev) {
  const celdas = [...document.querySelectorAll(`input[data-col="${ev.id}"]`)]
  const i = celdas.indexOf(e.target)
  e.target.blur()                       // dispara el guardado
  nextTick(() => celdas[i + 1]?.focus())
}

async function crearEvaluacion() {
  error.value = ''
  const asignatura = formAsig.value.trim().replace(/\s+/g, ' ').toLocaleUpperCase('es-CL')
  const nombre = formNombre.value.trim().replace(/\s+/g, ' ').toLocaleUpperCase('es-CL')
  if (!asignatura || !nombre) { error.value = 'Indica la asignatura y el nombre de la evaluación (ej.: Prueba 1).'; return }
  trabajando.value = true
  const { error: e } = await supabase.from('evaluaciones').insert({ curso_id: curso.value.id, asignatura, nombre, fecha: formFecha.value || null })
  trabajando.value = false
  if (e) { error.value = e.code === '23505' ? `Ya existe “${nombre}” en ${asignatura}.` : textoError(e); return }
  asig.value = asignatura
  formNombre.value = ''; mostrarNueva.value = false
  await cargar()
}
function abrirNueva() { mostrarNueva.value = !mostrarNueva.value; formAsig.value = asig.value }

async function descargar() {
  generando.value = true
  try {
    const { descargarExcel } = await import('../exportar.js')
    const cabeceras = ['N°', 'Estudiante', ...columnas.value.map((c) => `${c.nombre}${c.fecha ? ` (${c.fecha.split('-').reverse().join('-')})` : ''}`), 'Promedio']
    const nt = (x) => (x == null ? '' : { numero: x, formato: '0.0' })
    const filas = alumnos.value.map((a, i) => [i + 1, a.nombre, ...columnas.value.map((c) => nt(nota(c.id, a.id))), nt(promedioAlumno(a.id))])
    filas.push(['', 'PROMEDIO DEL CURSO', ...columnas.value.map((c) => nt(promedioColumna(c.id))), nt(promedioCurso.value)])
    await descargarExcel({ hoja: asig.value.slice(0, 30), cabeceras, filas }, `notas-${curso.value.nombre}-${asig.value}-${hoyISO()}.xlsx`.replace(/[^\w.-]+/g, '_'))
  } catch (e) { error.value = `No se pudo generar el Excel: ${e.message}` } finally { generando.value = false }
}
const fechaCorta = (f) => (f ? f.split('-').reverse().slice(0, 2).join('-') : '')
</script>

<template>
  <main class="caja ancha">
    <h2>Calificaciones</h2>
    <SelectorCurso @crear="emit('ir', 'cursos')" />

    <template v-if="curso">
      <div class="toolbar">
        <div v-if="asignaturas.length" class="chips" role="tablist" aria-label="Asignatura">
          <button v-for="a in asignaturas" :key="a" class="chip curso" :class="{ on: a === asig }" role="tab" @click="asig = a">{{ a }}</button>
        </div>
        <span class="grow"></span>
        <button class="btn sec" @click="abrirNueva">+ Evaluación</button>
        <button class="btn" :disabled="!columnas.length || generando" @click="descargar"><Icono n="descargar" :s="16" /> {{ generando ? 'Generando…' : 'Excel' }}</button>
      </div>

      <form v-if="mostrarNueva || (!cargando && !evaluaciones.length)" class="nueva-caja" @submit.prevent="crearEvaluacion">
        <label>Asignatura <input v-model="formAsig" list="lista-asig" placeholder="Ej: Matemática" maxlength="60" autocomplete="off" /></label>
        <datalist id="lista-asig"><option v-for="a in asignaturas" :key="a" :value="a" /></datalist>
        <label>Evaluación <input v-model="formNombre" placeholder="Ej: Prueba 1" maxlength="80" autocomplete="off" /></label>
        <label style="flex:0 0 150px">Fecha <input type="date" v-model="formFecha" /></label>
        <button class="btn" :disabled="trabajando">Crear evaluación</button>
        <button v-if="evaluaciones.length" type="button" class="btn sec" @click="mostrarNueva = false">Cancelar</button>
      </form>

      <p v-if="error" class="error">{{ error }}</p>

      <div v-if="columnas.length" class="scroll-x">
        <table class="tabla tabla-modulo tabla-notas">
          <thead><tr>
            <th>Estudiante</th>
            <th v-for="c in columnas" :key="c.id">{{ c.nombre }}<small>{{ fechaCorta(c.fecha) }}</small></th>
            <th>Promedio</th>
          </tr></thead>
          <tbody>
            <tr v-for="a in alumnos" :key="a.id">
              <td class="nombre">{{ a.nombre }}</td>
              <td v-for="c in columnas" :key="c.id" style="text-align:center">
                <input class="celda-nota" :class="{ baja: esNotaBaja(nota(c.id, a.id)), mala: malas[clave(c.id, a.id)] }" inputmode="decimal" autocomplete="off"
                  :data-col="c.id" :value="formatearNota(nota(c.id, a.id))" :aria-label="`Nota de ${a.nombre} en ${c.nombre}`" placeholder="–"
                  @change="guardarNota(c, a, $event.target)" @keydown.enter.prevent="siguienteFila($event, c)" />
              </td>
              <td class="prom" :class="{ baja: esNotaBaja(promedioAlumno(a.id)) }">{{ formatearNota(promedioAlumno(a.id)) || '–' }}</td>
            </tr>
            <tr v-if="!cargando && !alumnos.length"><td :colspan="columnas.length + 2" class="muted">Este curso no tiene estudiantes activos. Agrégalos en <a href="#" @click.prevent="emit('ir', 'cursos')">Cursos y estudiantes</a>.</td></tr>
          </tbody>
          <tfoot v-if="alumnos.length"><tr>
            <td style="text-align:left">Promedio del curso</td>
            <td v-for="c in columnas" :key="c.id" :class="{ 'pct-baja': esNotaBaja(promedioColumna(c.id)) }">{{ formatearNota(promedioColumna(c.id)) || '–' }}</td>
            <td :class="{ 'pct-baja': esNotaBaja(promedioCurso) }">{{ formatearNota(promedioCurso) || '–' }}</td>
          </tr></tfoot>
        </table>
      </div>
      <p v-else-if="cargando" class="muted">Cargando…</p>
      <p class="muted">Escala 1.0 a 7.0 (rojo bajo 4.0). Escribe <b>5,5</b> o simplemente <b>55</b>; con <b>Enter</b> bajas al siguiente estudiante. El promedio es el promedio simple de las evaluaciones de la asignatura. Se guarda sola.</p>
    </template>
    <p v-else class="vacio">Primero crea un curso en <a href="#" @click.prevent="emit('ir', 'cursos')">Cursos y estudiantes</a>.</p>
  </main>
</template>
