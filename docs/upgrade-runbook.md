# MediChannel upgrade runbook

This is the safe procedure for upgrading the live backend, frontend, and
database. The production apps are `sanjaya-dev` and `sanjaya-dev-web`.

## Before every upgrade

```powershell
cd D:\UOVT\codex\medichannel
git status
git fetch origin
git checkout sanjaya_dev
git pull --ff-only origin sanjaya_dev
heroku container:login
```

Create a database backup before a schema or application change:

```powershell
heroku pg:backups capture -a sanjaya-dev
heroku pg:backups -a sanjaya-dev
```

Run the relevant tests locally:

```powershell
Push-Location backend
mvn -B test
Pop-Location

Push-Location frontend
npm ci
npm run build
Pop-Location

git diff --check
```

## Upgrade the backend server

Use this when Java code, backend configuration, or backend dependencies change:

```powershell
docker build `
  -f backend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev/web `
  .
docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
heroku ps -a sanjaya-dev
```

Check startup and health:

```powershell
heroku logs -a sanjaya-dev --num 200
Invoke-WebRequest https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
```

If only a runtime configuration value changes, rebuild is not necessary:

```powershell
heroku config:set NAME=value -a sanjaya-dev
heroku restart -a sanjaya-dev
```

Do not put secrets in `application.yml`, Dockerfiles, Git commits, or shell
history that is copied into a ticket.

## Upgrade the frontend server

Use this when Next.js pages, middleware, browser dependencies, public assets,
or frontend build arguments change:

```powershell
docker build `
  --build-arg NEXT_PUBLIC_APP_NAME=MediChannel `
  --build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" `
  -f frontend/Dockerfile `
  -t registry.heroku.com/sanjaya-dev-web/web `
  frontend
docker push registry.heroku.com/sanjaya-dev-web/web
heroku container:release web -a sanjaya-dev-web
heroku ps -a sanjaya-dev-web
```

Verify the browser-facing app and configuration:

```powershell
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/api/config
heroku logs -a sanjaya-dev-web --num 200
```

If images or old JavaScript remain in a browser after a release, use a hard
refresh or an incognito window. The container image itself is replaced by the
Heroku release; clearing a local browser cache is not a server deployment step.

## Upgrade the database schema

Schema changes must be added as a new Flyway migration under:

```text
database/migrations/V<next-number>__<description>.sql
```

Example:

```sql
-- database/migrations/V10__add_example_column.sql
ALTER TABLE example_table
    ADD COLUMN IF NOT EXISTS example_column VARCHAR(100);
```

Rules:

1. Never edit an already-applied migration.
2. Never drop production data as part of a normal release.
3. Prefer additive, backward-compatible changes first.
4. Use `IF NOT EXISTS` or equivalent safeguards where appropriate.
5. Take a Heroku Postgres backup before applying the change.
6. Deploy the backend image from the repository root so migrations are packaged.
7. Confirm the Flyway version and application startup in the logs.

Deploy a migration with the backend release:

```powershell
heroku pg:backups capture -a sanjaya-dev
docker build -f backend/Dockerfile -t registry.heroku.com/sanjaya-dev/web .
docker push registry.heroku.com/sanjaya-dev/web
heroku container:release web -a sanjaya-dev
heroku logs -a sanjaya-dev --num 250 | Select-String "Flyway|Migrat|Started MediChannelApplication|ERROR"
```

Flyway is configured to baseline an existing schema at version 2 and apply
subsequent migrations. A failed migration normally prevents the backend from
starting, which is safer than running with an unvalidated schema. Fix the
migration and release a corrected image; do not delete the database.

## Upgrade the Heroku database plan/server

Inspect the actual add-on name and current plan first:

```powershell
heroku addons -a sanjaya-dev
heroku addons:info <postgres-addon-name> -a sanjaya-dev
heroku pg:info -a sanjaya-dev
```

Capture a backup, then upgrade to a plan available to the account:

```powershell
heroku pg:backups capture -a sanjaya-dev
heroku addons:upgrade <postgres-addon-name>:<target-plan> -a sanjaya-dev
heroku pg:wait -a sanjaya-dev
heroku pg:info -a sanjaya-dev
heroku restart -a sanjaya-dev
```

The exact target plan is account- and region-dependent. Confirm pricing,
storage, connection limits, and maintenance behavior in Heroku before running
the upgrade. Do not destroy and recreate the add-on for an upgrade.

## Upgrade dependencies

For backend dependency changes:

```powershell
Push-Location backend
mvn -B test
Pop-Location
```

For frontend dependency changes:

```powershell
Push-Location frontend
npm ci
npm run build
Pop-Location
```

Review `npm audit` and Maven dependency warnings separately. Do not apply an
automatic breaking upgrade such as `npm audit fix --force` directly to
production without testing the resulting application.

## Post-upgrade smoke test

```powershell
Invoke-WebRequest https://sanjaya-dev-30f572bf1f33.herokuapp.com/actuator/health
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/
Invoke-WebRequest https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/api/config
heroku ps -a sanjaya-dev
heroku ps -a sanjaya-dev-web
```

Also test one login, one protected dashboard, one role-mismatch redirect, one
database-backed read, and one state-changing operation. Review both apps' logs
for database, CORS, cookie, WebSocket, and migration errors.
