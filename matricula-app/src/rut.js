// Utilidades de RUT chileno
export function limpiarRut(v) {
  return String(v ?? '').replace(/[^0-9kK]/g, '').toUpperCase()
}

export function dv(cuerpo) {
  let suma = 0, mul = 2
  for (let i = cuerpo.length - 1; i >= 0; i--) {
    suma += Number(cuerpo[i]) * mul
    mul = mul === 7 ? 2 : mul + 1
  }
  const r = 11 - (suma % 11)
  return r === 11 ? '0' : r === 10 ? 'K' : String(r)
}

// Devuelve "12345678-5" o null si es inválido
export function normalizarRut(v) {
  const l = limpiarRut(v)
  if (l.length < 8 || l.length > 9) return null
  const cuerpo = l.slice(0, -1), d = l.slice(-1)
  if (!/^\d+$/.test(cuerpo)) return null
  return dv(cuerpo) === d ? `${Number(cuerpo)}-${d}` : null
}

export function formatearRut(v) {
  const n = normalizarRut(v)
  if (!n) return String(v ?? '')
  const [c, d] = n.split('-')
  return c.replace(/\B(?=(\d{3})+(?!\d))/g, '.') + '-' + d
}
