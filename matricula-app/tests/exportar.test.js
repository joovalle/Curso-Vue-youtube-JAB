import test from 'node:test'
import assert from 'node:assert/strict'
import { generarExcel, construirHoja } from '../src/exportar.js'
import { normalizarValor } from '../src/campos.js'

test('mayúsculas en texto, minúsculas en correo, fechas y listas intactas', () => {
  assert.equal(normalizarValor('nombre', 'juan pérez ñandú'), 'JUAN PÉREZ ÑANDÚ')
  assert.equal(normalizarValor('celular', '+56 9 abc'), '+56 9 ABC')
  assert.equal(normalizarValor('email', 'Juan@Correo.CL'), 'juan@correo.cl')
  assert.equal(normalizarValor('fecha', '2026-12-08'), '2026-12-08')
  assert.equal(normalizarValor('estado', 'Matriculado'), 'Matriculado')
})
test('el Excel se genera como archivo zip válido (.xlsx) y trata "=..." como texto', async () => {
  const blob = await generarExcel({ hoja: 'Fichas', cabeceras: ['RUT', 'Nombre'], filas: [['11.111.111-1', '=1+1'], ['22.222.222-2', '']] })
  const bytes = new Uint8Array(await blob.arrayBuffer())
  assert.equal(String.fromCharCode(bytes[0], bytes[1]), 'PK')
  assert.ok(bytes.length > 1000)
  const { data } = construirHoja(['A'], [['=1+1']])
  assert.equal(data[1][0].type, String)
})

test('Excel: los números van como números (con formato) y el texto sigue siendo texto', () => {
  const { data } = construirHoja(['N°', 'Nota', 'Nombre'], [[1, { numero: 5.5, formato: '0.0' }, '=2+2'], ['', '', 'x']])
  assert.equal(data[1][0].type, Number); assert.equal(data[1][0].value, 1)
  assert.equal(data[1][1].type, Number); assert.equal(data[1][1].value, 5.5); assert.equal(data[1][1].format, '0.0')
  assert.equal(data[1][2].type, String)
  assert.equal(data[2][0], null)
})
