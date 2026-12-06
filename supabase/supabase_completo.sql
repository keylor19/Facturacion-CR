-- =====================================================================
-- supabase_completo.sql — Los tres scripts en uno (01 + 02 + 03)
-- Para pegar de una sola vez en el SQL Editor de Supabase.
-- =====================================================================

-- =====================================================================
-- 01_esquema.sql — Esquema completo de la base de facturación electrónica
-- =====================================================================
-- Origen: las 23 migraciones de Alembic (0001 a 0023) aplicadas sobre
-- PostgreSQL 16 y exportadas con pg_dump --schema-only.
-- Contiene: 1 tipo enumerado, 40 tablas (39 del sistema + alembic_version),
-- llaves primarias, únicas, foráneas e índices.
--
-- Cómo cargarlo en Supabase: SQL Editor > New query > pegar y ejecutar
-- (o con psql, ver README.md). Se ejecuta en una sola transacción:
-- si algo falla, no queda nada a medias.
-- =====================================================================

BEGIN;

--
-- PostgreSQL database dump
--


-- Dumped from database version 16.15
-- Dumped by pg_dump version 16.15

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;

--


--
-- Name: estadofactura; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.estadofactura AS ENUM (
    'PENDIENTE',
    'ENVIADO',
    'ACEPTADO',
    'RECHAZADO',
    'ERROR_COMUNICACION',
    'CONTINGENCIA'
);


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: abonos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.abonos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    factura_id uuid NOT NULL,
    fecha date NOT NULL,
    monto numeric(18,5) NOT NULL,
    medio_pago character varying(2) DEFAULT '04'::character varying NOT NULL,
    referencia character varying(100),
    nota character varying(250),
    registrado_por character varying(200),
    anulado boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: ajustes_ventas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ajustes_ventas (
    id integer NOT NULL,
    emisor_ventas_id uuid,
    codigo_cabys character varying(13),
    codigo_tarifa_iva character varying(2) NOT NULL,
    precio_incluye_iva boolean NOT NULL,
    tipo_comprobante character varying(2) NOT NULL,
    medio_pago character varying(2) NOT NULL,
    updated_at timestamp with time zone,
    instrucciones_pago text,
    contacto_ventas character varying(200),
    correo_avisos character varying(160),
    autoregistro boolean DEFAULT true NOT NULL,
    prueba_documentos integer DEFAULT 20 NOT NULL,
    prueba_dias integer DEFAULT 15 NOT NULL,
    precio_web_mensual numeric(18,2),
    moneda_web character varying(3) DEFAULT 'CRC'::character varying NOT NULL,
    precio_contabilidad_mensual numeric(18,2),
    precio_contador_mensual numeric(18,2),
    dias_para_pagar integer DEFAULT 10 NOT NULL
);


--
-- Name: ajustes_ventas_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ajustes_ventas_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ajustes_ventas_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ajustes_ventas_id_seq OWNED BY public.ajustes_ventas.id;


--
-- Name: alembic_version; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.alembic_version (
    version_num character varying(32) NOT NULL
);


--
-- Name: api_keys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.api_keys (
    id uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    prefijo character varying(12) NOT NULL,
    hash character varying(64) NOT NULL,
    es_admin boolean NOT NULL,
    emisor_id uuid,
    activa boolean NOT NULL,
    ultimo_uso timestamp with time zone,
    created_at timestamp with time zone
);


--
-- Name: asiento_lineas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asiento_lineas (
    id uuid NOT NULL,
    asiento_id uuid NOT NULL,
    cuenta_id uuid NOT NULL,
    debe numeric(18,2) DEFAULT '0'::numeric NOT NULL,
    haber numeric(18,2) DEFAULT '0'::numeric NOT NULL,
    detalle character varying(200)
);


--
-- Name: asientos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.asientos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    numero integer NOT NULL,
    fecha date NOT NULL,
    descripcion character varying(300) NOT NULL,
    origen character varying(15) DEFAULT 'manual'::character varying NOT NULL,
    documento_ref character varying(80),
    editado boolean DEFAULT false NOT NULL,
    anulado boolean DEFAULT false NOT NULL,
    creado_por character varying(200),
    created_at timestamp with time zone
);


--
-- Name: auditoria; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.auditoria (
    id uuid NOT NULL,
    fecha timestamp with time zone,
    actor character varying(200) NOT NULL,
    accion character varying(60) NOT NULL,
    emisor_id uuid,
    detalle text,
    ip character varying(64)
);


--
-- Name: borradores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.borradores (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    clase character varying(10) NOT NULL,
    numero integer,
    tipo_documento character varying(2) NOT NULL,
    receptor_nombre character varying(200),
    receptor_identificacion character varying(20),
    receptor_correo character varying(160),
    moneda character varying(3) NOT NULL,
    monto_impuesto numeric(18,5),
    monto_total numeric(18,5),
    datos jsonb NOT NULL,
    vence date,
    estado character varying(10) NOT NULL,
    factura_id uuid,
    creado_por character varying(200),
    created_at timestamp with time zone,
    updated_at timestamp with time zone
);


--
-- Name: buzones_correo; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.buzones_correo (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    servidor character varying(200) NOT NULL,
    puerto integer NOT NULL,
    usuario character varying(200) NOT NULL,
    password_cifrado bytea NOT NULL,
    carpeta character varying(200) NOT NULL,
    activo boolean NOT NULL,
    uid_validity bigint,
    ultimo_uid bigint,
    ultima_revision timestamp with time zone,
    ultimo_error text,
    documentos_importados integer NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone
);


--
-- Name: cabys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cabys (
    codigo character varying(13) NOT NULL,
    descripcion text NOT NULL,
    impuesto numeric(5,2) NOT NULL,
    categorias jsonb NOT NULL,
    busqueda text NOT NULL,
    busqueda_categorias text NOT NULL,
    actualizado_en timestamp with time zone NOT NULL
);


--
-- Name: cajas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cajas (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    sucursal integer NOT NULL,
    terminal integer NOT NULL,
    estado character varying(10) NOT NULL,
    monto_apertura numeric(18,2) NOT NULL,
    abierta_por character varying(200),
    abierta_en timestamp with time zone NOT NULL,
    monto_contado numeric(18,2),
    cerrada_por character varying(200),
    cerrada_en timestamp with time zone,
    notas text,
    resumen jsonb
);


--
-- Name: categorias; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.categorias (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    nombre character varying(60) NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: clientes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clientes (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    tipo_identificacion character varying(2) NOT NULL,
    numero_identificacion character varying(20) NOT NULL,
    nombre character varying(100) NOT NULL,
    nombre_comercial character varying(80),
    correo character varying(160),
    telefono character varying(20),
    codigo_actividad character varying(6),
    provincia character varying(1),
    canton character varying(2),
    distrito character varying(2),
    otras_senas character varying(250),
    notas text,
    activo boolean NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone
);


--
-- Name: cobros_mensuales; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cobros_mensuales (
    id uuid NOT NULL,
    cliente character varying(40) NOT NULL,
    emisor_id uuid,
    usuario_id uuid,
    periodo date NOT NULL,
    lineas jsonb NOT NULL,
    total numeric(18,2) NOT NULL,
    moneda character varying(3) DEFAULT 'CRC'::character varying NOT NULL,
    emitido date NOT NULL,
    vence date NOT NULL,
    estado character varying(10) DEFAULT 'PENDIENTE'::character varying NOT NULL,
    referencia_pago character varying(100),
    reportado_en timestamp with time zone,
    pagado_en timestamp with time zone,
    confirmado_por character varying(200),
    factura_id uuid,
    comprobante_error text,
    created_at timestamp with time zone
);


--
-- Name: combo_componentes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.combo_componentes (
    id uuid NOT NULL,
    combo_id uuid NOT NULL,
    producto_id uuid NOT NULL,
    cantidad numeric(18,3) NOT NULL
);


--
-- Name: consecutivos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.consecutivos (
    emisor_id uuid NOT NULL,
    sucursal integer NOT NULL,
    terminal integer NOT NULL,
    tipo_documento character varying(2) NOT NULL,
    ultimo bigint NOT NULL
);


--
-- Name: consumos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.consumos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    paquete_id uuid NOT NULL,
    referencia character varying(71) NOT NULL,
    tipo_documento character varying(2) NOT NULL,
    factura_id uuid,
    documento_recibido_id uuid,
    created_at timestamp with time zone
);


--
-- Name: contrataciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contrataciones (
    id uuid NOT NULL,
    cliente character varying(40) NOT NULL,
    emisor_id uuid,
    usuario_id uuid,
    servicio character varying(20) NOT NULL,
    precio numeric(18,2) NOT NULL,
    moneda character varying(3) DEFAULT 'CRC'::character varying NOT NULL,
    desde date NOT NULL,
    hasta date,
    gratis_hasta date,
    creado_por character varying(200),
    created_at timestamp with time zone
);


--
-- Name: cuentas_contables; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cuentas_contables (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    codigo character varying(30) NOT NULL,
    nombre character varying(150) NOT NULL,
    tipo character varying(10) NOT NULL,
    acepta_movimientos boolean DEFAULT true NOT NULL,
    clave_sistema character varying(30),
    activa boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: descuentos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.descuentos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    tipo character varying(10) NOT NULL,
    valor numeric(18,5) NOT NULL,
    alcance character varying(10) NOT NULL,
    categoria_id uuid,
    producto_id uuid,
    cantidad_minima numeric(18,3),
    codigo_descuento character varying(2) NOT NULL,
    desde date,
    hasta date,
    activo boolean NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: documentos_recibidos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.documentos_recibidos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    clave character varying(50) NOT NULL,
    tipo_documento character varying(2),
    fecha_emision timestamp with time zone,
    proveedor_tipo_identificacion character varying(2),
    proveedor_identificacion character varying(20) NOT NULL,
    proveedor_nombre character varying(200),
    moneda character varying(3) NOT NULL,
    tipo_cambio numeric(18,5),
    total_impuesto numeric(18,5) NOT NULL,
    total_comprobante numeric(18,5) NOT NULL,
    firma_valida boolean,
    xml_original text NOT NULL,
    xml_respuesta_proveedor text,
    mensaje character varying(1),
    detalle_mensaje character varying(160),
    codigo_actividad character varying(6),
    condicion_impuesto character varying(2),
    monto_impuesto_acreditar numeric(18,5),
    monto_gasto_aplicable numeric(18,5),
    consecutivo_receptor character varying(20),
    fecha_mensaje timestamp with time zone,
    xml_firmado text,
    estado public.estadofactura,
    estado_hacienda character varying(100),
    mensaje_hacienda text,
    envio_json jsonb,
    clave_consulta character varying(71),
    intentos_envio integer NOT NULL,
    ultimo_envio timestamp with time zone,
    xml_respuesta text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    origen character varying(10) NOT NULL
);


--
-- Name: emisores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.emisores (
    id uuid NOT NULL,
    tipo_identificacion character varying(2) NOT NULL,
    numero_identificacion character varying(12) NOT NULL,
    nombre character varying(100) NOT NULL,
    nombre_comercial character varying(80),
    codigo_actividad character varying(6) NOT NULL,
    correo character varying(160) NOT NULL,
    telefono_codigo_pais character varying(3),
    telefono character varying(20),
    provincia character varying(1) NOT NULL,
    canton character varying(2) NOT NULL,
    distrito character varying(2) NOT NULL,
    barrio character varying(50),
    otras_senas character varying(250) NOT NULL,
    proveedor_sistemas character varying(20),
    ambiente character varying(4) NOT NULL,
    hacienda_usuario character varying(100),
    hacienda_password_cifrado bytea,
    cert_p12_cifrado bytea,
    cert_password_cifrado bytea,
    cert_sujeto character varying(300),
    cert_vence timestamp with time zone,
    webhook_url character varying(500),
    webhook_secret_cifrado bytea,
    activo boolean NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    registro_fiscal_8707 character varying(12),
    facturacion_web boolean DEFAULT false NOT NULL,
    logo bytea,
    logo_tipo character varying(20),
    acceso_api boolean DEFAULT true NOT NULL,
    recordar_cobros boolean DEFAULT false NOT NULL,
    solo_contabilidad boolean DEFAULT false NOT NULL,
    contador_id uuid
);


--
-- Name: facturas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facturas (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    clave character varying(50) NOT NULL,
    numero_consecutivo character varying(20) NOT NULL,
    tipo_documento character varying(2) NOT NULL,
    fecha_emision timestamp with time zone NOT NULL,
    referencia_externa character varying(100),
    factura_origen_id uuid,
    receptor_nombre character varying(200),
    receptor_identificacion character varying(20),
    receptor_tipo_identificacion character varying(2),
    receptor_correo character varying(160),
    condicion_venta character varying(2),
    moneda character varying(3) NOT NULL,
    tipo_cambio numeric(18,5),
    total_venta numeric(18,5) NOT NULL,
    total_descuentos numeric(18,5) NOT NULL,
    total_gravado numeric(18,5) NOT NULL,
    total_exento numeric(18,5) NOT NULL,
    total_exonerado numeric(18,5) NOT NULL,
    total_otros_cargos numeric(18,5) NOT NULL,
    monto_impuesto numeric(18,5) NOT NULL,
    monto_total numeric(18,5) NOT NULL,
    estado public.estadofactura NOT NULL,
    estado_hacienda character varying(100),
    mensaje_hacienda text,
    envio_json jsonb,
    clave_consulta character varying(71),
    intentos_envio integer NOT NULL,
    ultimo_envio timestamp with time zone,
    correo_enviado boolean NOT NULL,
    xml_firmado text,
    xml_respuesta text,
    json_original jsonb,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    situacion character varying(1) DEFAULT '1'::character varying NOT NULL,
    total_no_sujeto numeric(18,5) DEFAULT '0'::numeric NOT NULL,
    total_iva_devuelto numeric(18,5) DEFAULT '0'::numeric NOT NULL,
    caja_id uuid,
    codigo_referencia character varying(2),
    referencia_clave character varying(50),
    periodo_fiscal date,
    importada boolean DEFAULT false NOT NULL
);


--
-- Name: facturas_detalles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facturas_detalles (
    id uuid NOT NULL,
    factura_id uuid,
    linea_numero integer NOT NULL,
    codigo_cabys character varying(13),
    codigo_producto character varying(50),
    descripcion character varying(500) NOT NULL,
    unidad_medida character varying(15),
    es_servicio boolean NOT NULL,
    cantidad numeric(18,6) NOT NULL,
    precio_unitario numeric(18,6) NOT NULL,
    descuento numeric(18,5) NOT NULL,
    subtotal numeric(18,5) NOT NULL,
    base_imponible numeric(18,5) NOT NULL,
    codigo_tarifa_iva character varying(2),
    impuesto_porcentaje numeric(5,2),
    impuesto_monto numeric(18,5),
    monto_exonerado numeric(18,5) NOT NULL,
    impuesto_neto numeric(18,5) NOT NULL,
    monto_total numeric(18,5) NOT NULL,
    impuesto_asumido numeric(18,5) DEFAULT '0'::numeric NOT NULL
);


--
-- Name: facturas_eventos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facturas_eventos (
    id uuid NOT NULL,
    factura_id uuid,
    documento_recibido_id uuid,
    evento character varying(50) NOT NULL,
    detalle text,
    created_at timestamp with time zone
);


--
-- Name: facturas_recurrentes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facturas_recurrentes (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    nombre character varying(120) NOT NULL,
    datos jsonb NOT NULL,
    frecuencia character varying(10) DEFAULT 'mensual'::character varying NOT NULL,
    proxima date NOT NULL,
    hasta date,
    activa boolean DEFAULT true NOT NULL,
    emitidas integer DEFAULT 0 NOT NULL,
    ultima_factura_id uuid,
    ultimo_error text,
    creada_por character varying(200),
    created_at timestamp with time zone,
    updated_at timestamp with time zone
);


--
-- Name: movimientos_caja; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.movimientos_caja (
    id uuid NOT NULL,
    caja_id uuid NOT NULL,
    tipo character varying(10) NOT NULL,
    monto numeric(18,2) NOT NULL,
    motivo character varying(200) NOT NULL,
    usuario character varying(200),
    fecha timestamp with time zone NOT NULL
);


--
-- Name: movimientos_inventario; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.movimientos_inventario (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    producto_id uuid NOT NULL,
    fecha timestamp with time zone,
    tipo character varying(12) NOT NULL,
    cantidad numeric(18,3) NOT NULL,
    existencia_resultante numeric(18,3) NOT NULL,
    costo_unitario numeric(18,5),
    factura_id uuid,
    nota character varying(300),
    usuario character varying(200)
);


--
-- Name: paquetes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.paquetes (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    plan_id uuid,
    nombre character varying(80) NOT NULL,
    documentos integer NOT NULL,
    usados integer NOT NULL,
    precio numeric(18,2) NOT NULL,
    moneda character varying(3) NOT NULL,
    referencia_pago character varying(100),
    notas text,
    vence timestamp with time zone,
    anulado boolean NOT NULL,
    creado_por character varying(160),
    created_at timestamp with time zone,
    factura_id uuid,
    comprobante_error text
);


--
-- Name: periodos_cerrados; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.periodos_cerrados (
    emisor_id uuid NOT NULL,
    mes date NOT NULL,
    cerrado_por character varying(200),
    created_at timestamp with time zone
);


--
-- Name: planes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.planes (
    id uuid NOT NULL,
    nombre character varying(80) NOT NULL,
    descripcion character varying(300),
    documentos integer NOT NULL,
    precio numeric(18,2) NOT NULL,
    moneda character varying(3) NOT NULL,
    dias_vigencia integer,
    activo boolean NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: productos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.productos (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    codigo_cabys character varying(13) NOT NULL,
    descripcion character varying(200) NOT NULL,
    unidad_medida character varying(15) NOT NULL,
    es_servicio boolean NOT NULL,
    precio_unitario numeric(18,5) NOT NULL,
    codigo_tarifa_iva character varying(2) NOT NULL,
    costo_unitario numeric(18,5),
    controla_inventario boolean NOT NULL,
    existencia numeric(18,3) NOT NULL,
    existencia_minima numeric(18,3),
    activo boolean NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    categoria_id uuid,
    es_combo boolean NOT NULL
);


--
-- Name: registros; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.registros (
    id uuid NOT NULL,
    token_hash character varying(64) NOT NULL,
    emisor_id uuid,
    usuario_id uuid NOT NULL,
    expira timestamp with time zone NOT NULL,
    confirmado timestamp with time zone,
    ip character varying(45),
    created_at timestamp with time zone
);


--
-- Name: registros_hacienda; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.registros_hacienda (
    id uuid NOT NULL,
    tipo character varying(20) NOT NULL,
    clave character varying(60) NOT NULL,
    ruta character varying(80) NOT NULL,
    parametros jsonb NOT NULL,
    encontrado boolean NOT NULL,
    datos jsonb,
    actualizado_en timestamp with time zone NOT NULL,
    usado_en timestamp with time zone NOT NULL
);


--
-- Name: sesiones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sesiones (
    id uuid NOT NULL,
    usuario_id uuid NOT NULL,
    token_hash character varying(64) NOT NULL,
    expira timestamp with time zone NOT NULL,
    ip character varying(64),
    created_at timestamp with time zone
);


--
-- Name: solicitudes_compra; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.solicitudes_compra (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    plan_id uuid,
    documentos integer DEFAULT 0 NOT NULL,
    meses_web integer DEFAULT 0 NOT NULL,
    monto numeric(18,2) NOT NULL,
    moneda character varying(3) DEFAULT 'CRC'::character varying NOT NULL,
    medio_pago character varying(2) DEFAULT '06'::character varying NOT NULL,
    referencia character varying(100) NOT NULL,
    comprobante bytea,
    comprobante_tipo character varying(40),
    estado character varying(10) DEFAULT 'PENDIENTE'::character varying NOT NULL,
    motivo character varying(300),
    solicitada_por character varying(200),
    resuelta_por character varying(200),
    resuelta_en timestamp with time zone,
    created_at timestamp with time zone
);


--
-- Name: suscripciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.suscripciones (
    id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    servicio character varying(20) NOT NULL,
    desde timestamp with time zone NOT NULL,
    hasta timestamp with time zone NOT NULL,
    meses integer NOT NULL,
    precio numeric(18,2) NOT NULL,
    moneda character varying(3) NOT NULL,
    referencia_pago character varying(100),
    notas text,
    anulada boolean NOT NULL,
    creado_por character varying(200),
    created_at timestamp with time zone,
    factura_id uuid,
    comprobante_error text
);


--
-- Name: tipos_cambio; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tipos_cambio (
    fecha date NOT NULL,
    usd_compra numeric(12,4),
    usd_venta numeric(12,4),
    eur_colones numeric(12,4),
    eur_dolares numeric(12,6),
    actualizado_en timestamp with time zone NOT NULL
);


--
-- Name: usuario_empresas; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.usuario_empresas (
    usuario_id uuid NOT NULL,
    emisor_id uuid NOT NULL,
    rol character varying(20) DEFAULT 'contador'::character varying NOT NULL,
    created_at timestamp with time zone
);


--
-- Name: usuarios; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.usuarios (
    id uuid NOT NULL,
    email character varying(160) NOT NULL,
    nombre character varying(100) NOT NULL,
    password_hash character varying(300) NOT NULL,
    es_admin boolean NOT NULL,
    emisor_id uuid,
    activo boolean NOT NULL,
    intentos_fallidos integer NOT NULL,
    bloqueado_hasta timestamp with time zone,
    ultimo_login timestamp with time zone,
    created_at timestamp with time zone,
    totp_secreto_cifrado bytea,
    totp_activo boolean DEFAULT false NOT NULL,
    totp_ultimo_paso bigint,
    rol character varying(20) DEFAULT 'dueno'::character varying NOT NULL,
    es_contador boolean DEFAULT false NOT NULL,
    oauth_proveedor character varying(20),
    oauth_sub character varying(255)
);


--
-- Name: ajustes_ventas id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ajustes_ventas ALTER COLUMN id SET DEFAULT nextval('public.ajustes_ventas_id_seq'::regclass);


--
-- Name: abonos abonos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.abonos
    ADD CONSTRAINT abonos_pkey PRIMARY KEY (id);


--
-- Name: ajustes_ventas ajustes_ventas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ajustes_ventas
    ADD CONSTRAINT ajustes_ventas_pkey PRIMARY KEY (id);


--
-- Name: alembic_version alembic_version_pkc; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alembic_version
    ADD CONSTRAINT alembic_version_pkc PRIMARY KEY (version_num);


--
-- Name: api_keys api_keys_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_hash_key UNIQUE (hash);


--
-- Name: api_keys api_keys_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_pkey PRIMARY KEY (id);


--
-- Name: asiento_lineas asiento_lineas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asiento_lineas
    ADD CONSTRAINT asiento_lineas_pkey PRIMARY KEY (id);


--
-- Name: asientos asientos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asientos
    ADD CONSTRAINT asientos_pkey PRIMARY KEY (id);


--
-- Name: auditoria auditoria_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria
    ADD CONSTRAINT auditoria_pkey PRIMARY KEY (id);


--
-- Name: borradores borradores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.borradores
    ADD CONSTRAINT borradores_pkey PRIMARY KEY (id);


--
-- Name: buzones_correo buzones_correo_emisor_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.buzones_correo
    ADD CONSTRAINT buzones_correo_emisor_id_key UNIQUE (emisor_id);


--
-- Name: buzones_correo buzones_correo_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.buzones_correo
    ADD CONSTRAINT buzones_correo_pkey PRIMARY KEY (id);


--
-- Name: cabys cabys_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cabys
    ADD CONSTRAINT cabys_pkey PRIMARY KEY (codigo);


--
-- Name: cajas cajas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cajas
    ADD CONSTRAINT cajas_pkey PRIMARY KEY (id);


--
-- Name: categorias categorias_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categorias
    ADD CONSTRAINT categorias_pkey PRIMARY KEY (id);


--
-- Name: clientes clientes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clientes
    ADD CONSTRAINT clientes_pkey PRIMARY KEY (id);


--
-- Name: cobros_mensuales cobros_mensuales_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cobros_mensuales
    ADD CONSTRAINT cobros_mensuales_pkey PRIMARY KEY (id);


--
-- Name: combo_componentes combo_componentes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.combo_componentes
    ADD CONSTRAINT combo_componentes_pkey PRIMARY KEY (id);


--
-- Name: consecutivos consecutivos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consecutivos
    ADD CONSTRAINT consecutivos_pkey PRIMARY KEY (emisor_id, sucursal, terminal, tipo_documento);


--
-- Name: consumos consumos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_pkey PRIMARY KEY (id);


--
-- Name: consumos consumos_referencia_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_referencia_key UNIQUE (referencia);


--
-- Name: contrataciones contrataciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrataciones
    ADD CONSTRAINT contrataciones_pkey PRIMARY KEY (id);


--
-- Name: cuentas_contables cuentas_contables_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuentas_contables
    ADD CONSTRAINT cuentas_contables_pkey PRIMARY KEY (id);


--
-- Name: descuentos descuentos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuentos
    ADD CONSTRAINT descuentos_pkey PRIMARY KEY (id);


--
-- Name: documentos_recibidos documentos_recibidos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documentos_recibidos
    ADD CONSTRAINT documentos_recibidos_pkey PRIMARY KEY (id);


--
-- Name: emisores emisores_numero_identificacion_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emisores
    ADD CONSTRAINT emisores_numero_identificacion_key UNIQUE (numero_identificacion);


--
-- Name: emisores emisores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emisores
    ADD CONSTRAINT emisores_pkey PRIMARY KEY (id);


--
-- Name: facturas_detalles facturas_detalles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_detalles
    ADD CONSTRAINT facturas_detalles_pkey PRIMARY KEY (id);


--
-- Name: facturas_eventos facturas_eventos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_eventos
    ADD CONSTRAINT facturas_eventos_pkey PRIMARY KEY (id);


--
-- Name: facturas facturas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas
    ADD CONSTRAINT facturas_pkey PRIMARY KEY (id);


--
-- Name: facturas_recurrentes facturas_recurrentes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_recurrentes
    ADD CONSTRAINT facturas_recurrentes_pkey PRIMARY KEY (id);


--
-- Name: movimientos_caja movimientos_caja_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_caja
    ADD CONSTRAINT movimientos_caja_pkey PRIMARY KEY (id);


--
-- Name: movimientos_inventario movimientos_inventario_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_inventario
    ADD CONSTRAINT movimientos_inventario_pkey PRIMARY KEY (id);


--
-- Name: paquetes paquetes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paquetes
    ADD CONSTRAINT paquetes_pkey PRIMARY KEY (id);


--
-- Name: periodos_cerrados periodos_cerrados_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.periodos_cerrados
    ADD CONSTRAINT periodos_cerrados_pkey PRIMARY KEY (emisor_id, mes);


--
-- Name: planes planes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.planes
    ADD CONSTRAINT planes_pkey PRIMARY KEY (id);


--
-- Name: productos productos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.productos
    ADD CONSTRAINT productos_pkey PRIMARY KEY (id);


--
-- Name: registros_hacienda registros_hacienda_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros_hacienda
    ADD CONSTRAINT registros_hacienda_pkey PRIMARY KEY (id);


--
-- Name: registros registros_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros
    ADD CONSTRAINT registros_pkey PRIMARY KEY (id);


--
-- Name: registros registros_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros
    ADD CONSTRAINT registros_token_hash_key UNIQUE (token_hash);


--
-- Name: sesiones sesiones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sesiones
    ADD CONSTRAINT sesiones_pkey PRIMARY KEY (id);


--
-- Name: sesiones sesiones_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sesiones
    ADD CONSTRAINT sesiones_token_hash_key UNIQUE (token_hash);


--
-- Name: solicitudes_compra solicitudes_compra_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitudes_compra
    ADD CONSTRAINT solicitudes_compra_pkey PRIMARY KEY (id);


--
-- Name: suscripciones suscripciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suscripciones
    ADD CONSTRAINT suscripciones_pkey PRIMARY KEY (id);


--
-- Name: tipos_cambio tipos_cambio_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tipos_cambio
    ADD CONSTRAINT tipos_cambio_pkey PRIMARY KEY (fecha);


--
-- Name: asientos uq_asiento_numero; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asientos
    ADD CONSTRAINT uq_asiento_numero UNIQUE (emisor_id, numero);


--
-- Name: borradores uq_borrador_numero; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.borradores
    ADD CONSTRAINT uq_borrador_numero UNIQUE (emisor_id, clase, numero);


--
-- Name: categorias uq_categoria_emisor_nombre; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categorias
    ADD CONSTRAINT uq_categoria_emisor_nombre UNIQUE (emisor_id, nombre);


--
-- Name: clientes uq_cliente_emisor_identificacion; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clientes
    ADD CONSTRAINT uq_cliente_emisor_identificacion UNIQUE (emisor_id, numero_identificacion);


--
-- Name: cobros_mensuales uq_cobro_cliente_periodo; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cobros_mensuales
    ADD CONSTRAINT uq_cobro_cliente_periodo UNIQUE (cliente, periodo);


--
-- Name: cuentas_contables uq_cuenta_emisor_codigo; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuentas_contables
    ADD CONSTRAINT uq_cuenta_emisor_codigo UNIQUE (emisor_id, codigo);


--
-- Name: facturas uq_factura_referencia_externa; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas
    ADD CONSTRAINT uq_factura_referencia_externa UNIQUE (emisor_id, referencia_externa);


--
-- Name: productos uq_producto_emisor_codigo; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.productos
    ADD CONSTRAINT uq_producto_emisor_codigo UNIQUE (emisor_id, codigo);


--
-- Name: documentos_recibidos uq_recibido_emisor_clave; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documentos_recibidos
    ADD CONSTRAINT uq_recibido_emisor_clave UNIQUE (emisor_id, clave);


--
-- Name: registros_hacienda uq_registro_hacienda; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros_hacienda
    ADD CONSTRAINT uq_registro_hacienda UNIQUE (tipo, clave);


--
-- Name: usuario_empresas usuario_empresas_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuario_empresas
    ADD CONSTRAINT usuario_empresas_pkey PRIMARY KEY (usuario_id, emisor_id);


--
-- Name: usuarios usuarios_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_email_key UNIQUE (email);


--
-- Name: usuarios usuarios_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_pkey PRIMARY KEY (id);


--
-- Name: ix_abonos_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_abonos_emisor_id ON public.abonos USING btree (emisor_id);


--
-- Name: ix_abonos_factura_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_abonos_factura_id ON public.abonos USING btree (factura_id);


--
-- Name: ix_api_keys_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_api_keys_emisor_id ON public.api_keys USING btree (emisor_id);


--
-- Name: ix_asiento_lineas_asiento_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_asiento_lineas_asiento_id ON public.asiento_lineas USING btree (asiento_id);


--
-- Name: ix_asiento_lineas_cuenta_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_asiento_lineas_cuenta_id ON public.asiento_lineas USING btree (cuenta_id);


--
-- Name: ix_asientos_emisor_fecha; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_asientos_emisor_fecha ON public.asientos USING btree (emisor_id, fecha);


--
-- Name: ix_auditoria_accion; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_auditoria_accion ON public.auditoria USING btree (accion);


--
-- Name: ix_auditoria_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_auditoria_emisor_id ON public.auditoria USING btree (emisor_id);


--
-- Name: ix_auditoria_fecha; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_auditoria_fecha ON public.auditoria USING btree (fecha);


--
-- Name: ix_borradores_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_borradores_created_at ON public.borradores USING btree (created_at);


--
-- Name: ix_borradores_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_borradores_emisor_id ON public.borradores USING btree (emisor_id);


--
-- Name: ix_cajas_abierta_en; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_cajas_abierta_en ON public.cajas USING btree (abierta_en);


--
-- Name: ix_cajas_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_cajas_emisor_id ON public.cajas USING btree (emisor_id);


--
-- Name: ix_categorias_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_categorias_emisor_id ON public.categorias USING btree (emisor_id);


--
-- Name: ix_clientes_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_clientes_emisor_id ON public.clientes USING btree (emisor_id);


--
-- Name: ix_cobros_mensuales_estado; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_cobros_mensuales_estado ON public.cobros_mensuales USING btree (estado);


--
-- Name: ix_combo_componentes_combo_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_combo_componentes_combo_id ON public.combo_componentes USING btree (combo_id);


--
-- Name: ix_consumos_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_consumos_created_at ON public.consumos USING btree (created_at);


--
-- Name: ix_consumos_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_consumos_emisor_id ON public.consumos USING btree (emisor_id);


--
-- Name: ix_consumos_paquete_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_consumos_paquete_id ON public.consumos USING btree (paquete_id);


--
-- Name: ix_contrataciones_cliente; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_contrataciones_cliente ON public.contrataciones USING btree (cliente, servicio);


--
-- Name: ix_cuentas_contables_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_cuentas_contables_emisor_id ON public.cuentas_contables USING btree (emisor_id);


--
-- Name: ix_descuentos_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_descuentos_emisor_id ON public.descuentos USING btree (emisor_id);


--
-- Name: ix_documentos_recibidos_clave; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_documentos_recibidos_clave ON public.documentos_recibidos USING btree (clave);


--
-- Name: ix_documentos_recibidos_clave_consulta; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_documentos_recibidos_clave_consulta ON public.documentos_recibidos USING btree (clave_consulta);


--
-- Name: ix_documentos_recibidos_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_documentos_recibidos_emisor_id ON public.documentos_recibidos USING btree (emisor_id);


--
-- Name: ix_documentos_recibidos_estado; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_documentos_recibidos_estado ON public.documentos_recibidos USING btree (estado);


--
-- Name: ix_documentos_recibidos_fecha_emision; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_documentos_recibidos_fecha_emision ON public.documentos_recibidos USING btree (fecha_emision);


--
-- Name: ix_facturas_caja_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_caja_id ON public.facturas USING btree (caja_id);


--
-- Name: ix_facturas_clave; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_facturas_clave ON public.facturas USING btree (clave);


--
-- Name: ix_facturas_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_created_at ON public.facturas USING btree (created_at);


--
-- Name: ix_facturas_detalles_factura_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_detalles_factura_id ON public.facturas_detalles USING btree (factura_id);


--
-- Name: ix_facturas_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_emisor_id ON public.facturas USING btree (emisor_id);


--
-- Name: ix_facturas_estado; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_estado ON public.facturas USING btree (estado);


--
-- Name: ix_facturas_eventos_documento_recibido_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_eventos_documento_recibido_id ON public.facturas_eventos USING btree (documento_recibido_id);


--
-- Name: ix_facturas_eventos_factura_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_eventos_factura_id ON public.facturas_eventos USING btree (factura_id);


--
-- Name: ix_facturas_fecha_emision; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_fecha_emision ON public.facturas USING btree (fecha_emision);


--
-- Name: ix_facturas_periodo_fiscal; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_periodo_fiscal ON public.facturas USING btree (periodo_fiscal);


--
-- Name: ix_facturas_recurrentes_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_recurrentes_emisor_id ON public.facturas_recurrentes USING btree (emisor_id);


--
-- Name: ix_facturas_recurrentes_proxima; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_recurrentes_proxima ON public.facturas_recurrentes USING btree (proxima);


--
-- Name: ix_facturas_referencia_clave; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_facturas_referencia_clave ON public.facturas USING btree (referencia_clave);


--
-- Name: ix_movimientos_caja_caja_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_movimientos_caja_caja_id ON public.movimientos_caja USING btree (caja_id);


--
-- Name: ix_movimientos_inventario_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_movimientos_inventario_emisor_id ON public.movimientos_inventario USING btree (emisor_id);


--
-- Name: ix_movimientos_inventario_factura_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_movimientos_inventario_factura_id ON public.movimientos_inventario USING btree (factura_id);


--
-- Name: ix_movimientos_inventario_fecha; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_movimientos_inventario_fecha ON public.movimientos_inventario USING btree (fecha);


--
-- Name: ix_movimientos_inventario_producto_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_movimientos_inventario_producto_id ON public.movimientos_inventario USING btree (producto_id);


--
-- Name: ix_paquetes_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_paquetes_created_at ON public.paquetes USING btree (created_at);


--
-- Name: ix_paquetes_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_paquetes_emisor_id ON public.paquetes USING btree (emisor_id);


--
-- Name: ix_productos_categoria_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_productos_categoria_id ON public.productos USING btree (categoria_id);


--
-- Name: ix_productos_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_productos_emisor_id ON public.productos USING btree (emisor_id);


--
-- Name: ix_registros_hacienda_actualizado_en; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_registros_hacienda_actualizado_en ON public.registros_hacienda USING btree (actualizado_en);


--
-- Name: ix_sesiones_usuario_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_sesiones_usuario_id ON public.sesiones USING btree (usuario_id);


--
-- Name: ix_solicitudes_compra_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_solicitudes_compra_emisor_id ON public.solicitudes_compra USING btree (emisor_id);


--
-- Name: ix_solicitudes_compra_estado; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_solicitudes_compra_estado ON public.solicitudes_compra USING btree (estado);


--
-- Name: ix_suscripciones_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_suscripciones_created_at ON public.suscripciones USING btree (created_at);


--
-- Name: ix_suscripciones_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_suscripciones_emisor_id ON public.suscripciones USING btree (emisor_id);


--
-- Name: ix_suscripciones_hasta; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_suscripciones_hasta ON public.suscripciones USING btree (hasta);


--
-- Name: ix_usuario_empresas_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_usuario_empresas_emisor_id ON public.usuario_empresas USING btree (emisor_id);


--
-- Name: ix_usuarios_emisor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_usuarios_emisor_id ON public.usuarios USING btree (emisor_id);


--
-- Name: uq_asiento_documento; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_asiento_documento ON public.asientos USING btree (emisor_id, documento_ref) WHERE (documento_ref IS NOT NULL);


--
-- Name: uq_caja_abierta; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_caja_abierta ON public.cajas USING btree (emisor_id, sucursal, terminal) WHERE ((estado)::text = 'ABIERTA'::text);


--
-- Name: uq_usuario_oauth; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_usuario_oauth ON public.usuarios USING btree (oauth_proveedor, oauth_sub) WHERE (oauth_sub IS NOT NULL);


--
-- Name: abonos abonos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.abonos
    ADD CONSTRAINT abonos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: abonos abonos_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.abonos
    ADD CONSTRAINT abonos_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE CASCADE;


--
-- Name: ajustes_ventas ajustes_ventas_emisor_ventas_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ajustes_ventas
    ADD CONSTRAINT ajustes_ventas_emisor_ventas_id_fkey FOREIGN KEY (emisor_ventas_id) REFERENCES public.emisores(id) ON DELETE SET NULL;


--
-- Name: api_keys api_keys_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.api_keys
    ADD CONSTRAINT api_keys_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: asiento_lineas asiento_lineas_asiento_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asiento_lineas
    ADD CONSTRAINT asiento_lineas_asiento_id_fkey FOREIGN KEY (asiento_id) REFERENCES public.asientos(id) ON DELETE CASCADE;


--
-- Name: asiento_lineas asiento_lineas_cuenta_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asiento_lineas
    ADD CONSTRAINT asiento_lineas_cuenta_id_fkey FOREIGN KEY (cuenta_id) REFERENCES public.cuentas_contables(id);


--
-- Name: asientos asientos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.asientos
    ADD CONSTRAINT asientos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: auditoria auditoria_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.auditoria
    ADD CONSTRAINT auditoria_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE SET NULL;


--
-- Name: borradores borradores_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.borradores
    ADD CONSTRAINT borradores_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: borradores borradores_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.borradores
    ADD CONSTRAINT borradores_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id);


--
-- Name: buzones_correo buzones_correo_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.buzones_correo
    ADD CONSTRAINT buzones_correo_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: cajas cajas_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cajas
    ADD CONSTRAINT cajas_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: categorias categorias_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categorias
    ADD CONSTRAINT categorias_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: clientes clientes_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clientes
    ADD CONSTRAINT clientes_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: cobros_mensuales cobros_mensuales_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cobros_mensuales
    ADD CONSTRAINT cobros_mensuales_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: cobros_mensuales cobros_mensuales_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cobros_mensuales
    ADD CONSTRAINT cobros_mensuales_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: cobros_mensuales cobros_mensuales_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cobros_mensuales
    ADD CONSTRAINT cobros_mensuales_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: combo_componentes combo_componentes_combo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.combo_componentes
    ADD CONSTRAINT combo_componentes_combo_id_fkey FOREIGN KEY (combo_id) REFERENCES public.productos(id) ON DELETE CASCADE;


--
-- Name: combo_componentes combo_componentes_producto_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.combo_componentes
    ADD CONSTRAINT combo_componentes_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id);


--
-- Name: consecutivos consecutivos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consecutivos
    ADD CONSTRAINT consecutivos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: consumos consumos_documento_recibido_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_documento_recibido_id_fkey FOREIGN KEY (documento_recibido_id) REFERENCES public.documentos_recibidos(id) ON DELETE SET NULL;


--
-- Name: consumos consumos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: consumos consumos_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: consumos consumos_paquete_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consumos
    ADD CONSTRAINT consumos_paquete_id_fkey FOREIGN KEY (paquete_id) REFERENCES public.paquetes(id);


--
-- Name: contrataciones contrataciones_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrataciones
    ADD CONSTRAINT contrataciones_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: contrataciones contrataciones_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contrataciones
    ADD CONSTRAINT contrataciones_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: cuentas_contables cuentas_contables_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cuentas_contables
    ADD CONSTRAINT cuentas_contables_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: descuentos descuentos_categoria_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuentos
    ADD CONSTRAINT descuentos_categoria_id_fkey FOREIGN KEY (categoria_id) REFERENCES public.categorias(id) ON DELETE CASCADE;


--
-- Name: descuentos descuentos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuentos
    ADD CONSTRAINT descuentos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: descuentos descuentos_producto_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.descuentos
    ADD CONSTRAINT descuentos_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id) ON DELETE CASCADE;


--
-- Name: documentos_recibidos documentos_recibidos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.documentos_recibidos
    ADD CONSTRAINT documentos_recibidos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id);


--
-- Name: facturas_detalles facturas_detalles_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_detalles
    ADD CONSTRAINT facturas_detalles_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE CASCADE;


--
-- Name: facturas facturas_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas
    ADD CONSTRAINT facturas_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id);


--
-- Name: facturas_eventos facturas_eventos_documento_recibido_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_eventos
    ADD CONSTRAINT facturas_eventos_documento_recibido_id_fkey FOREIGN KEY (documento_recibido_id) REFERENCES public.documentos_recibidos(id) ON DELETE CASCADE;


--
-- Name: facturas_eventos facturas_eventos_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_eventos
    ADD CONSTRAINT facturas_eventos_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE CASCADE;


--
-- Name: facturas facturas_factura_origen_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas
    ADD CONSTRAINT facturas_factura_origen_id_fkey FOREIGN KEY (factura_origen_id) REFERENCES public.facturas(id);


--
-- Name: facturas_recurrentes facturas_recurrentes_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_recurrentes
    ADD CONSTRAINT facturas_recurrentes_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: facturas_recurrentes facturas_recurrentes_ultima_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas_recurrentes
    ADD CONSTRAINT facturas_recurrentes_ultima_factura_id_fkey FOREIGN KEY (ultima_factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: emisores fk_emisores_contador; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emisores
    ADD CONSTRAINT fk_emisores_contador FOREIGN KEY (contador_id) REFERENCES public.usuarios(id) ON DELETE SET NULL;


--
-- Name: facturas fk_facturas_caja_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facturas
    ADD CONSTRAINT fk_facturas_caja_id FOREIGN KEY (caja_id) REFERENCES public.cajas(id);


--
-- Name: paquetes fk_paquetes_factura_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paquetes
    ADD CONSTRAINT fk_paquetes_factura_id FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: productos fk_productos_categoria_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.productos
    ADD CONSTRAINT fk_productos_categoria_id FOREIGN KEY (categoria_id) REFERENCES public.categorias(id) ON DELETE SET NULL;


--
-- Name: suscripciones fk_suscripciones_factura_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suscripciones
    ADD CONSTRAINT fk_suscripciones_factura_id FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: movimientos_caja movimientos_caja_caja_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_caja
    ADD CONSTRAINT movimientos_caja_caja_id_fkey FOREIGN KEY (caja_id) REFERENCES public.cajas(id) ON DELETE CASCADE;


--
-- Name: movimientos_inventario movimientos_inventario_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_inventario
    ADD CONSTRAINT movimientos_inventario_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: movimientos_inventario movimientos_inventario_factura_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_inventario
    ADD CONSTRAINT movimientos_inventario_factura_id_fkey FOREIGN KEY (factura_id) REFERENCES public.facturas(id) ON DELETE SET NULL;


--
-- Name: movimientos_inventario movimientos_inventario_producto_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.movimientos_inventario
    ADD CONSTRAINT movimientos_inventario_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id) ON DELETE CASCADE;


--
-- Name: paquetes paquetes_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paquetes
    ADD CONSTRAINT paquetes_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: paquetes paquetes_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paquetes
    ADD CONSTRAINT paquetes_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.planes(id);


--
-- Name: periodos_cerrados periodos_cerrados_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.periodos_cerrados
    ADD CONSTRAINT periodos_cerrados_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: productos productos_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.productos
    ADD CONSTRAINT productos_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: registros registros_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros
    ADD CONSTRAINT registros_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: registros registros_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.registros
    ADD CONSTRAINT registros_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: sesiones sesiones_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sesiones
    ADD CONSTRAINT sesiones_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: solicitudes_compra solicitudes_compra_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitudes_compra
    ADD CONSTRAINT solicitudes_compra_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: solicitudes_compra solicitudes_compra_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.solicitudes_compra
    ADD CONSTRAINT solicitudes_compra_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.planes(id) ON DELETE SET NULL;


--
-- Name: suscripciones suscripciones_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suscripciones
    ADD CONSTRAINT suscripciones_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: usuario_empresas usuario_empresas_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuario_empresas
    ADD CONSTRAINT usuario_empresas_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- Name: usuario_empresas usuario_empresas_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuario_empresas
    ADD CONSTRAINT usuario_empresas_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: usuarios usuarios_emisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_emisor_id_fkey FOREIGN KEY (emisor_id) REFERENCES public.emisores(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--



COMMIT;


-- =====================================================================
-- 02_seguridad.sql — Cerrar las tablas a la API pública de Supabase
-- =====================================================================
-- Supabase publica automáticamente todo lo que está en el esquema "public"
-- por su API REST/GraphQL, usando los roles "anon" y "authenticated".
-- Este sistema NO usa esa API: la aplicación se conecta directo a
-- PostgreSQL. Si no se cierra, cualquiera con la "anon key" del proyecto
-- podría leer credenciales cifradas, facturas y datos de clientes.
--
-- Este script:
--   1. Activa Row Level Security (RLS) en todas las tablas, sin políticas:
--      para anon y authenticated equivale a "no se ve nada".
--   2. Les quita todo permiso sobre tablas, secuencias y funciones.
--   3. Hace lo mismo con las tablas que creen migraciones futuras.
--
-- La aplicación debe conectarse con el usuario "postgres" (dueño de las
-- tablas). El dueño no queda limitado por RLS, así que la aplicación sigue
-- funcionando igual.
-- =====================================================================

BEGIN;

-- 1. RLS en todas las tablas del esquema public
DO $$
DECLARE t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t.tablename);
  END LOOP;
END $$;

-- 2 y 3. Quitar permisos a los roles de la API (solo existen en Supabase)
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon', 'authenticated'] LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', r);
      EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', r);
      EXECUTE format('REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM %I', r);
    END IF;
  END LOOP;
END $$;

COMMIT;

-- Comprobación: debe devolver 0 filas (ninguna tabla sin RLS)
SELECT tablename AS tabla_sin_rls
FROM pg_tables
WHERE schemaname = 'public' AND NOT rowsecurity;


-- =====================================================================
-- 03_version_alembic.sql — Marcar la base como migrada hasta la 0023
-- =====================================================================
-- El esquema de 01_esquema.sql ya incluye todas las migraciones.
-- Con esta fila, cuando la API arranque y ejecute "alembic upgrade head",
-- Alembic sabrá que no tiene nada que aplicar. Sin ella intentaría crear
-- las tablas de nuevo desde la migración 0001 y fallaría.
--
-- Si después del corte se agregan migraciones nuevas (0024 en adelante),
-- Alembic las aplicará normalmente sobre Supabase.
-- =====================================================================

INSERT INTO public.alembic_version (version_num) VALUES ('0023')
ON CONFLICT (version_num) DO NOTHING;

SELECT version_num AS version_alembic FROM public.alembic_version;
