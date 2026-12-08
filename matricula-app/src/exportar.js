// Exportación a Excel (.xlsx). La librería se carga solo al descargar.
// Se usa la variante sin Web Workers para no tener que aflojar la política de seguridad (CSP).

// Arma las filas para la hoja: encabezado destacado + datos como TEXTO
// (como texto, Excel nunca interpreta "=..." como fórmula)
export function construirHoja(cabeceras, filas) {
  const cab = cabeceras.map((h) => ({
    value: String(h), type: String, fontWeight: 'bold', textColor: '#FFFFFF', backgroundColor: '#1B3A7A', wrap: true, alignVertical: 'center',
  }))
  const cuerpo = filas.map((f) => f.map((v) => {
    const s = String(v ?? '')
    return s === '' ? null : { value: s, type: String }
  }))
  const columns = cabeceras.map((h, i) => {
    const largo = Math.max(String(h).length * 0.7, ...filas.map((f) => String(f[i] ?? '').length))
    return { width: Math.min(45, Math.max(10, Math.ceil(largo) + 2)) }
  })
  return { data: [cab, ...cuerpo], columns }
}

export async function generarExcel({ hoja, cabeceras, filas }) {
  const { default: writeExcelFile } = await import('write-excel-file/universal-single-thread')
  const { data, columns } = construirHoja(cabeceras, filas)
  return writeExcelFile(data, { sheet: hoja, columns, stickyRowsCount: 1 }).toBlob()
}

export async function descargarExcel(opciones, nombreArchivo) {
  const blob = await generarExcel(opciones)
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = nombreArchivo
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 1000)
}
