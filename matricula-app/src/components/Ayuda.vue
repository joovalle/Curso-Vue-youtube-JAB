<template>
  <main class="caja ancha texto-ayuda">
    <h2>Instructivo de uso</h2>

    <h3>1. Abrir o crear una ficha</h3>
    <p>En <b>Fichas</b> escribe el RUT del estudiante (con o sin puntos) y pulsa <b>Abrir / Crear</b>.
      Si el RUT ya existe, la ficha aparece rellena. Si no existe, se crea en blanco al empezar a escribir.
      El sistema revisa el dígito verificador: si el RUT es inválido, avisa.</p>

    <h3>2. Llenar la ficha entre varias personas</h3>
    <p>Pueden abrir <b>la misma ficha al mismo tiempo</b>. Lo que escribe uno aparece en la pantalla de los demás en segundos
      (el campo se marca en amarillo un momento) y arriba se ve "También aquí: …".
      Cada persona solo modifica los campos que toca, así que no se pisan entre sí.
      <b>Evita que dos personas escriban en el mismo campo a la vez</b>: gana el último que guarde.</p>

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

    <h3>6. Base de datos y respaldo</h3>
    <p>En <b>Base de datos</b> ves todas las fichas en una tabla, puedes filtrar y <b>descargar un CSV</b> (se abre en Excel).
      Haz un respaldo cada cierto tiempo, por ejemplo al terminar cada semana de matrículas.
      Guarda el archivo en un lugar privado: contiene datos de menores.</p>

    <h3>7. Actividad</h3>
    <p>Muestra quién modificó qué ficha y cuándo. Sirve para saber a quién consultar si algo cambió por error.
      Nada se borra: cada cambio queda registrado.</p>

    <h3>8. Seguridad</h3>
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
      <li><b>"RUT inválido"</b>: revisa el dígito verificador (el último). Las K van en mayúscula o minúscula, da igual.</li>
    </ul>
  </main>
</template>
