# validate-lua

Declarative table/schema validation for Lua, with precise error paths.

![CI](https://github.com/roekdee/validate-lua/actions/workflows/ci.yml/badge.svg)

Describe the shape you expect as a plain Lua table, hand it a value, and get back
either a clean pass or a flat list of every violation — each tagged with the exact
dotted path to the field that failed (e.g. `user.address.zip`).

## Features

- **Types** — `string`, `number`, `boolean`, `table`, `function`
- **Required fields** — flag fields that must be present
- **Bounds** — `min` / `max` apply to numbers (by value) and strings (by length)
- **Enums** — `oneof` restricts a value to a fixed set
- **Nested objects** — recurse into sub-tables via `fields`
- **Arrays** — validate every element against a single `array` element schema
- **Precise error paths** — `user.address.zip`, `items[2].id`, `[1]`
- **All errors at once** — one pass collects every violation, not just the first
- Pure Lua, zero dependencies, compatible with Lua 5.1–5.4

## Usage

```lua
local validate = require("validate").validate

local schema = {
  type = "table",
  fields = {
    name = { type = "string", required = true, min = 1 },
    role = { type = "string", oneof = { "admin", "user" } },
    age  = { type = "number", min = 0, max = 120 },
    user = {
      type = "table",
      fields = {
        address = {
          type = "table",
          fields = {
            zip = { type = "string", required = true, min = 5, max = 5 },
          },
        },
      },
    },
    tags = { type = "table", array = { type = "string" } },
  },
}

local ok, errors = validate({
  name = "Ada",
  role = "wizard",
  age  = 200,
  user = { address = { zip = "12" } },
  tags = { "a", 7 },
}, schema)

print(ok)            --> false
for _, e in ipairs(errors) do
  print(e.path, e.message)
end
```

Output:

```
false
role           value wizard is not one of {admin, user}
age            value 200 is above maximum 120
user.address.zip   length 2 is below minimum 5
tags[2]        expected type 'string' but got 'number'
```

A valid value returns `true` and an empty error list:

```lua
local ok, errors = validate({ name = "Ada" }, { type = "table",
  fields = { name = { type = "string", required = true } } })
-- ok == true, errors == {}
```

## Run tests

```sh
luarocks install busted
busted
```

## Tech

- Lua 5.1 / 5.2 / 5.3 / 5.4
- [busted](https://lunarmodules.github.io/busted/) for testing
- LuaRocks rockspec for packaging
- GitHub Actions CI
