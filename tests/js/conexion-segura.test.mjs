// node --test tests/js/   (pruebas del archivo único de conexión cifrado)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cifrar, descifrar, generarFrase, validarFrase, ErrorConexion } from '../../scripts/conexion-segura.mjs';

const ENV = 'DATABASE_URL=postgresql://postgres.abc:Cl4ve-Secreta-Supabase@aws-1-us-east-1.pooler.supabase.com:5432/postgres\nMASTER_KEY=llave-maestra\n';
const FRASE = 'Kx7pQm2vRt9wLz4b';

test('ida y vuelta, y nada queda en texto plano', () => {
  const archivo = cifrar(ENV, FRASE);
  assert.ok(!archivo.includes('Cl4ve') && !archivo.includes('supabase') && !archivo.includes('MASTER_KEY'));
  assert.equal(descifrar(archivo, FRASE), ENV);
});

test('cada guardado usa sal e IV nuevos', () => {
  const a = JSON.parse(cifrar(ENV, FRASE));
  const b = JSON.parse(cifrar(ENV, FRASE));
  assert.notEqual(a.sal, b.sal);
  assert.notEqual(a.iv, b.iv);
});

test('frase equivocada no abre', () => {
  assert.throws(() => descifrar(cifrar(ENV, FRASE), 'Kx7pQm2vRt9wLz4c'), ErrorConexion);
});

test('cambiar los datos o la cabecera rompe el archivo', () => {
  const c = JSON.parse(cifrar(ENV, FRASE));
  const datos = Buffer.from(c.datos, 'base64'); datos[0] ^= 1;
  assert.throws(() => descifrar(JSON.stringify({ ...c, datos: datos.toString('base64') }), FRASE), ErrorConexion);
  assert.throws(() => descifrar(JSON.stringify({ ...c, N: 2 ** 10 }), FRASE), /no permitidos/);   // bajar scrypt
  assert.throws(() => descifrar(JSON.stringify({ ...c, N: 2 ** 18 }), FRASE), ErrorConexion);       // cabecera autenticada
  assert.throws(() => descifrar('no es json', FRASE), /dañado/);
});

test('frases cortas o repetidas no se aceptan', () => {
  assert.throws(() => validarFrase('corta123'), /16/);
  assert.throws(() => validarFrase('aaaaaaaaaaaaaaaa'), /repite/);
  assert.throws(() => cifrar(ENV, 'corta'), ErrorConexion);
});

test('la frase generada tiene 16 caracteres, mayúscula, minúscula y número', () => {
  for (let i = 0; i < 50; i++) {
    const f = generarFrase();
    assert.equal(f.length, 16);
    assert.match(f, /[A-Z]/); assert.match(f, /[a-z]/); assert.match(f, /[0-9]/);
    assert.doesNotMatch(f, /[0O1lI]/);
    validarFrase(f);
  }
});
