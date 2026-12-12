# MediChannel documentation

This directory contains the current project documentation.

| Document | Purpose |
|---|---|
| [API reference](api-reference.md) | Backend REST endpoints, roles, request bodies, and command examples |
| [Frontend routes](frontend-routes.md) | Every Next.js page and its access permission |
| [Deployment record and runbook](deployment-runbook.md) | The real Docker/Heroku deployment used for the live system |
| [Makefile README](makefile-readme.md) | WSL Make targets and the automated deployment workflow |
| [Upgrade runbook](upgrade-runbook.md) | Safe upgrade procedures for the backend, frontend, and database |
| [Architecture](architecture.md) | High-level application structure |
| [Database design](database-design.md) | Database entities and relationships |
| [Security and encryption](security-and-encryption.md) | Authentication, authorization, and encrypted data |

## Current production endpoints

- Frontend: <https://medichannel.online>
- Frontend alternate hostname: <https://www.medichannel.online>
- Backend API: <https://api.medichannel.online>
- Backend health: <https://api.medichannel.online/actuator/health>

The frontend normally calls the backend through its same-origin Next.js proxy
at `/api/backend/*`. This keeps the JWT cookie HTTP-only and avoids exposing
the token to browser JavaScript.
