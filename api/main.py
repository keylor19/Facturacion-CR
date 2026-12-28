"""
Punto de entrada de la aplicación web (FastAPI).

Arma la app: registra las rutas de la API (/api/v1/...), sirve el panel web
(/panel/), aplica los encabezados de seguridad (CSP sin scripts en línea) y el
límite de solicitudes. La lógica de negocio vive en api/services/; las rutas
solo validan, autorizan y llaman a esos servicios.
"""
import logging
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles

from api.routes import (
    administracion, auth, borradores, buzon, cajas, callback, catalogo, cobros, compras, contabilidad, emisores,
    empresa, facturas, hacienda, health, publico, recepcion, recurrentes, registro, reportes, saldo, servicios,
    sitio,
)
from api.services import enlaces
from config.settings import get_settings

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
settings = get_settings()

es_prod = settings.AMBIENTE == "prod"
ocultar_docs = es_prod and not settings.DOCS_PUBLICAS
PANEL_DIR = Path(__file__).parent / "panel"

app = FastAPI(
    title="Conta Abi — API de facturación electrónica",
    description="Emisión y recepción de comprobantes electrónicos v4.4 ante el Ministerio de "
                "Hacienda de Costa Rica, para varios emisores. Panel web en /panel/.",
    version="3.0.0",
    # En producción la documentación solo se publica si DOCS_PUBLICAS=true
    docs_url=None if ocultar_docs else "/docs",
    redoc_url=None if ocultar_docs else "/redoc",
    openapi_url=None if ocultar_docs else "/openapi.json",
)

# Política de contenido del panel: solo recursos propios, sin scripts inline.
CSP_PANEL = (
    "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data: blob:; "
    "connect-src 'self'; font-src 'self'; object-src 'none'; base-uri 'none'; "
    "form-action 'self'; frame-ancestors 'none'"
)


@app.middleware("http")
async def cabeceras_seguridad(request: Request, call_next):
    response = await call_next(request)
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("X-Frame-Options", "DENY")
    response.headers.setdefault("Referrer-Policy", "no-referrer")
    if request.url.path.startswith("/panel"):
        response.headers["Content-Security-Policy"] = CSP_PANEL
        response.headers["Cache-Control"] = "no-cache"
    elif request.url.path.startswith("/api/"):
        response.headers.setdefault("Cache-Control", "no-store")
    if es_prod:
        response.headers.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
    return response


if settings.cors_origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
        allow_headers=["Content-Type", "X-API-Key", "X-Emisor-Id", "Authorization"],
        # El panel en otro dominio solo puede leer los encabezados que se listan aquí
        expose_headers=["X-Documentos-Disponibles", "Retry-After", "X-Requiere-Servicio", "X-Requiere-2FA"],
        max_age=600,
    )

app.include_router(auth.router)
app.include_router(facturas.router)
app.include_router(recepcion.router)
app.include_router(buzon.router)
app.include_router(reportes.router)
app.include_router(saldo.router)
app.include_router(saldo.admin)
app.include_router(catalogo.router)
app.include_router(borradores.router)
app.include_router(cajas.router)
app.include_router(cobros.router)
app.include_router(recurrentes.router)
app.include_router(publico.router)
app.include_router(empresa.router)
app.include_router(registro.router)
app.include_router(registro.oauth_router)
app.include_router(compras.router)
app.include_router(compras.admin)
app.include_router(contabilidad.router)
app.include_router(servicios.router)
app.include_router(servicios.admin)
app.include_router(hacienda.router)
app.include_router(emisores.router)
app.include_router(administracion.router)
app.include_router(sitio.publico)
app.include_router(sitio.router)
app.include_router(sitio.admin)
app.include_router(callback.router)
app.include_router(health.router)

if settings.SERVIR_PANEL:
    # Un solo servidor (y desarrollo): la API también entrega el panel
    app.mount("/panel", StaticFiles(directory=PANEL_DIR, html=True), name="panel")


@app.get("/", include_in_schema=False)
def inicio():
    # Con el panel en otro servidor, quien abra la dirección de la API llega al panel
    return RedirectResponse(f"{enlaces.url_panel(absoluta=False)}/")
