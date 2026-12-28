# Puesta en línea del servicio — Conta Abi

Guía paso a paso para instalar Conta Abi:

- **Parte A:** en una computadora, para usarlo o probarlo.
- **Parte B:** en internet, con el **API en un VPS**, la **página de promoción y el panel en otro VPS**
  y la **base de datos en Supabase**. Es la forma recomendada para vender el servicio.
- **Parte C:** todo en un solo VPS (alternativa más simple, sin separación).

Las partes D, E, F y G explican la operación diaria, los problemas frecuentes, la seguridad del
servidor y la lista de verificación antes de vender.

En toda la guía se usa como ejemplo el dominio `sufacturacion.cr`. Cámbielo por el suyo.

---

## Cómo está armado

```
   Navegador de las personas                    Sistemas de sus clientes (API keys)
            │                                                │
            ▼                                                ▼
 ┌──────────────────────────┐   el panel llama   ┌─────────────────────────────────┐
 │ VPS del SITIO            │ ─────────────────► │ VPS del API                     │
 │ sufacturacion.cr         │      al API        │ api.sufacturacion.cr            │
 │  /        promoción      │                    │  Caddy (HTTPS) · API · worker   │
 │  /panel/  panel web      │                    │  beat · Redis · respaldos       │
 │ Sin secretos             │                    │ Todos los secretos (.env)       │
 └──────────────────────────┘                    └───────────────┬─────────────────┘
                                                                 │ conexión cifrada
                                                                 ▼
                                                  ┌─────────────────────────────────┐
                                                  │ Supabase (base de datos)        │
                                                  └─────────────────────────────────┘
```

| Pieza | Qué lleva | Si se cae… |
|---|---|---|
| **VPS del API** | API, worker (envía a Hacienda), beat (tareas programadas), Redis, Caddy con HTTPS y respaldo diario | La página de promoción sigue en línea y el panel abre, pero muestra «No se pudo conectar con el servidor» hasta que el API vuelva. |
| **VPS del sitio** | Página de promoción en `/` y panel web en `/panel/` (solo archivos públicos) | El API sigue funcionando: los sistemas conectados por API siguen facturando y Hacienda sigue respondiendo. |
| **Supabase** | Base de datos administrada, con sus propios respaldos | El API no puede trabajar hasta que vuelva (los comprobantes quedan en cola y se reintentan). |

Además, quien logre entrar al VPS del sitio no encuentra secretos, ni certificados, ni acceso a la base.

**Un solo comando para todo:** el proyecto trae un `package.json`. En cualquier lugar (computadora,
VPS del API o VPS del sitio) se instala con `npm run instalar` y se maneja con `npm start`,
`npm run detener`, `npm run estado`, etc. El instalador pregunta dónde está y configura lo que toca.

---

## Parte A. En su computadora (Windows)

Sirve para usar el sistema en la oficina, probar cambios o mostrarlo a un cliente. El API y el
sitio corren como **dos proyectos de Docker separados**, igual que en los dos VPS.

### A.1 Instalar los programas (una sola vez)

| Programa | Dónde | Notas |
|---|---|---|
| **Docker Desktop** | https://www.docker.com/products/docker-desktop | Instálelo con las opciones por defecto y reinicie si se lo pide. Ábralo y espere a que diga **Engine running**. |
| **Git** | https://git-scm.com/download/win | Opciones por defecto. |
| **Node.js 18 o más nuevo** | https://nodejs.org (versión LTS) | Opciones por defecto. Trae `npm`. |

Para revisar que quedaron instalados, abra **PowerShell** y escriba:

```powershell
docker --version
git --version
node --version
```

Cada uno debe mostrar un número de versión.

### A.2 Descargar el proyecto

```powershell
cd C:\
mkdir Proyectos -ErrorAction SilentlyContinue
cd C:\Proyectos
git clone https://github.com/keylor19/Facturacion-CR.git conta-abi
cd conta-abi
```

Si el repositorio es privado, Git abre una ventana para iniciar sesión en GitHub.
Para usar otra rama: `git checkout <nombre-de-la-rama>`.

### A.3 Instalar y arrancar (un comando)

```powershell
npm run instalar
```

No hace falta `npm install`: el instalador solo usa lo que trae Node.

El instalador va mostrando cada paso:

1. **Revisa Docker.** Si Docker Desktop está cerrado, lo abre y espera a que arranque.
2. **Pregunta dónde está instalando.** Elija **1) En esta computadora**.
3. **Pregunta por la base de datos.**
   - Deje vacío y presione Enter para usar una base de datos **en la computadora** (lo más fácil).
   - O pegue la cadena *Session pooler* de Supabase para usar esa base (vea B.2).
4. **Crea el archivo `.env`** con secretos nuevos (`MASTER_KEY`, `CALLBACK_TOKEN`, contraseña de la base).
5. **Descarga los XSD de Hacienda** (archivos oficiales que validan cada comprobante).
6. **Construye y arranca** el API y el sitio. La primera vez tarda varios minutos.
7. **Espera a que respondan** y muestra un ✔ por cada uno.
8. **Le ofrece crear su usuario administrador.** Escriba `s`, su correo, su nombre y una
   contraseña de 10 caracteres o más. La contraseña no se ve mientras la escribe; es normal.

Al final muestra las direcciones:

| Qué | Dirección |
|---|---|
| Página de promoción | http://localhost:8080/ |
| Panel (sitio separado) | http://localhost:8080/panel/ |
| Panel (servido por el API, de respaldo) | http://localhost:8000/panel/ |
| API | http://localhost:8000/api/v1 |
| Documentación del API | http://localhost:8000/docs |

> ⚠️ **Guarde una copia de `MASTER_KEY`** (está en el archivo `.env`) en un gestor de contraseñas.
> Sin ella no se pueden leer los certificados ni las contraseñas de Hacienda guardados en la base.

### A.4 Probar que uno sigue si el otro se cae

```powershell
npm run sitio:detener     # apaga la página y el panel
npm run estado            # el API sigue respondiendo ✔, el sitio no ✘
npm run sitio:iniciar     # lo vuelve a encender

npm run api:detener       # apaga el API
npm run estado            # el sitio sigue respondiendo ✔, el API no ✘
npm run api:iniciar
```

### A.5 Uso diario en la computadora

| Para | Comando |
|---|---|
| Encender todo | `npm start` |
| Apagar todo (los datos se conservan) | `npm run detener` |
| Apagar y encender | `npm run reiniciar` |
| Ver qué está corriendo y si responde | `npm run estado` |
| Ver los registros del API (Ctrl+C para salir) | `npm run logs` |
| Ver los registros del sitio | `npm run logs sitio` |
| Crear otro administrador del panel | `npm run usuario` |
| Bajar cambios nuevos y reconstruir | `npm run actualizar` |
| Ver todos los comandos | `npm run ayuda` |

Docker Desktop debe estar abierto. Si está cerrado, los comandos intentan abrirlo.

### A.6 Cambiar de base de datos

```powershell
# Pasar a Supabase (la base de Supabase debe tener el esquema cargado, vea B.2)
npm run usar-supabase -- "postgresql://postgres.<ref>:<contraseña>@<host-pooler>:5432/postgres?sslmode=require"

# Volver a la base de datos de la computadora
npm run usar-base-local
```

Cada comando apaga el API, cambia el `.env` y lo vuelve a encender. Los datos no se copian de
una base a la otra (para eso vea `supabase/README.md`, sección 3).

### A.7 Si los puertos 8000 u 8080 están ocupados

```powershell
npm run instalar -- --puerto-api=8100 --puerto-sitio=8180
```

O, si ya está instalado, agregue en `.env` las líneas `API_PUERTO=8100` y `SITIO_PUERTO=8180`
y ejecute `npm run reiniciar`.

### A.8 Llevarlo a otra computadora con los mismos datos

El `.env` **no** se sube a Git, pero va **cifrado** en el archivo `conexion.conta-abi`, que sí
viaja con el proyecto. Se abre con la **frase clave** (16 caracteres), que solo tiene usted.

1. Descargue el proyecto (A.2).
2. Ejecute `npm run instalar`. Al ver `conexion.conta-abi` le pide la frase clave, crea el
   `.env` (con la misma base de Supabase y la misma `MASTER_KEY`) y arranca todo.

Si cambia algo del `.env` (por ejemplo la contraseña de Supabase), en la computadora donde lo
cambió ejecute `npm run guardar-conexion`, haga commit de `conexion.conta-abi` y súbalo.

| | |
|---|---|
| Cifrado | AES-256-GCM con llave derivada por scrypt (N=2^17, r=8, p=1); sal e IV nuevos en cada guardado |
| Sin la frase | No se puede leer. Si el archivo se altera, no abre |
| Si pierde la frase | El archivo no se recupera: copie el `.env` a mano y cree uno nuevo con `npm run guardar-conexion` |
| Servidores sin pantalla | `CONTA_ABI_CLAVE='frase' npm run abrir-conexion` |
| Empezar de cero aunque exista el archivo | `npm run instalar -- --nuevo` |

Guarde la frase en su gestor de contraseñas. **Nunca** la escriba en el repositorio ni la mande
por correo o WhatsApp.

---

## Parte B. En internet: dos VPS y Supabase (recomendado)

### B.1 Lo que necesita

| Recurso | Recomendación |
|---|---|
| **VPS del API** | Ubuntu 24.04, 2 vCPU, 4 GB de RAM, 40 GB de disco. |
| **VPS del sitio** | Ubuntu 24.04, 1 vCPU, 1 GB de RAM. Puede ser de **otro proveedor o de otra región**, para que una falla del proveedor no tumbe los dos. |
| Proveedores | DigitalOcean, Hetzner, AWS Lightsail, Vultr o un hosting nacional. |
| **Dominio** | Por ejemplo `sufacturacion.cr`, con acceso a su DNS. |
| **Supabase** | Un proyecto (https://supabase.com). Elija la región más cercana a sus VPS. |
| **Correo saliente** | Cuenta SMTP (Google Workspace, Microsoft 365, Amazon SES, Brevo…) para enviar facturas y avisos. |
| **Repositorio** | El proyecto en GitHub o GitLab, con los últimos cambios subidos. |

Orden recomendado: **Supabase → DNS → VPS del API → VPS del sitio → pruebas**.

### B.2 Supabase (base de datos)

1. Entre a https://supabase.com → **New project**.
   - Ponga un nombre (por ejemplo `conta-abi`).
   - **Database password:** use solo letras y números (sin `@ : / # ? %`). Si lleva esos símbolos,
     la cadena de conexión se rompe. Guárdela en su gestor de contraseñas.
   - Región: la más cercana a sus VPS.
2. Cuando el proyecto esté listo, vaya a **SQL Editor → New query**, pegue todo el contenido de
   `supabase/supabase_completo.sql` y presione **Run**. Al final deben aparecer `tabla_sin_rls` sin
   filas y `version_alembic` con un número. Detalles en `supabase/README.md`.
3. Presione el botón **Connect** (arriba) → pestaña **Session pooler** (puerto **5432**) y copie
   la cadena. Se ve así:

   ```
   postgresql://postgres.abcdefghijklmnop:[YOUR-PASSWORD]@aws-1-us-east-1.pooler.supabase.com:5432/postgres
   ```

4. Reemplace `[YOUR-PASSWORD]` por la contraseña del paso 1 y agregue `?sslmode=require` al final:

   ```
   postgresql://postgres.abcdefghijklmnop:SuClave123@aws-1-us-east-1.pooler.supabase.com:5432/postgres?sslmode=require
   ```

   Esa es la **cadena de Supabase** que pide el instalador.

> - Use **Session pooler**, no la conexión directa (solo IPv6) ni el *Transaction pooler* (6543).
> - **Copie la cadena desde Supabase, no la escriba a mano.** El error `tenant/user ... not found`
>   casi siempre es un host equivocado (por ejemplo `aws-0` en vez de `aws-1`) o un error en el `<ref>`.
> - Active la verificación en dos pasos en su cuenta de Supabase.
> - Supabase pausa los proyectos gratuitos sin uso; en producción use un plan pagado.

### B.3 DNS

En el panel de su dominio cree dos registros **A**:

| Nombre | Tipo | Valor |
|---|---|---|
| `sufacturacion.cr` (o `@`) | A | IP del **VPS del sitio** |
| `api.sufacturacion.cr` (o `api`) | A | IP del **VPS del API** |

Opcional: `www` como CNAME a `sufacturacion.cr` (el sitio no lo atiende si no lo configura aparte).

Hágalo **antes** de instalar: Caddy necesita que el dominio ya apunte al servidor para sacar el
certificado HTTPS. Puede revisar desde su computadora con `nslookup api.sufacturacion.cr`.

### B.4 Preparar cada VPS (hacer en los dos)

Conéctese por SSH desde PowerShell (el proveedor le da la IP y el usuario):

```bash
ssh root@<IP-del-VPS>
```

Cree un usuario para trabajar (no use `root` para todo) y entre con él:

```bash
adduser conta                    # pide una contraseña
usermod -aG sudo conta
su - conta
```

Instale Docker, Git y Node.js:

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y docker.io docker-compose-v2 git nodejs npm
sudo systemctl enable --now docker
sudo usermod -aG docker $USER
exit                             # salga y vuelva a entrar para que tome el grupo docker
```

Vuelva a entrar (`ssh conta@<IP-del-VPS>`) y revise:

```bash
docker compose version && git --version && node --version   # Node debe ser 18 o más nuevo
```

Cierre el firewall (solo SSH, HTTP y HTTPS):

```bash
sudo ufw default deny incoming
sudo ufw allow OpenSSH && sudo ufw allow 80,443/tcp
sudo ufw enable
```

El resto de la seguridad del servidor (SSH solo con llave, actualizaciones automáticas) está en la parte F.

### B.5 VPS del API

```bash
git clone https://github.com/keylor19/Facturacion-CR.git conta-abi
cd conta-abi
npm run instalar
```

Respuestas:

| Pregunta | Qué escribir |
|---|---|
| ¿Dónde está instalando? | **2** (VPS del API) |
| Dominio del API | `api.sufacturacion.cr` |
| Dominio del sitio y el panel | `sufacturacion.cr` |
| Cadena "Session pooler" de Supabase | La cadena de B.2, paso 4 |

El instalador:

1. Crea el `.env` con `AMBIENTE=prod`, secretos nuevos y todo lo de la separación:

   ```ini
   AMBIENTE=prod
   DOMINIO=api.sufacturacion.cr
   CALLBACK_BASE_URL=https://api.sufacturacion.cr
   URL_PUBLICA=https://api.sufacturacion.cr
   DATABASE_URL=postgresql://postgres.<ref>:<contraseña>@<host-pooler>:5432/postgres?sslmode=require
   SERVIR_PANEL=false                         # el API ya no entrega el panel
   URL_PANEL=https://sufacturacion.cr/panel   # enlaces de los correos y vuelta de Google/Microsoft
   CORS_ORIGINS=https://sufacturacion.cr      # el panel puede usar el API desde el navegador
   DB_POOL_SIZE=2  DB_MAX_OVERFLOW=2  WORKER_CONCURRENCIA=2   # límite de conexiones de Supabase
   MASTER_KEY=…  CALLBACK_TOKEN=…             # generados
   ```

2. Descarga los XSD de Hacienda.
3. Arranca Caddy (HTTPS), API, worker, beat, Redis y el respaldo diario, sin base de datos local.
4. Espera a que `https://api.sufacturacion.cr/api/v1/health` responda (Caddy saca el certificado
   la primera vez; puede tardar uno o dos minutos).
5. Le ofrece crear su usuario administrador: escriba `s`. Si dice que no, después use `npm run usuario`.

**Después de instalar:**

1. **Guarde `MASTER_KEY`** fuera del servidor:

   ```bash
   grep ^MASTER_KEY .env
   ```

   Cópiela a su gestor de contraseñas. Nunca la guarde junto a los respaldos.

2. **Proteja el `.env`:**

   ```bash
   chmod 600 .env
   ```

3. **Configure el correo** con `nano .env` (Ctrl+O para guardar, Ctrl+X para salir):

   ```ini
   SMTP_HOST=smtp.gmail.com
   SMTP_PORT=587
   SMTP_USER=facturas@sufacturacion.cr
   SMTP_PASSWORD=<contraseña de aplicación>
   SMTP_FROM=facturas@sufacturacion.cr
   ```

   Opcionales en el mismo archivo:

   ```ini
   ALERTA_URL=                                      # recibe un aviso si falla el respaldo diario
   GOOGLE_CLIENT_ID=  GOOGLE_CLIENT_SECRET=         # botón «Continuar con Google» (vea B.8)
   MICROSOFT_CLIENT_ID=  MICROSOFT_CLIENT_SECRET=   # botón «Continuar con Microsoft»
   ```

   Luego aplique los cambios:

   ```bash
   npm run reiniciar
   ```

4. **Revise:**

   ```bash
   npm run estado
   ```

   Debe mostrar `✔ API responde`. En el navegador, `https://api.sufacturacion.cr/docs` muestra
   la documentación del API.

> Con `AMBIENTE=prod` el API **se niega a arrancar** si algo está mal configurado (falta
> `MASTER_KEY`, la contraseña de la base es débil, falta `URL_PANEL`, el dominio del panel no está
> en `CORS_ORIGINS`…). El motivo aparece en `npm run logs`.

### B.6 VPS del sitio (página de promoción y panel)

```bash
git clone https://github.com/keylor19/Facturacion-CR.git conta-abi
cd conta-abi
npm run instalar
```

Respuestas:

| Pregunta | Qué escribir |
|---|---|
| ¿Dónde está instalando? | **3** (VPS del sitio y el panel) |
| Dominio del sitio | `sufacturacion.cr` |
| Dominio del API | `api.sufacturacion.cr` |

El `.env` de este servidor queda con solo dos líneas y **ningún secreto**:

```ini
SITIO_DOMINIO=sufacturacion.cr
API_URL=https://api.sufacturacion.cr
```

Al arrancar, el contenedor:
- Escribe `API_URL` en el panel (`js/config.js`).
- Agrega `API_URL` a la política de seguridad del navegador. Así el panel solo puede hablar con su API.
- Saca el certificado HTTPS de `sufacturacion.cr`.

Revise con `npm run estado`. Debe mostrar `✔ Sitio responde`.

### B.7 Probar todo

Desde su computadora:

- [ ] `https://sufacturacion.cr/` muestra la página de promoción, con el candado de HTTPS.
- [ ] `https://sufacturacion.cr/panel/` muestra el inicio de sesión y puede entrar con su usuario.
- [ ] `https://api.sufacturacion.cr/docs` muestra la documentación del API.
- [ ] `https://api.sufacturacion.cr/panel/` **no** existe (404): el panel solo vive en el sitio.
- [ ] `https://sufacturacion.cr/salud` y `https://api.sufacturacion.cr/api/v1/health` responden.
- [ ] En el panel, cree una empresa de prueba y emita un comprobante en el ambiente de pruebas de Hacienda.
- [ ] **Separación:** en el VPS del sitio ejecute `npm run detener`; el API sigue respondiendo en
      `/docs`. Encienda con `npm start`. Luego haga lo mismo en el VPS del API: la página de
      promoción sigue en línea.

### B.8 Google y Microsoft (inicio de sesión con esas cuentas, opcional)

La dirección de retorno que registra en la consola de Google y en la de Microsoft es la **del API**:

```
https://api.sufacturacion.cr/api/v1/auth/oauth/google/callback
https://api.sufacturacion.cr/api/v1/auth/oauth/microsoft/callback
```

Al terminar, el API lleva a la persona al panel (`URL_PANEL`). Cómo crear las credenciales:
manual del administrador, sección 0.1.

### B.9 Forma manual (sin Node)

Si prefiere no instalar Node en los VPS, haga lo mismo con Docker directamente.

**VPS del API:**

```bash
git clone <su-repositorio> conta-abi && cd conta-abi
cp .env.example .env
docker compose run --rm --no-deps api python -m api.cli generar-master-key   # → MASTER_KEY
python3 -c "import secrets; print(secrets.token_urlsafe(32))"               # → CALLBACK_TOKEN
nano .env      # ponga los valores de B.5, paso 1, y quite la línea POSTGRES_PASSWORD
docker compose run --rm --no-deps --user root api python -m api.cli descargar-xsd
docker compose -f docker-compose.yml -f docker-compose.prod.yml -f docker-compose.supabase.yml up -d --build
docker compose -f docker-compose.yml -f docker-compose.prod.yml -f docker-compose.supabase.yml \
  run --rm api python -m api.cli crear-usuario --email usted@correo.cr --nombre "Su nombre" --admin
```

**VPS del sitio.** Solo necesita las carpetas `sitio/`, `api/panel/` y `deploy/sitio/`, más
`docker-compose.sitio.yml`:

```bash
git clone <su-repositorio> conta-abi && cd conta-abi
printf 'SITIO_DOMINIO=sufacturacion.cr\nAPI_URL=https://api.sufacturacion.cr\n' > .env
docker compose -f docker-compose.sitio.yml up -d --build
```

---

## Parte C. Todo en un solo VPS (alternativa)

Más barato y simple, pero sin separación: si el servidor se cae, se cae todo. El API entrega el
panel en `https://api.sufacturacion.cr/panel/` y no hay página de promoción.

1. Prepare el VPS como en B.4 y cree el registro DNS de `api.sufacturacion.cr`.
2. Clone el proyecto, copie `.env.example` a `.env` y edítelo:

   ```ini
   AMBIENTE=prod
   DOMINIO=api.sufacturacion.cr
   CALLBACK_BASE_URL=https://api.sufacturacion.cr
   URL_PUBLICA=https://api.sufacturacion.cr
   POSTGRES_PASSWORD=<contraseña larga, 16+ caracteres, solo letras y números>
   DATABASE_URL=postgresql+psycopg2://facturacion:<la misma contraseña>@db:5432/facturacion
   MASTER_KEY=<generada>
   CALLBACK_TOKEN=<generada>
   DOCS_PUBLICAS=true
   SMTP_HOST=… SMTP_USER=… SMTP_PASSWORD=… SMTP_FROM=facturas@sufacturacion.cr
   ```

   Si usa Supabase: ponga su cadena en `DATABASE_URL` y quite `POSTGRES_PASSWORD`.

3. Genere los secretos y descargue los XSD como en B.9.
4. Arranque y cree su usuario:

   ```bash
   docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build
   # con Supabase agregue: -f docker-compose.supabase.yml
   docker compose -f docker-compose.yml -f docker-compose.prod.yml run --rm api python -m api.cli crear-usuario --email usted@correo.cr --nombre "Su nombre" --admin
   ```

   Con `.env` en `AMBIENTE=prod`, los comandos `npm` también funcionan en este servidor
   (`npm start`, `npm run estado`, etc.).

---

## Parte D. Operación

### D.1 Qué queda funcionando en el VPS del API

| Servicio | Función |
|---|---|
| `caddy` | HTTPS automático (Let's Encrypt, se renueva solo), redirección de HTTP a HTTPS, límite de 6 MB por solicitud |
| `api` | API (y el panel si `SERVIR_PANEL=true`). No se expone directamente a internet. |
| `worker` | Envía a Hacienda, consulta estados, correos, webhooks |
| `beat` | Reintentos, consultas pendientes, avisos de certificados y paquetes por vencer, facturas recurrentes (7:00) y recordatorios de cobro (8:00) |
| `redis` | Cola de trabajos |
| `db` | Base de datos local (no se levanta si usa Supabase) |
| `respaldo` | Respaldo diario y verificado de la base de `DATABASE_URL` (local o Supabase) en `respaldos/`. Se conservan `DIAS_RETENCION_RESPALDO` días; si falla, avisa a `ALERTA_URL`. |

En el VPS del sitio solo corre un contenedor `sitio` (Caddy con los archivos públicos).

### D.2 Tareas frecuentes

Se ejecutan en la carpeta del proyecto, en el servidor que corresponda.

| Tarea | Con npm | Equivalente con Docker (VPS del API con Supabase) |
|---|---|---|
| Ver estado | `npm run estado` | `docker compose -f docker-compose.yml -f docker-compose.prod.yml -f docker-compose.supabase.yml ps` |
| Ver errores | `npm run logs` | `… logs -f --tail=100 api worker beat` |
| Encender / apagar | `npm start` / `npm run detener` | `… up -d` / `… down` |
| Actualizar a una versión nueva | `npm run actualizar` | `git pull && … up -d --build` |
| Crear un administrador | `npm run usuario` | `… run --rm api python -m api.cli crear-usuario --email … --nombre … --admin` |
| Quitar la verificación en dos pasos a alguien | — | `… run --rm api python -m api.cli reiniciar-2fa --email …` |
| Salud del servicio | — | `https://api.sufacturacion.cr/api/v1/health` (para un monitor externo como UptimeRobot) |

Las migraciones de la base se aplican solas cada vez que el API arranca.

**Actualizar:** cada servidor se actualiza por separado con `npm run actualizar`. Si el cambio es
solo del panel o de la página de promoción, basta con actualizar el VPS del sitio.

### D.3 Respaldos

- El VPS del API guarda un respaldo diario en `respaldos/`, también cuando la base está en Supabase.
- **Copie los respaldos fuera del servidor** al menos una vez al día (otro proveedor o un
  almacenamiento en la nube, idealmente cifrados con `rclone` o `gpg --symmetric`). Si el servidor
  se pierde, se pierden también los respaldos que están en él.
- Supabase tiene sus propios respaldos según el plan.

**Restaurar un respaldo** (VPS del API):

```bash
npm run detener
docker compose -f docker-compose.yml -f docker-compose.prod.yml -f docker-compose.supabase.yml \
  run --rm --entrypoint sh respaldo -c \
  'pg_restore --clean --if-exists --no-owner --no-privileges -d "$(echo $DATABASE_URL | sed s/+psycopg2//)" /respaldos/<archivo>.dump'
npm start
```

Con la base local, quite `-f docker-compose.supabase.yml`. Si la base es PostgreSQL 15 o 16,
aparece el aviso `unrecognized configuration parameter "transaction_timeout"`. Es inofensivo: lo
agrega `pg_restore` 17 y esas versiones no lo conocen. Los datos se restauran completos.

---

## Parte E. Problemas frecuentes

| Síntoma | Causa y solución |
|---|---|
| `Docker no responde` / `Cannot connect to the Docker daemon` | Abra Docker Desktop y espere a **Engine running**. En Linux: `sudo systemctl start docker`, y confirme que su usuario está en el grupo `docker` (B.4). |
| `npm: command not found` | Falta Node.js: en Windows instálelo de nodejs.org; en Ubuntu `sudo apt install -y nodejs npm`. |
| `tenant/user postgres.xxxx not found` | La cadena de Supabase está mal (host `aws-0`/`aws-1` equivocado o `<ref>` mal escrito) o el proyecto está pausado. Cópiela de nuevo desde **Connect → Session pooler** y ejecute `npm run usar-supabase -- "<cadena>"`. |
| `password authentication failed` | La contraseña de Supabase en la cadena no es la correcta, o tiene símbolos que rompen la cadena. Cámbiela en Supabase (*Project Settings → Database*) por una de solo letras y números. |
| El API no arranca y los registros dicen qué falta | Con `AMBIENTE=prod` el API valida la configuración. Corrija lo que indica en `.env` y `npm run reiniciar`. |
| No sale el certificado HTTPS | El DNS todavía no apunta al servidor, o los puertos 80/443 están cerrados. Revise con `nslookup` y `sudo ufw status`. |
| El panel dice «No se pudo conectar con el servidor» | El API está apagado, o `CORS_ORIGINS` del API no tiene el dominio del sitio, o `API_URL` del sitio está mal. Revise `npm run estado` en los dos VPS. |
| `port is already allocated` (en la computadora) | Otro programa usa el puerto 8000 u 8080. Vea A.7. |
| `relation "…" does not exist` | La base no tiene el esquema. En Supabase, cargue `supabase/supabase_completo.sql` (B.2, paso 2). |

---

## Parte F. Seguridad del servidor

La aplicación ya trae sus protecciones: cifrado de certificados y contraseñas, verificación en dos
pasos, límites de intentos, bitácora y HTTPS. El servidor también hay que cerrarlo. En Ubuntu, en
los **dos** VPS:

```bash
# Firewall: solo SSH, HTTP y HTTPS
sudo ufw default deny incoming
sudo ufw allow OpenSSH && sudo ufw allow 80,443/tcp
sudo ufw enable

# SSH solo con llave (primero copie su llave desde su computadora: ssh-copy-id conta@<IP>)
sudo sed -i 's/^#\?PasswordAuthentication .*/PasswordAuthentication no/; s/^#\?PermitRootLogin .*/PermitRootLogin no/' /etc/ssh/sshd_config
sudo systemctl restart ssh

# Actualizaciones de seguridad automáticas y bloqueo de ataques a SSH
sudo apt install -y unattended-upgrades fail2ban
sudo dpkg-reconfigure -plow unattended-upgrades
```

- **Docker y el firewall:** `docker-compose.prod.yml` no publica los puertos de la base, Redis ni
  el API; solo Caddy (80/443). No agregue `ports:` a esos servicios, porque Docker los abriría
  saltándose `ufw`.
- **`.env` es lo más valioso del VPS del API:** `chmod 600 .env`. Con `MASTER_KEY` y una copia de la
  base se descifran los certificados de todos los clientes. Guarde `MASTER_KEY` en un gestor de
  contraseñas y **nunca** en el mismo lugar que los respaldos.
- **El VPS del sitio no guarda secretos**, pero igual ciérrelo: quien lo controle podría cambiar el
  panel que ven sus clientes.
- **Proveedor de la nube y Supabase:** active la verificación en dos pasos en las cuentas (quien
  entra ahí puede apagar o copiar el servidor o la base completa).
- **Actualizar la aplicación** cada mes (`npm run actualizar`) para recibir parches de las
  librerías. Antes puede revisarlas con `pip-audit -r requirements.txt`.

---

## Parte G. Lista de verificación antes de vender

- [ ] DNS de `sufacturacion.cr` y `api.sufacturacion.cr` apuntando a sus VPS, con HTTPS funcionando.
- [ ] Página de promoción y panel en el VPS del sitio; el panel inicia sesión contra el API.
- [ ] Prueba de separación hecha (B.7): con un VPS apagado, el otro sigue respondiendo.
- [ ] `MASTER_KEY` respaldada fuera del servidor.
- [ ] Respaldos diarios copiándose fuera del servidor.
- [ ] SMTP configurado (los clientes reciben facturas y avisos de saldo).
- [ ] Monitor externo vigilando `https://api.sufacturacion.cr/api/v1/health` y `https://sufacturacion.cr/salud`.
- [ ] "Proveedor de sistemas" = su cédula en cada empresa (usted es el proveedor del software ante Hacienda).
- [ ] Términos de servicio y política de privacidad completos (`api/panel/legal/`), con sus datos reales.
- [ ] Una factura real en producción emitida y aceptada para su propia empresa.
- [ ] Firewall, SSH solo con llave y actualizaciones automáticas en los dos VPS (parte F).
- [ ] Verificación en dos pasos activada en todos los administradores del panel.
- [ ] Las API keys de administrador de `API_KEYS` (`.env`) solo las conoce usted; los sistemas de los clientes usan llaves **de su empresa**, nunca de administrador.
- [ ] Supabase: `02_seguridad.sql` aplicado (la consulta final no devuelve tablas sin RLS), plan pagado (no se pausa), 2FA en la cuenta y la contraseña de la base en el gestor de contraseñas.
- [ ] Una nota de crédito con código de referencia 13 o 14 y un recibo electrónico de pago (código 17) aceptados en el ambiente de pruebas de Hacienda.
