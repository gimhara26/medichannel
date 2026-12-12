# MediChannel: local Docker and production deployment guide

This is the full deployment procedure for MediChannel. It explains how to
create the local Docker environment, handle environment variables, test the
containers, and deploy the backend, Neon database, and frontend to Heroku.

The repository also includes a root `Makefile` for WSL/GNU Make. The manual
commands below remain available for troubleshooting and for understanding each
step; the common workflow can use `make deploy-verified`.

This document describes the current repository structure:

```text
medichannel/
├── backend/                 Spring Boot API and WebSocket server
├── frontend/                Next.js application
├── database/
│   ├── schema.sql            Initial local PostgreSQL schema
│   └── migrations/          Flyway V3+ production migrations
├── infra/docker-compose.yml  Local PostgreSQL, backend, and frontend stack
└── docs/
```

The live deployment uses:

| Component | Hosting | Name/URL |
|---|---|---|
| Database | Neon PostgreSQL | Project `MediChannel`, branch `production` |
| Backend | Heroku Container Stack | `sanjaya-dev` |
| Frontend | Heroku Container Stack | `sanjaya-dev-web` |
| Frontend URL | HTTPS | <https://medichannel.online> (also <https://www.medichannel.online>) |
| Backend API URL | HTTPS | <https://api.medichannel.online> |

Namecheap DNS records used for the custom domain:

| Host | Type | Value |
|---|---|---|
| `@` | ALIAS | `experimental-ocean-4a7ao8vjskqnznu6brehdw70.herokudns.com` |
| `www` | CNAME | `arcane-banana-j5ej0u875nq76et6bpk1pbnh.herokudns.com` |
| `api` | CNAME | `computational-grasshopper-5ph18jk8q8gi90p6k7k9gt6y.herokudns.com` |

Enable Heroku Automatic Certificate Management after adding the records:

```powershell
heroku certs:auto:enable -a sanjaya-dev-web
heroku certs:auto:enable -a sanjaya-dev
heroku certs:auto --wait -a sanjaya-dev-web
heroku certs:auto --wait -a sanjaya-dev
```

## 1. Required software

Install and verify Git, Docker Desktop with Linux containers, Heroku CLI,
Java 21/Maven for backend tests, and Node.js 20/npm for frontend tests.

```powershell
git --version
docker version
heroku --version
java -version
mvn -version
node --version
npm --version
```

Start Docker Desktop before building images. If Docker is not on `PATH`, use
the Docker Desktop CLI path used on the deployment workstation:

```powershell
$Docker = "C:\Users\SanjayaMadusankaPali\AppData\Local\Programs\DockerDesktop\resources\bin\docker.exe"
& $Docker version
```

## 2. Get the source and choose the release branch

```powershell
git clone https://github.com/madusankaPalihakoon/medichannel.git
cd medichannel
git fetch origin
git checkout sanjaya_dev
git pull --ff-only origin sanjaya_dev
git status
```

To bring the latest approved changes from `main` into the deploy branch:

```powershell
git fetch origin
git checkout sanjaya_dev
git merge origin/main --no-edit
git push origin sanjaya_dev
```

Resolve and test merge conflicts before building an image. Do not use
`git reset --hard` as a deployment shortcut.

## 3. Environment-variable model

There are three configuration locations:

1. Local Docker Compose variables are read from the repository-root `.env`.
2. Backend runtime secrets are Heroku config vars on `sanjaya-dev`.
3. Frontend public build/runtime values are set on `sanjaya-dev-web`.

Never commit `.env`, passwords, JWT secrets, encryption keys, or HMAC keys.
The repository ignores `.env`; `.env.example` is the safe template.

### 3.1 Create the local environment file

```powershell
Copy-Item .env.example .env
notepad .env
```

Replace all placeholders. A local `.env` contains values like these:

```dotenv
POSTGRES_DB=medichannel_db
POSTGRES_USER=postgres
POSTGRES_PASSWORD=<local-postgres-password>
POSTGRES_PORT=5432

SERVER_PORT=8080
DB_URL=jdbc:postgresql://localhost:5432/medichannel_db
DB_USERNAME=medichannel_app
DB_PASSWORD=<local-application-password>
FRONTEND_URL=http://localhost:3000

JWT_SECRET=<random-secret-at-least-32-bytes>
JWT_EXPIRATION_MINUTES=30
APP_ENCRYPTION_KEY_BASE64=<base64-of-32-random-bytes>
APP_HMAC_KEY_BASE64=<different-base64-of-32-random-bytes>
AUTH_SECURE_COOKIE=false

INITIAL_ADMIN_NAME=System Administrator
INITIAL_ADMIN_EMAIL=admin@example.test
INITIAL_ADMIN_PASSWORD=<strong-local-admin-password>

NEXT_PUBLIC_APP_NAME=MediChannel
NEXT_PUBLIC_HOSPITAL_NAME=Lanka Care Hospital
NEXT_PUBLIC_API_BASE_URL=http://localhost:8080/api
NEXT_PUBLIC_WS_URL=ws://localhost:8080/ws
```

Generate a base64-encoded 32-byte key in PowerShell:

```powershell
$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
[Convert]::ToBase64String($bytes)
```

Run it twice and use different output for
`APP_ENCRYPTION_KEY_BASE64` and `APP_HMAC_KEY_BASE64`. Generate a separate
`JWT_SECRET`; do not reuse either encryption key as the JWT secret.

### 3.2 Variable reference

| Variable | Used by | Purpose |
|---|---|---|
| `POSTGRES_DB` | Compose/Postgres | Local database name |
| `POSTGRES_USER` | Compose/Postgres | Local PostgreSQL administrator |
| `POSTGRES_PASSWORD` | Compose/backend | Local PostgreSQL administrator password |
| `POSTGRES_PORT` | Compose | Host port mapped to PostgreSQL 5432 |
| `SERVER_PORT` | Backend | Spring Boot port; Heroku supplies `PORT` in production |
| `DB_URL` or `JDBC_DATABASE_URL` | Backend | PostgreSQL JDBC connection URL |
| `NEON_DATABASE_URL` | Backend | Optional hosted PostgreSQL URL; takes precedence over Heroku's `DATABASE_URL` |
| `DB_USERNAME` | Backend | Application database user |
| `DB_PASSWORD` | Backend | Application database password |
| `FRONTEND_URL` | Backend | Allowed frontend origin for CORS |
| `JWT_SECRET` | Backend | JWT signing secret |
| `JWT_EXPIRATION_MINUTES` | Backend/frontend | JWT lifetime |
| `APP_ENCRYPTION_KEY_BASE64` | Backend | Encryption key for protected personal data |
| `APP_HMAC_KEY_BASE64` | Backend | Lookup HMAC key for protected values |
| `AUTH_SECURE_COOKIE` | Backend | `true` over HTTPS; `false` for local HTTP |
| `AUTH_COOKIE_NAME` | Backend/frontend | Shared JWT cookie name, normally `medichannel_token` |
| `INITIAL_ADMIN_NAME` | Backend | Bootstrap administrator name |
| `INITIAL_ADMIN_EMAIL` | Backend | Bootstrap administrator email |
| `INITIAL_ADMIN_PASSWORD` | Backend | Bootstrap administrator password |
| `NEXT_PUBLIC_APP_NAME` | Frontend | Public application name |
| `NEXT_PUBLIC_HOSPITAL_NAME` | Frontend | Public hospital name |
| `NEXT_PUBLIC_API_BASE_URL` | Frontend | Public API reference value |
| `NEXT_PUBLIC_WS_URL` | Frontend | Public WebSocket URL |
| `BACKEND_API_URL` | Frontend server only | Backend URL used by Next.js routes and middleware |

`NEXT_PUBLIC_*` values can be included in browser bundles. Never put secrets
in a `NEXT_PUBLIC_*` variable. `BACKEND_API_URL`, database passwords, JWT
secrets, and encryption keys must remain server-side.

## 4. Create the local Docker environment

The Compose file defines PostgreSQL 16, the Spring Boot backend, and the
Next.js frontend. Use `--env-file` explicitly:

```powershell
& $Docker compose --env-file .env -f infra/docker-compose.yml config
& $Docker compose --env-file .env -f infra/docker-compose.yml up -d --build
& $Docker compose --env-file .env -f infra/docker-compose.yml ps
```

Open a second terminal for logs and checks:

```powershell
& $Docker compose --env-file .env -f infra/docker-compose.yml logs -f backend
Invoke-WebRequest http://localhost:8080/actuator/health
Invoke-WebRequest http://localhost:3000/
Invoke-WebRequest http://localhost:3000/api/config
```

Expected results are HTTP 200 from the backend health endpoint and frontend
landing page. The browser uses `localhost:3000`; the frontend container talks
to `http://backend:8080` over the Compose network.

### 4.1 Local database initialization

On first PostgreSQL container creation, Compose mounts `database/schema.sql`
into `/docker-entrypoint-initdb.d/01-schema.sql`. The named volume means this
script runs only when the database volume is empty.

The backend then runs Flyway from migrations packaged in `backend/Dockerfile`.
Existing initial schemas are baselined at version 2 and V3 onward is applied.

Inspect the migration history:

```powershell
& $Docker exec -it medichannel-postgres psql `
  -U postgres -d medichannel_db `
  -c "select version, description, success from flyway_schema_history order by installed_rank;"
```

For a disposable local environment only, remove the local database volume:

```powershell
& $Docker compose --env-file .env -f infra/docker-compose.yml down -v
& $Docker compose --env-file .env -f infra/docker-compose.yml up -d --build
```

The `-v` option deletes local PostgreSQL data and must never be used against
production.

### 4.2 Stop the local environment

```powershell
& $Docker compose --env-file .env -f infra/docker-compose.yml down
```

This stops containers and preserves the named PostgreSQL volume.

## 5. Run tests before deployment

### 5.1 Optional WSL Makefile workflow

From WSL, after Docker Desktop WSL integration is enabled:

```bash
make help
make check-tools
make registry-login
make local-config
make local-up
make test
```

The deployment targets are intentionally split so image creation, registry
push, and Heroku release can be run independently:

```bash
make build
make push
make release
```

For the complete validated deployment workflow:

```bash
make deploy-verified
```

Useful operational commands:

```bash
make health
make status
make logs-backend
make logs-frontend
make db-backup
make db-info
```

Override the default app names or URLs without editing the Makefile:

```bash
make deploy-verified \
  BACKEND_APP=sanjaya-dev \
  FRONTEND_APP=sanjaya-dev-web \
  BACKEND_URL=https://api.medichannel.online \
  FRONTEND_URL=https://medichannel.online
```

If WSL cannot see the Windows-installed executables, use the `.exe` names:

```bash
make DOCKER=docker.exe HEROKU=heroku.exe deploy-verified
```

Docker Desktop must have WSL integration enabled for the selected Linux
distribution. Heroku authentication is still required before `make push` or
`make release`.

`make local-reset` deletes only the local Compose PostgreSQL volume. Never use
it as a production database command.

Backend tests:

```powershell
Push-Location backend
mvn -B test
Pop-Location
```

Frontend production build:

```powershell
Push-Location frontend
npm ci
npm run build
Pop-Location
```

Static checks:

```powershell
git diff --check
git status
```

Build the same production images that will be deployed:

```powershell
& $Docker build -f backend/Dockerfile -t medichannel-backend:local .
& $Docker build `
  --build-arg NEXT_PUBLIC_APP_NAME=MediChannel `
  --build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  -f frontend/Dockerfile `
  -t medichannel-frontend:local `
  frontend
```

The backend image must use the repository root as its build context because it
copies `database/migrations`. The frontend image uses `frontend` as context.

## 6. Prepare Heroku

Authenticate and inspect the existing applications:

```powershell
heroku login
heroku container:login
heroku git:remote -a sanjaya-dev
heroku apps
heroku info -a sanjaya-dev
heroku info -a sanjaya-dev-web
```

The backend and frontend are separate apps because each Heroku web dyno exposes
one HTTP port.

## 7. Provision and verify the production database

The production database is Neon. Install and authenticate the Neon CLI, then
link the repository to the existing project and branch:

```powershell
npm i -g neon@latest
neon init -y --org-id org-snowy-boat-53759198 --project-id aged-unit-48463522 --branch production --services postgres
neon deploy
```

If the CLI opens a browser, finish the Neon sign-in there. `neon deploy` pulls
the connection variables into the ignored root `.env` file. Use
`DATABASE_URL_UNPOOLED` for the Heroku backend's `NEON_DATABASE_URL` value.

The original Heroku Postgres add-on is retained only as a rollback copy during
the migration. Before a migration, capture a backup:

```powershell
heroku pg:backups:capture -a sanjaya-dev
heroku pg:backups -a sanjaya-dev
heroku pg:backups:url b<backup-number> -a sanjaya-dev
```

Restore the backup with a PostgreSQL client compatible with the dump format,
then verify the target before cutover. This migration used `postgres:18-alpine`
because the backup was newer than the PostgreSQL 16 client. Keep connection
strings private and remove temporary dump files after verification.

The backend uses `NEON_DATABASE_URL` first and falls back to Heroku's
`DATABASE_URL` only for rollback compatibility.

### 7.1 Production database migrations

The current migrations are:

```text
V3__encrypted_patient_registration.sql
V4__user_timezone.sql
V5__utc_defaults.sql
V6__staff_roles.sql
V7__prescription_queue.sql
V8__notification_references.sql
V9__user_token_version.sql
```

The backend Dockerfile copies them to the classpath and Spring Boot runs Flyway
on application startup. A normal backend release therefore performs pending
migrations before creating the application context.

Do not manually run `schema.sql` against production after Flyway is enabled.
Do not edit an already-applied migration. Add a new migration such as
`V10__add_feature.sql`, back up the database, and deploy the backend image.

## 8. Set production environment variables

Set backend secrets on the backend app:

```powershell
heroku config:set `
  NEON_DATABASE_URL="<Neon-direct-connection-string>" `
  FRONTEND_URL=https://medichannel.online `
  AUTH_SECURE_COOKIE=true `
  APP_BUSINESS_TIME_ZONE=Asia/Colombo `
  JWT_SECRET="<fresh-random-secret>" `
  APP_ENCRYPTION_KEY_BASE64="<fresh-base64-32-byte-key>" `
  APP_HMAC_KEY_BASE64="<different-fresh-base64-32-byte-key>" `
  INITIAL_ADMIN_NAME="System Administrator" `
  INITIAL_ADMIN_EMAIL="<admin-email>" `
  INITIAL_ADMIN_PASSWORD="<strong-bootstrap-password>" `
  -a sanjaya-dev
```

Set frontend configuration on the frontend app:

```powershell
heroku config:set `
  BACKEND_API_URL=https://api.medichannel.online `
  AUTH_COOKIE_NAME=medichannel_token `
  JWT_EXPIRATION_MINUTES=30 `
  NEXT_PUBLIC_APP_NAME=MediChannel `
  NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  NEXT_PUBLIC_API_BASE_URL=https://api.medichannel.online/api `
  NEXT_PUBLIC_WS_URL=wss://api.medichannel.online/ws `
  -a sanjaya-dev-web
```

Review variable names without copying secret values into documentation or
tickets:

```powershell
heroku config -a sanjaya-dev
heroku config -a sanjaya-dev-web
```

Heroku restarts the dyno after a config change. A manual restart is also safe:

```powershell
heroku restart -a sanjaya-dev
heroku restart -a sanjaya-dev-web
```

## 9. Build, push, and release the backend

```powershell
heroku container:login
& $Docker build `
  -f backend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev/web `
  .
& $Docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
```

Verify the backend:

```powershell
heroku ps -a sanjaya-dev
heroku logs -a sanjaya-dev --num 200
Invoke-WebRequest https://api.medichannel.online/actuator/health
```

Look for `Successfully applied ... migrations`, `Started
MediChannelApplication`, and no schema-validation, database, encryption-key,
JWT, or CORS startup errors.

## 10. Build, push, and release the frontend

Build from the `frontend` directory context:

```powershell
& $Docker build `
  --build-arg NEXT_PUBLIC_APP_NAME=MediChannel `
  --build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  --build-arg NEXT_PUBLIC_WS_URL=wss://api.medichannel.online/ws `
  -f frontend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev-web/web `
  frontend
& $Docker push registry.heroku.com/sanjaya-dev-web/web
heroku container:release web -a sanjaya-dev-web
```

Verify the frontend and public assets:

```powershell
heroku ps -a sanjaya-dev-web
Invoke-WebRequest https://medichannel.online/
Invoke-WebRequest https://medichannel.online/api/config
Invoke-WebRequest https://medichannel.online/Images/medichannel-logo.png
Invoke-WebRequest https://medichannel.online/Images/doctor-consultation.png
```

## 11. End-to-end deployment verification

```powershell
Invoke-WebRequest https://api.medichannel.online/actuator/health
Invoke-WebRequest https://medichannel.online/
Invoke-WebRequest https://medichannel.online/api/config
heroku logs -a sanjaya-dev --num 250
heroku logs -a sanjaya-dev-web --num 250
```

Then verify in a browser:

1. Landing page loads with logo and hero images.
2. Patient registration and patient login work.
3. Each staff login redirects to the matching role dashboard.
4. Logout returns to the landing page.
5. A protected route without a session redirects to login.
6. A wrong-role account receives the forbidden page.
7. One database-backed read and one state-changing action work.
8. Admin users and audit-log pages load.
9. WebSocket/queue behavior works when enabled.

## 12. Updating an existing deployment

```powershell
cd D:\UOVT\codex\medichannel
git fetch origin
git checkout sanjaya_dev
git pull --ff-only origin sanjaya_dev

Push-Location backend
mvn -B test
Pop-Location

Push-Location frontend
npm ci
npm run build
Pop-Location

git diff --check
```

Rebuild and release only the changed image using Sections 9 and 10. If only
the backend changed, a frontend release is not required. If only frontend code
changed, a backend release is not required.

## 13. Backups, rollback, and database safety

Capture a backup before database migrations or infrastructure changes:

```powershell
heroku pg:backups capture -a sanjaya-dev
heroku pg:backups -a sanjaya-dev
```

List application releases and roll back an affected app if necessary:

```powershell
heroku releases -a sanjaya-dev
heroku releases -a sanjaya-dev-web
heroku rollback v<release-number> -a sanjaya-dev
heroku rollback v<release-number> -a sanjaya-dev-web
```

Database migrations are forward-only. If a migration has run, do not restore
an old application blindly; confirm schema compatibility and prefer a
corrective migration.

Never run these against production:

```powershell
docker compose down -v
heroku addons:destroy <postgres-addon>
DROP DATABASE ...
```

The first command is safe only for disposable local development. The latter
commands can permanently delete production data.

## 14. Upgrade backend, frontend, and database

### 14.1 Backend

Run tests, build the backend image from the repository root, push it, and
release it. Heroku starts the new dyno and keeps the previous release available
for rollback:

```powershell
Push-Location backend
mvn -B test
Pop-Location
docker build -f backend/Dockerfile -t registry.heroku.com/sanjaya-dev/web .
docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
heroku ps -a sanjaya-dev
```

### 14.2 Frontend

Build and release the frontend separately when frontend code, assets, or
middleware changes. A backend-only release does not require this step:

```powershell
Push-Location frontend
npm ci
npm run build
Pop-Location
docker build -f frontend/Dockerfile `
  --build-arg NEXT_PUBLIC_APP_NAME=MediChannel `
  --build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  -t registry.heroku.com/sanjaya-dev-web/web frontend
docker push registry.heroku.com/sanjaya-dev-web/web
heroku container:release web -a sanjaya-dev-web
```

### 14.3 Neon database

Neon database compute, storage, retention, and project limits are managed in
the Neon Console or by the Neon project policy. Apply repository policy changes
with:

```powershell
neon deploy
```

For schema changes, add a new Flyway migration, capture a backup or restore
point, deploy the backend image, and verify the Flyway result. Do not edit an
already-applied migration or delete the database to simulate an upgrade.

If the old Heroku Postgres add-on is ever upgraded while it is retained as a
rollback copy, inspect the actual add-on and plan first:

Inspect the actual add-on and current plan:

```powershell
heroku addons -a sanjaya-dev
heroku addons:info <postgres-addon-name> -a sanjaya-dev
heroku pg:info -a sanjaya-dev
```

After taking a backup, use a target plan available to the account:

```powershell
heroku pg:backups:capture -a sanjaya-dev
heroku addons:upgrade <postgres-addon-name>:<target-plan> -a sanjaya-dev
heroku pg:wait -a sanjaya-dev
heroku pg:info -a sanjaya-dev
heroku restart -a sanjaya-dev
```

The exact plan depends on account, region, pricing, storage, and connection
requirements. Never destroy and recreate the add-on as an upgrade shortcut.

## 15. Troubleshooting

### Docker is not running

Start Docker Desktop, then run `docker version` again. A client-only version
without a server section means the Docker engine is not ready.

### Backend crashes with a missing column

Check for `Schema-validation: missing column`. Confirm the backend image was
built from the repository root and that migrations were copied into the image.
Release the corrected image; do not manually drop tables.

### Frontend shows a raw session error

Check `BACKEND_API_URL`, confirm the backend health endpoint, and verify that
the frontend image contains current middleware. Release a new frontend image
after middleware changes.

### Images are broken

Check that files are under `frontend/public/Images` and browser URLs use
`/Images/...` with the correct case. Rebuild after asset changes and hard
refresh the browser.

### Login fails after changing domains

Update backend `FRONTEND_URL`, keep `AUTH_SECURE_COOKIE=true` for HTTPS, verify
the shared `AUTH_COOKIE_NAME`, restart the backend, and clear stale browser
cookies before trying again.

### Heroku cannot release the image

Run `heroku container:login`, confirm the tag matches
`registry.heroku.com/<app>/web`, push again, and check the release output.
