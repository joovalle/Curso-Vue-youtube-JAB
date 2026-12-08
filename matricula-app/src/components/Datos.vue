<script setup>
import { ref, computed, onMounted, watch } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'
import { todosLosCampos, normalizarValor } from '../campos'
import { ESTADOS, claseEstado, fechaLarga } from '../estado'
import Icono from './Icono.vue'

const emit = defineEmits(['abrir'])
const filas = ref([])
const filtro = ref('')
const filtroEstado = ref('')
const papelera = ref(false)
const cargando = ref(true)
const error = ref('')
const aEliminar = ref(null)
const confirmacion = ref('')
const trabajando = ref(false)

async function cargar() {
  cargando.value = true
  error.value = ''
  const out = []
  for (let desde = 0; ; desde += 1000) {
    let q = supabase.from('fichas')
      .select('rut, datos, actualizado_en, actualizado_por, eliminada_en, eliminada_por')
      .order('rut').range(desde, desde + 999)
    q = papelera.value ? q.not('eliminada_en', 'is', null) : q.is('eliminada_en', null)
    const { data, error: e } = await q
    if (e) { error.value = `${e.message}${e.code ? ` (${e.code})` : ''}`; break }
    out.push(...data)
    if (data.length < 1000) break
  }
  filas.value = out
  cargando.value = false
}
onMounted(cargar)
watch(papelera, () => { filtroEstado.value = ''; cargar() })

const estadoDe = (f) => (ESTADOS.includes(f.datos.estado) ? f.datos.estado : 'Pendiente')
const conteo = computed(() => {
  const c = Object.fromEntries(ESTADOS.map((e) => [e, 0]))
  for (const f of filas.value) c[estadoDe(f)]++
  return c
})

const lista = computed(() => {
  const q = filtro.value.trim().toLowerCase().replace(/[.]/g, '')
  return filas.value.filter((x) =>
    (!filtroEstado.value || estadoDe(x) === filtroEstado.value) &&
    (!q || (`${x.rut} ${Object.values(x.datos).join(' ')}`).toLowerCase().replace(/[.]/g, '').includes(q)))
})

const fecha = (s) => new Date(s).toLocaleString('es-CL', { dateStyle: 'short', timeStyle: 'short' })

// ---- eliminar (a la papelera) y restaurar ----
function pedirEliminar(f) { aEliminar.value = f; confirmacion.value = ''; error.value = '' }
async function eliminar() {
  if (confirmacion.value.trim().toUpperCase() !== 'ELIMINAR') return
  trabajando.value = true
  const { data, error: e } = await supabase.rpc('eliminar_ficha', { p_rut: aEliminar.value.rut })
  trabajando.value = false
  if (e || !data) { error.value = e ? `${e.message}${e.code ? ` (${e.code})` : ''}` : 'No se pudo eliminar (¿ya estaba eliminada?)'; aEliminar.value = null; return }
  filas.value = filas.value.filter((x) => x.rut !== aEliminar.value.rut)
  aEliminar.value = null
}
async function restaurar(f) {
  const { data, error: e } = await supabase.rpc('restaurar_ficha', { p_rut: f.rut })
  if (e || !data) { error.value = e ? `${e.message}${e.code ? ` (${e.code})` : ''}` : 'No se pudo restaurar'; return }
  filas.value = filas.value.filter((x) => x.rut !== f.rut)
}

const generando = ref(false)
async function descargar() {
  generando.value = true
  error.value = ''
  try {
    const { descargarExcel } = await import('../exportar.js')
    const campos = todosLosCampos()
    const cabeceras = ['RUT', ...campos.map((c) => c.label), 'Última edición', 'Editado por']
    const filas = lista.value.map((f) => [
      formatearRut(f.rut),
      ...campos.map((c) => (c.k === 'estado' ? estadoDe(f) : normalizarValor(c.k, f.datos[c.k] ?? ''))),
      fecha(f.actualizado_en), f.actualizado_por,
    ])
    await descargarExcel(
      { hoja: papelera.value ? 'Papelera' : 'Fichas', cabeceras, filas },
      `fichas-matricula${papelera.value ? '-papelera' : ''}-${new Date().toISOString().slice(0, 10)}.xlsx`,
    )
  } catch (e) {
    error.value = `No se pudo generar el Excel: ${e.message}`
  } finally {
    generando.value = false
  }
}
</script>

<template>
  <main class="caja ancha">
    <div class="fila titulo-fila">
      <h2>{{ papelera ? 'Papelera' : 'Base de datos' }} <span class="muted">({{ lista.length }} de {{ filas.length }})</span></h2>
      <span class="grow"></span>
      <button class="btn sec" @click="papelera = !papelera">{{ papelera ? '← Volver a las fichas' : '🗑 Ver papelera' }}</button>
      <button class="btn" :disabled="!lista.length || generando" @click="descargar"><Icono n="descargar" :s="16" /> {{ generando ? 'Generando…' : 'Descargar Excel' }}</button>
    </div>

    <div v-if="!papelera" class="chips">
      <button class="chip" :class="{ on: !filtroEstado }" @click="filtroEstado = ''">Todos <b>{{ filas.length }}</b></button>
      <button v-for="e in ESTADOS" :key="e" class="chip" :class="[claseEstado(e), { on: filtroEstado === e }]" @click="filtroEstado = filtroEstado === e ? '' : e">
        {{ e }} <b>{{ conteo[e] }}</b>
      </button>
    </div>

    <input v-model="filtro" placeholder="Filtrar por cualquier dato: nombre, RUT, curso, apoderado…" />
    <p v-if="error" class="error">{{ error }}</p>
    <p v-if="papelera" class="muted">Las fichas eliminadas no se ven en el resto de la aplicación. Puedes restaurarlas. El borrado definitivo solo lo hace el administrador desde Supabase.</p>
    <p v-else class="muted">El archivo Excel (.xlsx) incluye todos los campos y respeta los filtros aplicados. Contiene datos de menores: guárdalo en un lugar privado.</p>

    <div class="scroll-x">
      <table class="tabla">
        <thead><tr>
          <th>RUT</th><th>Estudiante</th><th>Estado</th><th>Curso</th><th>Especialidad</th><th>Apoderado titular</th><th>Tel. apoderado</th><th>N° mat.</th>
          <th>{{ papelera ? 'Eliminada' : 'Última edición' }}</th><th></th>
        </tr></thead>
        <tbody>
          <tr v-for="f in lista" :key="f.rut" @click="!papelera && emit('abrir', f.rut)">
            <td>{{ formatearRut(f.rut) }}</td>
            <td>{{ f.datos.nombre }}</td>
            <td>
              <span class="badge" :class="claseEstado(estadoDe(f))">{{ estadoDe(f) }}</span>
              <small v-if="['Retirado','Expulsado'].includes(estadoDe(f)) && f.datos.estado_fecha" class="muted bloque">{{ fechaLarga(f.datos.estado_fecha) }}</small>
            </td>
            <td>{{ f.datos.curso_nuevo }}</td><td>{{ f.datos.especialidad }}</td>
            <td>{{ f.datos.apt_nombre }}</td><td>{{ f.datos.apt_telefono }}</td><td>{{ f.datos.n_matricula }}</td>
            <td>{{ papelera ? `${fecha(f.eliminada_en)} · ${f.eliminada_por}` : fecha(f.actualizado_en) }}</td>
            <td class="acciones">
              <button v-if="!papelera" class="icon-btn peligro" title="Eliminar ficha" aria-label="Eliminar ficha" @click.stop="pedirEliminar(f)"><Icono n="papelera" :s="16" /></button>
              <button v-else class="btn sec" @click.stop="restaurar(f)">Restaurar</button>
            </td>
          </tr>
          <tr v-if="!cargando && !lista.length"><td colspan="10" class="muted">{{ papelera ? 'La papelera está vacía' : 'Sin resultados' }}</td></tr>
          <tr v-if="cargando"><td colspan="10" class="muted">Cargando…</td></tr>
        </tbody>
      </table>
    </div>

    <div v-if="aEliminar" class="modal-fondo" @click.self="aEliminar = null">
      <form class="modal" @submit.prevent="eliminar" role="dialog" aria-modal="true">
        <h3>¿Eliminar esta ficha?</h3>
        <p><b>{{ aEliminar.datos.nombre || 'Sin nombre' }}</b><br /><span class="muted">RUT {{ formatearRut(aEliminar.rut) }}</span></p>
        <p>La ficha se moverá a la <b>papelera</b>: dejará de verse en la aplicación, pero no se pierde y se puede restaurar.</p>
        <label>Para confirmar, escribe <b>ELIMINAR</b>
          <input v-model="confirmacion" autocomplete="off" autofocus />
        </label>
        <div class="fila fin">
          <button type="button" class="btn sec" @click="aEliminar = null">Cancelar</button>
          <button class="btn rojo" :disabled="confirmacion.trim().toUpperCase() !== 'ELIMINAR' || trabajando">{{ trabajando ? 'Eliminando…' : 'Eliminar' }}</button>
        </div>
      </form>
    </div>
  </main>
</template>
