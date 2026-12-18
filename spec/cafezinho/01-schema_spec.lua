-- Schema tests: fast, no Kong instance needed (still run inside Pongo).
local PLUGIN_NAME = "cafezinho"

local schema_def = require("kong.plugins." .. PLUGIN_NAME .. ".schema")
local v = require("spec.helpers").validate_plugin_config_schema


describe(PLUGIN_NAME .. ": (schema)", function()

  it("accepts an empty config and fills the defaults", function()
    local entity, err = v({}, schema_def)
    assert.is_nil(err)
    assert.is_truthy(entity)
    assert.equal("X-Cafezinho",   entity.config.header_name)
    assert.equal("pt-BR",         entity.config.language)
    assert.equal("Willian Leite", entity.config.served_by)
    assert.is_true(entity.config.add_brew_time)
    assert.is_false(entity.config.teapot_mode)
    assert.equal("X-Brew",        entity.config.brew_header)
  end)

  it("accepts English and a custom header name", function()
    local entity, err = v({ language = "en", header_name = "X-Coffee" }, schema_def)
    assert.is_nil(err)
    assert.is_truthy(entity)
  end)

  it("rejects an unsupported language", function()
    local ok, err = v({ language = "es" }, schema_def)
    assert.falsy(ok)
    assert.is_not_nil(err.config.language)
  end)

  it("rejects a served_by value that isn't safe for a header", function()
    local ok, err = v({ served_by = "Willian ☕" }, schema_def)
    assert.falsy(ok)
    assert.is_not_nil(err.config.served_by)
  end)

  it("rejects an invalid header name", function()
    local ok, err = v({ header_name = "not a header!" }, schema_def)
    assert.falsy(ok)
    assert.is_not_nil(err.config.header_name)
  end)

end)
