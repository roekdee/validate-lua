--- validate.lua
-- A small declarative table/schema validator for Lua (5.1-5.4 compatible).
--
-- Schemas are plain Lua tables describing field constraints. The validator
-- walks a value against a schema and returns a boolean plus a list of
-- structured errors, each carrying the dotted path to the offending field.
--
-- @module validate

local M = {}

-- Supported scalar/aggregate type names.
local KNOWN_TYPES = {
  string = true,
  number = true,
  boolean = true,
  table = true,
  ["function"] = true,
}

-- Join a parent path and a key into a dotted path string.
-- Numeric keys are rendered as array indices: parent[1].
local function joinPath(parent, key)
  if parent == nil or parent == "" then
    if type(key) == "number" then
      return "[" .. tostring(key) .. "]"
    end
    return tostring(key)
  end
  if type(key) == "number" then
    return parent .. "[" .. tostring(key) .. "]"
  end
  return parent .. "." .. tostring(key)
end

-- Append a structured error to the accumulator.
local function addError(errors, path, message)
  errors[#errors + 1] = { path = path, message = message }
end

-- Determine whether a value's Lua type matches the expected schema type.
local function typeMatches(value, expected)
  return type(value) == expected
end

-- Forward declarations for mutual recursion (table/array schemas).
local validateNode
local validateFields
local validateArray

-- Validate min/max bounds. For numbers this compares the value directly;
-- for strings it compares the string length.
local function checkBounds(value, schema, path, errors)
  local subject, label
  if type(value) == "number" then
    subject, label = value, "value"
  elseif type(value) == "string" then
    subject, label = #value, "length"
  else
    return
  end

  if schema.min ~= nil and subject < schema.min then
    addError(errors, path,
      string.format("%s %s is below minimum %s", label, tostring(subject), tostring(schema.min)))
  end
  if schema.max ~= nil and subject > schema.max then
    addError(errors, path,
      string.format("%s %s is above maximum %s", label, tostring(subject), tostring(schema.max)))
  end
end

-- Validate an enum (oneof) constraint.
local function checkEnum(value, schema, path, errors)
  if schema.oneof == nil then
    return
  end
  for _, allowed in ipairs(schema.oneof) do
    if value == allowed then
      return
    end
  end
  local rendered = {}
  for i, allowed in ipairs(schema.oneof) do
    rendered[i] = tostring(allowed)
  end
  addError(errors, path,
    string.format("value %s is not one of {%s}", tostring(value), table.concat(rendered, ", ")))
end

-- Validate a single node (value) against its schema.
-- `path` is the dotted path used in error messages.
validateNode = function(value, schema, path, errors)
  -- A schema must declare a type.
  local expected = schema.type
  if expected == nil then
    addError(errors, path, "schema is missing a 'type' field")
    return
  end
  if not KNOWN_TYPES[expected] then
    addError(errors, path, "schema declares unknown type '" .. tostring(expected) .. "'")
    return
  end

  -- Type check.
  if not typeMatches(value, expected) then
    addError(errors, path,
      string.format("expected type '%s' but got '%s'", expected, type(value)))
    return
  end

  -- Bounds (numbers and string length).
  checkBounds(value, schema, path, errors)

  -- Enum.
  checkEnum(value, schema, path, errors)

  -- Nested object schema.
  if expected == "table" and schema.fields ~= nil then
    validateFields(value, schema.fields, path, errors)
  end

  -- Array element schema.
  if expected == "table" and schema.array ~= nil then
    validateArray(value, schema.array, path, errors)
  end
end

-- Validate the fields of an object against a fields schema.
validateFields = function(tbl, fields, path, errors)
  for fieldName, fieldSchema in pairs(fields) do
    local fieldPath = joinPath(path, fieldName)
    local fieldValue = tbl[fieldName]

    if fieldValue == nil then
      if fieldSchema.required then
        addError(errors, fieldPath, "required field is missing")
      end
      -- Optional + absent: nothing further to validate.
    else
      validateNode(fieldValue, fieldSchema, fieldPath, errors)
    end
  end
end

-- Validate every element of an array against an element schema.
validateArray = function(tbl, elementSchema, path, errors)
  -- Length constraints on the array itself live on the parent schema's
  -- min/max, already handled via checkBounds when type is number/string;
  -- here we validate element-by-element using the contiguous array part.
  local n = #tbl
  for i = 1, n do
    local elemPath = joinPath(path, i)
    validateNode(tbl[i], elementSchema, elemPath, errors)
  end
end

--- Validate a value against a schema.
-- @param value any The value to validate.
-- @param schema table The schema describing the expected shape.
-- @return boolean ok True when no errors were found.
-- @return table errors List of { path = string, message = string } entries.
function M.validate(value, schema)
  if type(schema) ~= "table" then
    error("validate: schema must be a table", 2)
  end
  local errors = {}
  validateNode(value, schema, "", errors)
  return #errors == 0, errors
end

return M
