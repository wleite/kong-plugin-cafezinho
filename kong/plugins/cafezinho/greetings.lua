-- greetings.lua
--
-- Plain data module: the phrases the plugin "serves".
-- Splitting data out of handler.lua shows that a plugin can be made of
-- several Lua modules, loaded with `require "kong.plugins.<name>.<module>"`.
--
-- Header greetings are ASCII-only on purpose: HTTP header values should be
-- plain ASCII, so the Portuguese phrases drop their accents here.
-- The 418 body is JSON, so it can keep accents and emoji.

local greetings = {}

greetings.header = {
  ["pt-BR"] = {
    "Ola! Bora tomar um cafezinho?",
    "Acabou de passar um cafe fresquinho!",
    "Cafe coado na hora, pode se servir.",
    "Cafezinho e API bem governada: combinacao perfeita.",
  },
  ["en"] = {
    "Hi! How about a little coffee?",
    "A fresh pot of coffee was just brewed!",
    "Freshly brewed coffee, help yourself.",
    "Good coffee and well-governed APIs: a perfect match.",
  },
}

greetings.teapot = {
  ["pt-BR"] = "Sou um bule de chá, não uma cafeteira. Procure outro lugar para o seu café! ☕",
  ["en"]    = "I'm a teapot, not a coffee pot. Find somewhere else for your coffee! ☕",
}

greetings.teapot_rfc = "https://www.rfc-editor.org/rfc/rfc2324#section-2.3.2"

return greetings
