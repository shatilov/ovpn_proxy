# ovpn_proxy

Dockerized OpenVPN-based outbound proxy with two local endpoints:

- HTTP proxy via `tinyproxy`
- SOCKS5 proxy via `danted`

Traffic from both proxies goes through the OpenVPN tunnel.

## Features

- Single container for OpenVPN + HTTP + SOCKS5
- Healthcheck for both proxy protocols
- Runtime configuration via `.env`
- Makefile shortcuts for initialization and operations

## Requirements

- Docker
- Docker Compose v2
- Linux host with `/dev/net/tun`

## Quick start

1. Place your OpenVPN config file in the project directory.
2. Set its filename in `.env` (`OVPN_CONFIG_FILE`).
3. Initialize and validate configuration:

```bash
make init
```

4. Start the service:

```bash
make up
```

5. Check status:

```bash
make status
make health
```

## Configuration

Primary runtime variables are stored in `.env`:

- service/container names
- bind addresses and ports
- OpenVPN config mount path
- healthcheck options

Template is available in `.env.example`.

## Usage

Default local endpoints:

- HTTP: `127.0.0.1:8888`
- SOCKS5: `127.0.0.1:1080`

Examples:

```bash
curl --proxy http://127.0.0.1:8888 https://api.ipify.org
curl --socks5-hostname 127.0.0.1:1080 https://api.ipify.org
```

## Make targets

- `make init` - create local `.env` (if missing) and validate compose
- `make build` - build image
- `make up` - start stack in background
- `make down` - stop stack
- `make restart` - restart running service
- `make logs` - follow logs
- `make ps` / `make status` - list containers
- `make config` - print resolved compose config
- `make health` - run proxy health checks
- `make clean` - stop and remove volumes/orphans

## Security notes

- Current proxy config allows unauthenticated access from any source that can reach exposed ports.
- Default compose binding is localhost-only; keep it that way unless you intentionally need remote access.

## Russian documentation

See `README.ru.md`.
