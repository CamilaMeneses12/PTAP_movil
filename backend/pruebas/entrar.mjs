// Uso: node pruebas/entrar.mjs correo clave
// Guarda el token web (8 h) en un archivo oculto de esta carpeta.
import { guardarToken, llamar } from './comun.mjs';

const [correo, clave] = process.argv.slice(2);
const r = await llamar('POST', '/api/auth/entrar', { cuerpo: { correo, clave } });
if (r.estado !== 200) {
  console.log(`HTTP ${r.estado}: ${r.datos?.message ?? JSON.stringify(r.datos)}`);
  process.exitCode = 1;
} else {
  guardarToken('web', r.datos.token);
  console.log(`Sesión iniciada: ${r.datos.usuario.nombre} (${r.datos.usuario.rol}).`);
  console.log('Token guardado en pruebas/.token-web (8 horas).');
}
