<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'
import { cursos, cursosDelAnio, curso, anio, anios, elegirCurso, elegirAnio, cargarCursos } from '../cursoActual'
import { LIMITE_CURSO, anioPorDefecto, normalizarNombreCurso, nombreCursoValido, parsearLista, porNombre } from '../cursos.js'
import { leerTodo, textoError } from '../leer.js'
import SelectorCurso from './SelectorCurso.vue'

const alumnos = ref([])
const cargando = ref(false)
const error = ref('')
const aviso = ref('')
const mostrarCrear = ref(false)
const nuevoNombre = ref('')
const nuevoAnio = ref(anioPorDefecto())
const texto = ref('')
const trabajando = ref(false)

const activos = computed(() => alumnos.value.filter((a) => a.activo))
const cupo = computed(() => LIMITE_CURSO - activos.value.length)
const lectura = computed(() => parsearLista(texto.value))
const lista = computed(() => [...alumnos.value].sort((a, b) => (b.activo - a.activo) || porNombre(a, b)))
const otrosCursos = computed(() => cursosDelAnio.value.filter((c) => c.id !== curso.value?.id))

async function cargar() {
  error.value = ''
  alumnos.value = []
  if (!curso.value) return
  cargando.value = true
  try {
    alumnos.value = await leerTodo((d, h) => supabase.from('estudiantes').select('id, rut, nombre, activo, curso_id')
      .eq('curso_id', curso.value.id).order('id').range(d, h))
  } catch (e) { error.value = textoError(e) } finally { cargando.value = false }
}
onMounted(async () => { await cargarCursos(); cargar() })
watch(() => curso.value?.id, cargar)

async function crearCurso() {
  error.value = ''; aviso.value = ''
  if (!nombreCursoValido(nuevoNombre.value)) { error.value = 'Escribe el nombre del curso, por ejemplo 1A o 2B (hasta 12 caracteres).'; return }
  const nombre = normalizarNombreCurso(nuevoNombre.value)
  trabajando.value = true
  const { data, error: e } = await supabase.from('cursos').insert({ anio: Number(nuevoAnio.value), nombre }).select('id, anio, nombre').single()
  trabajando.value = false
  if (e) { error.value = e.code === '23505' ? `El curso ${nombre} ya existe en ${nuevoAnio.value}.` : textoError(e); return }
  await cargarCursos()
  elegirAnio(data.anio); elegirCurso(data.id)
  nuevoNombre.value = ''; mostrarCrear.value = false
  aviso.value = `Curso ${data.nombre} creado. Ahora agrega sus estudiantes.`
}

async function agregar() {
  error.value = ''; aviso.value = ''
  const { validos } = lectura.value
  if (!validos.length) return
  if (validos.length > cupo.value) { error.value = `Solo quedan ${cupo.value} cupos en este curso (máximo ${LIMITE_CURSO}); la lista trae ${validos.length}.`; return }
  trabajando.value = true
  const { data, error: e } = await supabase.rpc('importar_estudiantes', { p_curso: curso.value.id, p_lista: validos })
  trabajando.value = false
  if (e) { error.value = String(e.message).startsWith('LIMITE_CURSO') ? 'El curso superaría el máximo de estudiantes activos.' : textoError(e); return }
  aviso.value = `Se agregaron ${data.nuevos} estudiante${data.nuevos === 1 ? '' : 's'}${data.omitidos ? ` (${data.omitidos} ya estaban en el curso)` : ''}.`
  texto.value = ''
  await Promise.all([cargar(), cargarCursos()])
}

async function actualizar(a, cambios) {
  error.value = ''; aviso.value = ''
  const { error: e } = await supabase.from('estudiantes').update(cambios).eq('id', a.id)
  if (e) { error.value = String(e.message).startsWith('LIMITE_CURSO') ? 'No hay cupo: el curso ya tiene el máximo de estudiantes activos.' : textoError(e); return false }
  await Promise.all([cargar(), cargarCursos()])
  return true
}
const alternar = (a) => actualizar(a, { activo: !a.activo })
async function renombrar(a, ev) {
  const nombre = ev.target.value.trim().replace(/\s+/g, ' ').toLocaleUpperCase('es-CL')
  if (!nombre) { ev.target.value = a.nombre; return }
  if (nombre === a.nombre) return
  if (await actualizar(a, { nombre })) aviso.value = 'Nombre actualizado.'
}
async function mover(a, ev) {
  const id = Number(ev.target.value)
  ev.target.value = ''
  if (!id) return
  const destino = cursos.value.find((c) => c.id === id)
  if (!confirm(`¿Mover a ${a.nombre} al curso ${destino.nombre}? Sus notas y asistencia anteriores quedan en ${curso.value.nombre}.`)) return
  if (await actualizar(a, { curso_id: id })) aviso.value = `${a.nombre} ahora está en ${destino.nombre}.`
}
</script>

<template>
  <main class="caja ancha">
    <h2>Cursos y estudiantes</h2>
    <SelectorCurso @crear="mostrarCrear = !mostrarCrear" />

    <form v-if="mostrarCrear || !cursosDelAnio.length" class="nueva-caja" @submit.prevent="crearCurso">
      <label>Nombre del curso <input v-model="nuevoNombre" placeholder="Ej: 1A, 2B, 3C" maxlength="12" autocomplete="off" /></label>
      <label style="flex:0 0 110px">Año
        <select v-model="nuevoAnio"><option v-for="a in [...new Set([...anios, anioPorDefecto(), anioPorDefecto() + 1])].sort()" :key="a" :value="a">{{ a }}</option></select>
      </label>
      <button class="btn" :disabled="trabajando">Crear curso</button>
      <button v-if="cursosDelAnio.length" type="button" class="btn sec" @click="mostrarCrear = false">Cancelar</button>
    </form>

    <p v-if="error" class="error">{{ error }}</p>
    <p v-if="aviso" class="completo">{{ aviso }}</p>

    <template v-if="curso">
      <h3>Agregar estudiantes a {{ curso.nombre }} <span class="muted">({{ cupo }} cupos libres de {{ LIMITE_CURSO }})</span></h3>
      <p class="muted">Copia desde tu Excel las columnas <b>RUT</b> y <b>Nombre</b> (una persona por fila) y pégalas aquí. Si el RUT ya está en el curso, se omite.</p>
      <textarea v-model="texto" class="lista-pegar" placeholder="12.345.678-5    JUAN PÉREZ SOTO&#10;9.876.543-3    MARÍA ÑANDÚ ROJAS" spellcheck="false"></textarea>
      <ul v-if="lectura.errores.length" class="errores-lista">
        <li v-for="e in lectura.errores.slice(0, 6)" :key="e.linea">Línea {{ e.linea }}: {{ e.motivo }} — <code>{{ e.texto }}</code></li>
        <li v-if="lectura.errores.length > 6">…y {{ lectura.errores.length - 6 }} más</li>
      </ul>
      <div class="fila" style="margin-top:.5rem">
        <button class="btn" :disabled="!lectura.validos.length || trabajando || lectura.validos.length > cupo" @click="agregar">
          {{ trabajando ? 'Agregando…' : `Agregar ${lectura.validos.length || ''} estudiante${lectura.validos.length === 1 ? '' : 's'}` }}
        </button>
        <span v-if="lectura.validos.length > cupo" class="error">Superas el cupo del curso.</span>
      </div>

      <h3>Estudiantes de {{ curso.nombre }} <span class="muted">({{ activos.length }} activos<span v-if="alumnos.length > activos.length">, {{ alumnos.length - activos.length }} retirados</span>)</span></h3>
      <div class="scroll-x">
        <table class="tabla tabla-modulo">
          <thead><tr><th class="num">N°</th><th>RUT</th><th>Nombre</th><th>Situación</th><th></th></tr></thead>
          <tbody>
            <tr v-for="(a, i) in lista" :key="a.id" :class="{ 'retirado-fila': !a.activo }">
              <td class="num">{{ a.activo ? i + 1 : '' }}</td>
              <td>{{ formatearRut(a.rut) }}</td>
              <td class="nombre"><input :value="a.nombre" aria-label="Nombre" @change="renombrar(a, $event)" /></td>
              <td><span class="badge" :class="a.activo ? 'e-matriculado' : 'e-retirado'">{{ a.activo ? 'Activo' : 'Retirado del curso' }}</span></td>
              <td class="acciones">
                <select v-if="a.activo && otrosCursos.length" class="mover" aria-label="Mover a otro curso" @change="mover(a, $event)">
                  <option value="">Mover a…</option>
                  <option v-for="c in otrosCursos" :key="c.id" :value="c.id">{{ c.nombre }}</option>
                </select>
                <button class="btn sec" @click="alternar(a)">{{ a.activo ? 'Retirar' : 'Reactivar' }}</button>
              </td>
            </tr>
            <tr v-if="!cargando && !alumnos.length"><td colspan="5" class="muted">Este curso aún no tiene estudiantes. Pega la lista arriba.</td></tr>
            <tr v-if="cargando"><td colspan="5" class="muted">Cargando…</td></tr>
          </tbody>
        </table>
      </div>
      <p class="muted">“Retirar” saca al estudiante de las listas del día, pero <b>conserva su asistencia y notas</b>. No hay borrado definitivo desde la aplicación.</p>
    </template>
    <p v-else-if="!mostrarCrear && cursosDelAnio.length === 0" class="vacio">Crea el primer curso para empezar.</p>
  </main>
</template>

<style scoped>
.mover { width:auto; margin-right:.4rem; padding:.35rem .4rem }
</style>
