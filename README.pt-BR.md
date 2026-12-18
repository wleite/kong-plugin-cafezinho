# ☕ kong-plugin-cafezinho

> 🇺🇸 **Read in English:** [README.md](README.md)

Um pequeno plugin customizado para o [Kong Gateway](https://developer.konghq.com/gateway/), escrito em Lua, que serve um cafezinho nos headers de resposta da sua API. Porque nenhuma visita fica sem cafezinho, nem mesmo uma requisição HTTP.

> [!NOTE]
> **Este é um projeto de estudo.** Criei para aprender como funcionam os plugins customizados do Kong, seguindo o guia oficial [Get started with custom plugin development](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/) e adicionando alguns temperos meus. Não é software de produção e não tem suporte da Kong. Fique à vontade para fazer um fork e estudar também.

---

## O que ele faz

Em toda requisição que passa por uma rota/serviço com o plugin habilitado:

| Fase | O que acontece |
|---|---|
| `access` | Guarda em `kong.ctx.plugin` o momento em que a requisição chegou ao plugin. Se `teapot_mode` estiver ligado e o cliente enviar `X-Brew: coffee`, o próprio Kong responde **`418 I'm a teapot`** ([RFC 2324](https://www.rfc-editor.org/rfc/rfc2324#section-2.3.2)) sem chamar o upstream. |
| `header_filter` | Adiciona três headers na resposta: uma saudação aleatória, quem serviu o café e quanto tempo ele levou para ser passado. |

```http
HTTP/1.1 200 OK
X-Cafezinho: Ola! Bora tomar um cafezinho?
X-Cafezinho-Served-By: Willian Leite
X-Cafezinho-Brew-Time-Ms: 87
```

> Por que "Ola" sem acento? Valores de header HTTP devem ser ASCII puro, então as frases em português perdem os acentos nos headers. No corpo JSON do 418 os acentos (e o ☕) ficam.

### Configuração

| Campo | Tipo | Padrão | Descrição |
|---|---|---|---|
| `header_name` | nome de header | `X-Cafezinho` | Header principal. `-Served-By` e `-Brew-Time-Ms` derivam dele. |
| `language` | `pt-BR` \| `en` | `pt-BR` | Idioma da saudação e da mensagem do 418. |
| `served_by` | string (ASCII, 1-64) | `Willian Leite` | Valor de `<header_name>-Served-By`. |
| `add_brew_time` | boolean | `true` | Adiciona `<header_name>-Brew-Time-Ms`. |
| `teapot_mode` | boolean | `false` | Liga o easter egg do 418. |
| `brew_header` | nome de header | `X-Brew` | Header da requisição verificado pelo `teapot_mode`. |

---

## Por que plugins? (o conceito)

O Kong Gateway fica entre os clientes e as suas APIs. Quase tudo o que ele faz com o tráfego (autenticação, rate limiting, transformações, logs, guardrails de IA) é implementado como **plugin**: um código que o Kong executa em **fases** específicas de cada requisição (`rewrite`, `access`, `header_filter`, `body_filter`, `log`, …).

O Kong já vem com um catálogo grande de plugins prontos. Você escreve um **plugin customizado** quando o catálogo não cobre o seu caso, por exemplo:

- Um esquema de autenticação ou contrato de headers específico da empresa.
- Consultar um serviço interno (permissões, score de fraude, feature flags) antes de encaminhar a requisição.
- Enriquecimento, mascaramento ou validação que só existe no seu negócio.
- Emitir uma métrica ou log num formato que só a sua plataforma entende.

O ganho é que essa lógica fica **em um lugar só, no gateway**, em vez de ser reimplementada em cada microsserviço, e é configurada com as mesmas ferramentas de todo o resto do Kong (Admin API, decK, Terraform, Konnect, CRDs no Kubernetes).

Um plugin do Kong tem dois arquivos obrigatórios:

- **`schema.lua`**: o modelo de configuração. O Kong valida cada instância do plugin contra ele antes de executar o código.
- **`handler.lua`**: a lógica. Uma tabela com `PRIORITY`, `VERSION` e uma função para cada fase em que você quer atuar.

## Por que Lua?

O Kong Gateway é construído sobre o [OpenResty](https://openresty.org/) (NGINX + [LuaJIT](https://luajit.org/)). Lua é a linguagem nativa do Kong, então:

- **Roda dentro do processo.** Um plugin Lua executa dentro do worker do NGINX, no mesmo event loop não bloqueante que faz o proxy da requisição. Sem processo extra, sem serialização, sem salto de rede.
- **É a opção mais rápida.** O Kong também oferece PDKs para Go, Python e JavaScript, mas eles rodam como plugin servers externos e conversam com o Kong via IPC. Cada chamada ao PDK custa uma ida e volta, então a performance depende de quantas chamadas o plugin faz por requisição.
- **Tem o conjunto completo de recursos.** Toda fase e toda função do PDK existem primeiro em Lua. Algumas fases são limitadas ou indisponíveis em outras linguagens (por exemplo, o PDK de Go historicamente não tinha `header_filter`/`body_filter`).
- **É assim que os plugins do próprio Kong são escritos**, então os plugins nativos são o melhor código de referência para estudar.
- **Lua é pequena.** A linguagem se aprende numa tarde; a curva de aprendizado de verdade está no PDK do Kong e no ciclo de vida da requisição.

As contrapartidas são uma comunidade de desenvolvedores menor e ferramentas mais simples (debuggers, suporte de IDE) do que Go ou JavaScript. Para lógicas do tipo "olhar a requisição/resposta e decidir", Lua costuma ser a escolha certa.

---

## Estrutura do projeto

```
kong-plugin-cafezinho/
├── kong/plugins/cafezinho/
│   ├── handler.lua        # lógica do plugin (fases access + header_filter)
│   ├── schema.lua         # modelo de configuração e validação
│   └── greetings.lua      # módulo de dados (mostra plugin com vários arquivos)
├── spec/cafezinho/
│   ├── 01-schema_spec.lua       # testes do schema
│   └── 02-integration_spec.lua  # Kong de verdade, com Postgres e DB-less
├── examples/kong.yml      # config declarativa do playground (compatível com decK)
├── scripts/smoke-test.sh  # smoke test com HTTPie
├── docker-compose.yml     # playground local (DB-less)
├── Dockerfile             # embute o plugin numa imagem do Kong
├── Makefile               # atalhos: make help
├── .pongo/pongorc         # dependências do Pongo (Postgres)
├── .luacheckrc            # regras de lint para o `pongo lint`
└── kong-plugin-cafezinho-0.1.0-1.rockspec  # empacotamento LuaRocks
```

> Os nomes de pasta `kong/plugins/<nome>` e `spec/<nome>` precisam bater exatamente com o nome do plugin; o Kong carrega o plugin como o módulo Lua `kong.plugins.cafezinho.*`.

---

## Pré-requisitos

Testado no macOS (Apple Silicon) com Colima. Qualquer runtime compatível com Docker deve funcionar.

| Ferramenta | Para quê | Instalação |
|---|---|---|
| Docker CLI + um runtime ([Colima](https://github.com/abiosoft/colima) ou Docker Desktop) | Roda o Kong e o Pongo | `brew install colima docker docker-compose` |
| Docker Compose v2 | Playground local | incluído acima |
| [HTTPie](https://httpie.io/) | Smoke test | `brew install httpie` |
| [Pongo](https://github.com/Kong/kong-pongo) | Testes automatizados | `curl -Ls https://get.konghq.com/pongo \| bash` |
| GNU Make | Atalhos (opcional) | já vem no macOS |
| decK (opcional) | Sincronizar `examples/kong.yml` com um Kong com banco | `brew install kong/deck/deck` |

**Dicas para Colima**

- Dê um pouco mais de recurso para a VM; Kong + Postgres no Pongo funcionam melhor acima do padrão: `colima start --cpu 4 --memory 6`.
- Por padrão o Colima só compartilha a sua pasta home com a VM. Mantenha o repositório dentro de `~` (por exemplo `~/Developer`), senão os volumes montam vazios.
- Se aparecer `docker: 'compose' is not a docker command`, aponte o Docker para o plugin do Homebrew: adicione `"cliPluginsExtraDirs": ["/opt/homebrew/lib/docker/cli-plugins"]` em `~/.docker/config.json`.
- Se `docker ps` falhar, confira `docker context ls` e rode `docker context use colima`.

---

## Teste em 2 minutos (playground local)

```bash
git clone https://github.com/wleite/kong-plugin-cafezinho.git
cd kong-plugin-cafezinho

make up        # Kong Gateway (DB-less) com o plugin montado de ./kong/plugins
make smoke     # smoke test com HTTPie
```

Ou na mão:

```bash
http :8000/cafe/anything                        # saudação em pt-BR
http :8000/teapot/anything                      # inglês, header X-Coffee
http :8000/teapot/anything X-Brew:coffee        # 418 I'm a teapot ☕
http :8001/ | grep cafezinho                    # plugin habilitado no nó
```

**Porta 8000/8001 já em uso?** (por exemplo, outro Kong rodando) Use outras portas: `PROXY_PORT=18000 ADMIN_PORT=18001 make up smoke` (passe as mesmas variáveis no `make smoke`/`make down`).

Alterou o código Lua? `make restart` recarrega. Para parar tudo, `make down`.

O playground usa `kong/kong-gateway:3.16` por padrão. Para outra versão: `KONG_VERSION=3.10 make up`. Sem licença a imagem roda em modo free, o que basta para plugins customizados.

> O upstream é `https://httpbin.konghq.com`, então o playground precisa de internet.

## Testes automatizados (Pongo)

O [Pongo](https://github.com/Kong/kong-pongo) é a ferramenta da Kong para testar plugins. Ele sobe o Kong e as dependências em containers e roda as specs [busted](https://lunarmodules.github.io/busted/) da pasta `spec/`.

**Instale o Pongo** (não existe fórmula no Homebrew; este é o script de instalação da Kong):

```bash
curl -Ls https://get.konghq.com/pongo | bash

# o script instala em ~/.local/bin; adicione ao seu PATH (zsh)
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
pongo help
```

> Com Colima, o primeiro `pongo run` gera uma imagem de testes e sobe o Postgres. Fica bem mais rápido (e com menos chance de falhar) com mais recursos: `colima stop && colima start --cpu 4 --memory 6`.

**Rode os testes:**

```bash
pongo run          # ou: make test   (testes de schema + integração)
pongo lint         # ou: make lint   (luacheck)
pongo shell        # shell dentro de um container do Kong; rode `kms` para migrar e iniciar o Kong
pongo down         # para o ambiente de testes
```

A spec de integração roda duas vezes: com Postgres e DB-less (`off`). Ela cobre os headers padrão, uma configuração customizada e o short-circuit do 418. Para fixar uma versão do Kong: `KONG_VERSION=<versão> pongo run` (veja `pongo help` para os formatos aceitos).

## Indo além do seu notebook

- **Imagem Docker:** `make image` gera `kong-gateway-cafezinho:0.1.0` com o plugin copiado para dentro da imagem (veja o [Dockerfile](Dockerfile)).
- **Kong Gateway on-prem (tradicional, híbrido, DB-less):** distribua os arquivos Lua para todos os nós (imagem, volume ou LuaRocks) e adicione o plugin em `KONG_PLUGINS=bundled,cafezinho`.
- **Konnect (híbrido):** envie o `schema.lua` para o control plane e instale o código do plugin em todos os data planes. Veja [Custom plugins in Konnect hybrid mode](https://developer.konghq.com/custom-plugins/konnect-hybrid-mode/).
- **Streaming de plugins customizados (Kong Gateway 3.15+):** o schema e o handler podem ir dentro da configuração das entidades em vez de ficar em disco, com algumas limitações. Veja [Streaming custom plugins](https://developer.konghq.com/custom-plugins/streaming-plugins/). Este plugin tem três módulos, então confira essas limitações antes de tentar.

---

## O que mudei em relação ao tutorial oficial

- **`header_filter` em vez de `response`.** O tutorial usa o handler `response`, que obriga o Kong a bufferizar todo o corpo do upstream antes de executar. Este plugin só mexe em headers, então `header_filter` mantém as respostas em streaming.
- **Estado compartilhado entre fases** com `kong.ctx.plugin` (início salvo no `access`, usado no `header_filter`).
- **Short-circuit** com `kong.response.exit()` (o easter egg do 418).
- **Validação de schema** com `one_of`, `match`, `len_min`/`len_max` e `typedefs` do Kong, com testes para entradas inválidas.
- **Plugin com vários módulos** (`greetings.lua`), rockspec e um playground DB-less com HTTPie.

## Para estudar mais

**Documentação oficial da Kong** (em inglês)
- [Get started with custom plugin development](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/) (série em 6 partes; este repositório segue ela)
  1. [Set up the plugin project](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/)
  2. [Add plugin testing](https://developer.konghq.com/custom-plugins/get-started/add-plugin-testing/)
  3. [Add plugin configuration](https://developer.konghq.com/custom-plugins/get-started/add-plugin-configuration/)
  4. [Consume external services](https://developer.konghq.com/custom-plugins/get-started/consume-external-services/)
  5. [Add metrics](https://developer.konghq.com/custom-plugins/get-started/add-metrics/)
  6. [Deploy plugins](https://developer.konghq.com/custom-plugins/get-started/deploy-plugins/)
- [Developing custom plugins (visão geral, PDKs em outras linguagens)](https://developer.konghq.com/custom-plugins/)
- [Referência do handler.lua: fases e execução](https://developer.konghq.com/custom-plugins/handler.lua/)
- [Referência do PDK: `kong.response`](https://developer.konghq.com/gateway/pdk/reference/kong.response/)
- [Instalação e distribuição de plugins customizados](https://developer.konghq.com/custom-plugins/installation-and-distribution/)
- [Plugins (referência da entidade)](https://developer.konghq.com/gateway/entities/plugin/)

**Ferramentas e templates**
- [Kong/kong-pongo](https://github.com/Kong/kong-pongo): ferramenta de testes de plugins
- [Kong/kong-plugin](https://github.com/Kong/kong-plugin): template oficial de plugin
- [Blog da Kong: boas práticas para plugins Lua](https://konghq.com/blog/engineering/lua-custom-plugin-best-practices)
- [Blog da Kong: como criar um plugin Lua](https://konghq.com/blog/custum-lua-plugin-kong-gateway)

**Lua e OpenResty**
- [Programming in Lua (primeira edição, gratuita online)](https://www.lua.org/pil/contents.html)
- [Learn Lua in Y minutes](https://learnxinyminutes.com/docs/lua/)
- [OpenResty](https://openresty.org/) e [lua-nginx-module](https://github.com/openresty/lua-nginx-module)

---

## Autor

**Willian Leite**: projeto de estudo, feito com ☕ no Brasil.

Licença [MIT](LICENSE). Kong, Kong Gateway e Konnect são marcas da Kong Inc.; este projeto não é afiliado nem endossado pela Kong.
