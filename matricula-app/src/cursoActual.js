// Estado compartido del módulo: lista de cursos y curso seleccionado (se recuerda en este dispositivo)
import { ref, computed } from 'vue'
import { supabase } from './supabase'
import { anioPorDefecto } from './cursos.js'
import { leerTodo, textoError } from './leer.js'

export const cursos = ref([])
export const conteos = ref({})          // curso_id -> estudiantes activos
export const cargandoCursos = ref(true)
export const errorCursos = ref('')
export const anio = ref(Number(localStorage.getItem('anioEscolar')) || anioPorDefecto())
export const cursoId = ref(Number(localStorage.getItem('cursoId')) || null)

export const anios = computed(() => [...new Set([...cursos.value.map((c) => c.anio), anio.value])].sort((a, b) => b - a))
export const cursosDelAnio = computed(() =>
  cursos.value.filter((c) => c.anio === anio.value).sort((a, b) => a.nombre.localeCompare(b.nombre, 'es-CL', { numeric: true })))
export const curso = computed(() => cursosDelAnio.value.find((c) => c.id === cursoId.value) ?? null)

export function elegirAnio(a) {
  anio.value = Number(a)
  localStorage.setItem('anioEscolar', String(anio.value))
  if (!curso.value) elegirCurso(cursosDelAnio.value[0]?.id ?? null)
}
export function elegirCurso(id) {
  cursoId.value = id
  if (id) localStorage.setItem('cursoId', String(id)); else localStorage.removeItem('cursoId')
}

export async function cargarCursos() {
  cargandoCursos.value = true
  errorCursos.value = ''
  try {
    const { data, error } = await supabase.from('cursos').select('id, anio, nombre').order('nombre')
    if (error) throw error
    cursos.value = data
    const act = await leerTodo((d, h) => supabase.from('estudiantes').select('curso_id').eq('activo', true).order('id').range(d, h))
    const c = {}
    for (const e of act) c[e.curso_id] = (c[e.curso_id] || 0) + 1
    conteos.value = c
    // si el año recordado no tiene cursos pero otro sí, se muestra el más reciente
    if (!cursosDelAnio.value.length && data.length) anio.value = Math.max(...data.map((x) => x.anio))
    if (!curso.value) elegirCurso(cursosDelAnio.value[0]?.id ?? null)
  } catch (e) {
    errorCursos.value = textoError(e)
  } finally {
    cargandoCursos.value = false
  }
}
