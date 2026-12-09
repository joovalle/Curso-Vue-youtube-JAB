<script setup>
import { ref } from 'vue'
import { supabase } from '../supabase'
import { ANIO_MATRICULA } from '../campos'

defineProps({ sinAcceso: Boolean })
const emit = defineEmits(['entro'])
const email = ref('')
const clave = ref('')
const error = ref('')
const cargando = ref(false)
const ver = ref(false)
let fallos = 0
let bloqueadoHasta = 0

async function entrar() {
  error.value = ''
  if (Date.now() < bloqueadoHasta) {
    error.value = 'Demasiados intentos. Espera unos segundos.'
    return
  }
  cargando.value = true
  const { data, error: e } = await supabase.auth.signInWithPassword({
    email: email.value.trim().toLowerCase(),
    password: clave.value,
  })
  cargando.value = false
  if (e) {
    fallos++
    if (fallos >= 5) { bloqueadoHasta = Date.now() + 30000; fallos = 0 }
    const msg = String(e.message || '').toLowerCase()
    if (msg.includes('not confirmed')) {
      error.value = 'Tu cuenta aún no está confirmada. Pide que la confirmen en Supabase (Authentication > Users).'
    } else if (e.status === 400 && msg.includes('invalid login')) {
      error.value = 'Correo o contraseña incorrectos.' // genérico a propósito
    } else {
      error.value = `No se pudo conectar con el servidor de acceso (${e.status ?? 'red'}). Revisa la configuración de Supabase en Vercel.`
    }
    return
  }
  clave.value = ''
  emit('entro', data.session)
}
</script>

<template>
  <div class="pantalla">
    <div class="tarjeta">
      <aside class="marca">
        <img src="/logo.png" alt="Escudo Liceo Industrial Juan Antonio Ríos" class="escudo" />
        <h2>Liceo Industrial<br />Juan Antonio Ríos</h2>
        <p class="lugar">Talcahuano</p>
        <span class="sello">Matrícula {{ ANIO_MATRICULA }}</span>
      </aside>

      <form class="panel" @submit.prevent="entrar" autocomplete="on">
        <h1>Bienvenido/a</h1>
        <p class="sub">Ingresa con tu cuenta del equipo de matrícula.</p>

        <p v-if="sinAcceso" class="alerta">Tu cuenta no tiene permiso para usar esta aplicación.</p>

        <label class="campo-login">
          <span>Correo electrónico</span>
          <input v-model="email" type="email" autocomplete="username" placeholder="nombre@correo.cl" required />
        </label>

        <label class="campo-login">
          <span>Contraseña</span>
          <div class="con-ojo">
            <input v-model="clave" :type="ver ? 'text' : 'password'" autocomplete="current-password" placeholder="••••••••" required />
            <button type="button" class="ojo" @click="ver = !ver" :aria-label="ver ? 'Ocultar contraseña' : 'Mostrar contraseña'">
              {{ ver ? 'Ocultar' : 'Mostrar' }}
            </button>
          </div>
        </label>

        <p v-if="error" class="alerta" role="alert">{{ error }}</p>

        <button class="entrar" :disabled="cargando">{{ cargando ? 'Ingresando…' : 'Ingresar' }}</button>
        <p class="pie">🔒 Acceso restringido. Los datos de estudiantes son confidenciales.</p>
      </form>
    </div>
  </div>
</template>

<style scoped>
.pantalla { color-scheme:light; min-height:100vh; display:grid; place-items:center; padding:1rem;
  background: radial-gradient(circle at 15% 10%, #2b4f9e 0, transparent 45%), radial-gradient(circle at 90% 90%, #e8a31733 0, transparent 40%), linear-gradient(135deg,#0f2350,#1b3a7a 60%,#274a94); }
.tarjeta { width:min(880px,100%); display:grid; grid-template-columns:1fr 1.1fr; background:#fff; border-radius:20px; overflow:hidden; box-shadow:0 30px 70px #0008; }
.marca { background:linear-gradient(160deg,#16306b,#0f2350); color:#fff; padding:2.5rem 2rem; display:flex; flex-direction:column; align-items:center; justify-content:center; text-align:center; gap:.6rem; position:relative; overflow:hidden; }
.marca::after { content:""; position:absolute; inset:auto -40px -40px auto; width:180px; height:180px; border-radius:50%; background:#e8a31722; }
.escudo { width:150px; background:#fff; padding:14px; border-radius:24px; box-shadow:0 12px 30px #0006, 0 0 0 4px #e8a31788; }
.marca h2 { color:#fff; margin:.6rem 0 0; font-size:1.3rem; line-height:1.25; letter-spacing:.02em }
.lugar { margin:0; color:#e8a317; font-weight:700; letter-spacing:.25em; text-transform:uppercase; font-size:.8rem }
.sello { margin-top:.8rem; background:#e8a317; color:#1a1a1a; font-weight:700; font-size:.8rem; padding:.3rem .9rem; border-radius:99px }
.panel { padding:2.5rem 2.2rem; display:flex; flex-direction:column; gap:1rem; justify-content:center }
h1 { margin:0; font-size:1.7rem; color:#0f2350 }
.sub { margin:0 0 .4rem; color:#6b7280 }
.campo-login { gap:.35rem; font-size:.85rem; font-weight:600; color:#334155 }
.sub, .pie { -webkit-text-fill-color:currentColor }
.campo-login input { padding:.75rem .9rem; border:1.5px solid #cbd5e1; border-radius:10px; font-size:1rem; background:#f8fafc; color:#0f172a; -webkit-text-fill-color:#0f172a; caret-color:#1b3a7a; transition:.15s; color-scheme:light }
.campo-login input::placeholder { color:#94a3b8; -webkit-text-fill-color:#94a3b8; opacity:1 }
.campo-login input:-webkit-autofill, .campo-login input:-webkit-autofill:focus { -webkit-text-fill-color:#0f172a; box-shadow:0 0 0 1000px #f8fafc inset; caret-color:#0f172a }
.campo-login input:focus { outline:none; border-color:#1b3a7a; background:#fff; box-shadow:0 0 0 4px #1b3a7a22 }
.con-ojo { position:relative } .con-ojo input { padding-right:5.2rem }
.ojo { position:absolute; right:.4rem; top:50%; transform:translateY(-50%); background:none; border:0; color:#1b3a7a; font-weight:600; font-size:.8rem; cursor:pointer; padding:.4rem .6rem; border-radius:6px }
.ojo:hover { background:#1b3a7a14 }
.entrar { margin-top:.4rem; padding:.85rem; border:0; border-radius:10px; font-size:1rem; font-weight:700; color:#fff; cursor:pointer; background:linear-gradient(135deg,#1b3a7a,#2b4f9e); box-shadow:0 8px 20px #1b3a7a55; transition:.15s }
.entrar:hover:not(:disabled) { transform:translateY(-1px); box-shadow:0 12px 24px #1b3a7a66 }
.entrar:disabled { opacity:.7; cursor:wait }
.alerta { margin:0; background:#fef2f2; color:#991b1b; border:1px solid #fecaca; padding:.6rem .8rem; border-radius:10px; font-size:.85rem }
.pie { margin:.2rem 0 0; font-size:.75rem; color:#94a3b8; text-align:center }
@media (max-width:720px) { .tarjeta { grid-template-columns:1fr } .marca { padding:1.5rem 1rem } .escudo { width:90px; padding:8px; border-radius:16px } .marca h2 { font-size:1.05rem } .sello { display:none } .panel { padding:1.6rem 1.3rem } }
</style>
