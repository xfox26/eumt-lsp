--**
-- Modular JSON backend adapter for `eumt-lsp` ([ADR-003]).
--
-- Currently backed by `ext/json/json.e` (eu-json) **Layer 2 (Strict Typed)**,
-- which uses pure Euphoria sequences (zero `std/map.e` handles) and is safe to
-- share across threads and `shared_freeze()`.
--
-- If a zero-dependency pure-Euphoria backend is needed in the future, only this
-- file needs to be replaced; `rpc.e`, `main.ex`, and providers remain unchanged.

namespace ja

include ext/json/json.e as eujson

public constant
	J_NULL   = eujson:JSON_NULL,
	J_TRUE   = eujson:JSON_TRUE,
	J_FALSE  = eujson:JSON_FALSE,
	J_OBJECT = eujson:JSON_OBJECT,
	J_ARRAY  = eujson:JSON_ARRAY

--**
-- Return 1 if `x` is JSON `null`.
public function is_null(object x)
	return eujson:is_json_null(x)
end function

--**
-- Return 1 if `x` is JSON `true` or `false`.
public function is_bool(object x)
	return eujson:is_json_bool(x)
end function

--**
-- Return 1 if `x` is a typed JSON object `{J_OBJECT, {{key, val}, ...}}`.
public function is_obj(object x)
	return eujson:is_json_object(x)
end function

--**
-- Return 1 if `x` is a typed JSON array `{J_ARRAY, {elem, ...}}`.
public function is_arr(object x)
	return eujson:is_json_array(x)
end function

--**
-- Convert a Euphoria truthy integer to `J_TRUE` or `J_FALSE`.
public function bool_val(integer flag)
	if flag then
		return J_TRUE
	end if
	return J_FALSE
end function

--**
-- Convert a JSON boolean sentinel (or integer) to Euphoria `1`/`0`.
public function to_bool(object x, integer default_val = 0)
	if is_bool(x) then
		return equal(x, J_TRUE)
	elsif atom(x) then
		return x != 0
	end if
	return default_val
end function

--**
-- Construct a typed JSON object from `{{key, val}, ...}`.
public function obj(sequence pairs = {})
	return {J_OBJECT, pairs}
end function

--**
-- Construct a typed JSON array from `{elem1, elem2, ...}`.
public function arr(sequence items = {})
	return {J_ARRAY, items}
end function

--**
-- Return 1 if typed JSON object `o` contains key `key`.
public function obj_has(object o, sequence key)
	if not is_obj(o) then
		return 0
	end if
	sequence pairs = o[2]
	for i = 1 to length(pairs) do
		if equal(pairs[i][1], key) then
			return 1
		end if
	end for
	return 0
end function

--**
-- Get value for `key` from typed JSON object `o`, or `default_val` if missing.
public function obj_get(object o, sequence key, object default_val = J_NULL)
	if not is_obj(o) then
		return default_val
	end if
	sequence pairs = o[2]
	for i = 1 to length(pairs) do
		if equal(pairs[i][1], key) then
			return pairs[i][2]
		end if
	end for
	return default_val
end function

--**
-- Return a new typed JSON object with `key` set to `val` (updating in place if present).
public function obj_set(object o, sequence key, object val)
	sequence pairs = {}
	if is_obj(o) then
		pairs = o[2]
	end if
	for i = 1 to length(pairs) do
		if equal(pairs[i][1], key) then
			pairs[i][2] = val
			return {J_OBJECT, pairs}
		end if
	end for
	pairs = append(pairs, {key, val})
	return {J_OBJECT, pairs}
end function

--**
-- Parse a UTF-8 JSON string into `{1, typed_value}` or `{0, error_message}`.
-- Distinguishes valid JSON `null` (`{1, J_NULL}`) from syntax errors (`{0, msg}`).
public function parse(sequence text)
	atom doc = eujson:json_parse(text, 0)
	if doc = 0 then
		sequence msg = eujson:json_last_error()
		if length(msg) = 0 then
			msg = "invalid JSON"
		end if
		return {0, msg}
	end if
	object val = eujson:json_decode_val_typed(eujson:json_root(doc))
	eujson:json_free(doc)
	return {1, val}
end function

--**
-- Serialize a typed JSON value tree to UTF-8 JSON bytes.
public function stringify(object val, integer pretty = 0)
	return eujson:json_encode_typed(val, pretty)
end function
