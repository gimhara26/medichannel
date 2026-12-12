# Heroku Docker deployment

For the complete deployment record, command-by-command runbook, and upgrade
instructions, see [deployment-runbook.md](deployment-runbook.md) and
[upgrade-runbook.md](upgrade-runbook.md).

MediChannel runs as two Heroku container apps:

- `sanjaya-dev` – Spring Boot REST API and WebSocket server
- a second app such as `sanjaya-dev-web` – Next.js frontend

Heroku dynos expose one public port per process, so keeping the frontend and
backend in separate apps avoids coupling two web servers to one dyno. Heroku
Postgres is attached to the backend app.

## 1. Prepare Docker and Heroku

Run these commands from PowerShell after installing Docker Desktop and the
Heroku CLI:

```powershell
heroku login
heroku container:login
docker version
```

The backend app already exists in this repository as `sanjaya-dev`.

## 2. Provision the backend database

Create the smallest Heroku Postgres plan available to your account:

```powershell
heroku addons:create heroku-postgresql:essential-0 -a sanjaya-dev
heroku pg:wait -a sanjaya-dev
```

The application reads Heroku's `DATABASE_URL` and converts it to a JDBC URL
with SSL enabled at startup.

## 3. Set backend configuration

Generate three fresh 32-byte values and set them as Heroku config vars. Do not
reuse the values in `.env.example`:

```powershell
heroku config:set `
  FRONTEND_URL=https://<frontend-app-hostname> `
  AUTH_SECURE_COOKIE=true `
  APP_BUSINESS_TIME_ZONE=Asia/Colombo `
  JWT_SECRET="<random-string-at-least-32-characters>" `
  APP_ENCRYPTION_KEY_BASE64="<base64-32-byte-key>" `
  APP_HMAC_KEY_BASE64="<base64-32-byte-key>" `
  INITIAL_ADMIN_NAME="System Administrator" `
  INITIAL_ADMIN_EMAIL="<admin-email>" `
  INITIAL_ADMIN_PASSWORD="<strong-admin-password>" `
  -a sanjaya-dev
```

Replace the frontend URL and placeholders before running the command.

## 4. Apply the schema once

Heroku Postgres is managed by Heroku, but the application schema still needs
to be loaded. From the repository root, use the Heroku CLI's Postgres console
or a local `psql` client against the database URL:

```powershell
heroku pg:psql -a sanjaya-dev -f database/schema.sql
```

The backend image packages the versioned migrations and runs them through Flyway
on startup. Existing databases are baselined at version 2, then migrations
`V3` onward are applied without dropping data. Do not load the fictional seed
data into a production database unless this is explicitly intended for a
demonstration environment.

## 5. Build and release the backend

Build the backend image from the repository root because the Dockerfile also
packages `database/migrations`:

```powershell
docker build -f backend/Dockerfile -t registry.heroku.com/sanjaya-dev/web .
docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
heroku info -a sanjaya-dev
```

The backend health endpoint is:

```text
https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
```

## 6. Create and deploy the frontend

Create a second Heroku app once; choose another globally available name if
`sanjaya-dev-web` is already taken:

```powershell
heroku create sanjaya-dev-web --stack container
heroku config:set `
  BACKEND_API_URL=https://sanjaya-dev-30f572bf1f33.herokuapp.com `
  AUTH_COOKIE_NAME=medichannel_token `
  JWT_EXPIRATION_MINUTES=30 `
  NEXT_PUBLIC_APP_NAME=MediChannel `
  NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  NEXT_PUBLIC_API_BASE_URL=https://sanjaya-dev-30f572bf1f33.herokuapp.com/api `
  NEXT_PUBLIC_WS_URL=wss://sanjaya-dev-30f572bf1f33.herokuapp.com/ws `
  -a sanjaya-dev-web

Push-Location frontend
heroku container:push web -a sanjaya-dev-web
heroku container:release web -a sanjaya-dev-web
Pop-Location
heroku info -a sanjaya-dev-web

# Replace <frontend-app-hostname> in the backend FRONTEND_URL with the
# hostname returned by the previous command, then restart the API app.
heroku config:set FRONTEND_URL=https://<frontend-app-hostname> -a sanjaya-dev
heroku restart -a sanjaya-dev
```

The frontend's same-origin Next.js proxy handles REST authentication cookies.
The live STOMP connection uses the explicit `wss://.../ws` URL.

## 7. Verify

```powershell
heroku logs --tail -a sanjaya-dev
heroku logs --tail -a sanjaya-dev-web
Invoke-WebRequest https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
```

Test registration, login, role-based dashboard access, appointment booking,
and an online consultation. A deploy is not complete until both logs are free
of database, CORS, cookie, and WebSocket errors.
