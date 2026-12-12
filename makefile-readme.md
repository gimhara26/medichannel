# MediChannel Makefile README

This document explains the root `Makefile` used to operate MediChannel from
WSL. It provides repeatable commands for local Docker development, validation,
container image creation, Heroku registry pushes, releases, health checks,
database backups, and logs.

The Makefile does not replace Docker, Heroku, or environment variables. It
only standardizes the commands and keeps the application/deployment names in
one place.

## 1. Requirements

Run these commands from a WSL Linux distribution at the repository root:

```bash
cd /mnt/d/UOVT/codex/medichannel
make --version
docker version
heroku --version
curl --version
```

Docker Desktop must be running with WSL integration enabled for the selected
distribution. Authenticate with Heroku before pushing or releasing images:

```bash
heroku login
make registry-login
```

If WSL cannot find the Windows-installed executables, use the Windows executable
names as Make variables:

```bash
make DOCKER=docker.exe HEROKU=heroku.exe help
```

## 2. Default values

The Makefile uses these defaults:

| Variable | Default |
|---|---|
| `BACKEND_APP` | `sanjaya-dev` |
| `FRONTEND_APP` | `sanjaya-dev-web` |
| `BACKEND_URL` | `https://sanjaya-dev-30f572bf1f33.herokuapp.com` |
| `FRONTEND_URL` | `https://sanjaya-dev-web-67e4a53939a7.herokuapp.com` |
| `DOCKER` | `docker` |
| `HEROKU` | `heroku` |
| Backend image | `registry.heroku.com/sanjaya-dev/web` |
| Frontend image | `registry.heroku.com/sanjaya-dev-web/web` |

Override a value without editing the file:

```bash
make BACKEND_APP=my-api FRONTEND_APP=my-web status
```

For a different deployment environment, override all app names and URLs:

```bash
make \
  BACKEND_APP=my-api \
  FRONTEND_APP=my-web \
  BACKEND_URL=https://my-api.example.com \
  FRONTEND_URL=https://my-web.example.com \
  deploy-verified
```

## 3. Environment variables

Local Docker Compose reads the repository-root `.env` file. Create it from the
template:

```bash
cp .env.example .env
$EDITOR .env
```

At minimum, set these local values:

```dotenv
POSTGRES_DB=medichannel_db
POSTGRES_USER=postgres
POSTGRES_PASSWORD=<local-postgres-password>
JWT_SECRET=<random-secret-at-least-32-bytes>
APP_ENCRYPTION_KEY_BASE64=<base64-32-byte-key>
APP_HMAC_KEY_BASE64=<different-base64-32-byte-key>
INITIAL_ADMIN_EMAIL=admin@example.test
INITIAL_ADMIN_PASSWORD=<strong-local-password>
```

The Makefile does not read production secrets from `.env`. Production secrets
must be Heroku config vars:

```bash
heroku config:set \
  JWT_SECRET='<fresh-secret>' \
  APP_ENCRYPTION_KEY_BASE64='<fresh-key>' \
  APP_HMAC_KEY_BASE64='<different-fresh-key>' \
  -a sanjaya-dev
```

Do not commit `.env` or paste secret values into logs, documentation, issues,
or pull requests. Never put secrets in `NEXT_PUBLIC_*` variables.

## 4. Target reference

### Help and checks

```bash
make help
```

Prints the main commands supported by the Makefile.

```bash
make check-tools
```

Checks that Docker, Heroku, and curl are available in WSL.

```bash
make check-env
```

Checks that the repository-root `.env` file exists. Docker Compose performs the
additional required-variable checks when it renders the configuration.

```bash
make registry-login
```

Runs `heroku container:login`, which authenticates Docker with the Heroku
container registry.

### Local Docker environment

```bash
make local-config
```

Renders `infra/docker-compose.yml` using `.env` without starting containers.
Use it to detect missing variables or invalid Compose configuration.

```bash
make local-up
```

Builds and starts PostgreSQL, backend, and frontend containers in detached mode,
then prints their status. The services are available at:

```text
Frontend: http://localhost:3000
Backend:  http://localhost:8080
Health:   http://localhost:8080/actuator/health
```

```bash
make local-down
```

Stops the local containers and preserves the named PostgreSQL volume.

```bash
make local-reset
```

Stops the stack and deletes the local PostgreSQL volume. This is only for a
disposable local database. It must never be used for production data.

### Tests and builds

```bash
make test-backend
```

Runs `mvn -B test` in `backend`.

```bash
make test-frontend
```

Runs `npm ci` and `npm run build` in `frontend`.

```bash
make test
```

Runs backend tests followed by the frontend production build.

```bash
make build-backend
```

Builds the backend image from the repository root:

```text
docker build -f backend/Dockerfile -t registry.heroku.com/sanjaya-dev/web .
```

The root context is required because the backend Dockerfile copies
`database/migrations` into the image.

```bash
make build-frontend
```

Builds the frontend image from the `frontend` context and supplies the public
application/hospital build arguments.

```bash
make build
```

Builds both production images. It does not push or release them.

### Registry and release operations

```bash
make push-backend
make push-frontend
make push
```

Pushes one or both tagged images to the Heroku container registry. Run
`make registry-login` first.

```bash
make release-backend
make release-frontend
make release
```

Releases one or both already-pushed `web` images to the matching Heroku app.
Release targets do not build or push images.

```bash
make deploy
```

Runs:

```text
build -> push -> release
```

It does not run tests first.

```bash
make deploy-verified
```

Runs:

```text
test -> build -> push -> release -> health
```

This is the recommended complete deployment target after code has been reviewed
and Heroku authentication is ready.

### Health and operations

```bash
make health
```

Checks the live backend health endpoint, frontend home page, and frontend
runtime configuration endpoint using curl. It fails if any request is not
successful.

```bash
make status
```

Shows the backend and frontend Heroku dyno status.

```bash
make logs-backend
make logs-frontend
```

Prints the last 200 log lines for the selected app. Use the Heroku CLI directly
for streaming logs:

```bash
heroku logs --tail -a sanjaya-dev
heroku logs --tail -a sanjaya-dev-web
```

### Database operations

```bash
make db-backup
```

Captures a Heroku Postgres backup and lists available backups.

```bash
make db-info
```

Lists database add-ons and PostgreSQL information for the backend app.

Database migrations are not run by a separate Make target. Flyway runs them
automatically when the backend container starts. This ensures the backend image
and its schema migrations are released together.

## 5. Recommended workflows

### First local setup

```bash
cp .env.example .env
$EDITOR .env
make check-tools
make local-config
make local-up
make health
```

### Backend-only deployment

Use this when only Java/backend code or database migrations changed:

```bash
make test-backend
make build-backend
make push-backend
make release-backend
make health
```

If a migration changed, capture a backup first:

```bash
make db-backup
make test-backend
make build-backend
make push-backend
make release-backend
make logs-backend
```

### Frontend-only deployment

Use this when only Next.js pages, middleware, assets, or frontend dependencies
changed:

```bash
make test-frontend
make build-frontend
make push-frontend
make release-frontend
make health
```

### Full deployment

```bash
make registry-login
make deploy-verified
make status
```

## 6. What each deployment stage changes

| Stage | Changes local machine | Changes registry | Changes Heroku runtime |
|---|---:|---:|---:|
| `test` | No | No | No |
| `build` | Docker images | No | No |
| `push` | No | Yes | No |
| `release` | No | No | Yes |
| `health` | No | No | Read-only checks |
| `db-backup` | No | No | Creates a database backup |
| `local-reset` | Deletes local volume | No | No |

The Makefile never performs a production database drop or destructive schema
reset. A database schema upgrade is performed by adding a new Flyway migration
and releasing the backend image.

## 7. Database migration workflow

Create a new migration with the next version under `database/migrations`:

```text
database/migrations/V10__short_description.sql
```

Example:

```sql
ALTER TABLE example_table
    ADD COLUMN IF NOT EXISTS example_column VARCHAR(100);
```

Then deploy it with the backend:

```bash
make db-backup
make test-backend
make build-backend
make push-backend
make release-backend
make logs-backend
make health
```

Never edit an already-applied migration. Prefer backward-compatible changes and
corrective forward migrations. Confirm `Started MediChannelApplication` and
successful Flyway messages in the backend logs.

## 8. Troubleshooting

### `make: command not found`

Install GNU Make in the WSL distribution:

```bash
sudo apt update
sudo apt install -y make
```

### Docker CLI not found

Enable Docker Desktop WSL integration, restart Docker Desktop, and test:

```bash
docker version
```

If only `docker.exe` is available:

```bash
make DOCKER=docker.exe check-tools
```

### Heroku CLI not found

Install the Heroku CLI inside WSL or use the Windows executable:

```bash
make HEROKU=heroku.exe check-tools
```

### Missing `.env`

```bash
cp .env.example .env
$EDITOR .env
make local-config
```

### Push is denied

Authenticate both Heroku and the registry:

```bash
heroku login
make registry-login
```

Confirm the image tag uses the correct app name:

```bash
docker image ls | grep registry.heroku.com
```

### Backend starts but migration/schema validation fails

Confirm that `build-backend` was run from the repository root. Check logs:

```bash
make logs-backend | grep -E "Flyway|Migrat|Schema-validation|ERROR|Started"
```

Do not delete the production database. Fix the migration or add a corrective
forward migration, rebuild, and release again.

### Browser displays stale assets

Use a hard refresh or an incognito window. If the asset is still missing,
rebuild and release the frontend image:

```bash
make build-frontend
make push-frontend
make release-frontend
```

## 9. Safety rules

- Review `make -n deploy-verified` before running a release if uncertain.
- Run `make build` before `make push`.
- Run `make db-backup` before database migrations or plan changes.
- Keep production secrets in Heroku config vars, not Git or `.env`.
- Never use `make local-reset` for production.
- Never run `heroku addons:destroy` as an upgrade method.
- Check `make status`, `make health`, and both app logs after release.
