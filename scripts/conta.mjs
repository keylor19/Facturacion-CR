#!/usr/bin/env node
// Instala y maneja Conta Abi con Docker. Solo usa lo que trae Node (no hace falta "npm install").
//
//   npm run instalar      configura .env, descarga los XSD, arranca todo y crea su usuario
//   npm start             arranca          npm run detener     apaga
//   npm run estado        qué está corriendo y si responde
//   npm run ayuda         todos los comandos
//
// El mismo comando sirve en tres lugares; el .env dice cuál es:
//   - local:  su computadora. API (http://localhost:8000) y sitio con el panel (http://localhost:8080)
//             corren como dos proyectos de Docker separados: puede apagar uno y el otro sigue.
//   - api:    VPS del API (AMBIENTE=prod). Caddy con HTTPS, worker, beat, Redis y respaldos.
//   - sitio:  VPS del sitio (el .env solo tiene SITIO_DOMINIO y API_URL, sin ningún secreto).
// La base de datos puede ser local (contenedor "db") o Supabase (DATABASE_URL de Supabase).

import { spawnSync, spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync, readdirSync, copyFileSync, chmodSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createInterface } from 'node:readline/promises';
import {
  ARCHIVO_CONEXION, ErrorConexion, cifrar, descifrar, iguales, pedirFrase, validarFrase,
} from './conexion-segura.mjs';

const RAIZ = join(dirname(fileURLToPath(import.meta.url)), '..');
process.chdir(RAIZ);

const ARCHIVO_ENV = join(RAIZ, '.env');
// Puertos en la computadora (se cambian en .env con API_PUERTO y SITIO_PUERTO si están ocupados)
const puertoApi = (v = {}) => v.API_PUERTO || '8000';
const puertoSitio = (v = {}) => v.SITIO_PUERTO || '8080';
const urlApiLocal = (v) => `http://localhost:${puertoApi(v)}`;
const urlSitioLocal = (v) => `http://localhost:${puertoSitio(v)}`;

// ---------- salida ----------
const color = (c, t) => (process.stdout.isTTY ? `\x1b[${c}m${t}\x1b[0m` : t);
const titulo = (t) => console.log(`\n${color('1;34', '▶ ' + t)}`);
const ok = (t) => console.log(`${color('32', '✔')} ${t}`);
const aviso = (t) => console.log(`${color('33', '!')} ${t}`);
const fallo = (t) => console.error(`${color('31', '✘')} ${t}`);
const salir = (t) => { fallo(t); process.exit(1); };

// ---------- .env ----------
function leerEnv() {
  if (!existsSync(ARCHIVO_ENV)) return null;
  const texto = readFileSync(ARCHIVO_ENV, 'utf8');
  const valores = {};
  for (const linea of texto.split(/\r?\n/)) {
    const m = linea.match(/^\s*([A-Z0-9_]+)\s*=(.*)$/);
    if (m) valores[m[1]] = m[2].replace(/\s+#.*$/, '').trim().replace(/^["']|["']$/g, '');
  }
  return { texto, valores };
}

function poner(texto, clave, valor) {
  const re = new RegExp(`^${clave}=.*$`, 'm');
  if (re.test(texto)) return texto.replace(re, () => `${clave}=${valor}`);
  return `${texto.replace(/\s*$/, '')}\n${clave}=${valor}\n`;
}

function quitar(texto, clave) {
  return texto.replace(new RegExp(`^${clave}=(.*)$`, 'm'), (_, v) => `# ${clave}=${v}`);
}

const secreto = {
  masterKey: () => randomBytes(32).toString('base64').replace(/\+/g, '-').replace(/\//g, '_'),
  token: () => randomBytes(32).toString('base64url'),
  clave: () => randomBytes(18).toString('hex'),
};

const baseLocal = (valores) => /@db:5432\//.test(valores.DATABASE_URL || '');

function modo(env) {
  if (!env) return null;
  const v = env.valores;
  if (!v.DATABASE_URL && v.API_URL) return 'sitio';
  if (v.AMBIENTE === 'prod') return 'api';
  return 'local';
}

const NOMBRE_MODO = {
  local: 'esta computadora (API y sitio separados)',
  api: 'VPS del API',
  sitio: 'VPS del sitio y el panel',
};

// ---------- docker ----------
function archivosApi(valores) {
  const f = ['-f', 'docker-compose.yml'];
  if (valores.AMBIENTE === 'prod') {
    f.push('-f', 'docker-compose.prod.yml');
    if (!baseLocal(valores)) f.push('-f', 'docker-compose.supabase.yml');
  } else if (!baseLocal(valores)) {
    f.push('-f', 'docker-compose.supabase-local.yml');
  }
  return f;
}

const ARCHIVOS_SITIO = ['-f', 'docker-compose.sitio.yml'];

// En la computadora el sitio corre sin HTTPS (puerto 8080) y habla con el API (puerto 8000)
const entornoSitioLocal = (v) => ({
  SITIO_DOMINIO: ':80',
  SITIO_PUERTO_HTTP: puertoSitio(v),
  SITIO_PUERTO_HTTPS: String(Number(puertoSitio(v)) + 363),
  API_URL: urlApiLocal(v),
});

function compose(archivos, args, entorno = {}) {
  const r = spawnSync('docker', ['compose', ...archivos, ...args], {
    stdio: 'inherit',
    env: { ...process.env, ...entorno },
  });
  if (r.error) salir(`No se pudo ejecutar docker: ${r.error.message}`);
  return r.status === 0;
}

const dockerResponde = () => spawnSync('docker', ['info'], { stdio: 'ignore' }).status === 0;

async function asegurarDocker() {
  if (spawnSync('docker', ['--version'], { stdio: 'ignore' }).error) {
    salir('No encontré Docker. Instale Docker Desktop (https://www.docker.com/products/docker-desktop) y vuelva a intentar.');
  }
  if (spawnSync('docker', ['compose', 'version'], { stdio: 'ignore' }).status !== 0) {
    salir('Su Docker no trae "docker compose". Actualice Docker Desktop (o instale docker-compose-v2 en Linux).');
  }
  if (dockerResponde()) return;

  if (process.platform === 'win32') {
    const candidatos = [
      join(process.env.ProgramFiles || 'C:\\Program Files', 'Docker', 'Docker', 'Docker Desktop.exe'),
      join(process.env.LOCALAPPDATA || '', 'Programs', 'DockerDesktop', 'Docker Desktop.exe'),
    ];
    const exe = candidatos.find((c) => existsSync(c));
    if (exe) {
      aviso('Docker Desktop está apagado: lo estoy abriendo (puede tardar un minuto)...');
      spawn(exe, [], { detached: true, stdio: 'ignore' }).unref();
      for (let i = 0; i < 90; i++) {
        await esperarMs(2000);
        if (dockerResponde()) return ok('Docker listo');
      }
    }
  }
  salir('Docker no responde. Abra Docker Desktop, espere a que diga "Engine running" y vuelva a intentar.'
    + (process.platform === 'linux' ? '\n  En Linux: sudo systemctl start docker (y sudo usermod -aG docker $USER, luego cierre la sesión).' : ''));
}

// ---------- utilidades ----------
const esperarMs = (ms) => new Promise((r) => setTimeout(r, ms));

async function responde(url) {
  try {
    const r = await fetch(url, { signal: AbortSignal.timeout(4000), redirect: 'manual' });
    return r.status >= 200 && r.status < 400;
  } catch {
    return false;
  }
}

async function esperar(url, segundos, nombre) {
  process.stdout.write(`  Esperando a ${nombre}`);
  const fin = Date.now() + segundos * 1000;
  while (Date.now() < fin) {
    if (await responde(url)) {
      process.stdout.write('\n');
      ok(`${nombre} responde (${url})`);
      return true;
    }
    process.stdout.write('.');
    await esperarMs(2000);
  }
  process.stdout.write('\n');
  return false;
}

async function preguntar(pregunta, porDefecto = '') {
  if (!process.stdin.isTTY) return porDefecto;
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  const extra = porDefecto ? ` [${porDefecto}]` : '';
  const r = (await rl.question(`${pregunta}${extra}: `)).trim();
  rl.close();
  return r || porDefecto;
}

const sinEsquema = (d) => d.replace(/^https?:\/\//, '').replace(/\/.*$/, '').trim();

function opciones(args) {
  const o = { _: [] };
  for (const a of args) {
    const m = a.match(/^--([a-z-]+)=(.*)$/);
    if (m) o[m[1]] = m[2];
    else o._.push(a);
  }
  return o;
}

function validarSupabase(cadena) {
  if (!/^postgres(ql)?(\+psycopg2)?:\/\/[^@\s]+@[^\s]+$/.test(cadena)) {
    salir('Esa no parece una cadena de conexión. En Supabase: botón "Connect" → "Session pooler", y copie la que empieza con postgresql://');
  }
  if (cadena.includes('[YOUR-PASSWORD]')) salir('Reemplace [YOUR-PASSWORD] por la contraseña de la base de Supabase.');
}

function conSupabase(texto, cadena) {
  validarSupabase(cadena);
  texto = poner(texto, 'DATABASE_URL', cadena);
  texto = quitar(texto, 'POSTGRES_PASSWORD');
  texto = quitar(texto, 'COMPOSE_FILE'); // este script elige los archivos de Docker solo
  // El pooler de Supabase tiene un límite de conexiones
  texto = poner(texto, 'DB_POOL_SIZE', '2');
  texto = poner(texto, 'DB_MAX_OVERFLOW', '2');
  texto = poner(texto, 'WORKER_CONCURRENCIA', '2');
  return texto;
}

// ---------- configurar .env la primera vez ----------
async function crearEnv(o) {
  let elegido = o.modo;
  if (!elegido) {
    console.log('\n¿Dónde está instalando Conta Abi?');
    console.log('  1) En esta computadora (para usarlo o probarlo)');
    console.log('  2) En el VPS del API');
    console.log('  3) En el VPS del sitio y el panel');
    elegido = { 1: 'local', 2: 'api', 3: 'sitio' }[await preguntar('Elija 1, 2 o 3', '1')] || 'local';
  }
  if (!NOMBRE_MODO[elegido]) salir('--modo debe ser local, api o sitio');

  if (elegido === 'sitio') {
    const sitio = sinEsquema(o.sitio || await preguntar('Dominio del sitio (p. ej. contaabi.cr)'));
    const api = sinEsquema(o.api || await preguntar(`Dominio del API (p. ej. api.${sitio || 'contaabi.cr'})`));
    if (!sitio || !api) salir('Faltan los dominios.');
    writeFileSync(ARCHIVO_ENV,
      '# VPS del sitio y el panel: sin secretos. Ver docs/despliegue.md, parte B\n'
      + `SITIO_DOMINIO=${sitio}\nAPI_URL=https://${api}\n`);
    ok('Creé .env para el VPS del sitio');
    return;
  }

  let texto = readFileSync(join(RAIZ, '.env.example'), 'utf8');
  texto = poner(texto, 'MASTER_KEY', secreto.masterKey());
  texto = poner(texto, 'CALLBACK_TOKEN', secreto.token());

  if (elegido === 'local') {
    const v = { API_PUERTO: o['puerto-api'], SITIO_PUERTO: o['puerto-sitio'] };
    if (v.API_PUERTO) texto = poner(texto, 'API_PUERTO', v.API_PUERTO);
    if (v.SITIO_PUERTO) texto = poner(texto, 'SITIO_PUERTO', v.SITIO_PUERTO);
    const clave = secreto.clave();
    texto = poner(texto, 'POSTGRES_PASSWORD', clave);
    texto = poner(texto, 'DATABASE_URL', `postgresql+psycopg2://facturacion:${clave}@db:5432/facturacion`);
    texto = poner(texto, 'CALLBACK_BASE_URL', urlApiLocal(v));
    texto = poner(texto, 'URL_PUBLICA', urlApiLocal(v));
    // El panel también se ve en http://localhost:8000/panel/, pero los enlaces van al sitio separado
    texto = poner(texto, 'SERVIR_PANEL', 'true');
    texto = poner(texto, 'URL_PANEL', `${urlSitioLocal(v)}/panel`);
    texto = poner(texto, 'CORS_ORIGINS', urlSitioLocal(v));
    texto = poner(texto, 'DOCS_PUBLICAS', 'true');
    const supabase = o.supabase ?? await preguntar(
      'Cadena "Session pooler" de Supabase (deje vacío para usar una base de datos en esta computadora)');
    if (supabase) texto = conSupabase(texto, supabase);
  } else {
    const api = sinEsquema(o.api || await preguntar('Dominio del API (p. ej. api.contaabi.cr)'));
    const sitio = sinEsquema(o.sitio || await preguntar('Dominio del sitio y el panel (p. ej. contaabi.cr)'));
    const supabase = o.supabase || await preguntar('Cadena "Session pooler" de Supabase');
    if (!api || !sitio || !supabase) salir('Faltan datos: dominio del API, dominio del sitio y cadena de Supabase.');
    texto = conSupabase(texto, supabase);
    texto = poner(texto, 'AMBIENTE', 'prod');
    texto = poner(texto, 'DOMINIO', api);
    texto = poner(texto, 'CALLBACK_BASE_URL', `https://${api}`);
    texto = poner(texto, 'URL_PUBLICA', `https://${api}`);
    texto = poner(texto, 'SERVIR_PANEL', 'false');
    texto = poner(texto, 'URL_PANEL', `https://${sitio}/panel`);
    texto = poner(texto, 'CORS_ORIGINS', `https://${sitio}`);
    texto = poner(texto, 'DOCS_PUBLICAS', 'true');
  }

  writeFileSync(ARCHIVO_ENV, texto);
  ok(`Creé .env para ${NOMBRE_MODO[elegido]}, con secretos nuevos`);
  aviso('Guarde una copia de MASTER_KEY (está en .env) fuera de esta máquina: sin ella no se pueden leer los certificados de Hacienda.');
  if (elegido === 'api') aviso('Llene los datos del correo (SMTP_HOST, SMTP_USER, SMTP_PASSWORD, SMTP_FROM) en .env para enviar facturas.');
}

// Un .env local que ya existía: le agrega lo mínimo para que el sitio en :8080 pueda usar el API
function completarEnvLocal(env) {
  if (modo(env) !== 'local') return;
  let t = env.texto;
  const cambios = [];
  if (!env.valores.MASTER_KEY) { t = poner(t, 'MASTER_KEY', secreto.masterKey()); cambios.push('MASTER_KEY'); }
  if (!env.valores.CALLBACK_TOKEN) { t = poner(t, 'CALLBACK_TOKEN', secreto.token()); cambios.push('CALLBACK_TOKEN'); }
  const origenes = (env.valores.CORS_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
  const sitio = urlSitioLocal(env.valores);
  if (!origenes.includes(sitio)) {
    t = poner(t, 'CORS_ORIGINS', [...origenes, sitio].join(','));
    cambios.push('CORS_ORIGINS');
  }
  if (cambios.length) {
    writeFileSync(ARCHIVO_ENV, t);
    ok(`Completé en .env: ${cambios.join(', ')}`);
  }
}

// ---------- archivo único de conexión (cifrado) ----------
const RUTA_CONEXION = join(RAIZ, ARCHIVO_CONEXION);

function escribirEnvPrivado(texto) {
  writeFileSync(ARCHIVO_ENV, texto, { mode: 0o600 });
  try { chmodSync(ARCHIVO_ENV, 0o600); } catch { /* Windows */ }
}

async function guardarConexion() {
  const env = exigirEnv();
  titulo(`Guardando la configuración cifrada en ${ARCHIVO_CONEXION}`);
  if (modo(env) !== 'sitio' && baseLocal(env.valores)) {
    aviso('Este .env usa la base de datos de esta computadora, no Supabase: en otra computadora se creará una base vacía.');
  }
  if (existsSync(RUTA_CONEXION)) aviso(`Ya existe ${ARCHIVO_CONEXION}: se reemplaza con el .env actual.`);
  try {
    const frase = await pedirFrase('Frase clave (mínimo 16 caracteres)');
    validarFrase(frase);
    if (!process.env.CONTA_ABI_CLAVE && !iguales(frase, await pedirFrase('Repítala'))) salir('Las frases no coinciden.');
    writeFileSync(RUTA_CONEXION, cifrar(env.texto, frase));
    // Comprobación: se vuelve a abrir antes de dar por bueno el archivo
    if (descifrar(readFileSync(RUTA_CONEXION, 'utf8'), frase) !== env.texto) salir('La comprobación del archivo falló.');
  } catch (e) {
    if (e instanceof ErrorConexion) salir(e.message);
    throw e;
  }
  ok(`Creé ${ARCHIVO_CONEXION} (AES-256-GCM, llave por scrypt). Se puede subir a git: sin la frase no se lee.`);
  aviso('Guarde la frase clave en su gestor de contraseñas. Si la pierde, este archivo no se puede abrir.');
  aviso(`Si cambia algo del .env (p. ej. la contraseña de Supabase), ejecute de nuevo: npm run guardar-conexion`);
}

async function abrirConexion({ preguntarSiHayEnv = true } = {}) {
  if (!existsSync(RUTA_CONEXION)) salir(`No encontré ${ARCHIVO_CONEXION} en la carpeta del proyecto.`);
  titulo(`Abriendo ${ARCHIVO_CONEXION}`);
  if (existsSync(ARCHIVO_ENV) && preguntarSiHayEnv) {
    const r = (await preguntar('Ya hay un .env. ¿Reemplazarlo? (se guarda una copia) (s/n)', 'n')).toLowerCase();
    if (!r.startsWith('s')) return false;
  }
  let texto;
  for (let intento = 1; ; intento++) {
    try {
      texto = descifrar(readFileSync(RUTA_CONEXION, 'utf8'), await pedirFrase('Frase clave de Conta Abi'));
      break;
    } catch (e) {
      if (!(e instanceof ErrorConexion)) throw e;
      if (intento >= 3 || process.env.CONTA_ABI_CLAVE || !process.stdin.isTTY) salir(e.message);
      fallo(e.message);
    }
  }
  if (existsSync(ARCHIVO_ENV)) {
    const copia = `.env.respaldo-${new Date().toISOString().replace(/[-:T]/g, '').slice(0, 14)}`;
    copyFileSync(ARCHIVO_ENV, join(RAIZ, copia));
    aviso(`Guardé el .env anterior como ${copia}`);
  }
  escribirEnvPrivado(texto);
  ok('Creé .env desde el archivo cifrado');
  return true;
}

// ---------- comandos ----------
function exigirEnv() {
  const env = leerEnv();
  if (!env) salir('Todavía no está instalado. Ejecute: npm run instalar');
  return env;
}

function partes(env, cual) {
  const m = modo(env);
  const quiere = cual || 'todo';
  if (!['todo', 'api', 'sitio'].includes(quiere)) salir('Use "api" o "sitio".');
  if (m === 'api' && quiere === 'sitio') salir('Este es el VPS del API: el sitio va en el otro VPS.');
  if (m === 'sitio' && quiere === 'api') salir('Este es el VPS del sitio: el API va en el otro VPS.');
  return {
    api: m !== 'sitio' && quiere !== 'sitio',
    sitio: (m === 'local' && quiere !== 'api') || m === 'sitio',
  };
}

const archivosSitio = (env) => (modo(env) === 'local' ? [ARCHIVOS_SITIO, entornoSitioLocal(env.valores)] : [ARCHIVOS_SITIO, {}]);

async function iniciar(env, cual, { esperarSalud = true } = {}) {
  await asegurarDocker();
  const m = modo(env);
  const p = partes(env, cual);
  console.log(`Modo: ${NOMBRE_MODO[m]}` + (m !== 'sitio' ? ` · base de datos: ${baseLocal(env.valores) ? 'local' : 'Supabase'}` : ''));

  if (p.api) {
    titulo('Arrancando el API (API, worker, beat y Redis)');
    if (!compose(archivosApi(env.valores), ['up', '-d', '--build'])) salir('No se pudo arrancar el API. Revise: npm run logs api');
  }
  if (p.sitio) {
    titulo('Arrancando el sitio y el panel');
    const [f, e] = archivosSitio(env);
    if (!compose(f, ['up', '-d', '--build'], e)) salir('No se pudo arrancar el sitio. Revise: npm run logs sitio');
  }
  if (!esperarSalud) return true;
  return revisar(env, p, true);
}

async function revisar(env, p, larga) {
  const m = modo(env);
  let todoBien = true;
  if (p.api) {
    const url = m === 'local' ? `${urlApiLocal(env.valores)}/api/v1/health` : `https://${env.valores.DOMINIO}/api/v1/health`;
    const bien = larga ? await esperar(url, m === 'local' ? 180 : 120, 'el API') : await responde(url);
    if (!larga) (bien ? ok : fallo)(`API ${bien ? 'responde' : 'no responde'} (${url})`);
    if (!bien) {
      todoBien = false;
      if (larga) {
        fallo('El API no respondió.');
        if (!baseLocal(env.valores)) aviso('Si los registros dicen "tenant/user not found" o "password authentication failed", la cadena de Supabase está mal: npm run usar-supabase -- "<cadena>"');
        if (m === 'api') aviso('En el VPS: revise que el DNS de ' + env.valores.DOMINIO + ' apunte a este servidor (Caddy necesita eso para el HTTPS).');
        aviso('Vea qué pasó con: npm run logs api');
      }
    }
  }
  if (p.sitio) {
    const url = m === 'local' ? `${urlSitioLocal(env.valores)}/salud` : `https://${env.valores.SITIO_DOMINIO}/salud`;
    const bien = larga ? await esperar(url, 60, 'el sitio') : await responde(url);
    if (!larga) (bien ? ok : fallo)(`Sitio ${bien ? 'responde' : 'no responde'} (${url})`);
    if (!bien) todoBien = false;
  }
  return todoBien;
}

function direcciones(env) {
  const m = modo(env);
  titulo('Direcciones');
  if (m === 'local') {
    const v = env.valores;
    console.log(`  Página de promoción:  ${urlSitioLocal(v)}/`);
    console.log(`  Panel:                ${urlSitioLocal(v)}/panel/`);
    console.log(`  API:                  ${urlApiLocal(v)}/api/v1`);
    console.log(`  Documentación API:    ${urlApiLocal(v)}/docs`);
    console.log('\n  Pruebe la separación: "npm run sitio:detener" (el API sigue) o "npm run api:detener" (el sitio sigue).');
  } else if (m === 'api') {
    console.log(`  API:                  https://${env.valores.DOMINIO}/api/v1`);
    console.log(`  Documentación API:    https://${env.valores.DOMINIO}/docs`);
  } else {
    console.log(`  Página de promoción:  https://${env.valores.SITIO_DOMINIO}/`);
    console.log(`  Panel:                https://${env.valores.SITIO_DOMINIO}/panel/`);
  }
}

async function crearUsuario(env, datos = {}) {
  if (modo(env) === 'sitio') salir('Los usuarios se crean en el VPS del API.');
  await asegurarDocker();
  const email = datos.email || await preguntar('Correo del administrador');
  const nombre = datos.nombre || await preguntar('Nombre', 'Administrador');
  if (!email) salir('Falta el correo.');
  console.log('Ahora escriba la contraseña (mínimo 10 caracteres; no se ve mientras la escribe).');
  return compose(archivosApi(env.valores),
    ['run', '--rm', 'api', 'python', '-m', 'api.cli', 'crear-usuario', '--email', email, '--nombre', nombre, '--admin']);
}

function hayXsd() {
  const dir = join(RAIZ, 'xsd');
  return existsSync(dir) && readdirSync(dir).some((f) => f.toLowerCase().endsWith('.xsd'));
}

async function instalar(o) {
  titulo('Revisando Docker');
  await asegurarDocker();
  ok('Docker funciona');

  titulo('Configuración (.env)');
  if (leerEnv()) {
    ok('Ya hay un .env: lo uso (bórrelo si quiere empezar de cero)');
  } else if (existsSync(RUTA_CONEXION) && !o.nuevo && !o._.includes('--nuevo')) {
    ok(`Encontré ${ARCHIVO_CONEXION}: con la frase clave se conecta a la misma base y configuración`);
    await abrirConexion({ preguntarSiHayEnv: false });
  } else {
    await crearEnv(o);
  }
  completarEnvLocal(leerEnv());
  const env = leerEnv();
  const m = modo(env);

  if (m !== 'sitio') {
    titulo('Archivos oficiales de Hacienda (XSD)');
    if (hayXsd()) ok('Ya están descargados');
    else if (!compose(archivosApi(env.valores), ['run', '--rm', '--no-deps', '--user', 'root', 'api', 'python', '-m', 'api.cli', 'descargar-xsd'])) {
      aviso('No se pudieron descargar ahora; el sistema funciona igual. Más tarde: npm run instalar');
    }
  }

  const bien = await iniciar(env, null);

  if (m !== 'sitio' && bien && process.stdin.isTTY) {
    const r = (await preguntar('\n¿Crear ahora su usuario administrador del panel? (s/n)', baseLocal(env.valores) ? 's' : 'n')).toLowerCase();
    if (r.startsWith('s')) await crearUsuario(env);
  }

  direcciones(env);
  if (bien) console.log(`\n${color('1;32', 'Listo. Conta Abi está funcionando.')}  Para apagarlo: npm run detener · para encenderlo: npm start`);
  else process.exitCode = 1;
}

async function detener(env, cual) {
  await asegurarDocker();
  const p = partes(env, cual);
  if (p.sitio) {
    titulo('Apagando el sitio y el panel');
    const [f, e] = archivosSitio(env);
    compose(f, ['down'], e);
  }
  if (p.api) {
    titulo('Apagando el API');
    compose(archivosApi(env.valores), ['down']);
  }
  ok('Apagado (los datos se conservan)');
}

async function estado(env) {
  await asegurarDocker();
  const p = partes(env, null);
  console.log(`Modo: ${NOMBRE_MODO[modo(env)]}`);
  if (p.api) { titulo('API'); compose(archivosApi(env.valores), ['ps']); }
  if (p.sitio) { titulo('Sitio y panel'); const [f, e] = archivosSitio(env); compose(f, ['ps'], e); }
  titulo('¿Responden?');
  await revisar(env, p, false);
}

async function logs(env, cual) {
  await asegurarDocker();
  const m = modo(env);
  const queSitio = cual === 'sitio' || m === 'sitio';
  if (queSitio) {
    const [f, e] = archivosSitio(env);
    return compose(f, ['logs', '-f', '--tail', '100'], e);
  }
  return compose(archivosApi(env.valores), ['logs', '-f', '--tail', '100', 'api', 'worker', 'beat']);
}

async function usarSupabase(env, cadena) {
  if (modo(env) === 'sitio') salir('El VPS del sitio no usa base de datos.');
  if (!cadena) cadena = await preguntar('Cadena "Session pooler" de Supabase');
  validarSupabase(cadena);
  if (dockerResponde()) await detener(env, 'api');
  writeFileSync(ARCHIVO_ENV, conSupabase(env.texto, cadena));
  ok('La base de datos ahora es Supabase');
  aviso('Si la base de Supabase está vacía, cargue primero supabase/supabase_completo.sql en su SQL Editor (ver supabase/README.md).');
  await iniciar(leerEnv(), 'api');
}

async function usarBaseLocal(env) {
  if (modo(env) !== 'local') salir('La base local es solo para esta computadora; en el VPS use Supabase.');
  if (dockerResponde()) await detener(env, 'api');
  const clave = env.valores.POSTGRES_PASSWORD || env.texto.match(/^# POSTGRES_PASSWORD=(.+)$/m)?.[1]?.trim() || secreto.clave();
  let t = env.texto.replace(/^# POSTGRES_PASSWORD=.*$/m, '');
  t = poner(t, 'POSTGRES_PASSWORD', clave);
  t = poner(t, 'DATABASE_URL', `postgresql+psycopg2://facturacion:${clave}@db:5432/facturacion`);
  t = poner(t, 'DB_POOL_SIZE', '5');
  t = poner(t, 'DB_MAX_OVERFLOW', '10');
  writeFileSync(ARCHIVO_ENV, t);
  ok('La base de datos ahora es la de esta computadora');
  await iniciar(leerEnv(), 'api');
}

function ayuda() {
  console.log(`
Conta Abi — comandos (escríbalos en la carpeta del proyecto)

  npm run instalar          La primera vez: configura, descarga, arranca y crea su usuario
  npm start                 Enciende todo                  npm run detener       Apaga todo
  npm run reiniciar         Apaga y enciende               npm run estado        Qué corre y si responde
  npm run logs              Registros del API              npm run logs sitio    Registros del sitio
  npm run usuario           Crea un usuario administrador del panel
  npm run actualizar        Baja los cambios de git y reconstruye

  npm run api:iniciar  / api:detener      Solo el API
  npm run sitio:iniciar / sitio:detener   Solo el sitio y el panel

  npm run usar-supabase -- "postgresql://..."   Cambia la base de datos a Supabase
  npm run usar-base-local                       Vuelve a la base de datos de esta computadora

  npm run guardar-conexion  Guarda el .env cifrado en ${ARCHIVO_CONEXION} (se sube a git)
  npm run abrir-conexion    Crea el .env desde ese archivo (pide la frase clave)
  (npm run instalar lo abre solo si no hay .env; --nuevo para empezar con una configuración nueva)

Instalar sin preguntas:
  npm run instalar -- --modo=local [--supabase="postgresql://..."] [--puerto-api=8000] [--puerto-sitio=8080]
  npm run instalar -- --modo=api   --api=api.contaabi.cr --sitio=contaabi.cr --supabase="postgresql://..."
  npm run instalar -- --modo=sitio --api=api.contaabi.cr --sitio=contaabi.cr
`);
}

// ---------- principal ----------
const [comando = 'ayuda', ...resto] = process.argv.slice(2);
const o = opciones(resto);

switch (comando) {
  case 'instalar': await instalar(o); break;
  case 'iniciar': {
    completarEnvLocal(exigirEnv());
    const env = exigirEnv();
    if (await iniciar(env, o._[0])) direcciones(env); else process.exitCode = 1;
    break;
  }
  case 'detener': await detener(exigirEnv(), o._[0]); break;
  case 'reiniciar': {
    const env = exigirEnv();
    await detener(env, o._[0]);
    if (await iniciar(env, o._[0])) direcciones(env); else process.exitCode = 1;
    break;
  }
  case 'estado': await estado(exigirEnv()); break;
  case 'logs': await logs(exigirEnv(), o._[0]); break;
  case 'usuario': await crearUsuario(exigirEnv(), { email: o.email, nombre: o.nombre }); break;
  case 'actualizar': {
    titulo('Bajando cambios');
    if (spawnSync('git', ['pull'], { stdio: 'inherit' }).status !== 0) salir('git pull falló.');
    const env = exigirEnv();
    if (await iniciar(env, null)) direcciones(env); else process.exitCode = 1;
    break;
  }
  case 'usar-supabase': await usarSupabase(exigirEnv(), o._[0]); break;
  case 'usar-base-local': await usarBaseLocal(exigirEnv()); break;
  case 'guardar-conexion': await guardarConexion(); break;
  case 'abrir-conexion': await abrirConexion(); break;
  default: ayuda();
}
