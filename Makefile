SHELL := /bin/bash

BACKEND_APP ?= sanjaya-dev
FRONTEND_APP ?= sanjaya-dev-web
BACKEND_URL ?= https://api.medichannel.online
FRONTEND_URL ?= https://medichannel.online
WS_URL ?= wss://api.medichannel.online/ws

DOCKER ?= docker
HEROKU ?= heroku
COMPOSE := $(DOCKER) compose --env-file .env -f infra/docker-compose.yml
BACKEND_IMAGE := registry.heroku.com/$(BACKEND_APP)/web
FRONTEND_IMAGE := registry.heroku.com/$(FRONTEND_APP)/web

.PHONY: help check-tools check-env registry-login local-config local-up local-down local-reset \
        test-backend test-frontend test build-backend build-frontend build \
        push-backend push-frontend push release-backend release-frontend \
        release deploy deploy-verified health status logs-backend logs-frontend \
        db-backup db-info

help:
	@echo "MediChannel WSL deployment commands"
	@echo ""
	@echo "Local Docker:"
	@echo "  make local-up       Build and start PostgreSQL, backend, and frontend"
	@echo "  make local-down     Stop the local stack and preserve database data"
	@echo "  make local-reset    Stop the stack and delete local database data"
	@echo ""
	@echo "Validation:"
	@echo "  make test           Run backend tests and frontend production build"
	@echo "  make health         Check live backend and frontend endpoints"
	@echo ""
	@echo "Deployment:"
	@echo "  make registry-login Heroku container registry login"
	@echo "  make build          Build both production images"
	@echo "  make push           Push both images to the Heroku registry"
	@echo "  make release        Release both images to Heroku"
	@echo "  make deploy         Build, push, and release both images"
	@echo "  make deploy-verified Validate, build, push, release, and verify"
	@echo ""
	@echo "Operations:"
	@echo "  make status         Show both Heroku dynos"
	@echo "  make logs-backend   Show backend logs"
	@echo "  make logs-frontend  Show frontend logs"
	@echo "  make db-backup     Capture a Heroku Postgres backup"

check-tools:
	@command -v $(DOCKER) >/dev/null || (echo "Docker CLI not found in WSL"; exit 1)
	@command -v $(HEROKU) >/dev/null || (echo "Heroku CLI not found in WSL"; exit 1)
	@command -v curl >/dev/null || (echo "curl not found in WSL"; exit 1)

check-env:
	@test -f .env || (echo "Missing .env. Copy .env.example to .env and set local values."; exit 1)

registry-login:
	$(HEROKU) container:login

local-config: check-env
	$(COMPOSE) config

local-up: check-tools check-env
	$(COMPOSE) up -d --build
	$(COMPOSE) ps

local-down: check-tools
	$(COMPOSE) down

local-reset: check-tools
	$(COMPOSE) down -v

test-backend:
	cd backend && mvn -B test

test-frontend:
	cd frontend && npm ci && npm run build

test: test-backend test-frontend

build-backend: check-tools
	$(DOCKER) build -f backend/Dockerfile -t $(BACKEND_IMAGE) .

build-frontend: check-tools
	$(DOCKER) build \
		--build-arg NEXT_PUBLIC_APP_NAME=MediChannel \
		--build-arg NEXT_PUBLIC_HOSPITAL_NAME="Lanka Care Hospital" \
		--build-arg NEXT_PUBLIC_WS_URL=$(WS_URL) \
		-f frontend/Dockerfile \
		-t $(FRONTEND_IMAGE) \
		frontend

build: build-backend build-frontend

push-backend: check-tools
	$(DOCKER) push $(BACKEND_IMAGE)

push-frontend: check-tools
	$(DOCKER) push $(FRONTEND_IMAGE)

push: push-backend push-frontend

release-backend:
	$(HEROKU) container:release web -a $(BACKEND_APP)

release-frontend:
	$(HEROKU) container:release web -a $(FRONTEND_APP)

release: release-backend release-frontend

deploy: build push release

deploy-verified: test build push release health

health:
	@echo "Backend health:"
	@curl --fail --silent --show-error $(BACKEND_URL)/actuator/health
	@echo
	@echo "Frontend:"
	@curl --fail --silent --show-error --head $(FRONTEND_URL) | head -n 1
	@echo "Frontend API config:"
	@curl --fail --silent --show-error $(FRONTEND_URL)/api/config
	@echo

status:
	$(HEROKU) ps -a $(BACKEND_APP)
	$(HEROKU) ps -a $(FRONTEND_APP)

logs-backend:
	$(HEROKU) logs -a $(BACKEND_APP) --num 200

logs-frontend:
	$(HEROKU) logs -a $(FRONTEND_APP) --num 200

db-backup:
	$(HEROKU) pg:backups capture -a $(BACKEND_APP)
	$(HEROKU) pg:backups -a $(BACKEND_APP)

db-info:
	$(HEROKU) addons -a $(BACKEND_APP)
	$(HEROKU) pg:info -a $(BACKEND_APP)
