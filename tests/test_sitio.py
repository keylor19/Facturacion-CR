"""Página de promoción administrable: promociones, precios y comentarios con aprobación."""
from datetime import timedelta
from decimal import Decimal

from api.models.database import Plan
from api.routes.sitio import enlace_valido
from api.services import administracion, usuarios
from api.services.fechas import ahora_cr

import pytest

PASSWORD = "Clave-Segura-2026"


def _sesion(app_client, email):
    token = app_client.post("/api/v1/auth/login", json={"email": email, "password": PASSWORD}).json()["token"]
    return {"Authorization": f"Bearer {token}", "X-API-Key": ""}


@pytest.fixture
def usuario(db, emisor, app_client):
    usuarios.crear_usuario(db, "duena@pruebas.cr", "María Pérez", PASSWORD, False, emisor.id, "dueno")
    return _sesion(app_client, "duena@pruebas.cr")


OPINION = {"nombre": "María Pérez", "empresa": "Pruebas S.A.", "calificacion": 5,
           "texto": "Facturo en un minuto y mi contadora ve todo al día. Muy recomendado."}


def test_el_comentario_solo_se_publica_cuando_el_administrador_lo_aprueba(app_client, admin, usuario):
    assert app_client.get("/api/v1/sitio/comentario", headers=usuario).json()["sugerido"] == {
        "nombre": "María Pérez", "empresa": "Pruebas S.A."}
    r = app_client.put("/api/v1/sitio/comentario", headers=usuario, json=OPINION)
    assert r.status_code == 200 and r.json()["estado"] == "PENDIENTE"
    assert app_client.get("/api/v1/publico/sitio").json()["comentarios"] == []

    lista = admin.get("/api/v1/admin/sitio/comentarios?estado=PENDIENTE").json()
    assert lista["conteo"]["PENDIENTE"] == 1
    c = lista["comentarios"][0]
    assert c["usuario"]["email"] == "duena@pruebas.cr" and c["usuario"]["empresa"] == "Pruebas S.A."
    assert admin.post(f"/api/v1/admin/sitio/comentarios/{c['id']}/aprobar").status_code == 200

    sitio = app_client.get("/api/v1/publico/sitio")
    assert sitio.headers["Cache-Control"] == "public, max-age=60"
    publicado = sitio.json()["comentarios"]
    assert publicado == [{"nombre": "María Pérez", "empresa": "Pruebas S.A.", "texto": OPINION["texto"],
                          "calificacion": 5, "fecha": publicado[0]["fecha"]}]
    assert "email" not in str(sitio.json())   # el sitio nunca muestra el correo
    assert sitio.json()["opiniones"] == {"total": 1, "promedio": 5.0}

    # Si lo cambia, sale del sitio hasta que se apruebe otra vez
    app_client.put("/api/v1/sitio/comentario", headers=usuario, json={**OPINION, "calificacion": 4})
    assert app_client.get("/api/v1/publico/sitio").json()["comentarios"] == []

    admin.post(f"/api/v1/admin/sitio/comentarios/{c['id']}/rechazar", json={"motivo": "Sin nombre de empresa real"})
    mio = app_client.get("/api/v1/sitio/comentario", headers=usuario).json()["comentario"]
    assert mio["estado"] == "RECHAZADO" and mio["motivo_rechazo"] == "Sin nombre de empresa real"

    assert app_client.delete("/api/v1/sitio/comentario", headers=usuario).status_code == 204
    assert app_client.get("/api/v1/sitio/comentario", headers=usuario).json()["comentario"] is None


def test_quien_puede_comentar_y_validaciones(app_client, admin, client, usuario):
    assert app_client.get("/api/v1/sitio/comentario", headers={"X-API-Key": ""}).status_code == 401   # sin sesión
    assert client.put("/api/v1/sitio/comentario", json=OPINION).status_code == 403   # llave de API
    assert admin.put("/api/v1/sitio/comentario", json=OPINION).status_code == 403    # administrador
    assert app_client.put("/api/v1/sitio/comentario", headers=usuario,
                          json={**OPINION, "calificacion": 6}).status_code == 422
    assert app_client.put("/api/v1/sitio/comentario", headers=usuario,
                          json={**OPINION, "texto": "   muy   bueno   "}).status_code == 422   # muy corto
    r = app_client.put("/api/v1/sitio/comentario", headers=usuario,
                       json={**OPINION, "nombre": "  Ana\x00  Mora ", "texto": "Línea uno   del texto\nlínea dos del texto"})
    assert r.json()["nombre"] == "Ana Mora" and r.json()["texto"] == "Línea uno del texto\nlínea dos del texto"
    # Un usuario no puede aprobar
    assert app_client.get("/api/v1/admin/sitio/comentarios", headers=usuario).status_code == 403


def test_promociones_vigentes_y_precios_del_panel(db, app_client, admin):
    hoy = ahora_cr().date()
    base = {"titulo": "Primer mes gratis", "texto": "Para contadores que se inscriben en enero.",
            "etiqueta": "Oferta", "boton_texto": "Aprovechar", "boton_enlace": "/panel/#/registro", "destacada": True}
    r = admin.post("/api/v1/admin/sitio/promociones", json=base)
    assert r.status_code == 201 and r.json()["vigente"] is True
    admin.post("/api/v1/admin/sitio/promociones", json={**base, "titulo": "Vencida", "hasta": str(hoy - timedelta(days=1))})
    admin.post("/api/v1/admin/sitio/promociones", json={**base, "titulo": "Apagada", "activo": False})
    admin.post("/api/v1/admin/sitio/promociones", json={**base, "titulo": "Futura", "desde": str(hoy + timedelta(days=3))})

    a = administracion.ajustes(db)
    a.precio_web_mensual, a.precio_contador_mensual, a.prueba_dias = Decimal("9000"), Decimal("15000"), 15
    db.add(Plan(nombre="Inicial", documentos=50, precio=Decimal("5000"), moneda="CRC", activo=True))
    db.add(Plan(nombre="Oculto", documentos=10, precio=Decimal("1"), moneda="CRC", activo=False))
    db.commit()

    s = app_client.get("/api/v1/publico/sitio").json()
    assert [p["titulo"] for p in s["promociones"]] == ["Primer mes gratis"]
    assert [p["nombre"] for p in s["planes"]] == ["Inicial"]
    assert s["mensualidades"] == {"sistema_en_linea": "9000.00", "contabilidad": None, "contador": "15000.00", "moneda": "CRC"}
    assert s["prueba"]["dias"] == 15

    pid = r.json()["id"]
    editada = admin.put(f"/api/v1/admin/sitio/promociones/{pid}", json={**base, "titulo": "Dos meses gratis"})
    assert editada.json()["titulo"] == "Dos meses gratis"
    assert app_client.get("/api/v1/publico/sitio").json()["promociones"][0]["titulo"] == "Dos meses gratis"
    assert admin.delete(f"/api/v1/admin/sitio/promociones/{pid}").status_code == 204
    assert app_client.get("/api/v1/publico/sitio").json()["promociones"] == []


@pytest.mark.parametrize("enlace", ["javascript:alert(1)", "//otro.com", "http://sin-cifrar.com", "/a b", '/"x'])
def test_la_promocion_solo_acepta_enlaces_seguros(admin, enlace):
    r = admin.post("/api/v1/admin/sitio/promociones",
                   json={"titulo": "Prueba", "texto": "Texto", "boton_texto": "Ver", "boton_enlace": enlace})
    assert r.status_code == 422


def test_enlaces_permitidos():
    assert enlace_valido("/panel/#/registro") == "/panel/#/registro"
    assert enlace_valido("https://wa.me/50688888888") == "https://wa.me/50688888888"
    assert enlace_valido("  ") is None


def test_el_contador_tambien_deja_su_opinion(db, app_client):
    u = usuarios.crear_usuario(db, "conta@pruebas.cr", "Sofía Solano", PASSWORD, False, None, "dueno")
    u.es_contador = True
    db.commit()
    h = _sesion(app_client, "conta@pruebas.cr")
    r = app_client.put("/api/v1/sitio/comentario", headers=h, json={**OPINION, "empresa": "Contadora pública"})
    assert r.status_code == 200 and r.json()["estado"] == "PENDIENTE"
