# validate-lua

Table/schema validation for Lua. You describe the shape you expect as a plain Lua table, pass it a value, and get back either a pass or a flat list of everything that's wrong — each error tagged with the dotted path to the field that failed (like `user.address.zip`).

![CI](https://github.com/roekdee/validate-lua/actions/workflows/ci.yml/badge.svg)

It collects every violation in one pass instead of bailing on the first one. Supported in a schema:

- types: `string`, `number`, `boolean`, `table`, `function`
- `required` fields
- `min` / `max` (numbers by value, strings by length)
- `oneof` for enums
- `fields` to recurse into nested tables, `array` to check every element against one element schema

Pure Lua, no dependencies, works on 5.1 through 5.4.

## Usage

```lua
local validate = require("validate").validate

local schema = {
  type = "table",
  fields = {
    name = { type = "string", required = true, min = 1 },
    role = { type = "string", oneof = { "admin", "user" } },
    age  = { type = "number", min = 0, max = 120 },
    tags = { type = "table", array = { type = "string" } },
  },
}

local ok, errors = validate({
  name = "Ada",
  role = "wizard",
  age  = 200,
  tags = { "a", 7 },
}, schema)

print(ok)  --> false
for _, e in ipairs(errors) do
  print(e.path, e.message)
end
```

That prints the `role`, `age`, and `tags[2]` violations, each with its path. A valid value returns `true` and an empty error list.

## Run tests

```sh
luarocks install busted
busted
```

## Notes

The dotted error paths were the main reason I built this — when a validation library only tells you "something failed" you still have to go hunting, so collecting every error with its exact path up front saves that round trip.

It only validates structure, not values beyond the few built-in checks — there's no custom-predicate or regex/pattern support yet, so anything like "must be a valid email" you'd handle yourself after. A `pattern` constraint and user-supplied validator functions are what I'd add next.

## License

MIT — see [LICENSE](LICENSE).
