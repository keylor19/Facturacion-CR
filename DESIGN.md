# Diseño de Conta Abi

Guía visual de la página de promoción (`sitio/`) y punto de partida del panel (`api/panel/`).

## Dirección

**Software financiero confiable, claro y actual.** Se inspira en los sitios de producto SaaS de pagos y contabilidad
(fondo claro con mucho aire, una imagen del producto como protagonista, tarjetas suaves, tipografía grande y apretada).
Debe sentirse costarricense y cercano: textos en "usted", sin tecnicismos y con lo que Hacienda exige
explicado en palabras simples.

- Lo que se muestra del producto es una **ilustración hecha con HTML y CSS**, no capturas. Así se ve nítida
  y carga rápido.
- El verde se reserva para lo que significa "aceptado por Hacienda" o "listo".
- Nada de testimonios, logos ni cifras inventadas. Los comentarios, las promociones y los precios vienen del
  API (los maneja el administrador en *Sitio web* del panel).

## Colores

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `--tinta` | `#0b1b33` | `#e8eefb` | Títulos |
| `--texto` | `#334155` | `#c3cede` | Texto |
| `--suave` | `#64748b` | `#8b9ab3` | Notas |
| `--fondo` | `#ffffff` | `#0a1220` | Fondo |
| `--fondo-2` | `#f5f8fd` | `#0f1a2d` | Secciones alternas |
| `--tarjeta` | `#ffffff` | `#13203a` | Tarjetas |
| `--borde` | `#e3e9f2` | `#22314d` | Bordes |
| `--azul` | `#2457d6` | `#6f9bff` | Acción principal, enlaces |
| `--azul-2` | `#5b4bd6` | `#9a8cff` | Acento del degradado |
| `--verde` | `#138a4a` | `#3fd08a` | Aceptado, listo |
| `--ambar` | `#b45309` | `#f4b25a` | Ofertas y etiquetas |

El modo oscuro sigue la configuración del equipo (`prefers-color-scheme`).

## Tipografía

Fuentes del sistema (`system-ui`, Segoe UI, Roboto), sin descargar archivos. Así cumple la CSP y carga al instante.

- Título principal: `clamp(2.3rem, 5vw, 3.9rem)`, peso 800, interletrado −0.035em.
- Títulos de sección: `clamp(1.8rem, 3.2vw, 2.6rem)`, peso 750.
- Texto: 17px, interlineado 1.6. Ancho máximo de párrafo: 62ch.

## Forma

- Radio: 10px en botones, 18px en tarjetas, 24px en paneles grandes.
- Sombras suaves, en capas; nunca negras sólidas.
- Espaciado de secciones: `clamp(72px, 10vw, 128px)` arriba y abajo.
- Contenedor: 1180px.

## Movimiento

Solo transiciones cortas (150–200 ms) en botones y tarjetas. Con `prefers-reduced-motion` no hay movimiento.

## Accesibilidad

- Contraste AA en claro y en oscuro.
- Foco visible en todo lo que se puede usar (`:focus-visible`, anillo azul de 3px).
- El menú del teléfono y las preguntas frecuentes usan `<details>`, así que funcionan sin JavaScript y con teclado.
- Enlace "Saltar al contenido".

## Seguridad (CSP del sitio)

- `script-src 'self'`: solo `sitio/js/sitio.js`, que lee `/api/v1/publico/sitio` y pinta con `textContent`.
- Si el API no responde, la página se ve completa. Solo se ocultan las promociones y las opiniones, y los
  precios dicen "consulte al crear su cuenta".
