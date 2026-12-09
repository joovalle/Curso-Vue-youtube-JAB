<script setup>
import { ref, computed, watch, onMounted, onUnmounted } from 'vue'
import { supabase } from '../supabase'
import { curso, cargarCursos } from '../cursoActual'
import { OPCIONES_ASISTENCIA, hoyISO, sumarDias, diaSemana, fechaLegible, resumenAsistencia, porNombre } from '../cursos.js'
import { leerTodo, textoError } from '../leer.js'
import SelectorCurso from './SelectorCurso.vue'

const emit = defineEmits(['ir'])
const hoy = hoyISO()
const fecha = ref(hoy)
const alumnos = ref([])
const marcas = ref({})            // estudiante_id -> 'P' | 'A' | 'J' | 'T'
const filaEstado = ref({})        // estudiante_id -> 'guardando' | mensaje de error
const cargando = ref(false)
const error = ref('')
let canal

const resumen = computed(() => resumenAsistencia(alumnos.value.map((a) => marcas.value[a.id])))
const sinRegistro = computed(() => alumnos.value.length - resumen.value.dias)
const esFinDeSemana = computed(() => [0, 6].includes(diaSemana(fecha.value)))

async function cargar() {
  error.value = ''
  alumnos.value = []; marcas.value = {}; filaEstado.value = {}
  if (!curso.value) return
  cargando.value = true
  const id = curso.value.id, f = fecha.value
  try {
    const al = await leerTodo((d, h) => supabase.from('estudiantes').select('id, rut, nombre').eq('curso_id', id).eq('activo', true).order('id').range(d, h))
    const ids = al.map((a) => a.id)
    const ms = ids.length ? await leerTodo((d, h) => supabase.from('asistencia').select('estudiante_id, estado').eq('fecha', f).in('estudiante_id', ids).order('estudiante_id').range(d, h)) : []
    if (id !== curso.value?.id || f !== fecha.value) return   // cambió de curso/fecha mientras cargaba
    alumnos.value = al.sort(porNombre)
    marcas.value = Object.fromEntries(ms.filter((m) => m.estado).map((m) => [m.estudiante_id, m.estado]))
  } catch (e) { error.value = textoError(e) } finally { cargando.value = false }
  suscribir()
}

function suscribir() {
  if (canal) { supabase.removeChannel(canal); canal = null }
  if (!curso.value) return
  canal = supabase.channel(`asistencia:${curso.value.id}:${fecha.value}`)
    .on('postgres_changes', { event: '*', schema: 'public', table: 'asistencia', filter: `fecha=eq.${fecha.value}` }, (p) => {
      const r = p.new
      if (!r || r.fecha !== fecha.value || !alumnos.value.some((a) => a.id === r.estudiante_id)) return
      if (filaEstado.value[r.estudiante_id] === 'guardando') return
      if (r.estado) marcas.value = { ...marcas.value, [r.estudiante_id]: r.estado }
      else { const { [r.estudiante_id]: _, ...resto } = marcas.value; marcas.value = resto }
    })
    .subscribe()
}

onMounted(async () => { if (!curso.value) await cargarCursos(); cargar() })
onUnmounted(() => { if (canal) supabase.removeChannel(canal) })
watch([() => curso.value?.id, fecha], cargar)

async function marcar(a, k) {
  const previo = marcas.value[a.id] ?? null
  const nuevo = previo === k ? null : k       // volver a tocar el mismo botón lo deja "sin registro"
  marcas.value = nuevo ? { ...marcas.value, [a.id]: nuevo } : (({ [a.id]: _, ...r }) => r)(marcas.value)
  filaEstado.value = { ...filaEstado.value, [a.id]: 'guardando' }
  const { error: e } = await supabase.rpc('marcar_asistencia', { p_estudiante: a.id, p_fecha: fecha.value, p_estado: nuevo })
  if (e) {
    marcas.value = previo ? { ...marcas.value, [a.id]: previo } : (({ [a.id]: _, ...r }) => r)(marcas.value)
    filaEstado.value = { ...filaEstado.value, [a.id]: `No se guardó: ${textoError(e)}` }
  } else {
    const { [a.id]: _, ...resto } = filaEstado.value
    filaEstado.value = resto
  }
}

async function todosPresentes() {
  error.value = ''
  const { error: e } = await supabase.rpc('marcar_curso_presente', { p_curso: curso.value.id, p_fecha: fecha.value })
  if (e) { error.value = textoError(e); return }
  cargar()
}

const moverDia = (n) => { const f = sumarDias(fecha.value, n); if (f <= hoy) fecha.value = f }
function cambiarFecha(ev) { const v = ev.target.value; if (/^\d{4}-\d{2}-\d{2}$/.test(v) && v <= hoy) fecha.value = v; else ev.target.value = fecha.value }
</script>

<template>
  <main class="caja ancha">
    <h2>Asistencia</h2>
    <SelectorCurso @crear="emit('ir', 'cursos')" />

    <template v-if="curso">
      <div class="toolbar">
        <button class="btn sec btn-icono" aria-label="Día anterior" @click="moverDia(-1)">‹</button>
        <input type="date" :value="fecha" :max="hoy" aria-label="Fecha" @change="cambiarFecha" />
        <button class="btn sec btn-icono" aria-label="Día siguiente" :disabled="fecha >= hoy" @click="moverDia(1)">›</button>
        <button class="btn sec" :disabled="fecha === hoy" @click="fecha = hoy">Hoy</button>
        <span class="grow"></span>
        <button class="btn" :disabled="!alumnos.length || !sinRegistro" @click="todosPresentes">✓ Marcar todos presentes</button>
      </div>
      <p class="muted fecha-larga">{{ fechaLegible(fecha) }}</p>
      <p v-if="esFinDeSemana" class="falta">Es fin de semana. Si hubo clases, puedes registrar igual la asistencia.</p>

      <div class="resumen-as" aria-live="polite">
        <span class="badge b-p">Presentes {{ resumen.P }}</span>
        <span class="badge b-t">Atrasos {{ resumen.T }}</span>
        <span class="badge b-j">Justificados {{ resumen.J }}</span>
        <span class="badge b-a">Ausentes {{ resumen.A }}</span>
        <span class="badge b-s">Sin registro {{ sinRegistro }}</span>
      </div>
      <p v-if="error" class="error">{{ error }}</p>

      <div class="scroll-x">
        <table class="tabla tabla-modulo">
          <thead><tr><th class="num">N°</th><th>Estudiante</th><th>Asistencia</th></tr></thead>
          <tbody>
            <tr v-for="(a, i) in alumnos" :key="a.id" :class="{ 'fila-error': filaEstado[a.id] && filaEstado[a.id] !== 'guardando' }">
              <td class="num">{{ i + 1 }}</td>
              <td class="nombre">{{ a.nombre }}<span v-if="filaEstado[a.id]" :class="filaEstado[a.id] === 'guardando' ? 'guardando' : 'err-fila'" class="bloque">{{ filaEstado[a.id] === 'guardando' ? 'guardando…' : filaEstado[a.id] }}</span></td>
              <td>
                <div class="marcas-as" role="group" :aria-label="`Asistencia de ${a.nombre}`">
                  <button v-for="o in OPCIONES_ASISTENCIA" :key="o.k" class="marca-as" :class="[o.clase, { on: marcas[a.id] === o.k }]"
                    :title="o.t" :aria-pressed="marcas[a.id] === o.k" @click="marcar(a, o.k)">{{ o.corto }}</button>
                </div>
              </td>
            </tr>
            <tr v-if="!cargando && !alumnos.length"><td colspan="3" class="muted">Este curso no tiene estudiantes activos. Agrégalos en <a href="#" @click.prevent="emit('ir', 'cursos')">Cursos y estudiantes</a>.</td></tr>
            <tr v-if="cargando"><td colspan="3" class="muted">Cargando…</td></tr>
          </tbody>
        </table>
      </div>
      <p class="muted"><b>P</b> presente · <b>A</b> ausente · <b>J</b> ausencia justificada · <b>T</b> atraso (cuenta como presente). Para borrar una marca, toca de nuevo el mismo botón. Se guarda sola.</p>
    </template>
    <p v-else class="vacio">Primero crea un curso en <a href="#" @click.prevent="emit('ir', 'cursos')">Cursos y estudiantes</a>.</p>
  </main>
</template>
