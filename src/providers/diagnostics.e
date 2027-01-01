--**
-- Live diagnostics provider (`textDocument/publishDiagnostics`) running
-- `eui -batch -test -no-exerr -json` on a background worker thread
-- (only for `.e`/`.ex`/`.exw`/`.exu`/`.eu`, skipping `.eup`).
--
-- Uses upstream `[UP-IMP-001]` (`-json`), `[UP-IMP-005]` (`-no-exerr` / auto-suppress in `-test`),
-- and `[UP-IMP-008]` (`-c <eu.cfg>` resolves relative `-i` against the `eu.cfg` directory).
-- No isolated temp-dir workaround is needed.
-- Falls back to human text parsing if `-json` output is not present (e.g., OE 4.2 vanilla).

namespace prov_diag

include std/io.e
include std/text.e
include std/filesys.e
include std/thread.e
include std/convert.e
include json_adapter.e
include uri.e
include rpc.e

-- Diagnostic severity (LSP)
constant
	DIAG_ERROR   = 1,
	DIAG_WARNING = 2

-- Parse `<file>:<line>` header (handles Windows `C:\...` drive colon safely).
function parse_loc_header(sequence line)
	sequence t = text:trim(line)
	integer n = length(t)
	if n < 3 then
		return {}
	end if
	integer in_pos = match(" in ", t)
	sequence head = t
	if in_pos > 0 then
		head = text:trim(t[1 .. in_pos - 1])
	end if
	integer colon = 0
	for i = length(head) to 1 by -1 do
		if head[i] = ':' then
			colon = i
			exit
		end if
	end for
	if colon <= 1 or colon >= length(head) then
		return {}
	end if
	sequence line_str = head[colon + 1 .. $]
	for i = 1 to length(line_str) do
		if line_str[i] < '0' or line_str[i] > '9' then
			return {}
		end if
	end for
	sequence fpath = text:trim(head[1 .. colon - 1])
	if length(fpath) = 0 then
		return {}
	end if
	return {fpath, convert:to_integer(line_str)}
end function

function split_lines(sequence text_in)
	sequence lines = {}
	integer start = 1
	integer n = length(text_in)
	for i = 1 to n do
		if text_in[i] = '\n' then
			sequence ln = ""
			if i > start then
				ln = text_in[start .. i - 1]
			end if
			if length(ln) > 0 and ln[$] = '\r' then
				ln = ln[1 .. $ - 1]
			end if
			lines = append(lines, ln)
			start = i + 1
		end if
	end for
	if start <= n then
		sequence ln = text_in[start .. n]
		if length(ln) > 0 and ln[$] = '\r' then
			ln = ln[1 .. $ - 1]
		end if
		lines = append(lines, ln)
	end if
	return lines
end function

--**
-- Parse JSON Lines emitted by `eui -json` (`[UP-IMP-001]`) into LSP Diagnostic objects.
-- Returns `{count_json_lines_parsed, diagnostics_list}`.
public function parse_json_diagnostics(sequence output)
	sequence lines = split_lines(output)
	sequence diags = {}
	integer json_hits = 0

	for i = 1 to length(lines) do
		sequence t = text:trim(lines[i])
		if length(t) < 2 or t[1] != '{' then
			continue
		end if
		sequence res = ja:parse(t)
		if res[1] = 0 or not ja:is_obj(res[2]) then
			continue
		end if
		object rec = res[2]
		object msg_val = ja:obj_get(rec, "message", "")
		if not sequence(msg_val) or length(msg_val) = 0 then
			continue
		end if
		json_hits += 1

		object sev_val = ja:obj_get(rec, "severity", "error")
		integer severity = DIAG_ERROR
		if sequence(sev_val) and equal(text:lower(sev_val), "warning") then
			severity = DIAG_WARNING
		end if

		object ln_val = ja:obj_get(rec, "line", 1)
		object col_val = ja:obj_get(rec, "column", 1)
		integer l0 = 0
		integer c0 = 0
		if atom(ln_val) and ln_val >= 1 then
			l0 = floor(ln_val) - 1
		end if
		if atom(col_val) and col_val >= 1 then
			c0 = floor(col_val) - 1
		end if

		object d = ja:obj({
			{"range", ja:obj({
				{"start", ja:obj({{"line", l0}, {"character", c0}})},
				{"end", ja:obj({{"line", l0}, {"character", c0 + 1}})}
			})},
			{"severity", severity},
			{"source", "eumt-lsp"},
			{"message", msg_val}
		})
		object code_val = ja:obj_get(rec, "code")
		if sequence(code_val) and not ja:is_null(code_val) and length(code_val) > 0 then
			d = ja:obj_set(d, "code", code_val)
		end if
		diags = append(diags, d)
	end for

	return {json_hits, diags}
end function

--**
-- Parse `eui -test` output (prefers `-json` JSON Lines, falls back to legacy human text).
public function parse_eui_diagnostics(sequence output)
	sequence jres = parse_json_diagnostics(output)
	if jres[1] > 0 then
		return jres[2]
	end if

	sequence lines = split_lines(output)
	sequence diags = {}
	integer i = 1
	while i <= length(lines) do
		sequence loc = parse_loc_header(lines[i])
		if length(loc) = 0 then
			i += 1
			continue
		end if
		integer line1 = loc[2]
		integer col1 = 1
		integer severity = DIAG_ERROR
		sequence msg = ""
		sequence code = ""

		integer j = i + 1
		while j <= length(lines) do
			sequence cur = lines[j]
			if length(text:trim(cur)) = 0 then
				exit
			end if
			if length(msg) = 0 then
				sequence ct = text:trim(cur)
				if length(ct) >= 7 and ct[1] = '<' and equal(ct[6 .. 8], ">::") then
					code = ct[2 .. 5]
					msg = text:trim(ct[9 .. $])
				else
					msg = ct
				end if
				if length(msg) >= 7 and equal(text:lower(msg[1 .. 7]), "warning") then
					severity = DIAG_WARNING
				end if
			else
				integer caret = find('^', cur)
				if caret > 0 then
					col1 = caret
					j += 1
					exit
				end if
			end if
			j += 1
		end while

		if length(msg) > 0 then
			integer l0 = line1 - 1
			integer c0 = col1 - 1
			if l0 < 0 then l0 = 0 end if
			if c0 < 0 then c0 = 0 end if
			object d = ja:obj({
				{"range", ja:obj({
					{"start", ja:obj({{"line", l0}, {"character", c0}})},
					{"end", ja:obj({{"line", l0}, {"character", c0 + 1}})}
				})},
				{"severity", severity},
				{"source", "eumt-lsp"},
				{"message", msg}
			})
			if length(code) > 0 then
				d = ja:obj_set(d, "code", code)
			end if
			diags = append(diags, d)
		end if
		i = j + 1
	end while

	return diags
end function

constant CHECKABLE_EXTS = {".e", ".ex", ".exw", ".exu", ".eu"}

function is_checkable_file(sequence file_path)
	sequence lower_p = text:lower(file_path)
	for i = 1 to length(CHECKABLE_EXTS) do
		sequence ext = CHECKABLE_EXTS[i]
		if length(lower_p) >= length(ext) and equal(lower_p[$ - length(ext) + 1 .. $], ext) then
			return 1
		end if
	end for
	return 0
end function

function quote_arg(sequence s)
	if find(' ', s) > 0 then
		return "\"" & s & "\""
	end if
	return s
end function

function find_local_cfg(sequence file_path)
	sequence norm = uri:normalize_slashes(file_path)
	for i = length(norm) to 1 by -1 do
		if norm[i] = '/' then
			sequence dir_path = norm[1 .. i - 1]
			if length(dir_path) > 0 then
				sequence cand = uri:to_native_path(dir_path & "/eu.cfg", -1)
				if filesys:file_exists(cand) then
					return cand
				end if
			end if
			exit
		end if
	end for
	return ""
end function

function diag_worker(sequence doc_uri, sequence file_path, sequence explicit_cfg, sequence eui_exe)
	sequence tmp_out = filesys:temp_file("", "eumt_diag_", ".json", 0)
	if length(tmp_out) = 0 then
		tmp_out = "/tmp/eumt_diag_out.json"
	end if

	sequence cfg_to_use = explicit_cfg
	if length(cfg_to_use) = 0 then
		cfg_to_use = find_local_cfg(file_path)
	end if

	-- Clean upstream invocation: `-test` suppresses `ex.err` (`-no-exerr` explicit),
	-- `-json` emits structured JSON Lines on stderr, and `-c` resolves relative `-i`
	-- against the `eu.cfg` directory (`[UP-IMP-001]`, `[UP-IMP-005]`, `[UP-IMP-008]`).
	sequence cmd = quote_arg(eui_exe) & " -batch -test -no-exerr -json"
	if length(cfg_to_use) > 0 then
		cmd &= " -c " & quote_arg(cfg_to_use)
	end if
	cmd &= " " & quote_arg(file_path) & " > " & quote_arg(tmp_out) & " 2>&1"

	system(cmd, 2)

	sequence output = ""
	integer fn = open(tmp_out, "r")
	if fn >= 0 then
		object ln = gets(fn)
		while sequence(ln) do
			output &= ln
			ln = gets(fn)
		end while
		close(fn)
	end if
	filesys:delete_file(tmp_out)

	sequence diags = parse_eui_diagnostics(output)
	object notif = rpc:make_notification("textDocument/publishDiagnostics", ja:obj({
		{"uri", doc_uri},
		{"diagnostics", ja:arr(diags)}
	}))
	rpc:send_json(notif)
	rpc:log_msg(sprintf("diagnostics published for %s: %d issue(s)", {file_path, length(diags)}))
	return length(diags)
end function

--**
-- Schedule background `eui -batch -test -no-exerr -json` check for `file_path`.
public procedure check_async(sequence doc_uri, sequence file_path, sequence explicit_cfg = "", sequence eui_exe = "eui")
	if not is_checkable_file(file_path) then
		return
	end if
	if not filesys:file_exists(file_path) then
		return
	end if
	thread_create(routine_id("diag_worker"), {doc_uri, file_path, explicit_cfg, eui_exe}, 1)
end procedure
