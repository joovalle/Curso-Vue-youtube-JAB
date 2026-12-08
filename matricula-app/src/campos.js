// Definición de la ficha. Cambiar el año/curso aquí para el próximo proceso.
export const ANIO_MATRICULA = 2027
export const ANIO_ANTERIOR = 2026

const t = (k, label, extra = {}) => ({ k, label, type: 'text', ...extra })

const persona = (p, tit) => ({
  titulo: tit,
  campos: [
    t(`${p}_nombre`, 'Nombre completo', { span: 12 }),
    t(`${p}_run`, 'RUN', { span: 4 }),
    t(`${p}_telefono`, 'Teléfono', { span: 4, type: 'tel' }),
    t(`${p}_nivel`, 'Nivel educacional', { span: 4 }),
    t(`${p}_domicilio`, 'Domicilio', { span: 8 }),
    t(`${p}_comuna`, 'Comuna', { span: 4 }),
    t(`${p}_ocupacion`, 'Ocupación', { span: 12 }),
  ],
})

export const ESPECIALIDADES = ['Mec. Industrial', 'Mec. Automotriz', 'Electricidad']

export const SECCIONES = [
  {
    id: 'estudiante',
    titulo: '1. Datos del/la estudiante',
    campos: [
      t('nombre', 'Nombre del estudiante', { span: 12 }),
      t('fecha_nacimiento', 'Fecha de nacimiento', { span: 4, type: 'date' }),
      t('nacionalidad', 'Nacionalidad', { span: 4 }),
      t('direccion', 'Dirección', { span: 8 }),
      t('comuna', 'Comuna', { span: 4, def: 'TALCAHUANO' }),
      t('email', 'Email', { span: 4, type: 'email' }),
      t('telefono_fijo', 'Teléfono red fija', { span: 4, type: 'tel' }),
      t('celular', 'Celular estudiante', { span: 4, type: 'tel' }),
      t('etnia', 'Pertenece a alguna etnia (mapuche, aymara, rapanui, atacameña, quechua, colla, diaguita, kawashkar, yagán o chango). Si pertenece, indicar cuál', { span: 12 }),
      t('vive_con', 'Vive con', { span: 6 }),
      t('colegio_procedencia', 'Colegio de procedencia', { span: 6 }),
      { k: 'especialidad', label: 'Especialidad de interés', type: 'select', opciones: ESPECIALIDADES, span: 12 },
    ],
  },
  {
    id: 'padres',
    titulo: '2. Datos de los padres',
    subs: [persona('madre', 'Madre'), persona('padre', 'Padre')],
  },
  {
    id: 'apoderados',
    titulo: '3. Datos del apoderado',
    subs: [
      {
        titulo: 'Apoderado titular',
        campos: [
          t('apt_nombre', 'Nombre completo', { span: 12 }),
          t('apt_relacion', 'Relación con el estudiante', { span: 4 }),
          t('apt_run', 'RUN', { span: 4 }),
          t('apt_telefono', 'Teléfono', { span: 4, type: 'tel' }),
          t('apt_domicilio', 'Domicilio', { span: 8 }),
          t('apt_comuna', 'Comuna', { span: 4 }),
        ],
      },
      {
        titulo: 'Apoderado suplente',
        campos: [
          t('aps_nombre', 'Nombre completo', { span: 12 }),
          t('aps_relacion', 'Relación con el estudiante', { span: 4 }),
          t('aps_run', 'RUN', { span: 4 }),
          t('aps_telefono', 'Teléfono', { span: 4, type: 'tel' }),
          t('aps_domicilio', 'Domicilio', { span: 8 }),
          t('aps_comuna', 'Comuna', { span: 4 }),
        ],
      },
    ],
  },
  {
    id: 'retiro',
    titulo: '4. Personas autorizadas para retirar al estudiante en caso de emergencia',
    campos: [1, 2, 3].flatMap((n) => [
      t(`ret${n}_nombre`, `${n}. Nombre`, { span: 5 }),
      t(`ret${n}_relacion`, 'Relación con estudiante', { span: 3 }),
      t(`ret${n}_run`, 'RUN', { span: 2 }),
      t(`ret${n}_telefono`, 'Teléfono', { span: 2, type: 'tel' }),
    ]),
  },
  {
    id: 'antecedentes',
    titulo: '5. Antecedentes generales',
    campos: [
      t('diagnostico', 'Diagnóstico médico', { span: 12 }),
      t('alergias', 'Alergias', { span: 6 }),
      t('cesfam', 'CESFAM', { span: 6 }),
      t('programa_red', 'Pertenece a algún programa de intervención de la red infancia', { span: 12 }),
      { k: 'pie', label: 'Programa de Integración Escolar (atención prof. diferencial, psicólogo o fonoaudiólogo)', type: 'select', opciones: ['SI', 'NO'], span: 12 },
    ],
  },
]

export const ESTADO_CAMPOS = [
  { k: 'estado', label: 'Estado', type: 'select', opciones: ['Pendiente', 'Matriculado', 'Retirado', 'Expulsado'], def: 'Pendiente' },
  t('estado_fecha', 'Fecha del estado', { type: 'date' }),
  t('estado_obs', 'Observación / motivo'),
]

export const CABECERA = [
  t('fecha', 'Fecha', { type: 'date' }),
  t('n_matricula', 'N° matrícula'),
  t('curso_anterior', `Curso ${ANIO_ANTERIOR}`),
  t('curso_nuevo', `Curso ${ANIO_MATRICULA}`),
]
export const EXTRA = [t('atiende', 'Atiende matrícula', { span: 12 })]

export function todosLosCampos() {
  const out = [...CABECERA, ...EXTRA, ...ESTADO_CAMPOS]
  for (const s of SECCIONES) {
    if (s.campos) out.push(...s.campos)
    for (const sub of s.subs ?? []) out.push(...sub.campos)
  }
  return out
}

export const CLAVES = new Set(todosLosCampos().map((c) => c.k))
const TIPOS = Object.fromEntries(todosLosCampos().map((c) => [c.k, c.type]))

// Texto y teléfonos en MAYÚSCULAS; el correo en minúsculas; fechas y listas sin tocar
export function normalizarValor(k, v) {
  const s = String(v ?? '')
  const t = TIPOS[k]
  if (t === 'text' || t === 'tel') return s.toLocaleUpperCase('es-CL')
  if (t === 'email') return s.toLowerCase()
  return s
}

export function valoresIniciales() {
  const d = {}
  for (const c of todosLosCampos()) if (c.def) d[c.k] = c.def
  d.fecha = new Date().toISOString().slice(0, 10)
  return d
}

// Descarta cualquier clave que no pertenezca a la ficha y fuerza strings cortos
export function sanear(obj) {
  const out = {}
  for (const [k, v] of Object.entries(obj ?? {})) {
    if (CLAVES.has(k)) out[k] = normalizarValor(k, v).slice(0, 500)
  }
  return out
}
