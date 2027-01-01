--**
-- `eu.cfg`, `EUINC`, and include directory resolver for Euphoria MT / OpenEuphoria 4.2.
--
-- Precedence order:
-- 1. Directory containing the current file (checked implicitly first by `resolve_include`)
-- 2. `eu.cfg` in the current file's directory
-- 3. `eu.cfg` in the workspace root (and optional explicit `--cfg` path)
-- 4. `EUINC` environment variable (`;` on Windows, `:` on Linux/Unix)
-- 5. `eu.cfg` / `include/` inferred from the Euphoria installation directory

namespace cfg

include std/io.e
include std/text.e
include std/filesys.e
include std/os.e
include uri.e

function is_win(integer force_windows)
	if force_windows >= 0 then
		return force_windows != 0
	end if
	ifdef WINDOWS then
		return 1
	elsedef
		return 0
	end ifdef
end function

function section_matches(sequence section_name, integer force_windows)
	sequence s = text:lower(text:trim(section_name))
	if length(s) = 0 or equal(s, "all") or equal(s, "interpret") then
		return 1
	end if
	integer win = is_win(force_windows)
	if equal(s, "windows") or equal(s, "win") then
		return win
	elsif equal(s, "unix") or equal(s, "linux") or equal(s, "posix") then
		return not win
	elsif equal(s, "translate") or equal(s, "bind") then
		return 0
	end if
	return 0
end function

function strip_quotes(sequence s)
	s = text:trim(s)
	if length(s) >= 2 and s[1] = '"' and s[$] = '"' then
		return s[2 .. $ - 1]
	elsif length(s) >= 2 and s[1] = '\'' and s[$] = '\'' then
		return s[2 .. $ - 1]
	end if
	return s
end function

function strip_comment(sequence line)
	integer in_dq = 0
	integer in_sq = 0
	for i = 1 to length(line) do
		integer c = line[i]
		if c = '"' and not in_sq then
			in_dq = not in_dq
		elsif c = '\'' and not in_dq then
			in_sq = not in_sq
		elsif (not in_dq) and (not in_sq) then
			if c = '-' and i < length(line) and line[i + 1] = '-' then
				return line[1 .. i - 1]
			end if
		end if
	end for
	return line
end function

function is_absolute_path(sequence p, integer force_windows)
	if length(p) = 0 then
		return 0
	end if
	if uri:is_windows_drive_path(p) then
		return 1
	end if
	if p[1] = '/' then
		return 1
	end if
	if is_win(force_windows) and length(p) >= 2 and p[1] = '\\' and p[2] = '\\' then
		return 1
	end if
	return 0
end function

function join_path(sequence base, sequence rel, integer force_windows)
	if length(base) = 0 then
		return uri:to_native_path(rel, force_windows)
	end if
	sequence b = uri:normalize_slashes(base)
	sequence r = uri:normalize_slashes(rel)
	while length(b) > 1 and b[$] = '/' do
		b = b[1 .. $ - 1]
	end while
	if equal(r, ".") then
		return uri:to_native_path(b, force_windows)
	end if
	if length(r) >= 2 and equal(r[1 .. 2], "./") then
		r = r[3 .. $]
	end if
	return uri:to_native_path(b & "/" & r, force_windows)
end function

function get_parent_dir(sequence file_path)
	sequence norm = uri:normalize_slashes(file_path)
	for i = length(norm) to 1 by -1 do
		if norm[i] = '/' then
			if i = 1 then
				return "/"
			end if
			return norm[1 .. i - 1]
		end if
	end for
	return ""
end function

function add_unique_dir(sequence dirs, sequence candidate, integer force_windows)
	sequence clean = uri:to_native_path(text:trim(candidate), force_windows)
	if length(clean) = 0 then
		return dirs
	end if
	sequence key = uri:path_key(clean, force_windows)
	for i = 1 to length(dirs) do
		if equal(uri:path_key(dirs[i], force_windows), key) then
			return dirs
		end if
	end for
	return append(dirs, clean)
end function

--**
-- Parse `eu.cfg` text content and extract active `-i` include directories.
-- Relative paths are resolved against `base_dir`.
-- `force_windows`: `-1` auto, `1` Windows sections, `0` Unix/Linux sections.
public function parse_eu_cfg_text(sequence content, sequence base_dir = "", integer force_windows = -1)
	sequence dirs = {}
	integer active = 1
	integer start = 1
	integer n = length(content)

	for i = 1 to n + 1 do
		if i > n or content[i] = '\n' then
			sequence line = ""
			if i > start then
				line = content[start .. i - 1]
			end if
			if length(line) > 0 and line[$] = '\r' then
				line = line[1 .. $ - 1]
			end if
			start = i + 1

			line = text:trim(strip_comment(line))
			if length(line) = 0 then
				continue
			end if

			-- Section header [all], [interpret], [windows], [unix], [linux], [translate], ...
			if line[1] = '[' and line[$] = ']' then
				active = section_matches(line[2 .. $ - 1], force_windows)
				continue
			end if

			if not active then
				continue
			end if

			sequence dir_val = ""
			if length(line) >= 3 and (equal(line[1 .. 3], "-i ") or equal(line[1 .. 3], "-I ") or
				equal(line[1 .. 3], "-i\t") or equal(line[1 .. 3], "-I\t") or
				equal(line[1 .. 3], "-i=") or equal(line[1 .. 3], "-I=")) then
				dir_val = strip_quotes(line[4 .. $])
			end if

			if length(dir_val) > 0 then
				if not is_absolute_path(dir_val, force_windows) and length(base_dir) > 0 then
					dir_val = join_path(base_dir, dir_val, force_windows)
				else
					dir_val = uri:to_native_path(dir_val, force_windows)
				end if
				dirs = add_unique_dir(dirs, dir_val, force_windows)
			end if
		end if
	end for

	return dirs
end function

--**
-- Parse an `eu.cfg` file on disk. Returns `{}` if missing or unreadable.
public function parse_eu_cfg_file(sequence cfg_path, integer force_windows = -1)
	integer fn = open(cfg_path, "r")
	if fn < 0 then
		return {}
	end if
	sequence content = ""
	object line = gets(fn)
	while sequence(line) do
		content &= line
		line = gets(fn)
	end while
	close(fn)
	return parse_eu_cfg_text(content, get_parent_dir(cfg_path), force_windows)
end function

--**
-- Split `EUINC` value into include directories (`;` on Windows, `:` on POSIX).
public function parse_euinc(sequence env_val, integer force_windows = -1)
	if length(env_val) = 0 then
		return {}
	end if
	integer sep = ':'
	if is_win(force_windows) then
		sep = ';'
	end if
	sequence dirs = {}
	integer start = 1
	integer n = length(env_val)
	for i = 1 to n + 1 do
		if i > n or env_val[i] = sep then
			if i > start then
				sequence part = strip_quotes(env_val[start .. i - 1])
				if length(part) > 0 then
					dirs = add_unique_dir(dirs, part, force_windows)
				end if
			end if
			start = i + 1
		end if
	end for
	return dirs
end function

--**
-- Collect include directories using Euphoria's standard precedence order.
public function collect_include_dirs(sequence file_dir = "", sequence workspace_root = "",
	sequence explicit_cfg = "", sequence eui_dir = "")
	sequence dirs = {}

	if length(file_dir) > 0 then
		sequence d = parse_eu_cfg_file(join_path(file_dir, "eu.cfg", -1))
		for i = 1 to length(d) do
			dirs = add_unique_dir(dirs, d[i], -1)
		end for
	end if

	if length(explicit_cfg) > 0 then
		sequence d = parse_eu_cfg_file(explicit_cfg)
		for i = 1 to length(d) do
			dirs = add_unique_dir(dirs, d[i], -1)
		end for
	end if

	if length(workspace_root) > 0 and not equal(uri:path_key(workspace_root), uri:path_key(file_dir)) then
		sequence d = parse_eu_cfg_file(join_path(workspace_root, "eu.cfg", -1))
		for i = 1 to length(d) do
			dirs = add_unique_dir(dirs, d[i], -1)
		end for
	end if

	object euinc = getenv("EUINC")
	if sequence(euinc) then
		sequence d = parse_euinc(euinc, -1)
		for i = 1 to length(d) do
			dirs = add_unique_dir(dirs, d[i], -1)
		end for
	end if

	-- Infer install `include/` from eui binary directory ([INS-005]: zero-config bundle)
	if length(eui_dir) > 0 then
		sequence parent = get_parent_dir(eui_dir)
		if length(parent) > 0 then
			sequence d = parse_eu_cfg_file(join_path(eui_dir, "eu.cfg", -1))
			for i = 1 to length(d) do
				dirs = add_unique_dir(dirs, d[i], -1)
			end for
			sequence inc_dir = join_path(parent, "include", -1)
			if filesys:file_exists(inc_dir) then
				dirs = add_unique_dir(dirs, inc_dir, -1)
			end if
		end if
	end if

	-- Also include runtime include_paths() reported by eui itself
	sequence rt_paths = include_paths(0)
	for i = 1 to length(rt_paths) do
		if length(rt_paths[i]) > 0 then
			dirs = add_unique_dir(dirs, rt_paths[i], -1)
		end if
	end for

	return dirs
end function

--**
-- Resolve an `include` target relative to `from_file` and the configured `include_dirs`.
-- Returns the resolved path if found, or `""` otherwise.
public function resolve_include(sequence inc_name, sequence from_file, sequence include_dirs)
	sequence clean = strip_quotes(inc_name)
	if length(clean) = 0 then
		return ""
	end if
	if is_absolute_path(clean, -1) then
		sequence native_abs = uri:to_native_path(clean, -1)
		if filesys:file_exists(native_abs) then
			return native_abs
		end if
		return ""
	end if

	sequence from_dir = get_parent_dir(from_file)
	if length(from_dir) > 0 then
		sequence cand = join_path(from_dir, clean, -1)
		if filesys:file_exists(cand) then
			return cand
		end if
	end if

	for i = 1 to length(include_dirs) do
		sequence cand = join_path(include_dirs[i], clean, -1)
		if filesys:file_exists(cand) then
			return cand
		end if
	end for

	return ""
end function
