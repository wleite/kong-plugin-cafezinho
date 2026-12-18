local plugin_name    = "cafezinho"
local package_name   = "kong-plugin-" .. plugin_name
local package_version = "0.1.0"
local rockspec_revision = "1"

local github_account_name = "wleite"
local github_repo_name    = package_name

package = package_name
version = package_version .. "-" .. rockspec_revision
supported_platforms = { "linux", "macosx" }

source = {
  url    = "git+https://github.com/" .. github_account_name .. "/" .. github_repo_name .. ".git",
  branch = "main",
}

description = {
  summary  = "Study project: a Kong Gateway plugin that serves a Brazilian cafezinho in your response headers.",
  homepage = "https://github.com/" .. github_account_name .. "/" .. github_repo_name,
  license  = "MIT",
}

dependencies = {
}

build = {
  type = "builtin",
  modules = {
    ["kong.plugins." .. plugin_name .. ".handler"]   = "kong/plugins/" .. plugin_name .. "/handler.lua",
    ["kong.plugins." .. plugin_name .. ".schema"]    = "kong/plugins/" .. plugin_name .. "/schema.lua",
    ["kong.plugins." .. plugin_name .. ".greetings"] = "kong/plugins/" .. plugin_name .. "/greetings.lua",
  },
}
