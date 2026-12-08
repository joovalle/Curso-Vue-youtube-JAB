
export const ESTADOS = ['Pendiente', 'Matriculado', 'Retirado', 'Expulsado']

// Datos mínimos para considerar completa una matrícula (con nombres claros para el aviso)
export const REQUERIDOS = {
  nombre: 'Nombre del estudiante',
  fecha_nacimiento: 'Fecha de nacimiento',
  direccion: 'Dirección',
  especialidad: 'Especialidad de interés',
  curso_nuevo: 'Curso del nuevo año',
  n_matricula: 'N° de matrícula',
  apt_nombre: 'Nombre del apoderado titular',
  apt_run: 'RUN del apoderado titular',
  apt_telefono: 'Teléfono del apoderado titular',
  ret1_nombre: 'Persona autorizada para retirar (1.)',
}

export const DEFINICIONES = {
  Pendiente: 'Matrícula en proceso: aún falta completar datos o documentos. No cambia sola: cámbiala a Matriculado cuando esté lista.',
  Matriculado: 'Matrícula completa y confirmada para el año.',
  Retirado: 'El estudiante dejó el establecimiento. Indica la fecha del retiro.',
  Expulsado: 'Matrícula cancelada por medida disciplinaria. Indica la fecha y el motivo.',
}

export const claseEstado = (e) => `e-${String(e || 'Pendiente').toLowerCase()}`

export function fechaLarga(iso) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso || '')
  if (!m) return ''
  return new Date(+m[1], +m[2] - 1, +m[3]).toLocaleDateString('es-CL', { day: 'numeric', month: 'long', year: 'numeric' })
}

export function faltantes(d) {
  return Object.entries(REQUERIDOS).filter(([k]) => !String(d?.[k] ?? '').trim()).map(([, etiqueta]) => etiqueta)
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
