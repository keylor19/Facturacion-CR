"""
Página de promoción administrable, sin tocar el código:

- Público: lo que muestra el sitio (precios vigentes, promociones y comentarios aprobados).
- Usuarios: cada usuario con cuenta deja (o cambia) su opinión; queda pendiente de aprobación.
- Administrador: aprueba o rechaza comentarios y maneja las promociones.

El sitio está en otro servidor y pinta estos datos con textContent: nunca se interpreta HTML.
"""
from datetime import date
from typing import Literal, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel, Field, field_validator, model_validator
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from api.models.database import ComentarioSitio, Emisor, Plan, PromocionSitio, Usuario, get_db
from api.security import Principal, autenticar, require_admin
from api.services import administracion, auditoria, limites
from api.services.cache import borrar, guardar_json, obtener_json
from api.services.fechas import ahora_cr

publico = APIRouter(prefix="/api/v1/publico/sitio", tags=["sitio de promoción"])
router = APIRouter(prefix="/api/v1/sitio", tags=["sitio de promoción"])
admin = APIRouter(prefix="/api/v1/admin/sitio", tags=["sitio de promoción"], dependencies=[Depends(require_admin)])

CLAVE_CACHE = "sitio:publico"
CACHE_SEGUNDOS = 60
MAX_PROMOCIONES = 6
MAX_COMENTARIOS = 12


def _texto(v: Optional[str]) -> Optional[str]:
    """Quita espacios de más y caracteres de control; vacío = None."""
    if v is None:
        return None
    sin_control = "".join(c for c in v if c == "\n" or c >= " ")
    limpio = "\n".join(" ".join(linea.split()) for linea in sin_control.split("\n")).strip()
    return limpio or None


def enlace_valido(v: Optional[str]) -> Optional[str]:
    """Solo rutas del mismo sitio (/panel/#/registro) o direcciones https://."""
    v = _texto(v)
    if v is None:
        return None
    if (v.startswith("/") and not v.startswith("//")) or v.startswith("https://"):
        if any(c in v for c in ' "\'<>\\'):
            raise ValueError("El enlace no puede tener espacios, comillas ni < >")
        return v
    raise ValueError("Use una ruta del sitio que empiece con / (p. ej. /panel/#/registro) o una dirección https://")


# ---------------------------------------------------------------- público

def contenido_publico(db: Session) -> dict:
    hoy = ahora_cr().date()
    a = administracion.ajustes(db)
    planes = db.scalars(select(Plan).where(Plan.activo.is_(True)).order_by(Plan.documentos)).all()
    promos = db.scalars(
        select(PromocionSitio).where(
            PromocionSitio.activo.is_(True),
            or_(PromocionSitio.desde.is_(None), PromocionSitio.desde <= hoy),
            or_(PromocionSitio.hasta.is_(None), PromocionSitio.hasta >= hoy),
        ).order_by(PromocionSitio.orden, PromocionSitio.created_at.desc()).limit(MAX_PROMOCIONES)
    ).all()
    aprobados = select(ComentarioSitio).where(ComentarioSitio.estado == "APROBADO")
    comentarios = db.scalars(aprobados.order_by(ComentarioSitio.revisado_en.desc()).limit(MAX_COMENTARIOS)).all()
    total, promedio = db.execute(
        select(func.count(ComentarioSitio.id), func.avg(ComentarioSitio.calificacion))
        .where(ComentarioSitio.estado == "APROBADO")).one()
    precio = lambda p: str(p) if p is not None else None   # noqa: E731
    return {
        "planes": [{"nombre": p.nombre, "descripcion": p.descripcion, "documentos": p.documentos,
                    "precio": str(p.precio), "moneda": p.moneda, "dias_vigencia": p.dias_vigencia} for p in planes],
        "mensualidades": {"sistema_en_linea": precio(a.precio_web_mensual),
                          "contabilidad": precio(a.precio_contabilidad_mensual),
                          "contador": precio(a.precio_contador_mensual),
                          "moneda": a.moneda_web},
        "precio_incluye_iva": a.precio_incluye_iva,
        "prueba": {"activa": bool(a.autoregistro), "dias": a.prueba_dias, "documentos": a.prueba_documentos},
        "contacto_ventas": a.contacto_ventas,
        "promociones": [{"titulo": p.titulo, "texto": p.texto, "etiqueta": p.etiqueta, "boton_texto": p.boton_texto,
                         "boton_enlace": p.boton_enlace, "destacada": p.destacada,
                         "hasta": p.hasta.isoformat() if p.hasta else None} for p in promos],
        "comentarios": [{"nombre": c.nombre, "empresa": c.empresa, "texto": c.texto, "calificacion": c.calificacion,
                         "fecha": (c.revisado_en or c.created_at).date().isoformat()} for c in comentarios],
        "opiniones": {"total": total, "promedio": round(float(promedio), 1) if promedio else None},
    }


@publico.get("")
def sitio_publico(request: Request, response: Response, db: Session = Depends(get_db)):
    """Lo que muestra la página de promoción. Sin datos personales: solo lo que el administrador publicó."""
    ip = request.client.host if request.client else "desconocida"
    limites.aplicar(f"sitio:{ip}", 60)
    datos = obtener_json(CLAVE_CACHE)
    if datos is None:
        datos = contenido_publico(db)
        db.commit()   # ajustes() puede crear la fila la primera vez
        guardar_json(CLAVE_CACHE, datos, CACHE_SEGUNDOS)
    response.headers["Cache-Control"] = f"public, max-age={CACHE_SEGUNDOS}"
    return datos


# ---------------------------------------------------------------- usuarios

class ComentarioRequest(BaseModel):
    nombre: str = Field(min_length=2, max_length=80, description="Como quiere aparecer en el sitio")
    empresa: Optional[str] = Field(default=None, max_length=120, description="Empresa o profesión (opcional)")
    texto: str = Field(min_length=20, max_length=600)
    calificacion: int = Field(ge=1, le=5)

    @field_validator("nombre", "empresa", "texto", mode="before")
    @classmethod
    def limpiar(cls, v):
        return _texto(v) if isinstance(v, str) else v


def _usuario(principal: Principal) -> str:
    if not principal.usuario_id or principal.es_admin:
        raise HTTPException(status_code=403, detail="Las opiniones las dejan los usuarios que usan el sistema")
    return principal.usuario_id


def _mi_comentario(c: Optional[ComentarioSitio]) -> Optional[dict]:
    if c is None:
        return None
    return {"nombre": c.nombre, "empresa": c.empresa, "texto": c.texto, "calificacion": c.calificacion,
            "estado": c.estado, "motivo_rechazo": c.motivo_rechazo, "actualizado": c.updated_at or c.created_at}


@router.get("/comentario")
def ver_mi_comentario(principal: Principal = Depends(autenticar), db: Session = Depends(get_db)):
    usuario_id = _usuario(principal)
    c = db.scalar(select(ComentarioSitio).where(ComentarioSitio.usuario_id == usuario_id))
    u = db.get(Usuario, usuario_id)
    e = db.get(Emisor, u.emisor_id) if u and u.emisor_id else None
    empresa = e.nombre if e else None
    return {"comentario": _mi_comentario(c), "sugerido": {"nombre": u.nombre if u else "", "empresa": empresa}}


@router.put("/comentario")
def guardar_mi_comentario(payload: ComentarioRequest, request: Request, principal: Principal = Depends(autenticar),
                          db: Session = Depends(get_db)):
    """Deja o cambia la opinión. Cada cambio vuelve a pasar por la aprobación del administrador."""
    usuario_id = _usuario(principal)
    limites.aplicar(f"comentario:{usuario_id}", 5)
    c = db.scalar(select(ComentarioSitio).where(ComentarioSitio.usuario_id == usuario_id))
    era_publico = c is not None and c.estado == "APROBADO"
    if c is None:
        c = ComentarioSitio(usuario_id=usuario_id)
        db.add(c)
    c.nombre, c.empresa, c.texto, c.calificacion = payload.nombre, payload.empresa, payload.texto, payload.calificacion
    c.estado, c.motivo_rechazo, c.revisado_por, c.revisado_en = "PENDIENTE", None, None, None
    db.commit()
    if era_publico:
        borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.comentario", principal=principal, request=request, detalle=f"{c.calificacion} estrellas")
    return _mi_comentario(c)


@router.delete("/comentario", status_code=204)
def borrar_mi_comentario(request: Request, principal: Principal = Depends(autenticar), db: Session = Depends(get_db)):
    usuario_id = _usuario(principal)
    c = db.scalar(select(ComentarioSitio).where(ComentarioSitio.usuario_id == usuario_id))
    if c is not None:
        db.delete(c)
        db.commit()
        borrar(CLAVE_CACHE)
        auditoria.registrar(db, "sitio.comentario.borrar", principal=principal, request=request)
    return Response(status_code=204)


# ---------------------------------------------------------------- administrador

EstadoComentario = Literal["PENDIENTE", "APROBADO", "RECHAZADO"]


class RechazoRequest(BaseModel):
    motivo: Optional[str] = Field(default=None, max_length=300, description="El usuario lo ve en su pantalla")


class PromocionRequest(BaseModel):
    titulo: str = Field(min_length=3, max_length=80)
    texto: str = Field(min_length=3, max_length=400)
    etiqueta: Optional[str] = Field(default=None, max_length=30)
    boton_texto: Optional[str] = Field(default=None, max_length=40)
    boton_enlace: Optional[str] = Field(default=None, max_length=300)
    destacada: bool = False
    desde: Optional[date] = None
    hasta: Optional[date] = None
    activo: bool = True
    orden: int = Field(default=0, ge=0, le=999)

    @field_validator("titulo", "texto", "etiqueta", "boton_texto", mode="before")
    @classmethod
    def limpiar(cls, v):
        return _texto(v) if isinstance(v, str) else v

    @field_validator("boton_enlace", mode="before")
    @classmethod
    def validar_enlace(cls, v):
        return enlace_valido(v) if isinstance(v, str) else v

    @model_validator(mode="after")
    def coherente(self):
        if self.desde and self.hasta and self.hasta < self.desde:
            raise ValueError("La fecha final no puede ser antes de la inicial")
        if bool(self.boton_texto) != bool(self.boton_enlace):
            raise ValueError("El botón necesita texto y enlace (o deje los dos vacíos)")
        return self


def _comentario_admin(c: ComentarioSitio, u: Optional[Usuario], empresa: Optional[str]) -> dict:
    return {"id": c.id, "nombre": c.nombre, "empresa": c.empresa, "texto": c.texto, "calificacion": c.calificacion,
            "estado": c.estado, "motivo_rechazo": c.motivo_rechazo, "revisado_por": c.revisado_por,
            "revisado_en": c.revisado_en, "fecha": c.updated_at or c.created_at,
            "usuario": {"email": u.email, "nombre": u.nombre, "es_contador": u.es_contador,
                        "empresa": empresa} if u else None}


def _promocion(p: PromocionSitio) -> dict:
    hoy = ahora_cr().date()
    vigente = p.activo and (p.desde is None or p.desde <= hoy) and (p.hasta is None or p.hasta >= hoy)
    return {"id": p.id, "titulo": p.titulo, "texto": p.texto, "etiqueta": p.etiqueta, "boton_texto": p.boton_texto,
            "boton_enlace": p.boton_enlace, "destacada": p.destacada, "desde": p.desde, "hasta": p.hasta,
            "activo": p.activo, "orden": p.orden, "vigente": vigente}


def _buscar_comentario(db: Session, comentario_id: UUID) -> ComentarioSitio:
    c = db.get(ComentarioSitio, str(comentario_id))
    if c is None:
        raise HTTPException(status_code=404, detail="Comentario no encontrado")
    return c


@admin.get("/comentarios")
def listar_comentarios(estado: Optional[EstadoComentario] = Query(default=None), db: Session = Depends(get_db)):
    q = select(ComentarioSitio, Usuario, Emisor.nombre) \
        .join(Usuario, Usuario.id == ComentarioSitio.usuario_id) \
        .outerjoin(Emisor, Emisor.id == Usuario.emisor_id)
    if estado:
        q = q.where(ComentarioSitio.estado == estado)
    filas = db.execute(q.order_by(ComentarioSitio.updated_at.desc()).limit(500)).all()
    conteo = dict(db.execute(select(ComentarioSitio.estado, func.count()).group_by(ComentarioSitio.estado)).all())
    return {"comentarios": [_comentario_admin(c, u, emp) for c, u, emp in filas],
            "conteo": {e: conteo.get(e, 0) for e in ("PENDIENTE", "APROBADO", "RECHAZADO")}}


@admin.post("/comentarios/{comentario_id}/aprobar")
def aprobar(comentario_id: UUID, request: Request, principal: Principal = Depends(require_admin),
            db: Session = Depends(get_db)):
    c = _buscar_comentario(db, comentario_id)
    c.estado, c.motivo_rechazo = "APROBADO", None
    c.revisado_por, c.revisado_en = auditoria.nombre_actor(db, principal), ahora_cr()
    db.commit()
    borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.comentario.aprobar", principal=principal, request=request, detalle=c.nombre)
    return {"estado": c.estado}


@admin.post("/comentarios/{comentario_id}/rechazar")
def rechazar(comentario_id: UUID, payload: RechazoRequest, request: Request,
             principal: Principal = Depends(require_admin), db: Session = Depends(get_db)):
    c = _buscar_comentario(db, comentario_id)
    era_publico = c.estado == "APROBADO"
    c.estado, c.motivo_rechazo = "RECHAZADO", _texto(payload.motivo)
    c.revisado_por, c.revisado_en = auditoria.nombre_actor(db, principal), ahora_cr()
    db.commit()
    if era_publico:
        borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.comentario.rechazar", principal=principal, request=request, detalle=c.nombre)
    return {"estado": c.estado}


@admin.delete("/comentarios/{comentario_id}", status_code=204)
def borrar_comentario(comentario_id: UUID, request: Request, principal: Principal = Depends(require_admin),
                      db: Session = Depends(get_db)):
    c = _buscar_comentario(db, comentario_id)
    nombre = c.nombre
    db.delete(c)
    db.commit()
    borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.comentario.borrar", principal=principal, request=request, detalle=nombre)
    return Response(status_code=204)


@admin.get("/promociones")
def listar_promociones(db: Session = Depends(get_db)):
    promos = db.scalars(select(PromocionSitio).order_by(PromocionSitio.orden, PromocionSitio.created_at.desc())).all()
    return [_promocion(p) for p in promos]


@admin.post("/promociones", status_code=201)
def crear_promocion(payload: PromocionRequest, request: Request, principal: Principal = Depends(require_admin),
                    db: Session = Depends(get_db)):
    p = PromocionSitio(**payload.model_dump(), creado_por=auditoria.nombre_actor(db, principal))
    db.add(p)
    db.commit()
    borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.promocion.crear", principal=principal, request=request, detalle=p.titulo)
    return _promocion(p)


@admin.put("/promociones/{promocion_id}")
def editar_promocion(promocion_id: UUID, payload: PromocionRequest, request: Request,
                     principal: Principal = Depends(require_admin), db: Session = Depends(get_db)):
    p = db.get(PromocionSitio, str(promocion_id))
    if p is None:
        raise HTTPException(status_code=404, detail="Promoción no encontrada")
    for campo, valor in payload.model_dump().items():
        setattr(p, campo, valor)
    db.commit()
    borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.promocion.editar", principal=principal, request=request, detalle=p.titulo)
    return _promocion(p)


@admin.delete("/promociones/{promocion_id}", status_code=204)
def borrar_promocion(promocion_id: UUID, request: Request, principal: Principal = Depends(require_admin),
                     db: Session = Depends(get_db)):
    p = db.get(PromocionSitio, str(promocion_id))
    if p is None:
        raise HTTPException(status_code=404, detail="Promoción no encontrada")
    titulo = p.titulo
    db.delete(p)
    db.commit()
    borrar(CLAVE_CACHE)
    auditoria.registrar(db, "sitio.promocion.borrar", principal=principal, request=request, detalle=titulo)
    return Response(status_code=204)
