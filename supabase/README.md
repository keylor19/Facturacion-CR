# Migración de la base de datos a Supabase — Conta Abi

Scripts para crear en Supabase la misma base que hoy crean las migraciones de Alembic (0001 a 0023).

| Archivo | Qué hace |
|---|---|
| `01_esquema.sql` | Crea el tipo `estadofactura`, las 40 tablas (39 del sistema + `alembic_version`), 60 llaves foráneas y los índices. |
| `02_seguridad.sql` | Activa RLS en todas las tablas y les quita los permisos a `anon` y `authenticated`, para que la API pública de Supabase no exponga nada. |
| `03_version_alembic.sql` | Registra la versión `0023` para que `alembic upgrade head` no intente crear las tablas otra vez. |
| `supabase_completo.sql` | Los tres anteriores en un solo archivo. |

Los scripts crean solo la estructura y no traen datos. Se probaron en PostgreSQL 15 y 17: cargan sin errores, Alembic reconoce la base en `0023 (head)` y el usuario `postgres` lee y escribe con RLS activo.

## 1. Cargar el esquema

**Opción A, desde el panel:** en Supabase, abra *SQL Editor* > *New query*, pegue el contenido de `supabase_completo.sql` y ejecútelo. Al final deben aparecer `tabla_sin_rls` sin filas y `version_alembic = 0023`.

**Opción B, con psql** (use la cadena de conexión del paso 2):

```bash
psql "postgresql://postgres.<ref>:<contraseña>@<host-pooler>:5432/postgres?sslmode=require" \
  -v ON_ERROR_STOP=1 -f supabase/supabase_completo.sql
```

Ejecútelo sobre un proyecto nuevo o vacío. Si las tablas ya existen, el script se detiene y no cambia nada.

## 2. Conectar la aplicación

Guía completa, con la instalación del servidor y los problemas frecuentes, en
[docs/conectar-supabase.md](../docs/conectar-supabase.md) (también en Word en `docs/manuales/`).
Resumen:

En Supabase, abra *Connect* y copie la cadena **Session pooler** (puerto 5432). La conexión directa usa solo IPv6, y el *Transaction pooler* (puerto 6543) no conviene para la API y los workers de Celery, que mantienen conexiones abiertas.

En el `.env` del servidor:

```
DATABASE_URL=postgresql://postgres.<ref>:<contraseña>@<host-pooler>:5432/postgres?sslmode=require
```

Use el usuario `postgres`: es el dueño de las tablas y RLS no lo limita. Con otro usuario, RLS bloquearía a la aplicación.

Al pasarse a Supabase, el servicio `db` de `docker-compose.yml` deja de ser necesario. La API sigue ejecutando `alembic upgrade head` al arrancar; con la versión `0023` ya registrada no hace nada, y las migraciones nuevas (0024 en adelante) se aplican solas.

## 3. Pasar los datos actuales (si hay)

Ejecute esto contra la base actual después de cargar el esquema en Supabase. Haga el corte con la API, el worker y el beat detenidos, para que no entren documentos nuevos durante la copia.

```bash
# 1. Exportar solo los datos de la base actual (sin alembic_version, que ya está cargada)
docker compose exec -T db pg_dump -U facturacion -d facturacion \
  --data-only --no-owner --no-privileges --exclude-table=alembic_version > datos.sql

# 2. Cargarlos en Supabase en una sola transacción
psql "<cadena de Supabase>" --single-transaction -v ON_ERROR_STOP=1 \
  -c "SET session_replication_role = replica" -f datos.sql
```

`session_replication_role = replica` desactiva la verificación de llaves foráneas solo durante la carga. Hace falta porque `emisores` y `usuarios` se apuntan entre sí, y ningún orden de carga satisface a las dos. Después, compare la cantidad de filas de cada tabla en las dos bases.

**Importante:** los datos cifrados (contraseñas de Hacienda, certificados .p12, buzones de correo, 2FA) solo se pueden leer con la misma `MASTER_KEY` del `.env` actual. El servidor que se conecte a Supabase tiene que usar exactamente el mismo valor; si cambia, esos datos ya no se pueden leer.

## Cómo regenerar `01_esquema.sql`

Si se agregan migraciones antes del corte, regenere el esquema así:
1. Cree una base PostgreSQL 16 vacía.
2. Ejecute `alembic upgrade head` contra ella.
3. Exporte con `pg_dump --schema-only --no-owner --no-privileges --schema=public`.
4. Quite del volcado las líneas `\restrict` y `\unrestrict`, `CREATE SCHEMA public;` y `SELECT pg_catalog.set_config('search_path', '', false);`.
5. Cambie la versión en `03_version_alembic.sql`.
