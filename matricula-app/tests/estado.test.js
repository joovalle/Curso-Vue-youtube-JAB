import test from 'node:test'
import assert from 'node:assert/strict'
import { resumenEstado, faltantes, fechaLarga } from '../src/estado.js'
import { sanear, valoresIniciales } from '../src/campos.js'

test('fecha larga en español', () => {
  assert.equal(fechaLarga('2027-02-24'), '24 de febrero de 2027')
  assert.equal(fechaLarga(''), '')
})
test('matriculado', () => {
  assert.equal(resumenEstado({ nombre: 'Juan Pérez', estado: 'Matriculado' }), 'Juan Pérez está matriculado/a.')
})
test('retirado con fecha', () => {
  assert.equal(resumenEstado({ nombre: 'Juanita Pilsen', estado: 'Retirado', estado_fecha: '2027-02-24' }),
    'Juanita Pilsen se encuentra retirado/a con fecha 24 de febrero de 2027.')
})
test('expulsado con motivo', () => {
  const t = resumenEstado({ nombre: 'X', estado: 'Expulsado', estado_fecha: '2027-03-10', estado_obs: 'Falta grave' })
  assert.match(t, /fue expulsado\/a con fecha 10 de marzo de 2027\./)
  assert.match(t, /Falta grave/)
})
test('pendiente enumera lo que falta', () => {
  const t = resumenEstado({ nombre: 'Ana', estado: 'Pendiente' })
  assert.match(t, /matrícula pendiente: falta/)
  assert.ok(faltantes({}).length > 5)
})
test('el aviso de faltantes nombra de quién es cada dato', () => {
  const f = faltantes({ nombre: 'Ana' })
  assert.ok(f.includes('Nombre del apoderado titular'))
  assert.ok(f.includes('RUN del apoderado titular'))
  assert.ok(!f.includes('Nombre del estudiante'))
  assert.deepEqual(faltantes({ nombre: 'a', fecha_nacimiento: 'a', direccion: 'a', especialidad: 'a', curso_nuevo: 'a', n_matricula: 'a', apt_nombre: 'a', apt_run: 'a', apt_telefono: 'a', ret1_nombre: 'a' }), [])
})
test('sin estado se considera pendiente y es el valor por defecto', () => {
  assert.match(resumenEstado({ nombre: 'Ana' }), /pendiente/)
  assert.equal(valoresIniciales().estado, 'Pendiente')
})
test('sanear conserva los campos de estado y descarta lo desconocido', () => {
  const r = sanear({ estado: 'Retirado', estado_fecha: '2027-02-24', hack: 'x' })
  assert.deepEqual(r, { estado: 'Retirado', estado_fecha: '2027-02-24' })
})
