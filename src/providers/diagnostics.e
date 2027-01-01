--**
-- Live diagnostics provider (`textDocument/publishDiagnostics`) running `eui -batch -test`
-- on a dedicated background worker thread (only for `.e`/`.ex`/`.exw`/`.exu`/`.eu`, skipping `.eup`).
--
-- Thread safety: `rpc:write_message_to_fn(1, ...)` is guarded by `rpc`'s stdout mutex,
-- so worker threads publish diagnostics immediately upon completion without waiting for
-- the next editor stdin message.

namespace prov_diag

include std/io.e
include std/text.e
include std/filesys.e
include std/thread.e
include std/convert.e
include json_adapter.e
include uri.e
include config.e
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
	-- Scan backwards for `:digits` (optionally followed by ` in ...`)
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

--**
-- Parse `eui -test` output into LSP Diagnostic JSON objects.
public function parse_eui_diagnostics(sequence output)
	sequence lines = {}
	integer start = 1
	integer n = length(output)
	for i = 1 to n do
		if output[i] = '\n' then
			sequence ln = ""
			if i > start then
				ln = output[start .. i - 1]
			end if
			if length(ln) > 0 and ln[$] = '\r' then
				ln = ln[1 .. $ - 1]
			end if
			lines = append(lines, ln)
			start = i + 1
		end if
	end for
	if start <= n then
		sequence ln = output[start .. n]
		if length(ln) > 0 and ln[$] = '\r' then
			ln = ln[1 .. $ - 1]
		end if
		lines = append(lines, ln)
	end if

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
	sequence tmp_dir = filesys:temp_file("", "eumt_diag_", "_d", 0)
	if length(tmp_dir) = 0 then
		tmp_dir = "/tmp/eumt_diag_d"
	end if
	filesys:create_directory(tmp_dir)
	sequence tmp_out = tmp_dir & "/out.txt"
	ifdef WINDOWS then
		tmp_out = tmp_dir & "\\out.txt"
	end ifdef

	sequence cfg_to_use = explicit_cfg
	if length(cfg_to_use) = 0 then
		cfg_to_use = find_local_cfg(file_path)
	end if

	-- Run inside isolated temp dir so `eui -test` never pollutes workspace with `ex.err`.
	-- Pass resolved absolute `-i` directories (not just `-c eu.cfg`) because `eui` resolves
	-- relative `-i` paths in `eu.cfg` against `cwd`, not against the `eu.cfg` directory.
	sequence cmd = ""
	ifdef WINDOWS then
		cmd = "cd /d " & quote_arg(tmp_dir) & " && " & quote_arg(eui_exe) & " -batch -test"
	elsedef
		cmd = "cd " & quote_arg(tmp_dir) & " && " & quote_arg(eui_exe) & " -batch -test"
	end ifdef
	if length(cfg_to_use) > 0 then
		sequence abs_inc_dirs = cfg:parse_eu_cfg_file(cfg_to_use)
		for i = 1 to length(abs_inc_dirs) do
			cmd &= " -i " & quote_arg(abs_inc_dirs[i])
		end for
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
	ifdef WINDOWS then
		filesys:delete_file(tmp_dir & "\\ex.err")
	elsedef
		filesys:delete_file(tmp_dir & "/ex.err")
	end ifdef
	filesys:remove_directory(tmp_dir)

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
-- Schedule background `eui -test` check for `file_path` (skips `.eup` and non-Euphoria files).
public procedure check_async(sequence doc_uri, sequence file_path, sequence explicit_cfg = "", sequence eui_exe = "eui")
	if not is_checkable_file(file_path) then
		return
	end if
	if not filesys:file_exists(file_path) then
		return
	end if
	thread_create(routine_id("diag_worker"), {doc_uri, file_path, explicit_cfg, eui_exe}, 1)
end procedure
