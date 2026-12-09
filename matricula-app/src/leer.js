// Lee todas las filas de una consulta de Supabase (el servidor entrega máx. 1000 por vez).
// fabrica(desde, hasta) debe devolver la consulta con .range(desde, hasta) ya aplicado.
export async function leerTodo(fabrica) {
  const out = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await fabrica(desde, desde + 999)
    if (error) throw error
    out.push(...data)
    if (data.length < 1000) break
  }
  return out
}
export const textoError = (e) => `${e?.message ?? e}${e?.code ? ` (${e.code})` : ''}`
