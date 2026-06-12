.PHONY: setup up down restart logs ps build reset migrate

setup:
	powershell -ExecutionPolicy Bypass -File setup.ps1

up:
	podman compose up -d

down:
	podman compose down

restart:
	podman compose down && podman compose up -d

logs:
	podman compose logs -f

ps:
	podman compose ps

build:
	podman compose build

migrate:
	podman exec medusa-backend npx medusa db:migrate

reset:
	podman compose down -v
