// Lógica del módulo Asistencia y Calificaciones (sin dependencias de pantalla: se puede probar sola)
import { normalizarRut } from './rut.js'

export const LIMITE_CURSO = 40          // debe coincidir con limite_estudiantes_curso() en la base
export const ESCALA = { min: 1.0, max: 7.0, aprueba: 4.0 }
export const ASISTENCIA_MINIMA = 85     // % exigido para promoción (referencia para el semáforo)

export const OPCIONES_ASISTENCIA = [
  { k: 'P', t: 'Presente', corto: 'P', clase: 'as-p' },
  { k: 'A', t: 'Ausente', corto: 'A', clase: 'as-a' },
  { k: 'J', t: 'Justificado', corto: 'J', clase: 'as-j' },
  { k: 'T', t: 'Atraso', corto: 'T', clase: 'as-t' },
]

// Fecha de hoy en Chile (YYYY-MM-DD), sin depender de la hora del servidor o del equipo
export function hoyISO(d = new Date()) {
  return d.toLocaleDateString('en-CA', { timeZone: 'America/Santiago' })
}
export function sumarDias(iso, n) {
  const [y, m, d] = iso.split('-').map(Number)
  const f = new Date(Date.UTC(y, m - 1, d + n))
  return f.toISOString().slice(0, 10)
}
export function diaSemana(iso) {
  const [y, m, d] = iso.split('-').map(Number)
  return new Date(Date.UTC(y, m - 1, d)).getUTCDay() // 0 = domingo
}
export function fechaLegible(iso) {
  const [y, m, d] = iso.split('-').map(Number)
  return new Date(y, m - 1, d).toLocaleDateString('es-CL', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })
}
// Año escolar sugerido: desde noviembre ya se prepara el año siguiente
export function anioPorDefecto(d = new Date()) {
  return d.getMonth() >= 10 ? d.getFullYear() + 1 : d.getFullYear()
}

export const normalizarNombreCurso = (s) => String(s ?? '').trim().replace(/\s+/g, ' ').toLocaleUpperCase('es-CL')
export const nombreCursoValido = (s) => /^[0-9A-ZÑ°º -]{1,12}$/.test(normalizarNombreCurso(s)) && normalizarNombreCurso(s).length > 0

// ---- Notas (1.0 a 7.0, un decimal) ----
// Acepta "5,5", "5.5", "5" y la forma rápida "55" (= 5.5). Vacío = sin nota (null). Inválido = undefined.
export function parseNota(texto) {
  const s = String(texto ?? '').trim().replace(',', '.')
  if (s === '') return null
  let n
  if (/^\d{2}$/.test(s)) n = Number(s) / 10
  else if (/^\d(\.\d{1,2})?$/.test(s)) n = Number(s)
  else return undefined
  n = Math.round(n * 10) / 10
  return n >= ESCALA.min && n <= ESCALA.max ? n : undefined
}
export const formatearNota = (n) => (n == null ? '' : Number(n).toFixed(1))
export const esNotaBaja = (n) => n != null && n < ESCALA.aprueba

// Promedio simple, con un decimal (0,05 sube). Se calcula en décimas enteras para evitar errores de coma flotante.
export function promedio(valores) {
  const v = valores.filter((x) => x != null && x !== '').map((x) => Math.round(Number(x) * 10))
  if (!v.length) return null
  const media = v.reduce((a, b) => a + b, 0) / v.length
  return Math.round(media + 1e-9) / 10
}

// ---- Asistencia ----
export function resumenAsistencia(estados) {
  const c = { P: 0, A: 0, J: 0, T: 0 }
  for (const e of estados) if (e in c) c[e]++
  const dias = c.P + c.A + c.J + c.T
  const presentes = c.P + c.T
  return { ...c, dias, presentes, pct: dias ? Math.round((presentes / dias) * 1000) / 10 : null }
}

// ---- Lista pegada desde Excel: "RUT <tab> Nombre" por línea ----
// Devuelve { validos: [{rut, nombre}], errores: [{linea, texto, motivo}] }
export function parsearLista(texto) {
  const validos = [], errores = [], vistos = new Set()
  String(texto ?? '').split(/\r?\n/).forEach((crudo, i) => {
    const linea = crudo.trim()
    if (!linea) return
    const partes = linea.split(/\t|;|\s{2,}/).map((p) => p.trim()).filter(Boolean)
    let rutTxt, nombre
    if (partes.length >= 2) { rutTxt = partes[0]; nombre = partes.slice(1).join(' ') }
    else { const m = /^(\S+)\s+(.+)$/.exec(linea); if (m) { rutTxt = m[1]; nombre = m[2] } else { rutTxt = linea; nombre = '' } }
    const rut = normalizarRut(rutTxt)
    if (!rut) return errores.push({ linea: i + 1, texto: linea, motivo: 'RUT inválido' })
    nombre = nombre.replace(/\s+/g, ' ').trim().toLocaleUpperCase('es-CL')
    if (!nombre) return errores.push({ linea: i + 1, texto: linea, motivo: 'falta el nombre' })
    if (nombre.length > 120) return errores.push({ linea: i + 1, texto: linea, motivo: 'nombre demasiado largo' })
    if (vistos.has(rut)) return errores.push({ linea: i + 1, texto: linea, motivo: 'RUT repetido en la lista' })
    vistos.add(rut)
    validos.push({ rut, nombre })
  })
  return { validos, errores }
}

// Orden alfabético en español (Ñ después de N, ignora tildes)
export const porNombre = (a, b) => a.nombre.localeCompare(b.nombre, 'es-CL')
