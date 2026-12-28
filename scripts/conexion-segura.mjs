// Archivo único de conexión: el .env completo (base de datos en Supabase, MASTER_KEY, correo, claves)
// cifrado con una frase clave, para que viaje con el proyecto en git sin que nadie lo pueda leer.
//
//   npm run guardar-conexion   cifra el .env de esta computadora en conexion.conta-abi
//   npm run abrir-conexion     lo descifra y crea el .env (npm run instalar lo hace solo)
//
// Cifrado: AES-256-GCM (confidencialidad + detecta cualquier cambio) con una llave derivada de la
// frase clave por scrypt (N=2^17, r=8, p=1: ~128 MB y ~0,5 s por intento, para que probar frases
// al azar sea inviable). Sal e IV aleatorios en cada guardado. La cabecera (formato y parámetros)
// va autenticada: si alguien la cambia, el archivo no abre.
//
// Sin servidor: la frase se pide en pantalla (no se ve) o se toma de la variable CONTA_ABI_CLAVE.
// Solo usa lo que trae Node.

import { createCipheriv, createDecipheriv, randomBytes, randomInt, scryptSync, timingSafeEqual } from 'node:crypto';

export const ARCHIVO_CONEXION = 'conexion.conta-abi';
export const LARGO_MINIMO = 16;
const FORMATO = 'conta-abi-conexion';
const VERSION = 1;
const SCRYPT = { N: 2 ** 17, r: 8, p: 1 };
// Sin letras que se confunden al copiarlas a mano (0/O, 1/l/I)
const ALFABETO = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

export class ErrorConexion extends Error {}

/** Frase clave aleatoria de 16 caracteres (~93 bits), con al menos una mayúscula, minúscula y número. */
export function generarFrase(largo = LARGO_MINIMO) {
  for (;;) {
    const f = Array.from({ length: largo }, () => ALFABETO[randomInt(ALFABETO.length)]).join('');
    if (/[A-Z]/.test(f) && /[a-z]/.test(f) && /[0-9]/.test(f)) return f;
  }
}

export function validarFrase(frase) {
  if (typeof frase !== 'string' || frase.length < LARGO_MINIMO) {
    throw new ErrorConexion(`La frase clave debe tener al menos ${LARGO_MINIMO} caracteres.`);
  }
  if (new Set(frase).size < 8) throw new ErrorConexion('La frase clave repite demasiado los mismos caracteres.');
}

function llave(frase, sal, p) {
  return scryptSync(frase.normalize('NFC'), sal, 32, { ...p, maxmem: 256 * 1024 * 1024 });
}

// Lo que se autentica junto con los datos: cambiar el formato o bajar los parámetros rompe el archivo
const cabecera = (c) => Buffer.from(JSON.stringify([c.formato, c.version, c.kdf, c.N, c.r, c.p, c.sal]));

export function cifrar(texto, frase) {
  validarFrase(frase);
  const sal = randomBytes(16);
  const iv = randomBytes(12);
  const c = { formato: FORMATO, version: VERSION, kdf: 'scrypt', ...SCRYPT, sal: sal.toString('base64'), cifrado: 'aes-256-gcm' };
  const cifrador = createCipheriv('aes-256-gcm', llave(frase, sal, SCRYPT), iv);
  cifrador.setAAD(cabecera(c));
  const datos = Buffer.concat([cifrador.update(texto, 'utf8'), cifrador.final()]);
  return `${JSON.stringify({
    ...c,
    iv: iv.toString('base64'),
    etiqueta: cifrador.getAuthTag().toString('base64'),
    datos: datos.toString('base64'),
    creado: new Date().toISOString().slice(0, 10),
    nota: 'Configuración de Conta Abi cifrada. Se abre con: npm run abrir-conexion (pide la frase clave).',
  }, null, 2)}\n`;
}

export function descifrar(contenido, frase) {
  let c;
  try {
    c = JSON.parse(contenido);
  } catch {
    throw new ErrorConexion(`${ARCHIVO_CONEXION} está dañado (no es JSON).`);
  }
  if (c.formato !== FORMATO || c.version !== VERSION || c.kdf !== 'scrypt' || c.cifrado !== 'aes-256-gcm') {
    throw new ErrorConexion(`${ARCHIVO_CONEXION} no es un archivo de conexión de Conta Abi o es de otra versión.`);
  }
  // No aceptar parámetros más débiles que los nuestros (ni absurdamente altos)
  if (c.N < SCRYPT.N || c.r < SCRYPT.r || c.p < SCRYPT.p || c.N > 2 ** 20 || c.r > 16 || c.p > 4) {
    throw new ErrorConexion(`${ARCHIVO_CONEXION} tiene parámetros de cifrado no permitidos.`);
  }
  const sal = Buffer.from(c.sal, 'base64');
  const iv = Buffer.from(c.iv, 'base64');
  const etiqueta = Buffer.from(c.etiqueta, 'base64');
  if (sal.length !== 16 || iv.length !== 12 || etiqueta.length !== 16) {
    throw new ErrorConexion(`${ARCHIVO_CONEXION} está dañado.`);
  }
  try {
    const descifrador = createDecipheriv('aes-256-gcm', llave(frase, sal, c), iv);
    descifrador.setAAD(cabecera(c));
    descifrador.setAuthTag(etiqueta);
    return Buffer.concat([descifrador.update(Buffer.from(c.datos, 'base64')), descifrador.final()]).toString('utf8');
  } catch {
    throw new ErrorConexion('La frase clave no es correcta (o el archivo fue modificado).');
  }
}

/** Pide la frase sin mostrarla en pantalla. CONTA_ABI_CLAVE la da sin preguntar (servidores, pruebas). */
export async function pedirFrase(pregunta = 'Frase clave') {
  if (process.env.CONTA_ABI_CLAVE) return process.env.CONTA_ABI_CLAVE;
  if (!process.stdin.isTTY) throw new ErrorConexion('Falta la frase clave: escríbala en una terminal o defina CONTA_ABI_CLAVE.');
  process.stdout.write(`${pregunta} (no se ve mientras la escribe): `);
  const entrada = process.stdin;
  entrada.setRawMode(true);
  entrada.resume();
  entrada.setEncoding('utf8');
  return new Promise((resolver, rechazar) => {
    let frase = '';
    const alTeclear = (texto) => {
      for (const ch of texto) {
        if (ch === '\r' || ch === '\n') {
          terminar();
          return resolver(frase);
        }
        if (ch === '\u0003') { terminar(); return rechazar(new ErrorConexion('Cancelado.')); }
        if (ch === '\u007f' || ch === '\b') frase = frase.slice(0, -1);
        else if (ch >= ' ') frase += ch;
      }
    };
    const terminar = () => {
      entrada.setRawMode(false);
      entrada.pause();
      entrada.removeListener('data', alTeclear);
      process.stdout.write('\n');
    };
    entrada.on('data', alTeclear);
  });
}

/** Compara sin filtrar por tiempo cuál carácter difiere (al confirmar la frase). */
export function iguales(a, b) {
  const x = Buffer.from(a);
  const y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}
