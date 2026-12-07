import test from 'node:test'
import assert from 'node:assert/strict'
import { normalizarRut, formatearRut, dv } from '../src/rut.js'

test('normaliza RUT válidos', () => {
  assert.equal(normalizarRut('12.345.678-5'), '12345678-5')
  assert.equal(normalizarRut('123456785'), '12345678-5')
  assert.equal(normalizarRut('11.111.111-1'), '11111111-1')
})
test('dígito K', () => {
  const cuerpo = '14000000'
  const d = dv(cuerpo)
  assert.equal(normalizarRut(cuerpo + d.toLowerCase()), `${cuerpo}-${d}`)
})
test('rechaza dígito verificador incorrecto', () => {
  assert.equal(normalizarRut('12.345.678-9'), null)
  assert.equal(normalizarRut('abc'), null)
  assert.equal(normalizarRut(''), null)
})
test('formatea', () => {
  assert.equal(formatearRut('123456785'), '12.345.678-5')
})
