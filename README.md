# ☕ kong-plugin-cafezinho

> 🇧🇷 **Leia em português:** [README.pt-BR.md](README.pt-BR.md)

A small custom plugin for [Kong Gateway](https://developer.konghq.com/gateway/), written in Lua, that serves a Brazilian *cafezinho* (a small cup of coffee, the universal Brazilian gesture of hospitality) in your API response headers.

> [!NOTE]
> **This is a study project.** I built it to learn how Kong custom plugins work, following Kong's official [Get started with custom plugin development](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/) guide and adding a few twists of my own. It is not production software and is not supported by Kong. Feel free to fork it and use it to learn too.

---

## What it does

For every request that goes through a route/service where the plugin is enabled:

| Phase | What happens |
|---|---|
| `access` | Saves the time the request reached the plugin in `kong.ctx.plugin`. If `teapot_mode` is on and the client sends `X-Brew: coffee`, Kong answers **`418 I'm a teapot`** itself ([RFC 2324](https://www.rfc-editor.org/rfc/rfc2324#section-2.3.2)) and never calls the upstream. |
| `header_filter` | Adds three response headers: a random greeting, who served it, and how long the "coffee" took to brew. |

```http
HTTP/1.1 200 OK
X-Cafezinho: Ola! Bora tomar um cafezinho?
X-Cafezinho-Served-By: Willian Leite
X-Cafezinho-Brew-Time-Ms: 87
```

### Configuration

| Field | Type | Default | Description |
|---|---|---|---|
| `header_name` | header name | `X-Cafezinho` | Main header. `-Served-By` and `-Brew-Time-Ms` are derived from it. |
| `language` | `pt-BR` \| `en` | `pt-BR` | Language of the greeting and of the 418 message. |
| `served_by` | string (ASCII, 1-64) | `Willian Leite` | Value of `<header_name>-Served-By`. |
| `add_brew_time` | boolean | `true` | Adds `<header_name>-Brew-Time-Ms`. |
| `teapot_mode` | boolean | `false` | Enables the 418 easter egg. |
| `brew_header` | header name | `X-Brew` | Request header checked by `teapot_mode`. |

---

## Why plugins? (the concept)

Kong Gateway sits between clients and your APIs. Almost everything it does to traffic (authentication, rate limiting, transformations, logging, AI guardrails) is implemented as a **plugin**: a piece of code that Kong runs at specific **phases** of each request (`rewrite`, `access`, `header_filter`, `body_filter`, `log`, …).

Kong ships with a large catalog of bundled plugins. You write a **custom plugin** when the catalog doesn't cover your case, for example:

- A company-specific auth scheme or header contract.
- Calling an internal service (entitlements, fraud score, feature flags) before proxying.
- Custom enrichment, masking or validation that is unique to your business.
- Emitting a metric or log in a format only your platform understands.

The value is that this logic lives **once, at the gateway**, instead of being re-implemented in every microservice, and is configured with the same tools as everything else in Kong (Admin API, decK, Terraform, Konnect, Kubernetes CRDs).

A Kong plugin has two required files:

- **`schema.lua`**: the configuration model. Kong validates every plugin instance against it before the code runs.
- **`handler.lua`**: the logic. A table with a `PRIORITY`, a `VERSION`, and one function per phase you want to hook into.

## Why Lua?

Kong Gateway is built on [OpenResty](https://openresty.org/) (NGINX + [LuaJIT](https://luajit.org/)). Lua is Kong's native language, so:

- **It runs in-process.** A Lua plugin executes inside the NGINX worker, on the same non-blocking event loop that proxies the request. No extra process, no serialization, no network hop.
- **It's the fastest option.** Kong also offers PDKs for Go, Python and JavaScript, but those run as external plugin servers and talk to Kong over IPC. Each PDK call costs a round trip, so performance depends on how many calls the plugin makes per request.
- **It has the full feature set.** Every phase and PDK function is available in Lua first. Some phases are limited or unavailable in other languages (for example, the Go PDK historically had no `header_filter`/`body_filter`).
- **It's how Kong's own plugins are written**, so the bundled plugins are the best reference code you can read.
- **Lua is small.** The language fits in an afternoon; the real learning curve is the Kong PDK and the request lifecycle.

The tradeoffs are a smaller developer pool and lighter tooling (debuggers, IDE support) than Go or JavaScript. For logic that is mostly "look at the request/response and decide", Lua is usually the right call.

---

## Project layout

```
kong-plugin-cafezinho/
├── kong/plugins/cafezinho/
│   ├── handler.lua        # plugin logic (access + header_filter phases)
│   ├── schema.lua         # configuration model and validation
│   └── greetings.lua      # data module (shows multi-file plugins)
├── spec/cafezinho/
│   ├── 01-schema_spec.lua       # schema tests
│   └── 02-integration_spec.lua  # real Kong, Postgres and DB-less
├── examples/kong.yml      # declarative config for the playground (decK-compatible)
├── scripts/smoke-test.sh  # HTTPie smoke test
├── docker-compose.yml     # local playground (DB-less)
├── Dockerfile             # bake the plugin into a Kong image
├── Makefile               # shortcuts: make help
├── .pongo/pongorc         # Pongo dependencies (Postgres)
├── .luacheckrc            # lint rules for `pongo lint`
└── kong-plugin-cafezinho-0.1.0-1.rockspec  # LuaRocks packaging
```

> The folder names `kong/plugins/<name>` and `spec/<name>` must match the plugin name exactly; Kong loads the plugin as the Lua module `kong.plugins.cafezinho.*`.

---

## Prerequisites

Tested on macOS (Apple Silicon) with Colima. Any Docker-compatible runtime should work.

| Tool | Why | Install |
|---|---|---|
| Docker CLI + a runtime ([Colima](https://github.com/abiosoft/colima) or Docker Desktop) | Runs Kong and Pongo | `brew install colima docker docker-compose` |
| Docker Compose v2 | Local playground | included above |
| [HTTPie](https://httpie.io/) | Smoke test | `brew install httpie` |
| [Pongo](https://github.com/Kong/kong-pongo) | Automated tests | `curl -Ls https://get.konghq.com/pongo \| bash` |
| GNU Make | Shortcuts (optional) | preinstalled on macOS |
| decK (optional) | Sync `examples/kong.yml` to a Kong with a database | `brew install kong/deck/deck` |

**Colima notes**

- Give the VM some room; Kong + Postgres under Pongo is happier with more than the defaults: `colima start --cpu 4 --memory 6`.
- Colima shares only your home folder with the VM by default. Keep the repo under `~` (for example `~/Developer`) or the volume mounts will come up empty.
- If `docker compose` is "not a docker command", point Docker at the Homebrew plugin: add `"cliPluginsExtraDirs": ["/opt/homebrew/lib/docker/cli-plugins"]` to `~/.docker/config.json`.
- If `docker ps` fails, check `docker context ls` and run `docker context use colima`.

---

## Try it in 2 minutes (local playground)

```bash
git clone https://github.com/wleite/kong-plugin-cafezinho.git
cd kong-plugin-cafezinho

make up        # Kong Gateway (DB-less) with the plugin mounted from ./kong/plugins
make smoke     # HTTPie smoke test
```

Or by hand:

```bash
http :8000/cafe/anything                        # pt-BR greeting
http :8000/teapot/anything                      # English, header X-Coffee
http :8000/teapot/anything X-Brew:coffee        # 418 I'm a teapot ☕
http :8001/ | grep cafezinho                    # plugin is enabled on the node
```

**Port 8000/8001 already in use?** (e.g. another Kong running) Use other ports: `PROXY_PORT=18000 ADMIN_PORT=18001 make up smoke` (pass the same variables to `make smoke`/`make down`).

Edit the Lua code, then `make restart` to reload. Stop everything with `make down`.

The playground uses `kong/kong-gateway:3.16` by default. Pick another version with `KONG_VERSION=3.10 make up`. Without a license the image runs in free mode, which is enough for custom plugins.

> The upstream is `https://httpbin.konghq.com`, so the playground needs internet access.

## Automated tests (Pongo)

[Pongo](https://github.com/Kong/kong-pongo) is Kong's tool for testing plugins. It starts Kong and its dependencies in containers and runs the [busted](https://lunarmodules.github.io/busted/) specs in `spec/`.

**Install Pongo** (there's no Homebrew formula; this is Kong's install script):

```bash
curl -Ls https://get.konghq.com/pongo | bash

# the script installs to ~/.local/bin; add it to your PATH (zsh)
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
pongo help
```

> With Colima, the first `pongo run` builds a test image and starts Postgres. It's much faster (and less likely to fail) with more resources: `colima stop && colima start --cpu 4 --memory 6`.

**Run the tests:**

```bash
pongo run          # or: make test   (runs schema + integration tests)
pongo lint         # or: make lint   (luacheck)
pongo shell        # a shell inside a Kong container; run `kms` to migrate and start Kong
pongo down         # stop the test environment
```

The integration spec runs twice: once with Postgres and once DB-less (`off`). It covers the default headers, a custom config, and the 418 short-circuit. Pin a Kong version with `KONG_VERSION=<version> pongo run` (see `pongo help` for the accepted formats).

## Deploying beyond your laptop

- **Docker image:** `make image` builds `kong-gateway-cafezinho:0.1.0` with the plugin copied into the image (see [Dockerfile](Dockerfile)).
- **Kong Gateway on-prem (traditional, hybrid, DB-less):** ship the Lua files to every node (image, volume or LuaRocks) and add the plugin to `KONG_PLUGINS=bundled,cafezinho`.
- **Konnect (hybrid):** upload `schema.lua` to the control plane and install the plugin code on every data plane. See [Custom plugins in Konnect hybrid mode](https://developer.konghq.com/custom-plugins/konnect-hybrid-mode/).
- **Streaming custom plugins (Kong Gateway 3.15+):** the schema and handler can be shipped inside the entity configuration instead of on disk, with some limitations. See [Streaming custom plugins](https://developer.konghq.com/custom-plugins/streaming-plugins/). This plugin is split into three modules, so check those limitations before trying it.

---

## What I changed from the official tutorial

- **`header_filter` instead of `response`.** The tutorial uses the `response` handler, which makes Kong buffer the whole upstream body before running. This plugin only touches headers, so `header_filter` keeps responses streaming.
- **State shared across phases** with `kong.ctx.plugin` (start time saved in `access`, used in `header_filter`).
- **Short-circuiting** with `kong.response.exit()` (the 418 easter egg).
- **Schema validation** with `one_of`, `match`, `len_min`/`len_max` and Kong `typedefs`, plus tests for invalid input.
- **A multi-module plugin** (`greetings.lua`), a rockspec, and a DB-less playground with HTTPie.

## Learn more

**Kong official docs**
- [Get started with custom plugin development](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/) (6-part series; this repo follows it)
  1. [Set up the plugin project](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/)
  2. [Add plugin testing](https://developer.konghq.com/custom-plugins/get-started/add-plugin-testing/)
  3. [Add plugin configuration](https://developer.konghq.com/custom-plugins/get-started/add-plugin-configuration/)
  4. [Consume external services](https://developer.konghq.com/custom-plugins/get-started/consume-external-services/)
  5. [Add metrics](https://developer.konghq.com/custom-plugins/get-started/add-metrics/)
  6. [Deploy plugins](https://developer.konghq.com/custom-plugins/get-started/deploy-plugins/)
- [Developing custom plugins (overview, PDKs in other languages)](https://developer.konghq.com/custom-plugins/)
- [handler.lua reference: phases and execution](https://developer.konghq.com/custom-plugins/handler.lua/)
- [PDK reference: `kong.response`](https://developer.konghq.com/gateway/pdk/reference/kong.response/)
- [Installation and distribution of custom plugins](https://developer.konghq.com/custom-plugins/installation-and-distribution/)
- [Plugins (entity reference)](https://developer.konghq.com/gateway/entities/plugin/)

**Tools and templates**
- [Kong/kong-pongo](https://github.com/Kong/kong-pongo): plugin test tooling
- [Kong/kong-plugin](https://github.com/Kong/kong-plugin): official plugin template
- [Kong blog: Lua custom plugin best practices](https://konghq.com/blog/engineering/lua-custom-plugin-best-practices)
- [Kong blog: How to create a custom Lua plugin](https://konghq.com/blog/custum-lua-plugin-kong-gateway)

**Lua and OpenResty**
- [Programming in Lua (first edition, free online)](https://www.lua.org/pil/contents.html)
- [Learn Lua in Y minutes](https://learnxinyminutes.com/docs/lua/)
- [OpenResty](https://openresty.org/) and [lua-nginx-module](https://github.com/openresty/lua-nginx-module)

---

## Author

**Willian Leite**: study project, made with ☕ in Brazil.

Licensed under [MIT](LICENSE). Kong, Kong Gateway and Konnect are trademarks of Kong Inc.; this project is not affiliated with or endorsed by Kong.
