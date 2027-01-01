--**
-- Binary-safe LSP stdio framing (`Content-Length` in bytes + `\r\n\r\n`)
-- and JSON-RPC 2.0 message helpers.
--
-- Never logs to `stdout` (fd 1); logs go strictly to `stderr` (fd 2) or `--log <path>`.

namespace rpc

include std/io.e
include std/text.e
include std/convert.e
include std/dll.e
include std/thread.e
include json_adapter.e

integer g_log_fn = -1
integer g_binary_initialized = 0
atom g_stdout_mtx = 0
atom g_log_mtx = 0

--**
-- Initialize mutexes protecting `stdout` (fd 1) and log file writes across threads.
-- Call from the main thread before spawning worker threads (`[EINS-006]` snapshot).
public procedure init_locks()
	if g_stdout_mtx = 0 then
		g_stdout_mtx = mutex_create()
	end if
	if g_log_mtx = 0 then
		g_log_mtx = mutex_create()
	end if
end procedure

--**
-- Open a log file path for appending diagnostic logs. Returns 1 on success.
public function set_log_file(sequence path)
	if g_log_fn >= 0 then
		close(g_log_fn)
		g_log_fn = -1
	end if
	if length(path) = 0 then
		return 1
	end if
	integer fn = open(path, "a")
	if fn < 0 then
		return 0
	end if
	g_log_fn = fn
	return 1
end function

--**
-- Close the active log file, if any.
public procedure close_log_file()
	if g_log_fn >= 0 then
		close(g_log_fn)
		g_log_fn = -1
	end if
end procedure

--**
-- Write a diagnostic line to the log file (if configured) or `stderr`.
-- Never touches `stdout`.
public procedure log_msg(sequence msg)
	if g_log_mtx != 0 then
		mutex_lock(g_log_mtx)
	end if
	integer fn = 2
	if g_log_fn >= 0 then
		fn = g_log_fn
	end if
	puts(fn, "[eumt-lsp] " & msg & "\n")
	flush(fn)
	if g_log_mtx != 0 then
		mutex_unlock(g_log_mtx)
	end if
end procedure

--**
-- Ensure `stdin` and `stdout` operate in strict binary mode on Windows
-- (`_O_BINARY = #8000`) to avoid `\n` <-> `\r\n` translation corrupting `Content-Length`.
public procedure init_stdio_binary()
	if g_binary_initialized then
		return
	end if
	g_binary_initialized = 1
	ifdef WINDOWS then
		atom crt = open_dll("msvcrt.dll")
		if crt != 0 then
			integer setmode_rid = define_c_func(crt, "_setmode", {C_INT, C_INT}, C_INT)
			if setmode_rid >= 0 then
				-- fd 0 = stdin, fd 1 = stdout, 0x8000 = _O_BINARY
				c_func(setmode_rid, {0, #8000})
				c_func(setmode_rid, {1, #8000})
			end if
		end if
	end ifdef
end procedure

--**
-- Frame a UTF-8 JSON byte sequence with LSP `Content-Length` header.
-- Uses `&` concatenation (never `sprintf("%s", ...)` so embedded `\0` cannot truncate).
public function frame_message(sequence json_bytes)
	return sprintf("Content-Length: %d\r\n\r\n", {length(json_bytes)}) & json_bytes
end function

--**
-- Parse a single LSP header block (without the trailing blank line) and return
-- `{ok, content_length}` where `content_length >= 0`.
public function parse_content_length(sequence headers)
	sequence lines = {}
	integer start = 1
	integer n = length(headers)
	for i = 1 to n do
		if headers[i] = '\n' then
			sequence ln = headers[start .. i - 1]
			if length(ln) > 0 and ln[$] = '\r' then
				ln = ln[1 .. $ - 1]
			end if
			lines = append(lines, ln)
			start = i + 1
		end if
	end for
	if start <= n then
		sequence ln = headers[start .. n]
		if length(ln) > 0 and ln[$] = '\r' then
			ln = ln[1 .. $ - 1]
		end if
		lines = append(lines, ln)
	end if

	for i = 1 to length(lines) do
		sequence ln = lines[i]
		integer colon = find(':', ln)
		if colon > 0 then
			sequence key = text:lower(text:trim(ln[1 .. colon - 1]))
			if equal(key, "content-length") then
				sequence val_str = text:trim(ln[colon + 1 .. $])
				if length(val_str) = 0 then
					return {0, -1}
				end if
				for j = 1 to length(val_str) do
					if val_str[j] < '0' or val_str[j] > '9' then
						return {0, -1}
					end if
				end for
				return {1, convert:to_integer(val_str)}
			end if
		end if
	end for
	return {0, -1}
end function

--**
-- Read one LSP-framed message from file handle `fn`.
-- Returns:
-- - `{1, json_bytes}` on success
-- - `{0, "eof"}` on clean EOF before a message header
-- - `{-1, error_msg}` on malformed header or truncated payload
public function read_message_from_fn(integer fn)
	sequence headers = ""
	integer b = 0

	-- Read header bytes until `\r\n\r\n` (or `\n\n`)
	while 1 do
		b = getc(fn)
		if b = -1 then
			if length(headers) = 0 then
				return {0, "eof"}
			end if
			return {-1, "unexpected EOF while reading LSP headers"}
		end if
		headers = append(headers, b)
		integer hl = length(headers)
		if hl >= 4 and equal(headers[hl - 3 .. hl], "\r\n\r\n") then
			headers = headers[1 .. hl - 4]
			exit
		elsif hl >= 2 and equal(headers[hl - 1 .. hl], "\n\n") then
			headers = headers[1 .. hl - 2]
			exit
		end if
		if hl > 16384 then
			return {-1, "LSP header section too large"}
		end if
	end while

	sequence cl_res = parse_content_length(headers)
	if cl_res[1] = 0 or cl_res[2] < 0 then
		return {-1, "missing or invalid Content-Length header"}
	end if

	integer expected = cl_res[2]
	if expected = 0 then
		return {1, ""}
	end if

	sequence body = repeat(0, expected)
	integer pos = 1
	while pos <= expected do
		integer remain = expected - pos + 1
		sequence chunk = get_bytes(fn, remain)
		integer got = length(chunk)
		if got = 0 then
			return {-1, sprintf("unexpected EOF reading LSP body (got %d of %d bytes)", {pos - 1, expected})}
		end if
		body[pos .. pos + got - 1] = chunk
		pos += got
	end while

	return {1, body}
end function

--**
-- Write a framed JSON-RPC message to file handle `fn` and flush.
public procedure write_message_to_fn(integer fn, sequence json_bytes)
	sequence framed = frame_message(json_bytes)
	if fn = 1 and g_stdout_mtx != 0 then
		mutex_lock(g_stdout_mtx)
	end if
	puts(fn, framed)
	flush(fn)
	if fn = 1 and g_stdout_mtx != 0 then
		mutex_unlock(g_stdout_mtx)
	end if
end procedure

--**
-- Build a JSON-RPC 2.0 success response object.
public function make_response(object id, object result)
	return ja:obj({
		{"jsonrpc", "2.0"},
		{"id", id},
		{"result", result}
	})
end function

--**
-- Build a JSON-RPC 2.0 error response object.
public function make_error(object id, integer code, sequence message, object data = ja:J_NULL)
	object err_obj = ja:obj({
		{"code", code},
		{"message", message}
	})
	if not ja:is_null(data) then
		err_obj = ja:obj_set(err_obj, "data", data)
	end if
	return ja:obj({
		{"jsonrpc", "2.0"},
		{"id", id},
		{"error", err_obj}
	})
end function

--**
-- Build a JSON-RPC 2.0 notification object.
public function make_notification(sequence method, object params)
	return ja:obj({
		{"jsonrpc", "2.0"},
		{"method", method},
		{"params", params}
	})
end function

--**
-- Convenience: encode and send a JSON-RPC typed object to `stdout` (fd 1).
public procedure send_json(object msg_obj)
	write_message_to_fn(1, ja:stringify(msg_obj, 0))
end procedure
