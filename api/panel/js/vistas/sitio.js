// Página de promoción administrable:
// - Administrador: aprobar comentarios, publicar promociones y revisar los precios que muestra el sitio.
// - Usuarios: dejar su opinión del sistema (sale en el sitio cuando el administrador la aprueba).
import { api } from '../api.js';
import { h, vaciar, dinero, fecha, tabla, modal, conBoton, toast, campo, aviso } from '../dom.js';
import { contexto } from '../app.js';

const ESTADO_COMENTARIO = { PENDIENTE: 'Por revisar', APROBADO: 'Publicado', RECHAZADO: 'Rechazado' };
const CALIFICACIONES = { 5: '★★★★★ Excelente', 4: '★★★★ Muy bueno', 3: '★★★ Bueno', 2: '★★ Regular', 1: '★ Malo' };
const estrellas = (n) => '★'.repeat(n) + '☆'.repeat(5 - n);
const etiquetaEstado = (e) => h('span', { class: `badge ${e}` }, ESTADO_COMENTARIO[e] || e);

const PESTANAS = [
  ['comentarios', 'Comentarios'],
  ['promociones', 'Promociones'],
  ['precios', 'Precios y prueba gratis'],
];

export async function vistaSitioAdmin(cont, pestana = 'comentarios') {
  if (!contexto.esAdmin) { vaciar(cont, aviso('Esta sección es solo para administradores.', 'alerta')); return; }
  const cuerpo = h('div');
  vaciar(cont,
    h('div', { class: 'encabezado' }, h('h1', {}, 'Sitio web'),
      h('a', { class: 'boton', href: '/', target: '_blank', rel: 'noopener' }, 'Ver el sitio ↗')),
    h('p', { class: 'suave' }, 'Lo que cambie aquí se ve en la página de promoción en menos de un minuto, sin tocar el código.'),
    h('nav', { class: 'pestanas', 'aria-label': 'Secciones del sitio' },
      PESTANAS.map(([id, texto]) => h('a', { href: `#/admin/sitio/${id}`, class: id === pestana ? 'activo' : '',
        'aria-current': id === pestana ? 'page' : null }, texto))),
    cuerpo);
  if (pestana === 'promociones') await pestanaPromociones(cuerpo);
  else if (pestana === 'precios') await pestanaPrecios(cuerpo);
  else await pestanaComentarios(cuerpo);
}

// ---------------------------------------------------------------- comentarios

async function pestanaComentarios(cont, filtro = 'PENDIENTE') {
  const datos = await api(`/admin/sitio/comentarios${filtro ? `?estado=${filtro}` : ''}`, { conEmisor: false });
  const recargar = (f = filtro) => pestanaComentarios(cont, f).catch((e) => toast(e.message, 'error'));
  const filtros = [['PENDIENTE', 'Por revisar'], ['APROBADO', 'Publicados'], ['RECHAZADO', 'Rechazados'], ['', 'Todos']];

  const tarjeta = (c) => h('article', { class: 'tarjeta comentario-admin' },
    h('div', { class: 'encabezado' },
      h('div', {},
        h('strong', {}, c.nombre), c.empresa ? h('span', { class: 'suave' }, ` · ${c.empresa}`) : null,
        h('div', { class: 'estrellas', 'aria-label': `${c.calificacion} de 5 estrellas` }, estrellas(c.calificacion))),
      etiquetaEstado(c.estado)),
    h('p', { class: 'texto-comentario' }, c.texto),
    h('p', { class: 'suave' },
      `De ${c.usuario?.nombre || '—'} (${c.usuario?.email || 'usuario borrado'})`,
      c.usuario?.empresa ? `, empresa ${c.usuario.empresa}` : '', c.usuario?.es_contador ? ', contador' : '',
      ` · ${fecha(c.fecha)}`),
    c.motivo_rechazo ? aviso(`Motivo del rechazo: ${c.motivo_rechazo}`, 'alerta') : null,
    h('div', { class: 'acciones-fila' },
      c.estado !== 'APROBADO' ? botonAccion('Aprobar y publicar', 'primario', async () => {
        await api(`/admin/sitio/comentarios/${c.id}/aprobar`, { method: 'POST', conEmisor: false });
        toast('Comentario publicado en el sitio', 'ok'); recargar();
      }) : null,
      c.estado !== 'RECHAZADO' ? h('button', { type: 'button', onclick: () => dialogoRechazo(c, recargar) },
        c.estado === 'APROBADO' ? 'Quitar del sitio' : 'Rechazar') : null,
      botonAccion('Borrar', 'peligro', async () => {
        if (!confirm(`¿Borrar el comentario de ${c.nombre}? No se puede deshacer.`)) return;
        await api(`/admin/sitio/comentarios/${c.id}`, { method: 'DELETE', conEmisor: false });
        toast('Comentario borrado', 'ok'); recargar();
      })));

  vaciar(cont,
    h('div', { class: 'filtros-chip', role: 'group', 'aria-label': 'Filtrar comentarios' },
      filtros.map(([valor, texto]) => h('button', { type: 'button', class: valor === filtro ? 'activo' : '',
        'aria-pressed': String(valor === filtro), onclick: () => recargar(valor) },
      texto, valor ? h('span', { class: 'contador' }, String(datos.conteo[valor] ?? 0)) : null))),
    datos.comentarios.length
      ? datos.comentarios.map(tarjeta)
      : aviso(filtro === 'PENDIENTE' ? 'No hay comentarios por revisar.' : 'No hay comentarios en esta lista.'),
    h('p', { class: 'suave' }, 'Los usuarios dejan su opinión desde el panel, en «Mi opinión». Cada cambio que hagan vuelve a pasar por aquí.'));
}

function botonAccion(texto, clase, accion) {
  const b = h('button', { type: 'button', class: clase, onclick: () => conBoton(b, accion) }, texto);
  return b;
}

function dialogoRechazo(c, alTerminar) {
  const motivo = h('textarea', { maxlength: '300', rows: '3', placeholder: 'Opcional. El usuario lo ve en su pantalla.' });
  const ok = h('button', { type: 'button', class: 'peligro', onclick: () => conBoton(ok, async () => {
    await api(`/admin/sitio/comentarios/${c.id}/rechazar`, { method: 'POST', conEmisor: false, body: { motivo: motivo.value.trim() || null } });
    m.cerrar(); toast(c.estado === 'APROBADO' ? 'Comentario quitado del sitio' : 'Comentario rechazado', 'ok'); alTerminar();
  }) }, c.estado === 'APROBADO' ? 'Quitar del sitio' : 'Rechazar');
  const m = modal(`Comentario de ${c.nombre}`, [campo('Motivo', motivo)], { acciones: [ok] });
}

// ---------------------------------------------------------------- promociones

async function pestanaPromociones(cont) {
  const lista = await api('/admin/sitio/promociones', { conEmisor: false });
  const recargar = () => pestanaPromociones(cont).catch((e) => toast(e.message, 'error'));
  const vigencia = (p) => {
    if (!p.activo) return h('span', { class: 'badge RECHAZADO' }, 'Apagada');
    if (p.vigente) return h('span', { class: 'badge ACEPTADO' }, 'En el sitio');
    return h('span', { class: 'badge PENDIENTE' }, 'Fuera de fechas');
  };
  vaciar(cont,
    h('div', { class: 'encabezado' },
      h('p', { class: 'suave' }, 'Ofertas y avisos que salen en la página. Las «destacadas» también aparecen en la franja de arriba. Se muestran hasta 6.'),
      h('button', { type: 'button', class: 'primario', onclick: () => dialogoPromocion(null, recargar) }, '+ Nueva promoción')),
    tabla([
      { titulo: 'Promoción', valor: (p) => [p.etiqueta ? h('span', { class: 'badge stag' }, p.etiqueta) : null, ' ', h('strong', {}, p.titulo),
        h('div', { class: 'suave' }, p.texto)] },
      { titulo: 'Fechas', valor: (p) => `${p.desde ? fecha(p.desde, false) : 'Ya'} – ${p.hasta ? fecha(p.hasta, false) : 'sin fin'}` },
      { titulo: 'Botón', valor: (p) => (p.boton_texto ? `${p.boton_texto} → ${p.boton_enlace}` : '—') },
      { titulo: 'Orden', num: true, valor: (p) => String(p.orden) },
      { titulo: 'Estado', valor: (p) => [vigencia(p), p.destacada ? h('div', { class: 'suave' }, 'Destacada') : null] },
      { titulo: '', valor: (p) => h('button', { type: 'button', class: 'chico', onclick: () => dialogoPromocion(p, recargar) }, 'Editar') },
    ], lista));
}

const ENLACES_RAPIDOS = [
  ['/panel/#/registro', 'Crear cuenta'],
  ['/#precios', 'Sección de precios'],
  ['/#contadores', 'Sección para contadores'],
];

function dialogoPromocion(p, alTerminar) {
  const titulo = h('input', { type: 'text', maxlength: '80', value: p?.titulo || '', placeholder: 'Primer mes gratis para contadores' });
  const texto = h('textarea', { maxlength: '400', rows: '3', placeholder: 'Qué incluye y hasta cuándo' });
  texto.value = p?.texto || '';
  const etiqueta = h('input', { type: 'text', maxlength: '30', value: p?.etiqueta || '', placeholder: 'Oferta, Nuevo…' });
  const botonTexto = h('input', { type: 'text', maxlength: '40', value: p?.boton_texto || '', placeholder: 'Aprovechar' });
  const enlace = h('input', { type: 'text', maxlength: '300', value: p?.boton_enlace || '', list: 'enlaces-sitio',
    placeholder: '/panel/#/registro o https://…' });
  const sugerencias = h('datalist', { id: 'enlaces-sitio' }, ENLACES_RAPIDOS.map(([v, t]) => h('option', { value: v }, t)));
  const desde = h('input', { type: 'date', value: p?.desde || '' });
  const hasta = h('input', { type: 'date', value: p?.hasta || '' });
  const orden = h('input', { type: 'number', min: '0', max: '999', value: String(p?.orden ?? 0) });
  const destacada = h('input', { type: 'checkbox', checked: Boolean(p?.destacada) });
  const activo = h('input', { type: 'checkbox', checked: p ? p.activo : true });

  const guardar = h('button', { type: 'button', class: 'primario', onclick: () => conBoton(guardar, async () => {
    const cuerpo = {
      titulo: titulo.value.trim(), texto: texto.value.trim(), etiqueta: etiqueta.value.trim() || null,
      boton_texto: botonTexto.value.trim() || null, boton_enlace: enlace.value.trim() || null,
      desde: desde.value || null, hasta: hasta.value || null, orden: Number(orden.value || 0),
      destacada: destacada.checked, activo: activo.checked,
    };
    await api(p ? `/admin/sitio/promociones/${p.id}` : '/admin/sitio/promociones',
      { method: p ? 'PUT' : 'POST', body: cuerpo, conEmisor: false });
    m.cerrar(); toast('Promoción guardada', 'ok'); alTerminar();
  }) }, 'Guardar');
  const borrar = p ? h('button', { type: 'button', class: 'peligro', onclick: () => conBoton(borrar, async () => {
    if (!confirm(`¿Borrar «${p.titulo}»?`)) return;
    await api(`/admin/sitio/promociones/${p.id}`, { method: 'DELETE', conEmisor: false });
    m.cerrar(); toast('Promoción borrada', 'ok'); alTerminar();
  }) }, 'Borrar') : null;

  const m = modal(p ? `Editar «${p.titulo}»` : 'Nueva promoción', [
    campo('Título', titulo), campo('Texto', texto),
    h('div', { class: 'campos' }, campo('Etiqueta (opcional)', etiqueta), campo('Orden (0 sale primero)', orden),
      campo('Desde (vacío = ya)', desde), campo('Hasta (vacío = sin fin)', hasta)),
    h('div', { class: 'campos dos' }, campo('Texto del botón (opcional)', botonTexto), campo('Enlace del botón', enlace)),
    sugerencias,
    h('label', { class: 'check' }, destacada, 'Destacada: también sale en la franja de arriba del sitio'),
    h('label', { class: 'check' }, activo, 'Activa (se muestra entre las fechas)'),
  ], { acciones: [borrar, guardar], ancho: true });
}

// ---------------------------------------------------------------- precios

async function pestanaPrecios(cont) {
  // Lo mismo que ve el público (el sitio lo lee de aquí)
  const s = await api('/publico/sitio', { conEmisor: false });
  const m = s.mensualidades;
  const fila = (nombre, precio) => ({ nombre, precio });
  const mensuales = [fila('Sistema en línea', m.sistema_en_linea), fila('Contabilidad', m.contabilidad), fila('Cuenta de contador', m.contador)];
  vaciar(cont,
    aviso('El sitio muestra los precios que ya maneja en el panel. Para cambiarlos use los botones de abajo; el sitio se actualiza solo.'),
    h('section', { class: 'tarjeta' },
      h('div', { class: 'encabezado' }, h('h2', {}, 'Paquetes de documentos'),
        h('a', { class: 'boton', href: '#/planes' }, 'Editar planes')),
      tabla([
        { titulo: 'Plan', valor: (p) => p.nombre },
        { titulo: 'Documentos', num: true, valor: (p) => p.documentos.toLocaleString('es-CR') },
        { titulo: 'Precio', num: true, valor: (p) => dinero(p.precio, p.moneda) },
        { titulo: 'Vigencia', valor: (p) => (p.dias_vigencia ? `${p.dias_vigencia} días` : 'No vence') },
      ], s.planes),
      s.planes.length ? null : h('p', { class: 'suave' }, 'No hay planes activos: el sitio dice «consulte los precios al crear su cuenta».')),
    h('section', { class: 'tarjeta' },
      h('div', { class: 'encabezado' }, h('h2', {}, 'Mensualidades y prueba gratis'),
        h('a', { class: 'boton', href: '#/admin/ajustes' }, 'Editar mensualidades')),
      tabla([
        { titulo: 'Servicio', valor: (f) => f.nombre },
        { titulo: 'Precio por mes', num: true, valor: (f) => (f.precio ? dinero(f.precio, m.moneda) : 'No se muestra') },
      ], mensuales),
      h('p', {}, s.prueba.activa
        ? `Prueba gratis: ${s.prueba.dias} días del sistema en línea y ${s.prueba.documentos} documentos.`
        : 'La inscripción propia está apagada: el sitio no ofrece prueba gratis.'),
      h('p', { class: 'suave' }, s.precio_incluye_iva ? 'Los precios se muestran con IVA incluido.' : 'Los precios se muestran sin IVA.'),
      s.contacto_ventas ? h('p', { class: 'suave' }, `Contacto de ventas que sale en el sitio: ${s.contacto_ventas}`) : null));
}

// ---------------------------------------------------------------- usuarios

export async function vistaMiOpinion(cont) {
  const { comentario: c, sugerido } = await api('/sitio/comentario', { conEmisor: false });
  const nombre = h('input', { type: 'text', maxlength: '80', required: true, value: c?.nombre || sugerido.nombre || '' });
  const empresa = h('input', { type: 'text', maxlength: '120', value: c?.empresa ?? sugerido.empresa ?? '',
    placeholder: 'Su empresa o profesión' });
  const calificacion = h('select', {}, Object.entries(CALIFICACIONES).reverse()
    .map(([v, t]) => h('option', { value: v, selected: Number(v) === (c?.calificacion || 5) }, t)));
  const texto = h('textarea', { maxlength: '600', rows: '5', required: true,
    placeholder: '¿Qué le ha servido más? ¿Cuánto tiempo le ahorra?' });
  texto.value = c?.texto || '';
  const cuenta = h('span', { class: 'suave' });
  const contar = () => { cuenta.textContent = `${texto.value.trim().length} de 600 (mínimo 20)`; };
  texto.addEventListener('input', contar); contar();

  const estado = !c ? null
    : c.estado === 'APROBADO' ? aviso('Su opinión está publicada en el sitio. ¡Gracias!', 'ok')
      : c.estado === 'RECHAZADO' ? aviso(`No se publicó${c.motivo_rechazo ? `: ${c.motivo_rechazo}` : '.'} Puede corregirla y enviarla otra vez.`, 'alerta')
        : aviso('Recibimos su opinión. Saldrá en el sitio cuando la revisemos.');

  const guardar = h('button', { type: 'submit', class: 'primario' }, c ? 'Enviar cambios' : 'Enviar mi opinión');
  const borrar = c ? h('button', { type: 'button', class: 'peligro', onclick: () => conBoton(borrar, async () => {
    if (!confirm('¿Borrar su opinión? Si estaba publicada, sale del sitio.')) return;
    await api('/sitio/comentario', { method: 'DELETE', conEmisor: false });
    toast('Opinión borrada', 'ok'); vistaMiOpinion(cont);
  }) }, 'Borrar mi opinión') : null;

  const form = h('form', { class: 'tarjeta', onsubmit: (e) => {
    e.preventDefault();
    conBoton(guardar, async () => {
      await api('/sitio/comentario', { method: 'PUT', conEmisor: false, body: {
        nombre: nombre.value.trim(), empresa: empresa.value.trim() || null,
        calificacion: Number(calificacion.value), texto: texto.value.trim() } });
      toast('¡Gracias! La revisaremos pronto', 'ok');
      vistaMiOpinion(cont);
    });
  } },
  h('div', { class: 'campos dos' }, campo('Su nombre, como quiere que aparezca', nombre), campo('Empresa o profesión (opcional)', empresa)),
  campo('Calificación', calificacion),
  campo('Su opinión', texto), cuenta,
  h('p', { class: 'suave' }, 'Se publica su nombre, la empresa y el texto. Nunca su correo.'),
  h('div', { class: 'acciones-fila' }, guardar, borrar));

  vaciar(cont,
    h('div', { class: 'encabezado' }, h('h1', {}, 'Mi opinión')),
    h('p', { class: 'suave' }, 'Cuéntenos cómo le va con Conta Abi. Con su permiso la mostramos en la página principal para ayudar a otros a decidir.'),
    estado, form);
}
