package = "validate-lua"
version = "0.1.0-1"

source = {
  url = "git+https://github.com/roekdee/validate-lua.git",
  tag = "v0.1.0",
}

description = {
  summary = "Declarative table/schema validator for Lua.",
  detailed = [[
    A small, dependency-free schema validator for Lua tables. Define a schema
    as a plain Lua table describing field types, required flags, min/max bounds
    (numbers and string length), enums (oneof), nested object schemas, and array
    element schemas. validate(value, schema) returns ok plus a list of errors,
    each with the precise dotted path to the offending field.
  ]],
  homepage = "https://github.com/roekdee/validate-lua",
  license = "MIT",
}

dependencies = {
  "lua >= 5.1, < 5.5",
}

build = {
  type = "builtin",
  modules = {
    ["validate"] = "src/validate.lua",
  },
}
