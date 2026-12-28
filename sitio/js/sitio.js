// Contenido que el administrador maneja desde el panel (Sitio web): promociones, precios y opiniones.
// Si la API no responde, la página se ve completa igual: solo quedan ocultas esas partes.
// Todo se pinta con textContent: lo que viene de la API nunca se interpreta como HTML.
import { API_URL } from '/panel/js/config.js';

const base = API_URL || window.location.origin;
const $ = (sel, raiz = document) => raiz.querySelector(sel);

function el(tag, attrs = {}, ...hijos) {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (v === null || v === undefined || v === false) continue;
    if (k === 'class') n.className = v; else n.setAttribute(k, v === true ? '' : String(v));
  }
  for (const h of hijos.flat()) if (h !== null && h !== undefined && h !== false) n.append(h instanceof Node ? h : String(h));
  return n;
}

// Mismo criterio que el API: solo rutas del sitio o https://
const enlaceSeguro = (v) => typeof v === 'string' && ((v.startsWith('/') && !v.startsWith('//')) || v.startsWith('https://'));

function dinero(monto, moneda = 'CRC') {
  const n = Number(monto);
  try {
    return new Intl.NumberFormat('es-CR', { style: 'currency', currency: moneda, maximumFractionDigits: n % 1 ? 2 : 0 }).format(n);
  } catch { return `${moneda} ${n.toLocaleString('es-CR')}`; }
}

const fechaLarga = (iso) => new Date(`${iso}T12:00:00`).toLocaleDateString('es-CR', { day: 'numeric', month: 'long' });

// ---------------------------------------------------------------- promociones

function pintarPromociones(promos) {
  if (!promos.length) return;
  const destacada = promos.find((p) => p.destacada);
  if (destacada) {
    const franja = $('#franja-promo');
    $('[data-etiqueta]', franja).textContent = destacada.etiqueta || '';
    $('[data-titulo]', franja).textContent = destacada.titulo;
    $('[data-texto]', franja).textContent = destacada.texto.length > 110 ? `${destacada.texto.slice(0, 107)}…` : destacada.texto;
    if (destacada.boton_texto && enlaceSeguro(destacada.boton_enlace)) {
      const a = $('[data-enlace]', franja);
      a.textContent = `${destacada.boton_texto} →`;
      a.href = destacada.boton_enlace;
      a.hidden = false;
    }
    franja.hidden = false;
  }
  $('#lista-promos').replaceChildren(...promos.map((p) => el('article', { class: 'promo' },
    p.etiqueta ? el('span', { class: 'chip' }, p.etiqueta) : null,
    el('h3', {}, p.titulo),
    el('p', {}, p.texto),
    p.hasta ? el('p', { class: 'vence' }, `Válida hasta el ${fechaLarga(p.hasta)}`) : null,
    p.boton_texto && enlaceSeguro(p.boton_enlace) ? el('a', { class: 'boton primario', href: p.boton_enlace }, p.boton_texto) : null)));
  $('#promociones').hidden = false;
}

// ---------------------------------------------------------------- precios

function pintarPrecios(d) {
  const iva = d.precio_incluye_iva ? 'IVA incluido' : 'más IVA';
  const planes = d.planes || [];
  if (planes.length) {
    // Se destaca el que sale más barato por documento sin ser el más grande (si hay 3 o más)
    const porDoc = planes.map((p) => Number(p.precio) / p.documentos);
    const destacado = planes.length >= 3 ? porDoc.indexOf(Math.min(...porDoc.slice(0, -1))) : -1;
    $('#lista-planes').replaceChildren(...planes.map((p, i) => el('article', { class: `plan${i === destacado ? ' destacado' : ''}` },
      i === destacado ? el('span', { class: 'insignia' }, 'Recomendado') : null,
      el('h4', {}, p.nombre),
      el('div', { class: 'precio' }, dinero(p.precio, p.moneda), ' ', el('small', {}, iva)),
      el('p', { class: 'detalle' }, `${p.documentos.toLocaleString('es-CR')} documentos · ${p.dias_vigencia ? `vigencia ${p.dias_vigencia} días` : 'no vencen'}`),
      p.descripcion ? el('p', { class: 'detalle' }, p.descripcion) : null,
      el('p', { class: 'por-doc' }, `${dinero(Number(p.precio) / p.documentos, p.moneda)} por documento`),
      el('a', { class: `boton ${i === destacado ? 'primario' : 'claro'}`, href: '/panel/#/registro' }, 'Empezar'))));
    $('#precios-planes').hidden = false;
  }

  const m = d.mensualidades || {};
  const servicios = [
    ['Sistema en línea', m.sistema_en_linea, 'Facturar desde el navegador, punto de venta, clientes e inventario.'],
    ['Contabilidad', m.contabilidad, 'Asientos automáticos, estados financieros y D-104 para su empresa.'],
    ['Cuenta de contador', m.contador, 'Lleve la contabilidad de todos sus clientes desde una cuenta.'],
  ].filter(([, precio]) => precio !== null && precio !== undefined);
  if (servicios.length) {
    const prueba = d.prueba?.activa && d.prueba.dias ? `Primeros ${d.prueba.dias} días gratis` : null;
    $('#lista-mensuales').replaceChildren(...servicios.map(([nombre, precio, detalle]) => el('article', { class: 'plan' },
      el('h4', {}, nombre),
      el('div', { class: 'precio' }, dinero(precio, m.moneda), ' ', el('small', {}, `por mes, ${iva}`)),
      el('p', { class: 'detalle' }, detalle),
      prueba && nombre === 'Sistema en línea' ? el('p', { class: 'por-doc' }, prueba) : null,
      el('a', { class: 'boton claro', href: '/panel/#/registro' }, 'Activar'))));
    $('#precios-mensuales').hidden = false;
  }

  if (planes.length || servicios.length) {
    $('#precios-vacio').hidden = true;
    const nota = $('#nota-precios');
    nota.textContent = 'Pago por SINPE o transferencia. Los servicios mensuales se facturan el día 1 de cada mes.';
    nota.hidden = false;
  }

  if (d.prueba?.activa) {
    const partes = [];
    if (d.prueba.dias) partes.push(`${d.prueba.dias} días`);
    if (d.prueba.documentos) partes.push(`${d.prueba.documentos} documentos`);
    if (partes.length) $('[data-prueba-texto]').textContent = `Prueba gratis: ${partes.join(' y ')}`;
  }

  if (d.contacto_ventas) {
    const c = $('#contacto-ventas');
    c.textContent = `¿Dudas? Escríbanos: ${d.contacto_ventas}`;
    c.hidden = false;
  }
}

// ---------------------------------------------------------------- opiniones

function pintarOpiniones(lista, resumen) {
  if (!lista.length) return;
  $('#lista-opiniones').replaceChildren(...lista.map((c) => el('figure', { class: 'opinion' },
    el('div', { class: 'estrellas', role: 'img', 'aria-label': `${c.calificacion} de 5 estrellas` },
      '★'.repeat(c.calificacion) + '☆'.repeat(5 - c.calificacion)),
    el('blockquote', {}, c.texto),
    el('figcaption', {},
      el('span', { class: 'inicial', 'aria-hidden': 'true' }, (c.nombre.trim()[0] || '?').toUpperCase()),
      el('span', {}, el('strong', {}, c.nombre), c.empresa ? el('small', {}, c.empresa) : null)))));
  if (resumen?.total && resumen.promedio) {
    $('#resumen-opiniones').textContent =
      `${resumen.promedio.toLocaleString('es-CR')} de 5 en ${resumen.total} ${resumen.total === 1 ? 'opinión' : 'opiniones'} de usuarios verificados.`;
  }
  $('#opiniones').hidden = false;
}

async function cargar() {
  let datos;
  try {
    const r = await fetch(`${base}/api/v1/publico/sitio`, { credentials: 'omit', headers: { Accept: 'application/json' } });
    if (!r.ok) return;
    datos = await r.json();
  } catch {
    return;   // sin API la página queda con su contenido fijo
  }
  for (const [pintar, ...args] of [
    [pintarPromociones, datos.promociones || []],
    [pintarPrecios, datos],
    [pintarOpiniones, datos.comentarios || [], datos.opiniones],
  ]) {
    try { pintar(...args); } catch (e) { console.error(e); }
  }
}

// Menú del teléfono: se cierra al elegir una sección (sin JavaScript igual funciona, solo queda abierto)
document.querySelectorAll('.menu-movil a').forEach((a) => a.addEventListener('click', () => { a.closest('details').open = false; }));

cargar();
