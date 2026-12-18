-- handler.lua
--
-- ☕ cafezinho: a small study plugin for Kong Gateway.
--
-- What it does on every proxied request:
--   access        -> remembers when the request reached this plugin and,
--                    in teapot_mode, may answer 418 without calling upstream
--   header_filter -> adds a greeting header, a "served by" header and,
--                    optionally, how long the "coffee" took to brew (ms)
--
-- Only the public PDK (`kong.*`) is used, as Kong recommends.
-- `ngx.now()` / `ngx.update_time()` come from OpenResty, which Kong runs on.

local greetings = require "kong.plugins.cafezinho.greetings"

local kong   = kong
local ngx    = ngx
local floor  = math.floor
local random = math.random
local lower  = string.lower

local Cafezinho = {
  -- Higher priority runs earlier. 1000 is the value used in Kong's tutorial;
  -- it runs after auth plugins (e.g. key-auth = 1250), so unauthenticated
  -- requests never get coffee.
  PRIORITY = 1000,
  VERSION  = "0.1.0",
}

local function pick(list)
  return list[random(#list)]
end


function Cafezinho:access(conf)
  -- kong.ctx.plugin is a per-request table, private to this plugin.
  -- It's how you share state between phases of the same request.
  kong.ctx.plugin.brew_started_at = ngx.now()

  if conf.teapot_mode then
    local brew = kong.request.get_header(conf.brew_header)
    if brew and lower(brew) == "coffee" then
      -- Short-circuit: Kong answers directly, the upstream is never called.
      -- header_filter still runs, so the 418 also carries the greeting.
      return kong.response.exit(418, {
        message = greetings.teapot[conf.language],
        rfc     = greetings.teapot_rfc,
      })
    end
  end
end


-- header_filter (instead of the tutorial's `response` handler) on purpose:
-- `response` makes Kong buffer the whole upstream body before running,
-- while header_filter only touches headers and keeps responses streaming.
function Cafezinho:header_filter(conf)
  kong.response.set_header(conf.header_name, pick(greetings.header[conf.language]))
  kong.response.set_header(conf.header_name .. "-Served-By", conf.served_by)

  if conf.add_brew_time then
    local started = kong.ctx.plugin.brew_started_at
    if started then
      ngx.update_time()
      local ms = floor((ngx.now() - started) * 1000)
      kong.response.set_header(conf.header_name .. "-Brew-Time-Ms", ms)
    end
  end
end


return Cafezinho
