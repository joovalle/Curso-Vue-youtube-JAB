import { todosLosCampos } from './campos.js'

export const ESTADOS = ['Pendiente', 'Matriculado', 'Retirado', 'Expulsado']

// Datos mínimos para considerar completa una matrícula
export const REQUERIDOS = [
  'nombre', 'fecha_nacimiento', 'direccion', 'especialidad', 'curso_nuevo', 'n_matricula',
  'apt_nombre', 'apt_run', 'apt_telefono', 'ret1_nombre',
]

export const claseEstado = (e) => `e-${String(e || 'Pendiente').toLowerCase()}`

export function fechaLarga(iso) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso || '')
  if (!m) return ''
  return new Date(+m[1], +m[2] - 1, +m[3]).toLocaleDateString('es-CL', { day: 'numeric', month: 'long', year: 'numeric' })
}

export function faltantes(d) {
  const etiqueta = Object.fromEntries(todosLosCampos().map((c) => [c.k, c.label]))
  return REQUERIDOS.filter((k) => !String(d?.[k] ?? '').trim()).map((k) => etiqueta[k] ?? k)
}

// Frase que resume el estado actual del alumno
export function resumenEstado(d) {
  const nombre = String(d?.nombre ?? '').trim() || 'El/la estudiante'
  const estado = ESTADOS.includes(d?.estado) ? d.estado : 'Pendiente'
  const f = fechaLarga(d?.estado_fecha)
  const desde = f ? ` desde el ${f}` : ''
  const con = f ? ` con fecha ${f}` : ''
  let t
  if (estado === 'Matriculado') t = `${nombre} está matriculado/a${desde}.`
  else if (estado === 'Retirado') t = `${nombre} se encuentra retirado/a${con}.`
  else if (estado === 'Expulsado') t = `${nombre} fue expulsado/a${con}.`
  else {
    const falta = faltantes(d)
    t = `${nombre} tiene la matrícula pendiente` + (falta.length ? `: falta ${falta.join(', ')}.` : '.')
  }
  const obs = String(d?.estado_obs ?? '').trim()
  return obs ? `${t} Motivo/obs.: ${obs}` : t
}
