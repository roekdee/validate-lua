local validate = require("src.validate").validate

-- Helper: turn the error list into a path -> message lookup for easy asserts.
local function byPath(errors)
  local out = {}
  for _, e in ipairs(errors) do
    out[e.path] = e.message
  end
  return out
end

describe("validate", function()
  describe("type checking", function()
    it("accepts a value of the correct type", function()
      local ok, errors = validate("hello", { type = "string" })
      assert.is_true(ok)
      assert.are.same({}, errors)
    end)

    it("rejects a value of the wrong type", function()
      local ok, errors = validate(42, { type = "string" })
      assert.is_false(ok)
      assert.are.equal(1, #errors)
      assert.matches("expected type 'string' but got 'number'", errors[1].message)
    end)

    it("validates boolean, function and table types", function()
      assert.is_true((validate(true, { type = "boolean" })))
      assert.is_true((validate(function() end, { type = "function" })))
      assert.is_true((validate({}, { type = "table" })))
    end)

    it("reports an unknown declared type", function()
      local ok, errors = validate("x", { type = "integer" })
      assert.is_false(ok)
      assert.matches("unknown type 'integer'", errors[1].message)
    end)

    it("reports a schema missing its type", function()
      local ok, errors = validate("x", {})
      assert.is_false(ok)
      assert.matches("missing a 'type' field", errors[1].message)
    end)
  end)

  describe("required fields", function()
    local schema = {
      type = "table",
      fields = {
        name = { type = "string", required = true },
        nick = { type = "string" },
      },
    }

    it("passes when a required field is present", function()
      local ok = validate({ name = "Ada" }, schema)
      assert.is_true(ok)
    end)

    it("fails when a required field is missing", function()
      local ok, errors = validate({ nick = "A" }, schema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.matches("required field is missing", map["name"])
    end)

    it("ignores absent optional fields", function()
      local ok, errors = validate({ name = "Ada" }, schema)
      assert.is_true(ok)
      assert.are.same({}, errors)
    end)
  end)

  describe("numeric bounds", function()
    local schema = { type = "number", min = 1, max = 10 }

    it("accepts a value within bounds", function()
      assert.is_true((validate(5, schema)))
    end)

    it("rejects a value below the minimum", function()
      local ok, errors = validate(0, schema)
      assert.is_false(ok)
      assert.matches("below minimum 1", errors[1].message)
    end)

    it("rejects a value above the maximum", function()
      local ok, errors = validate(99, schema)
      assert.is_false(ok)
      assert.matches("above maximum 10", errors[1].message)
    end)
  end)

  describe("string length bounds", function()
    local schema = { type = "string", min = 2, max = 4 }

    it("accepts a string within length bounds", function()
      assert.is_true((validate("abc", schema)))
    end)

    it("rejects a string that is too short", function()
      local ok, errors = validate("a", schema)
      assert.is_false(ok)
      assert.matches("length 1 is below minimum 2", errors[1].message)
    end)

    it("rejects a string that is too long", function()
      local ok, errors = validate("abcde", schema)
      assert.is_false(ok)
      assert.matches("length 5 is above maximum 4", errors[1].message)
    end)
  end)

  describe("enum (oneof)", function()
    local schema = { type = "string", oneof = { "red", "green", "blue" } }

    it("accepts an allowed value", function()
      assert.is_true((validate("green", schema)))
    end)

    it("rejects a disallowed value and lists the options", function()
      local ok, errors = validate("purple", schema)
      assert.is_false(ok)
      assert.matches("is not one of {red, green, blue}", errors[1].message)
    end)
  end)

  describe("nested objects", function()
    local schema = {
      type = "table",
      fields = {
        user = {
          type = "table",
          required = true,
          fields = {
            address = {
              type = "table",
              required = true,
              fields = {
                zip = { type = "string", required = true, min = 5, max = 5 },
              },
            },
          },
        },
      },
    }

    it("validates a fully valid nested object", function()
      local ok, errors = validate(
        { user = { address = { zip = "12345" } } }, schema)
      assert.is_true(ok)
      assert.are.same({}, errors)
    end)

    it("reports the dotted path of a deeply nested error", function()
      local ok, errors = validate(
        { user = { address = { zip = "12" } } }, schema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.is_not_nil(map["user.address.zip"])
      assert.matches("below minimum 5", map["user.address.zip"])
    end)

    it("reports a missing deeply nested required field", function()
      local ok, errors = validate({ user = { address = {} } }, schema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.matches("required field is missing", map["user.address.zip"])
    end)

    it("reports a wrong type for a nested container", function()
      local ok, errors = validate({ user = "notatable" }, schema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.matches("expected type 'table' but got 'string'", map["user"])
    end)
  end)

  describe("arrays", function()
    local schema = {
      type = "table",
      array = { type = "number", min = 0 },
    }

    it("validates an array of valid elements", function()
      local ok, errors = validate({ 1, 2, 3 }, schema)
      assert.is_true(ok)
      assert.are.same({}, errors)
    end)

    it("reports the index path of a bad element", function()
      local ok, errors = validate({ 1, -5, 3 }, schema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.is_not_nil(map["[2]"])
      assert.matches("below minimum 0", map["[2]"])
    end)

    it("validates an array of objects with nested paths", function()
      local listSchema = {
        type = "table",
        array = {
          type = "table",
          fields = {
            id = { type = "number", required = true },
          },
        },
      }
      local ok, errors = validate({ { id = 1 }, { name = "x" } }, listSchema)
      assert.is_false(ok)
      local map = byPath(errors)
      assert.matches("required field is missing", map["[2].id"])
    end)
  end)

  describe("multiple errors", function()
    it("collects every violation in one pass", function()
      local schema = {
        type = "table",
        fields = {
          name = { type = "string", required = true },
          age = { type = "number", min = 0, max = 120 },
        },
      }
      local ok, errors = validate({ age = 200 }, schema)
      assert.is_false(ok)
      assert.are.equal(2, #errors)
      local map = byPath(errors)
      assert.matches("required field is missing", map["name"])
      assert.matches("above maximum 120", map["age"])
    end)
  end)

  it("raises when the schema is not a table", function()
    assert.has_error(function() validate(1, "nope") end)
  end)
end)
