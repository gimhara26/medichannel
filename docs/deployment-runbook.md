# MediChannel deployment record and runbook

This document records the deployment that is currently used and the commands
needed to reproduce it. Commands are written for Windows PowerShell.

## Deployment information

| Item | Details |
|---|---|
| Database hosting | Neon PostgreSQL, project `MediChannel`, branch `production` |
| Backend hosting | Heroku Container Stack, app `sanjaya-dev` |
| Frontend hosting | Heroku Container Stack, app `sanjaya-dev-web` |
| Frontend URL | <https://sanjaya-dev-web-67e4a53939a7.herokuapp.com> |
| Backend API URL | <https://sanjaya-dev-30f572bf1f33.herokuapp.com> |
| Backend health URL | <https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health> |
| Database deployment date | 2026-12-12 migrated from the Heroku Postgres backup; Flyway through V9 |
| Application deployment date | 2026-12-12 |
| Release branch | `sanjaya_dev` |
| Database migration backup | Heroku Postgres backup `b001`; retained as rollback copy |

The production database is Neon. The original Heroku Postgres add-on remains
attached to `sanjaya-dev` as a rollback copy and should not be destroyed until
the Neon deployment has been accepted. Neon supplies the connection string
through the Heroku `NEON_DATABASE_URL` config var.

The Neon migration is kept separate from the original Heroku add-on during the
cutover. The backend uses `NEON_DATABASE_URL` when it is set, which takes
precedence over the Heroku-provided `DATABASE_URL`. This preserves the Heroku
database as a rollback copy until it is intentionally retired.

## Architecture

```text
Browser
  |
  +-- HTTPS -> sanjaya-dev-web (Next.js container, port 3000)
                 +-- same-origin /api/backend/* proxy
                         |
                         +-- HTTPS -> sanjaya-dev (Spring Boot, port 8080)
                                      +-- REST API
                                      +-- WebSocket endpoint /ws
                                      +-- Neon PostgreSQL (production)
                                      +-- Heroku Postgres (rollback copy)
```

The frontend owns the HTTP-only JWT cookie. The Next.js proxy forwards only the
required authentication and CSRF cookies to the backend.

## 1. Authenticate and prepare the repository

```powershell
cd D:\UOVT\codex\medichannel
heroku login
heroku container:login
docker version
git status
git fetch origin
```

The release branch is `sanjaya_dev`. The latest fixes were brought from
`origin/main` with:

```powershell
git checkout sanjaya_dev
git merge origin/main --no-edit
git push origin sanjaya_dev
```

Do not use `git reset --hard` during a deployment. Preserve or commit local
work before merging.

## 2. Provision the database once

The current production database is Neon. The project was initialized and
deployed with the Neon CLI:

```powershell
npm i -g neon@latest
neon init -y --org-id org-snowy-boat-53759198 --project-id aged-unit-48463522 --branch production --services postgres
neon deploy
```

The CLI writes Neon connection variables to the ignored root `.env` file. Use
`DATABASE_URL_UNPOOLED` for the backend runtime connection and store it in
Heroku as `NEON_DATABASE_URL`; never commit it.

Before the one-time migration, capture the original Heroku database:

```powershell
heroku pg:backups:capture -a sanjaya-dev
heroku pg:backups -a sanjaya-dev
heroku pg:backups:url b001 -a sanjaya-dev
```

The backup was restored into Neon with a PostgreSQL 18 client because the dump
format was newer than the PostgreSQL 16 client. For a repeat migration, keep
both connection strings private, use `postgres:18-alpine` with `pg_restore`,
then verify the target with `psql` before cutover. The Heroku add-on remains a
rollback copy until it is intentionally retired.

The application schema is managed by Flyway. The backend image copies
`database/migrations` into the image and runs Flyway at startup. Existing
databases are baselined at version 2, then V3 and later are applied. This avoids
the earlier failure where `users.token_version` was missing.

Do not run `database/schema.sql` against the live database after Flyway has been
enabled, and do not load demo fixtures into production.

## 3. Configure the backend

Set secure, unique values for every deployment. The values below are names and
formats; secrets must not be committed to Git:

```powershell
heroku config:set `
  FRONTEND_URL=https://sanjaya-dev-web-67e4a53939a7.herokuapp.com `
  AUTH_SECURE_COOKIE=true `
  APP_BUSINESS_TIME_ZONE=Asia/Colombo `
  JWT_SECRET="<random-secret-at-least-32-characters>" `
  APP_ENCRYPTION_KEY_BASE64="<base64-encoded-32-byte-key>" `
  APP_HMAC_KEY_BASE64="<base64-encoded-32-byte-key>" `
  INITIAL_ADMIN_NAME="System Administrator" `
  INITIAL_ADMIN_EMAIL="<admin-email>" `
  INITIAL_ADMIN_PASSWORD="<strong-password>" `
  -a sanjaya-dev
```

Inspect configuration without printing secret values in tickets or logs:

```powershell
heroku config -a sanjaya-dev
```

## 4. Build and release the backend container

The backend Dockerfile must be built from the repository root because it copies
the migration directory into the image:

```powershell
docker build `
  -f backend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev/web `
  .

docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
```

Verify the API dyno and migrations:

```powershell
heroku ps -a sanjaya-dev
heroku logs -a sanjaya-dev --num 200
Invoke-WebRequest https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
```

The logs should contain `Successfully applied ... migrations` when migrations
are pending and `Started MediChannelApplication` after the application starts.

## 5. Configure, build, and release the frontend container

The frontend is a separate Heroku app so its Next.js server and the Spring Boot
server do not compete for one dyno port:

```powershell
heroku create sanjaya-dev-web --stack container
```

Run the create command only once. Configure the runtime values:

```powershell
heroku config:set `
  BACKEND_API_URL=https://sanjaya-dev-30f572bf1f33.herokuapp.com `
  AUTH_COOKIE_NAME=medichannel_token `
  JWT_EXPIRATION_MINUTES=30 `
  NEXT_PUBLIC_APP_NAME=MediChannel `
  NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  NEXT_PUBLIC_API_BASE_URL=https://sanjaya-dev-30f572bf1f33.herokuapp.com/api `
  NEXT_PUBLIC_WS_URL=wss://sanjaya-dev-30f572bf1f33.herokuapp.com/ws `
  -a sanjaya-dev-web
```

Build from the `frontend` context and pass the public build arguments:

```powershell
docker build `
  --build-arg NEXT_PUBLIC_APP_NAME=MediChannel `
  --build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  -f frontend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev-web/web `
  frontend

docker push registry.heroku.com/sanjaya-dev-web/web
heroku container:release web -a sanjaya-dev-web
```

Verify the frontend:

```powershell
heroku ps -a sanjaya-dev-web
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/api/config
```

## 6. Release verification checklist

Run the checks after both releases:

```powershell
heroku ps -a sanjaya-dev
heroku ps -a sanjaya-dev-web
heroku logs -a sanjaya-dev --num 200
heroku logs -a sanjaya-dev-web --num 200
Invoke-WebRequest https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/Images/medichannel-logo.png
```

Then verify the user flows in a browser:

1. Landing page loads with logo and hero image.
2. Patient registration and patient login work.
3. Staff login redirects to the correct role dashboard.
4. Logout returns to the landing page and protected URLs redirect to login.
5. Admin users and audit-log pages load.
6. Manager session, reception, payment, notice, and report pages load.
7. Doctor consultation and online consultation pages load.
8. Cashier and pharmacy actions work.
9. A wrong-role account receives the forbidden page.

## 7. Rollback

List releases before choosing a rollback target:

```powershell
heroku releases -a sanjaya-dev
heroku releases -a sanjaya-dev-web
```

Rollback the affected app to a known release:

```powershell
heroku rollback v<release-number> -a sanjaya-dev
heroku rollback v<release-number> -a sanjaya-dev-web
```

Database migrations are forward-only. If a release has already applied a
migration, roll back the application image only after confirming that the older
application can read the newer schema. Prefer a corrective forward migration
over deleting or manually reverting production columns.
