COMPOSE = docker compose

ifneq ("$(wildcard .env)","")
include .env
export
endif

.PHONY: init build up down restart logs ps status config health clean

init:
	cp -n .env.example .env || true
	$(COMPOSE) config

build:
	$(COMPOSE) build

up:
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down

restart:
	$(COMPOSE) restart

logs:
	$(COMPOSE) logs -f --tail=200

ps:
	$(COMPOSE) ps

status: ps

config:
	$(COMPOSE) config

health:
	$(COMPOSE) ps
	$(COMPOSE) exec -T $(SERVICE_NAME) curl --silent --show-error --fail --proxy http://127.0.0.1:$(HTTP_PROXY_PORT) $(HEALTHCHECK_URL)
	$(COMPOSE) exec -T $(SERVICE_NAME) curl --silent --show-error --fail --socks5-hostname 127.0.0.1:$(SOCKS_PROXY_PORT) $(HEALTHCHECK_URL)

clean:
	$(COMPOSE) down --volumes --remove-orphans
