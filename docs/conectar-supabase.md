# Conectar el servidor con la base de datos en Supabase — Conta Abi

Guía paso a paso para poner el sistema en línea en un servidor (VPS) usando la base de datos
que ya está cargada en Supabase. Al terminar quedan funcionando el panel, la API, el envío a
Hacienda, las tareas programadas y el respaldo diario.

**Antes de empezar debe tener:**

- El proyecto de Supabase con el esquema cargado (`supabase/supabase_completo.sql`), con
  `tabla_sin_rls` sin filas y `version_alembic = 0023`.
- Un servidor Ubuntu 24.04 (2 vCPU, 4 GB de RAM) con acceso por SSH.
- Un dominio con un registro DNS **A** que apunte a la IP del servidor, por ejemplo
  `facturas.sudominio.cr`.
- Los datos del correo de salida (SMTP).

---

## 1. Preparar Supabase

### 1.1 Contraseña de la base de datos

En Supabase: **Project Settings → Database → Database password → Reset database password**.

- Use **al menos 16 caracteres**: en producción el sistema no arranca con una contraseña más
  corta.
- Use **solo letras y números**. Los símbolos (`@ : / ? # %`) rompen la dirección de conexión
  si no se codifican. Si ya tiene una con símbolos, vea el problema 7 de la sección 8.
- Guárdela en su gestor de contraseñas.

### 1.2 Copiar la cadena de conexión

1. En el proyecto, toque **Connect** (arriba).
2. Elija **Session pooler**. No use *Direct connection*, que solo funciona con IPv6 y la
   mayoría de los servidores no lo tienen. Tampoco use *Transaction pooler*: el worker
   mantiene conexiones abiertas y ese modo no le sirve.
3. Copie la cadena. Tiene esta forma:

   ```
   postgresql://postgres.abcdefghijklmnop:[YOUR-PASSWORD]@aws-0-us-east-1.pooler.supabase.com:5432/postgres
   ```

4. Cambie `[YOUR-PASSWORD]` por la contraseña (sin los corchetes) y agregue al final
   `?sslmode=require`:

   ```
   postgresql://postgres.abcdefghijklmnop:SuClaveLarga123456@aws-0-us-east-1.pooler.supabase.com:5432/postgres?sslmode=require
   ```

   El usuario es `postgres.` seguido del identificador del proyecto. Debe ser ese: es el dueño
   de las tablas y la seguridad de Supabase (RLS) no lo limita.

### 1.3 Ver el límite de conexiones

En **Project Settings → Database → Connection pooling** anote el **Pool Size**. Es la cantidad
máxima de conexiones que acepta el *Session pooler*. Se usa en el paso 3.2.

### 1.4 Seguridad de la cuenta

- Active la **verificación en dos pasos** en su cuenta de Supabase.
- Si su plan lo ofrece, en **Database → Network restrictions** permita solo la IP del
  servidor.
- No necesita la *anon key* ni la *service_role key*: el sistema no usa la API de Supabase.
  No las copie al servidor.
- Para producción use un **plan de pago**. El gratuito tiene respaldos limitados y puede pausar
  proyectos inactivos.

---

## 2. Preparar el servidor

Entre por SSH y ejecute:

```bash
sudo apt update && sudo apt install -y docker.io docker-compose-v2 git
sudo usermod -aG docker $USER          # luego salga y vuelva a entrar por SSH
git clone <su-repositorio> facturacion && cd facturacion
cp .env.example .env && chmod 600 .env
```

Cierre el servidor (firewall, SSH solo con llave, actualizaciones automáticas) como indica la
sección 6 de `docs/despliegue.md`.

---

## 3. Configurar el archivo `.env`

Abra el archivo con `nano .env`.

### 3.1 Base de datos

Borre la línea `POSTGRES_PASSWORD` y cambie estas:

```ini
DATABASE_URL=postgresql://postgres.abcdefghijklmnop:SuClaveLarga123456@aws-0-us-east-1.pooler.supabase.com:5432/postgres?sslmode=require
COMPOSE_FILE=docker-compose.yml:docker-compose.prod.yml:docker-compose.supabase.yml
```

`COMPOSE_FILE` hace que todos los comandos `docker compose` usen la configuración de Supabase:
no se levanta la base local y nada la espera. Con esa línea no hace falta escribir `-f …` en
ningún comando de esta guía.

### 3.2 Conexiones

Cada proceso del sistema abre sus propias conexiones: la API, cada proceso del worker y el
beat. Use estos valores:

```ini
DB_POOL_SIZE=2
DB_MAX_OVERFLOW=2
WORKER_CONCURRENCIA=2
```

En el peor caso se abren (1 API + 2 worker + 1 beat) × (2 + 2) = **16** conexiones. Si el
*Pool Size* del paso 1.3 es menor que 16, baje `DB_MAX_OVERFLOW` a `1`, que deja el máximo en 12.

### 3.3 Lo demás

```ini
AMBIENTE=prod
DOMINIO=facturas.sudominio.cr
CALLBACK_BASE_URL=https://facturas.sudominio.cr
URL_PUBLICA=https://facturas.sudominio.cr
MASTER_KEY=<paso 4>
CALLBACK_TOKEN=<paso 4>
SMTP_HOST=…  SMTP_PORT=587  SMTP_USER=…  SMTP_PASSWORD=…  SMTP_FROM=facturas@sudominio.cr
DOCS_PUBLICAS=true             # para que los programadores de sus clientes vean /docs
ALERTA_URL=                    # opcional: aviso si falla el respaldo diario
GOOGLE_CLIENT_ID=  GOOGLE_CLIENT_SECRET=         # opcional
MICROSOFT_CLIENT_ID=  MICROSOFT_CLIENT_SECRET=   # opcional
```

---

## 4. Generar los secretos y descargar los XSD

```bash
docker compose build
docker compose run --rm --no-deps api python -m api.cli generar-master-key
python3 -c "import secrets; print(secrets.token_urlsafe(32))"
docker compose run --rm --no-deps --user root api python -m api.cli descargar-xsd
```

- Lo que imprime el segundo comando va en `MASTER_KEY`, y lo del tercero en `CALLBACK_TOKEN`.
- **Guarde `MASTER_KEY` en su gestor de contraseñas**, nunca junto a los respaldos. Con ella se
  cifran los certificados y contraseñas de Hacienda de sus clientes: si se pierde, hay que
  pedírselos todos de nuevo.
- Si va a pasar datos de otra base (sección 7), use la `MASTER_KEY` de esa instalación, no una
  nueva.

---

## 5. Probar la conexión antes de arrancar

Desde el servidor, con la misma dirección de `DATABASE_URL`:

```bash
docker run --rm postgres:17-alpine psql "$(grep ^DATABASE_URL .env | cut -d= -f2-)" \
  -c "select version_num from alembic_version;"
```

Debe responder `0023`. Si da error, resuélvalo con la sección 8 antes de seguir.

---

## 6. Arrancar y verificar

```bash
docker compose up -d
docker compose ps
```

Todos los servicios deben quedar `running`: `api`, `worker`, `beat`, `redis`, `caddy` y
`respaldo`. No debe aparecer `db`.

| Qué revisar | Cómo | Resultado correcto |
|---|---|---|
| La API arrancó y reconoció la base | `docker compose logs api \| grep -iE "alembic\|error"` | Líneas `Context impl PostgresqlImpl` y ninguna `Running upgrade` (la base ya estaba al día) |
| HTTPS y salud | Abra `https://facturas.sudominio.cr/api/v1/health` | `{"status": "ok", "database": true, "redis": true}`, con el candado en el navegador. `"database": false` es un problema de conexión (sección 8). |
| El worker se conectó | `docker compose logs worker \| tail -20` | `ready.` y sin errores de conexión |
| El respaldo diario | `docker compose logs respaldo` | `respaldo OK y verificado` |

Cree su usuario de administrador:

```bash
docker compose run --rm api python -m api.cli crear-usuario --email usted@correo.cr --nombre "Su nombre" --admin
```

Entre a `https://facturas.sudominio.cr/panel/`, active la verificación en dos pasos (es
obligatoria para administradores en producción) y confirme en Supabase, en **Table Editor →
usuarios**, que su usuario aparece.

Siga con la configuración del servicio en el **Manual del administrador**: empresa que factura
las ventas, precios y planes.

---

## 7. Pasar datos de otra instalación (solo si los hay)

Si ya tenía empresas y facturas en otra base, por ejemplo la del servidor de pruebas, cópielas
después del paso 5 y **antes** de crear usuarios:

1. Detenga la instalación vieja para que no entren documentos nuevos.
2. Siga la sección 3 de `supabase/README.md`, que exporta los datos y los carga en Supabase.
3. Use en el servidor nuevo **la misma `MASTER_KEY`** de la instalación vieja.

---

## 8. Problemas frecuentes

| # | Mensaje | Causa | Solución |
|---|---|---|---|
| 1 | `Network is unreachable` o una dirección IPv6 | Usó la *Direct connection* (`db.xxxx.supabase.co`) | Use la cadena **Session pooler** (paso 1.2) |
| 2 | `Tenant or user not found` | Usuario o región mal copiados | El usuario debe ser `postgres.<identificador>` y el servidor el del pooler de su proyecto. Copie de nuevo la cadena desde **Connect** |
| 3 | `password authentication failed` | Contraseña incorrecta | Restablézcala (paso 1.1) y actualice `DATABASE_URL` |
| 4 | `La contraseña de la base de datos (DATABASE_URL) es débil…` | Menos de 16 caracteres | Cree una más larga (paso 1.1) |
| 5 | `max clients reached` o `remaining connection slots are reserved` | Más conexiones que el *Pool Size* | Baje `DB_MAX_OVERFLOW` o `WORKER_CONCURRENCIA` (paso 3.2) y ejecute `docker compose up -d` |
| 6 | `relation "…" already exists` al arrancar la API | Falta la versión de Alembic en la base | En el SQL Editor de Supabase ejecute `supabase/03_version_alembic.sql` |
| 7 | `invalid literal for int()`, `could not translate host name` o la URL "se corta" | La contraseña tiene símbolos | Cámbiela por una de solo letras y números, o codifíquela: `python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" 'su-clave'` |
| 8 | `permission denied for table …` | Se conectó con otro usuario | Use el usuario `postgres.<identificador>` |
| 9 | `SSL connection is required` | Falta `?sslmode=require` | Agréguelo al final de `DATABASE_URL` |
| 10 | Aparece el servicio `db` o la API espera por él | Falta `COMPOSE_FILE` en `.env` | Agréguelo (paso 3.1) y ejecute `docker compose up -d --remove-orphans` |

Después de cualquier cambio en `.env`, aplíquelo con `docker compose up -d`.

---

## 9. Operación diaria

| Tarea | Comando |
|---|---|
| Ver estado | `docker compose ps` |
| Ver errores | `docker compose logs -f --tail=100 api worker` |
| Actualizar a una versión nueva | `git pull && docker compose up -d --build` (las migraciones nuevas se aplican solas en Supabase) |
| Restaurar un respaldo | Ver la sección 5 de `docs/despliegue.md` |

**Respaldos:**

- El servicio `respaldo` guarda cada día una copia verificada de la base de Supabase en la
  carpeta `respaldos/` del servidor.
- Supabase hace además sus propios respaldos, según el plan contratado.
- Copie la carpeta `respaldos/` fuera del servidor, cifrada, por si se pierde el servidor.

**Antes de vender:** revise la lista de verificación de la sección 7 de `docs/despliegue.md`.
