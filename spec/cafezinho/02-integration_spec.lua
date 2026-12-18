-- Integration tests: Pongo starts a real Kong Gateway with the plugin loaded
-- and proxies requests to Kong's built-in mock upstream.
local helpers   = require "spec.helpers"
local cjson     = require "cjson"
local greetings = require "kong.plugins.cafezinho.greetings"

local PLUGIN_NAME = "cafezinho"


local function contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end


-- Run every test against Postgres and DB-less ("off") Kong.
for _, strategy in helpers.all_strategies() do

  describe(PLUGIN_NAME .. ": (access) [#" .. strategy .. "]", function()
    local client

    lazy_setup(function()
      local bp = helpers.get_db_utils(strategy == "off" and "postgres" or strategy, nil, { PLUGIN_NAME })

      -- Route 1: default config (pt-BR, brew time on, teapot off)
      local route1 = bp.routes:insert({ hosts = { "cafe.test" } })
      bp.plugins:insert {
        name   = PLUGIN_NAME,
        route  = { id = route1.id },
        config = {},
      }

      -- Route 2: English, custom header, no brew time, teapot mode on
      local route2 = bp.routes:insert({ hosts = { "teapot.test" } })
      bp.plugins:insert {
        name   = PLUGIN_NAME,
        route  = { id = route2.id },
        config = {
          language      = "en",
          header_name   = "X-Coffee",
          served_by     = "Kong Study Group",
          add_brew_time = false,
          teapot_mode   = true,
        },
      }

      assert(helpers.start_kong({
        database           = strategy,
        nginx_conf         = "spec/fixtures/custom_nginx.template",
        plugins            = "bundled," .. PLUGIN_NAME,
        declarative_config = strategy == "off" and helpers.make_yaml_file() or nil,
      }))
    end)

    lazy_teardown(function()
      helpers.stop_kong(nil, true)
    end)

    before_each(function()
      client = helpers.proxy_client()
    end)

    after_each(function()
      if client then client:close() end
    end)


    describe("default config", function()
      it("serves a pt-BR greeting, the barista and the brew time", function()
        local r = client:get("/request", { headers = { host = "cafe.test" } })
        assert.response(r).has.status(200)

        local greeting = assert.response(r).has.header("X-Cafezinho")
        assert.is_true(contains(greetings.header["pt-BR"], greeting))

        local served_by = assert.response(r).has.header("X-Cafezinho-Served-By")
        assert.equal("Willian Leite", served_by)

        local brew_ms = assert.response(r).has.header("X-Cafezinho-Brew-Time-Ms")
        assert.matches("^%d+$", brew_ms)
      end)

      it("ignores X-Brew when teapot_mode is off", function()
        local r = client:get("/request", {
          headers = { host = "cafe.test", ["X-Brew"] = "coffee" },
        })
        assert.response(r).has.status(200)
      end)
    end)


    describe("custom config with teapot_mode", function()
      it("uses the custom header name, English and no brew time", function()
        local r = client:get("/request", { headers = { host = "teapot.test" } })
        assert.response(r).has.status(200)

        local greeting = assert.response(r).has.header("X-Coffee")
        assert.is_true(contains(greetings.header["en"], greeting))
        assert.equal("Kong Study Group", assert.response(r).has.header("X-Coffee-Served-By"))
        assert.response(r).has.no.header("X-Coffee-Brew-Time-Ms")
      end)

      it("answers 418 I'm a teapot when asked to brew coffee", function()
        local r = client:get("/request", {
          headers = { host = "teapot.test", ["X-Brew"] = "Coffee" },
        })
        local body = assert.res_status(418, r)
        local json = cjson.decode(body)
        assert.equal(greetings.teapot["en"], json.message)
        assert.equal(greetings.teapot_rfc, json.rfc)

        -- header_filter still runs on short-circuited responses
        assert.response(r).has.header("X-Coffee")
      end)
    end)

  end)
end
