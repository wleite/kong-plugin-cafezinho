# Shortcuts for the study workflow. Run `make help` to list them.
KONG_VERSION ?= 3.16
PROXY_PORT ?= 8000
ADMIN_PORT ?= 8001
export KONG_VERSION PROXY_PORT ADMIN_PORT

.DEFAULT_GOAL := help
.PHONY: help up down restart logs smoke test lint pongo-shell pongo-down image

help: ## List the available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

up: ## Start Kong (DB-less) with the plugin mounted
	docker compose up -d --wait

down: ## Stop the local playground
	docker compose down

restart: ## Reload Kong after editing the Lua code
	docker compose restart kong
	docker compose up -d --wait

logs: ## Follow Kong logs
	docker compose logs -f kong

smoke: ## Run the HTTPie smoke test against the playground
	PROXY=localhost:$(PROXY_PORT) ADMIN=localhost:$(ADMIN_PORT) ./scripts/smoke-test.sh

test: ## Run the automated tests with Pongo (schema + integration)
	pongo run

lint: ## Lint the Lua code with Pongo (luacheck)
	pongo lint

pongo-shell: ## Open a shell inside a Pongo Kong container
	pongo shell

pongo-down: ## Stop Pongo's test environment
	pongo down

image: ## Build a Kong image with the plugin baked in
	docker build --build-arg KONG_VERSION=$(KONG_VERSION) -t kong-gateway-cafezinho:0.1.0 .
