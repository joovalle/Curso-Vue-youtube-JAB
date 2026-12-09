import test from 'node:test'
import assert from 'node:assert/strict'
import { parseNota, promedio, formatearNota, resumenAsistencia, parsearLista, hoyISO, sumarDias, diaSemana, anioPorDefecto, nombreCursoValido, normalizarNombreCurso, esNotaBaja } from '../src/cursos.js'

test('notas: acepta coma, punto y forma rápida; rechaza fuera de 1.0–7.0', () => {
  assert.equal(parseNota('5,5'), 5.5)
  assert.equal(parseNota('5.5'), 5.5)
  assert.equal(parseNota('6'), 6)
  assert.equal(parseNota('55'), 5.5)
  assert.equal(parseNota('70'), 7)
  assert.equal(parseNota('10'), 1)
  assert.equal(parseNota(' '), null)
  assert.equal(parseNota(''), null)
  for (const mal of ['0', '0.9', '7.1', '71', '99', '8', 'abc', '5..5', '5,55,5', '-3', '1e1']) assert.equal(parseNota(mal), undefined, mal)
  assert.equal(parseNota('5,25'), 5.3)   // se redondea a un decimal
})

test('notas: formato y alerta de nota baja', () => {
  assert.equal(formatearNota(6), '6.0')
  assert.equal(formatearNota(null), '')
  assert.ok(esNotaBaja(3.9)); assert.ok(!esNotaBaja(4.0)); assert.ok(!esNotaBaja(null))
})

test('promedio simple con un decimal, sin errores de coma flotante', () => {
  assert.equal(promedio([5.0, 6.0]), 5.5)
  assert.equal(promedio([4.0, 4.0, 5.0]), 4.3)      // 4,333 → 4,3
  assert.equal(promedio([5.5, 5.0]), 5.3)           // 5,25 → 5,3 (sube el 0,05)
  assert.equal(promedio([6.1, 6.2]), 6.2)           // 6,15 → 6,2
  assert.equal(promedio([null, 7.0, '']), 7)
  assert.equal(promedio([]), null)
  assert.equal(promedio([null, null]), null)
})

test('asistencia: porcentaje cuenta presentes + atrasos; justificadas no suman', () => {
  const r = resumenAsistencia(['P', 'P', 'T', 'A', 'J', null, undefined])
  assert.deepEqual([r.P, r.A, r.J, r.T, r.dias, r.presentes], [2, 1, 1, 1, 5, 3])
  assert.equal(r.pct, 60)
  assert.equal(resumenAsistencia([]).pct, null)
  assert.equal(resumenAsistencia(['P', 'P', 'A']).pct, 66.7)
})

test('lista pegada desde Excel: RUT + nombre, con errores claros', () => {
  const txt = [
    '12.345.678-5\tJuan Pérez Soto',
    '  9.876.543-3 ;  maría ñandú  ',
    '11111111-1   Pedro  Pablo',
    '12.345.678-5\tRepetido',
    '12.345.678-9\tDígito malo',
    '15.000.000-K',
    '',
    'solo texto',
  ].join('\n')
  const { validos, errores } = parsearLista(txt)
  assert.deepEqual(validos.map((v) => v.rut), ['12345678-5', '9876543-3', '11111111-1'])
  assert.deepEqual(validos.map((v) => v.nombre), ['JUAN PÉREZ SOTO', 'MARÍA ÑANDÚ', 'PEDRO PABLO'])
  assert.deepEqual(errores.map((e) => e.motivo), ['RUT repetido en la lista', 'RUT inválido', 'RUT inválido', 'RUT inválido'])
})

test('fechas en horario de Chile', () => {
  assert.equal(hoyISO(new Date('2026-12-10T01:30:00Z')), '2026-12-09')  // todavía es 9 en Chile
  assert.equal(hoyISO(new Date('2026-12-10T12:00:00Z')), '2026-12-10')
  assert.equal(sumarDias('2026-12-31', 1), '2027-01-01')
  assert.equal(sumarDias('2027-03-01', -1), '2027-02-28')
  assert.equal(diaSemana('2026-12-09'), 3)  // miércoles
  assert.equal(anioPorDefecto(new Date(2026, 11, 9)), 2027)
  assert.equal(anioPorDefecto(new Date(2027, 4, 9)), 2027)
})

test('nombre de curso', () => {
  assert.equal(normalizarNombreCurso('  1a '), '1A')
  assert.ok(nombreCursoValido('1a')); assert.ok(nombreCursoValido('2° B')); assert.ok(nombreCursoValido('4D-EL'))
  assert.ok(!nombreCursoValido('')); assert.ok(!nombreCursoValido('curso demasiado largo')); assert.ok(!nombreCursoValido('1A;DROP'))
})
