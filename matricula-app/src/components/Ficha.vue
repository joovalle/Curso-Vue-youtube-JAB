<script setup>
import { ref, reactive, computed, onMounted, onUnmounted } from 'vue'
import { supabase } from '../supabase'
import { formatearRut } from '../rut'
import { SECCIONES, CABECERA, EXTRA, ESTADO_CAMPOS, ANIO_MATRICULA, valoresIniciales, sanear, normalizarValor } from '../campos'
import { resumenEstado, faltantes, claseEstado, DEFINICIONES } from '../estado'

const props = defineProps({ rut: String, email: String })
const emit = defineEmits(['cerrar'])

const datos = reactive({})
const sucios = new Set()
const remotoReciente = reactive({}) // campos recién cambiados por otra persona
const listo = ref(false)
const detalleError = ref('')
const estado = ref('cargando') // cargando | guardado | pendiente | guardando | error
const existe = ref(false)
const otros = ref([])
const meta = ref({})
let timer, canal, enVuelo = false

function aplicarRemoto(remoto, resaltar) {
  for (const [k, v] of Object.entries(sanear(remoto))) {
    if (sucios.has(k) || datos[k] === v) continue
    datos[k] = v
    if (resaltar) {
      remotoReciente[k] = true
      setTimeout(() => delete remotoReciente[k], 4000)
    }
  }
}

async function cargar() {
  const { data, error } = await supabase.from('fichas').select('*').eq('rut', props.rut).maybeSingle()
  if (error) { estado.value = 'error'; detalleError.value = `${error.message}${error.code ? ` (${error.code})` : ''}`; return }
  detalleError.value = ''
  listo.value = true
  if (data) {
    existe.value = true
    meta.value = data
    Object.assign(datos, valoresIniciales(), sanear(data.datos))
  } else {
    Object.assign(datos, valoresIniciales())
    // Ficha nueva: el RUT y los valores por defecto se guardan en el primer cambio
    for (const k of Object.keys(datos)) sucios.add(k)
  }
  estado.value = 'guardado'
  suscribir()
  if (!data) programar()
}

function suscribir() {
  canal = supabase
    .channel(`ficha:${props.rut}`, { config: { presence: { key: props.email } } })
    .on('postgres_changes', { event: '*', schema: 'public', table: 'fichas', filter: `rut=eq.${props.rut}` },
      (p) => {
        if (!p.new?.datos) return
        meta.value = p.new
        aplicarRemoto(p.new.datos, p.new.actualizado_por !== props.email)
      })
    .on('presence', { event: 'sync' }, () => {
      otros.value = Object.keys(canal.presenceState()).filter((e) => e !== props.email)
    })
    .subscribe((s) => { if (s === 'SUBSCRIBED') canal.track({ t: Date.now() }) })
}

// Escribe siempre en MAYÚSCULAS (el correo en minúsculas) sin mover el cursor
function entrada(k, e) {
  const el = e.target
  const pos = el.selectionStart
  const v = normalizarValor(k, el.value)
  if (v !== el.value) {
    el.value = v
    try { if (pos != null) el.setSelectionRange(pos, pos) } catch { /* tipos sin selección (date) */ }
  }
  datos[k] = v
  cambio(k)
}

function cambio(k) {
  sucios.add(k)
  estado.value = 'pendiente'
  programar()
}
function programar() {
  clearTimeout(timer)
  timer = setTimeout(guardar, 700)
}

async function guardar() {
  if (enVuelo) { programar(); return }
  if (!sucios.size) { estado.value = 'guardado'; return }
  const claves = [...sucios]
  const parche = {}
  for (const k of claves) parche[k] = normalizarValor(k, datos[k]).slice(0, 500)
  claves.forEach((k) => sucios.delete(k))
  enVuelo = true
  estado.value = 'guardando'
  const { data, error } = await supabase.rpc('guardar_ficha', { p_rut: props.rut, p_cambios: parche })
  enVuelo = false
  if (error) {
    claves.forEach((k) => sucios.add(k))
    detalleError.value = `${error.message}${error.code ? ` (${error.code})` : ''}`
    estado.value = 'error'
    timer = setTimeout(guardar, 4000)
    return
  }
  if (!data) { // la ficha está en la papelera: no se edita
    claves.forEach((k) => sucios.add(k))
    detalleError.value = 'Esta ficha está en la papelera. Restáurala para poder editarla.'
    estado.value = 'error'
    return
  }
  existe.value = true
  meta.value = data
  aplicarRemoto(data.datos, false)
  estado.value = sucios.size ? 'pendiente' : 'guardado'
  if (sucios.size) programar()
}

function nuevoProceso() {
  if (!confirm(`¿Preparar la ficha para el proceso ${ANIO_MATRICULA}? Se pone la fecha de hoy y se vacían N° matrícula, curso y "atiende matrícula". El resto de los datos se conserva para que lo revisen.`)) return
  datos.fecha = new Date().toISOString().slice(0, 10)
  datos.curso_anterior = datos.curso_nuevo || datos.curso_anterior || ''
  datos.curso_nuevo = ''
  datos.n_matricula = ''
  datos.atiende = ''
  ;['fecha', 'curso_anterior', 'curso_nuevo', 'n_matricula', 'atiende'].forEach(cambio)
}

function antesDeCerrar(e) {
  if (sucios.size || estado.value === 'guardando') { guardar(); e.preventDefault(); e.returnValue = '' }
}

async function imprimir() {
  clearTimeout(timer)
  await guardar()
  window.print()
}

async function volver() {
  clearTimeout(timer)
  if (sucios.size) await guardar()
  emit('cerrar')
}

onMounted(() => { cargar(); window.addEventListener('beforeunload', antesDeCerrar) })
onUnmounted(() => {
  clearTimeout(timer)
  if (sucios.size && listo.value) guardar() // no perder cambios si se navega con el menú lateral
  window.removeEventListener('beforeunload', antesDeCerrar)
  if (canal) supabase.removeChannel(canal)
})

const resumen = computed(() => resumenEstado(datos))
const falta = computed(() => faltantes(datos))
const hoyISO = () => new Date().toISOString().slice(0, 10)
function cambioEstado() {
  datos.estado_fecha = hoyISO()
  cambio('estado'); cambio('estado_fecha')
}
async function restaurar() {
  const { data, error } = await supabase.rpc('restaurar_ficha', { p_rut: props.rut })
  if (error || !data) { detalleError.value = error ? `${error.message}${error.code ? ` (${error.code})` : ''}` : 'No se pudo restaurar'; return }
  detalleError.value = ''
  meta.value = data
}

const textoEstado = {
  cargando: 'Cargando…', guardado: '✓ Guardado', pendiente: 'Cambios sin guardar…',
  guardando: 'Guardando…', error: '⚠ Problema al guardar o conectar',
}
const fechaHora = (s) => (s ? new Date(s).toLocaleString('es-CL', { dateStyle: 'short', timeStyle: 'short' }) : '')
</script>

<template>
  <main class="hoja-wrap">
    <div class="herramientas no-print">
      <button class="btn sec" @click="volver">← Volver</button>
      <span class="estado" :class="estado">{{ textoEstado[estado] }}</span>
      <span v-if="otros.length" class="otros">👥 También aquí: {{ otros.join(', ') }}</span>
      <span class="grow"></span>
      <span v-if="meta.actualizado_en" class="muted">Última edición: {{ fechaHora(meta.actualizado_en) }} · {{ meta.actualizado_por }}</span>
      <button class="btn sec" :disabled="!!meta.eliminada_en" @click="nuevoProceso">Actualizar para {{ ANIO_MATRICULA }}</button>
      <button class="btn" @click="imprimir">🖨 Imprimir / PDF</button>
    </div>

    <div v-if="detalleError" class="caja-error no-print">
      <b>{{ listo ? 'No se pudo guardar.' : 'No se pudo abrir la ficha.' }}</b> Detalle técnico: <code>{{ detalleError }}</code>
      <button v-if="!listo" class="btn" @click="cargar">Reintentar</button>
    </div>
    <div v-if="meta.eliminada_en" class="caja-papelera no-print">
      🗑 <b>Esta ficha está en la papelera</b> (eliminada por {{ meta.eliminada_por }}) y no se puede editar.
      <button class="btn" @click="restaurar">Restaurar ficha</button>
    </div>

    <fieldset class="sin-borde" :disabled="!!meta.eliminada_en">
    <section v-if="listo" class="panel-estado no-print">
      <div class="estado-cab">
        <span class="badge" :class="claseEstado(datos.estado)">{{ datos.estado || 'Pendiente' }}</span>
        <strong>{{ resumen }}</strong>
      </div>
      <div class="grid">
        <label v-for="c in ESTADO_CAMPOS" :key="c.k" class="campo s4" :class="{ nuevo: remotoReciente[c.k] }">
          <span>{{ c.label }}</span>
          <select v-if="c.type === 'select'" v-model="datos[c.k]" @change="cambioEstado">
            <option v-for="o in c.opciones" :key="o" :value="o">{{ o }}</option>
          </select>
          <input v-else v-model="datos[c.k]" :type="c.type" maxlength="500" @input="entrada(c.k, $event)" />
        </label>
      </div>
      <p class="def-estado"><b>{{ datos.estado || 'Pendiente' }}:</b> {{ DEFINICIONES[datos.estado] || DEFINICIONES.Pendiente }}</p>
      <p v-if="falta.length && !['Retirado', 'Expulsado'].includes(datos.estado)" class="falta">
        ⚠ Datos que faltan: {{ falta.join(', ') }}. <span class="muted-i">(Este aviso no cambia el estado: el estado lo eliges tú.)</span>
      </p>
      <p v-else-if="(datos.estado || 'Pendiente') === 'Pendiente'" class="completo">
        ✓ Los datos mínimos están completos. La ficha sigue en <b>Pendiente</b> hasta que cambies el estado a <b>Matriculado</b>.
      </p>
    </section>

    <article v-if="listo" class="hoja">
      <header class="encabezado">
        <img src="/logo.png" alt="Escudo del liceo" class="logo-ficha" />
        <div><div class="liceo">LICEO INDUSTRIAL JUAN ANTONIO RÍOS · TALCAHUANO</div>
        <h1 class="titulo-ficha">FICHA DE MATRÍCULA {{ ANIO_MATRICULA }}</h1></div>
      </header>

      <div class="grid cab">
        <label v-for="c in CABECERA" :key="c.k" class="campo" :class="{ nuevo: remotoReciente[c.k] }">
          <span>{{ c.label }}</span>
          <input v-model="datos[c.k]" :type="c.type" maxlength="500" @input="entrada(c.k, $event)" />
        </label>
      </div>

      <section v-for="s in SECCIONES" :key="s.id">
        <h2>{{ s.titulo }}</h2>
        <div v-if="s.campos" class="grid">
          <label v-for="c in s.campos" :key="c.k" class="campo" :class="[`s${c.span}`, { nuevo: remotoReciente[c.k] }]">
            <span>{{ c.label }}</span>
            <select v-if="c.type === 'select'" v-model="datos[c.k]" @change="cambio(c.k)">
              <option value=""></option>
              <option v-for="o in c.opciones" :key="o" :value="o">{{ o }}</option>
            </select>
            <input v-else v-model="datos[c.k]" :type="c.type" maxlength="500" @input="entrada(c.k, $event)" />
          </label>
        </div>
        <div v-for="sub in s.subs" :key="sub.titulo" class="sub">
          <h3>{{ sub.titulo }}</h3>
          <div class="grid">
            <label v-for="c in sub.campos" :key="c.k" class="campo" :class="[`s${c.span}`, { nuevo: remotoReciente[c.k] }]">
              <span>{{ c.label }}</span>
              <input v-model="datos[c.k]" :type="c.type" maxlength="500" @input="entrada(c.k, $event)" />
            </label>
          </div>
        </div>
      </section>

      <p class="obs"><strong>OBSERVACIÓN:</strong> <em>Hemos recibido extracto de Reglamento de Convivencia Escolar y Reglamento de Evaluación. Se firma Consentimiento de uso de imágenes y Encuesta de Religión.</em></p>

      <div class="firmas">
        <div><div class="linea"></div>FIRMA APODERADO(A) TITULAR</div>
        <div><div class="linea"></div>FIRMA APODERADO(A) SUPLENTE</div>
        <div><div class="linea"></div>FIRMA ESTUDIANTE</div>
      </div>
      <div class="grid atiende">
        <label v-for="c in EXTRA" :key="c.k" class="campo s8" :class="{ nuevo: remotoReciente[c.k] }">
          <span>{{ c.label }}</span>
          <input v-model="datos[c.k]" maxlength="500" @input="entrada(c.k, $event)" />
        </label>
        <div class="campo s4"><span>Firma</span><div class="linea"></div></div>
      </div>
      <p class="rut-pie">RUT estudiante: {{ formatearRut(rut) }}</p>
    </article>
    </fieldset>
  </main>
</template>
