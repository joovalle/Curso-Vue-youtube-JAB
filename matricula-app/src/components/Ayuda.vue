<template>
  <main class="caja ancha texto-ayuda">
    <h2>Instructivo de uso</h2>

    <h3>Antes de empezar: el menú</h3>
    <p>A la izquierda está el menú (en el celular se abre con el botón de las tres rayas ☰ arriba a la izquierda):</p>
    <ul>
      <li><b>Fichas:</b> buscar o crear una ficha por RUT, con el estado de cada alumno.</li>
      <li><b>Base de datos:</b> todas las fichas en una tabla, con filtros por estado, papelera y descarga en Excel.</li>
      <li><b>Actividad:</b> quién editó, eliminó o restauró fichas, y cuándo.</li>
      <li><b>Instructivo:</b> esta guía.</li>
      <li><b>Modo oscuro / claro:</b> cambia los colores de la pantalla. Se recuerda en ese dispositivo y no afecta lo que se imprime.</li>
      <li><b>Salir:</b> cierra tu sesión. Úsalo siempre en computadores compartidos.</li>
    </ul>
    <p>La aplicación funciona igual en computador y en celular: en el celular la tabla de fichas muestra solo RUT, nombre y estado,
      y la tabla completa de Base de datos se desliza hacia los lados.</p>

    <h3>1. Abrir o crear una ficha</h3>
    <p>En <b>Fichas</b> escribe el RUT del estudiante (con o sin puntos) y pulsa <b>Abrir / Crear</b>.
      Si el RUT ya existe, la ficha aparece rellena. Si no existe, se crea en blanco al empezar a escribir.
      El sistema revisa el dígito verificador: si el RUT es inválido, avisa.</p>

    <h3>2. Llenar la ficha entre varias personas</h3>
    <p>Pueden abrir <b>la misma ficha al mismo tiempo</b>. Lo que escribe uno aparece en la pantalla de los demás en segundos
      (el campo se marca en amarillo un momento) y arriba se ve "También aquí: …".
      Cada persona solo modifica los campos que toca, así que no se pisan entre sí.
      <b>Evita que dos personas escriban en el mismo campo a la vez</b>: gana el último que guarde.</p>

    <h3>2b. Todo en mayúsculas</h3>
    <p>La ficha se escribe <b>siempre en MAYÚSCULAS</b>: aunque escribas en minúsculas, el sistema las convierte mientras tecleas
      (incluye tildes y la Ñ). Así todas las fichas quedan iguales y es más fácil buscarlas. La única excepción es el <b>correo electrónico</b>,
      que se guarda en minúsculas. Las fechas y las listas desplegables (especialidad, estado, PIE) no cambian.</p>

    <h3>3. Guardado automático</h3>
    <p>No hay botón guardar. Arriba verás <b>✓ Guardado</b> unos segundos después de escribir.
      Si ves <b>⚠ Error al guardar</b>, revisa tu conexión: el sistema reintenta solo. No cierres la pestaña hasta que diga Guardado.</p>

    <h3>4. Imprimir o sacar PDF</h3>
    <p>Pulsa <b>Imprimir / PDF</b>. Se abre la ventana de impresión con la ficha en una hoja carta/A4, con el escudo del liceo y las líneas de firma.
      Para PDF elige "Guardar como PDF" como impresora. Los botones y colores de pantalla no salen impresos.</p>

    <h3>5. Actualizar para el siguiente año</h3>
    <p>Busca el RUT y pulsa <b>Actualizar para 2027</b>. Se pone la fecha de hoy, el curso actual pasa a "Curso anterior" y se
      vacían N° matrícula, curso nuevo y "Atiende matrícula". Revisen y corrijan lo que haya cambiado (dirección, teléfonos, etc.) y vuelvan a imprimir.
      El año del título se cambia en el código (<code>src/campos.js</code>).</p>

    <h3>6. Estado del alumno: qué significa cada uno</h3>
    <p>Arriba de cada ficha hay un recuadro con el <b>estado actual</b> y una frase que lo resume, por ejemplo:
      <i>"JUAN PÉREZ está matriculado/a."</i> o <i>"JUANITA PILSEN se encuentra retirado/a con fecha 24 de febrero de 2027."</i></p>
    <table class="tabla tabla-estados">
      <thead><tr><th>Estado</th><th>Qué significa</th><th>Cuándo usarlo</th></tr></thead>
      <tbody>
        <tr><td><span class="badge e-pendiente">Pendiente</span></td>
          <td>La matrícula está <b>en proceso</b>: aún falta completar datos o entregar documentos. Es el estado de toda ficha nueva.</td>
          <td>Al crear la ficha, y mientras falte algo (datos, firmas, certificados).</td></tr>
        <tr><td><span class="badge e-matriculado">Matriculado</span></td>
          <td>La matrícula está <b>completa y confirmada</b> para el año.</td>
          <td>Cuando ya están todos los datos y la ficha quedó firmada.</td></tr>
        <tr><td><span class="badge e-retirado">Retirado</span></td>
          <td>El estudiante <b>dejó el establecimiento</b>.</td>
          <td>Al registrar un retiro o traslado. Anota la fecha y, si corresponde, el motivo.</td></tr>
        <tr><td><span class="badge e-expulsado">Expulsado</span></td>
          <td>La matrícula fue <b>cancelada por una medida disciplinaria</b>.</td>
          <td>Solo cuando corresponda formalmente. Anota la fecha y el motivo.</td></tr>
      </tbody>
    </table>
    <p><b>Importante: el estado no cambia solo.</b> Lo eliges tú en el recuadro. Que una ficha esté <i>Pendiente</i> no significa
      necesariamente que falten datos, y completar todos los datos <b>no la pasa sola a Matriculado</b>:</p>
    <ul>
      <li>Si faltan datos mínimos (nombre del estudiante, fecha de nacimiento, dirección, especialidad, curso, N° de matrícula, nombre, RUN y teléfono del apoderado titular, y una persona autorizada para retirar),
        el recuadro muestra un aviso amarillo <b>"⚠ Datos que faltan"</b> con la lista. Es solo un aviso.</li>
      <li>Si ya no falta nada y sigue en Pendiente, aparece un aviso verde <b>"✓ Los datos mínimos están completos"</b>. Entonces cambia el estado a <b>Matriculado</b>.</li>
    </ul>
    <p>Al cambiar el estado, la <b>fecha</b> se pone sola con el día de hoy; corrígela si el hecho ocurrió otro día. Usa "Observación / motivo" para anotar la razón.
      El estado también aparece en la lista de Fichas y en Base de datos, donde puedes filtrar por estado con los botones de colores.</p>

    <h3>7. Eliminar una ficha y la papelera</h3>
    <p>En <b>Base de datos</b>, el icono de papelera 🗑 al final de cada fila elimina la ficha. Se pide escribir <b>ELIMINAR</b> para confirmar.
      La ficha <b>no se destruye</b>: pasa a la <b>papelera</b> (botón "Ver papelera"), desde donde se puede <b>Restaurar</b> con todos sus datos.
      Mientras está en la papelera no se ve en el resto de la aplicación ni se puede editar. Quién eliminó o restauró queda registrado en <b>Actividad</b>.</p>
    <p>El borrado definitivo, sin vuelta atrás, solo lo hace el administrador desde Supabase.</p>

    <h3>8. Base de datos y respaldo</h3>
    <p>En <b>Base de datos</b> ves todas las fichas en una tabla con su <b>estado</b> (y la fecha, si está retirado o expulsado).
      Arriba hay botones de colores con el conteo por estado: púlsalos para filtrar (por ejemplo, ver solo los <b>Pendientes</b> y completarlos),
      y el cuadro de texto filtra por cualquier dato. Con <b>Descargar Excel</b> obtienes un archivo <b>.xlsx</b> con todas las columnas de la ficha (incluido el estado y su fecha), que respeta los filtros aplicados: por ejemplo, filtra por <i>Pendiente</i> y descarga solo esa lista.
      Haz un respaldo cada cierto tiempo, por ejemplo al terminar cada semana de matrículas.
      Guarda el archivo en un lugar privado: contiene datos de menores.</p>

    <h3>9. Actividad</h3>
    <p>Muestra quién modificó qué ficha y cuándo. Sirve para saber a quién consultar si algo cambió por error.
      Incluye ediciones, eliminaciones y restauraciones. El historial nunca se borra.</p>

    <h3>Fichas de prueba (datos ficticios)</h3>
    <p>Para practicar sin riesgo hay 5 fichas inventadas. Los nombres dicen "PRUEBA" y los datos no corresponden a personas reales:</p>
    <table class="tabla">
      <thead><tr><th>RUT</th><th>Estudiante</th><th>Curso</th></tr></thead>
      <tbody>
        <tr><td>11.111.111-1</td><td>Alumno Prueba Uno</td><td>1° Medio A · Matriculado</td></tr>
        <tr><td>22.222.222-2</td><td>Alumna Prueba Dos</td><td>1° Medio B · Matriculada</td></tr>
        <tr><td>33.333.333-3</td><td>Alumno Prueba Tres</td><td>2° Medio C · Retirado (24 de febrero de 2027)</td></tr>
        <tr><td>44.444.444-4</td><td>Alumna Prueba Cuatro</td><td>3° Medio A · Expulsada (10 de marzo de 2027)</td></tr>
        <tr><td>55.555.555-5</td><td>Alumno Prueba Cinco</td><td>4° Medio B · Pendiente (falta certificado)</td></tr>
      </tbody>
    </table>
    <p>Úsalas para ensayar la <b>edición simultánea</b>: dos personas abren el mismo RUT, una escribe en "Celular" y la otra en
      "Alergias". Ambas deben ver el cambio del otro en pocos segundos, y ninguno debe perder lo suyo.
      Prueba también <b>Imprimir / PDF</b>, el filtro de <b>Base de datos</b> y la descarga del Excel.</p>
    <p>Practica también <b>eliminar y restaurar</b> con ellas. <b>Antes de empezar el proceso real</b> hay que quitarlas del todo:
      el administrador ejecuta <code>supabase/borrar_prueba.sql</code> en el SQL Editor de Supabase. Las fichas reales no se ven afectadas.</p>

    <h3>10. Seguridad</h3>
    <ul>
      <li>No compartas tu contraseña ni la anotes en lugares visibles.</li>
      <li>Cierra sesión (<b>Salir</b>) si usas un computador que no es tuyo. La sesión también se cierra sola tras 30 min sin actividad.</li>
      <li>No envíes capturas de fichas por chats públicos ni correos sin cifrar.</li>
      <li>Si sospechas que alguien más conoce tu clave, avisa para cambiarla de inmediato.</li>
    </ul>

    <h3>Problemas frecuentes</h3>
    <ul>
      <li><b>"Error al guardar"</b>: verifica internet; si persiste, copia el mensaje que aparece y avisa al administrador.</li>
      <li><b>Un dato no se actualiza</b>: recarga la página (Ctrl + F5). Lo que ya dice "Guardado" no se pierde.</li>
      <li><b>Completé todos los datos y la ficha sigue "Pendiente"</b>: es normal. El estado lo cambias tú a mano a <b>Matriculado</b> en el recuadro de arriba (ver sección 6).</li>
      <li><b>"Esta ficha está en la papelera"</b>: alguien la eliminó. Pulsa <b>Restaurar ficha</b> (o ve a Base de datos → Ver papelera) para volver a editarla.</li>
      <li><b>No encuentro una ficha en la lista</b>: puede estar en la papelera, o el filtro de estado está activo; pulsa "Todos".</li>
      <li><b>"RUT inválido"</b>: revisa el dígito verificador (el último). Las K van en mayúscula o minúscula, da igual.</li>
    </ul>
  </main>
</template>
