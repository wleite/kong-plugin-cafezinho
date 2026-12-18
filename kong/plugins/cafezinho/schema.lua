-- schema.lua
--
-- Defines the plugin's configuration model. Kong validates every plugin
-- instance against this schema (Admin API, decK, Konnect, declarative config)
-- before the handler ever sees it, so the handler can trust `conf`.

local typedefs = require "kong.db.schema.typedefs"

local PLUGIN_NAME = "cafezinho"

return {
  name = PLUGIN_NAME,
  fields = {
    -- This plugin does not make sense per consumer, only per service/route/global.
    { consumer = typedefs.no_consumer },
    -- HTTP(S) only (no TCP/UDP stream routes).
    { protocols = typedefs.protocols_http },
    { config = {
        type = "record",
        fields = {
          -- Name of the main response header. Two more headers are derived from it:
          --   <header_name>-Served-By and <header_name>-Brew-Time-Ms
          { header_name = typedefs.header_name {
              required = true,
              default  = "X-Cafezinho",
          } },

          -- Language of the greeting (and of the 418 teapot message).
          { language = {
              type     = "string",
              required = true,
              default  = "pt-BR",
              one_of   = { "pt-BR", "en" },
          } },

          -- Who is serving the coffee. ASCII letters, digits, spaces, dot,
          -- dash and underscore only, because it becomes a header value.
          { served_by = {
              type     = "string",
              required = true,
              default  = "Willian Leite",
              len_min  = 1,
              len_max  = 64,
              match    = "^[%w%s%.%-_]+$",
          } },

          -- Adds <header_name>-Brew-Time-Ms: time between the access phase
          -- and the response headers (roughly, upstream latency).
          { add_brew_time = {
              type     = "boolean",
              required = true,
              default  = true,
          } },

          -- Easter egg (RFC 2324, HTCPCP): when enabled, a request carrying
          -- <brew_header>: coffee is answered by Kong itself with 418.
          { teapot_mode = {
              type     = "boolean",
              required = true,
              default  = false,
          } },

          { brew_header = typedefs.header_name {
              required = true,
              default  = "X-Brew",
          } },
        },
    } },
  },
}
