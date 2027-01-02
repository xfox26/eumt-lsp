--**
-- Shared helpers for LSP providers (cursor extraction, scope lookup, include resolution,
-- LSP Range/Location JSON constructors).

namespace prov_common

include std/text.e
include json_adapter.e
include uri.e
include config.e
include parser.e
include workspace_index.e

public function is_ident_char(integer c)
	return (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or (c >= '0' and c <= '9') or c = '_'
end function

--**
-- Extract the 1-based line string for 0-based `line0`. Returns `""` if out of range.
public function get_line(sequence text, integer line0)
	integer cur = 0
	integer start = 1
	integer n = length(text)
	for i = 1 to n do
		if text[i] = '\n' then
			if cur = line0 then
				integer e = i - 1
				if e >= start and text[e] = '\r' then
					e -= 1
				end if
				if e < start then
					return ""
				end if
				return text[start .. e]
			end if
			cur += 1
			start = i + 1
		end if
	end for
	if cur = line0 and start <= n then
		integer e = n
		if text[e] = '\r' then
			e -= 1
		end if
		if e >= start then
			return text[start .. e]
		end if
	end if
	return ""
end function

--**
-- Extract `{namespace_prefix, word, start_col0, end_col0}` at 0-based LSP position `(line0, col0)`.
public function word_at(sequence text, integer line0, integer col0)
	sequence line = get_line(text, line0)
	integer n = length(line)
	if n = 0 then
		return {"", "", col0, col0}
	end if
	integer pos = col0 + 1 -- 1-based
	if pos > n + 1 then
		pos = n + 1
	end if
	if pos > n then
		if n > 0 and is_ident_char(line[n]) then
			pos = n
		else
			return {"", "", col0, col0}
		end if
	elsif not is_ident_char(line[pos]) then
		if pos > 1 and is_ident_char(line[pos - 1]) then
			pos -= 1
		else
			return {"", "", col0, col0}
		end if
	end if

	integer s = pos
	while s > 1 and is_ident_char(line[s - 1]) do
		s -= 1
	end while
	integer e = pos
	while e < n and is_ident_char(line[e + 1]) do
		e += 1
	end while
	sequence word = line[s .. e]

	-- Check optional `ns:` prefix immediately before `s`
	sequence ns = ""
	if s > 2 and line[s - 1] = ':' and is_ident_char(line[s - 2]) then
		integer ns_e = s - 2
		integer ns_s = ns_e
		while ns_s > 1 and is_ident_char(line[ns_s - 1]) do
			ns_s -= 1
		end while
		ns = line[ns_s .. ns_e]
	end if

	return {ns, word, s - 1, e}
end function

--**
-- Convert 1-based line/col/end_col into an LSP Range JSON object (0-based).
public function make_range(integer line1, integer col1, integer end_line1, integer end_col1)
	if line1 < 1 then line1 = 1 end if
	if col1 < 1 then col1 = 1 end if
	if end_line1 < line1 then end_line1 = line1 end if
	if end_col1 < 1 then end_col1 = col1 end if
	return ja:obj({
		{"start", ja:obj({
			{"line", line1 - 1},
			{"character", col1 - 1}
		})},
		{"end", ja:obj({
			{"line", end_line1 - 1},
			{"character", end_col1 - 1}
		})}
	})
end function

public function make_location(sequence file_path, integer line1, integer col1, integer end_line1, integer end_col1)
	return ja:obj({
		{"uri", uri:path_to_uri(file_path, -1)},
		{"range", make_range(line1, col1, end_line1, end_col1)}
	})
end function

--**
-- Return the name of the routine enclosing 1-based `line1`, or `""` at top level.
public function active_routine_at(sequence parsed_doc, integer line1)
	sequence syms = parsed_doc[parser:DOC_SYMBOLS]
	for i = 1 to length(syms) do
		sequence sym = syms[i]
		if find(sym[parser:SYM_KIND], {"procedure", "function", "type"}) > 0 then
			integer start_l = sym[parser:SYM_LINE]
			integer end_l = sym[parser:SYM_END_LINE]
			if line1 >= start_l and (line1 <= end_l or end_l = start_l) then
				return sym[parser:SYM_NAME]
			end if
		end if
	end for
	return ""
end function

--**
-- Return basename of a path (works for both `/` and `\`).
public function basename(sequence p)
	sequence norm = uri:normalize_slashes(p)
	for i = length(norm) to 1 by -1 do
		if norm[i] = '/' then
			return norm[i + 1 .. $]
		end if
	end for
	return norm
end function

constant MD_ALERTS = {
	{"> [!WARNING]",   "> **⚠ Warning:**"},
	{"> [!CAUTION]",   "> **⛔ Caution:**"},
	{"> [!IMPORTANT]", "> **❗ Important:**"},
	{"> [!TIP]",       "> **💡 Tip:**"},
	{"> [!NOTE]",      "> **ℹ Note:**"}
}

--**
-- Normalize GitHub Alert callout headers (`> [!WARNING]`, etc.) into readable
-- Markdown blockquotes for VS Code / Neovim / Zed / Helix hover renderers.
public function format_doc_markdown(sequence md)
	if length(md) = 0 then
		return ""
	end if
	sequence out = ""
	integer start = 1
	integer n = length(md)
	for i = 1 to n + 1 do
		if i > n or md[i] = '\n' then
			sequence ln = ""
			if i > start then
				ln = md[start .. i - 1]
			end if
			sequence trimmed = text:trim_head(ln)
			for a = 1 to length(MD_ALERTS) do
				sequence tag = MD_ALERTS[a][1]
				if length(trimmed) >= length(tag) and equal(trimmed[1 .. length(tag)], tag) then
					sequence rest = trimmed[length(tag) + 1 .. $]
					ln = MD_ALERTS[a][2] & rest
					exit
				end if
			end for
			if length(out) > 0 then
				out &= "\n"
			end if
			out &= ln
			start = i + 1
		end if
	end for
	return out
end function

--**
-- Compute a `docs.euphoriamt.org` URL anchor from a symbol name.
public function docs_anchor(sequence sym_name)
	if equal(sym_name, "?") then
		return "q_print"
	end if
	sequence s = text:lower(sym_name)
	sequence out = ""
	for i = 1 to length(s) do
		integer c = s[i]
		if (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c = '_' then
			out = append(out, c)
		else
			out = append(out, '_')
		end if
	end for
	while length(out) > 0 and out[1] = '_' do
		out = out[2 .. $]
	end while
	while length(out) > 0 and out[$] = '_' do
		out = out[1 .. $ - 1]
	end while
	return out
end function

--**
-- Build a clickable `https://docs.euphoriamt.org/...` URL for a built-in routine or type.
public function docs_url_for_builtin(sequence sym_name)
	sequence anchor = docs_anchor(sym_name)
	if length(anchor) = 0 then
		return ""
	end if
	return "https://docs.euphoriamt.org/builtins.html#" & anchor
end function

--**
-- Build a clickable `https://docs.euphoriamt.org/...` URL for a stdlib or bundle
-- extension file path. Returns `""` for user workspace files.
public function docs_url_for_path(sequence file_path, sequence sym_name)
	if length(file_path) = 0 or length(sym_name) = 0 then
		return ""
	end if
	sequence norm = uri:normalize_slashes(file_path)
	sequence anchor = docs_anchor(sym_name)
	if length(anchor) = 0 then
		return ""
	end if

	-- Standard library: .../include/std/... or .../include/euphoria/...
	integer pos_std = match("/include/std/", norm)
	integer pos_eu = match("/include/euphoria/", norm)
	integer pos_ext = match("/include/ext/", norm)

	if pos_std > 0 then
		sequence rel = norm[pos_std + 9 .. $] -- `std/net/socket.e`
		if length(rel) > 2 and equal(text:lower(rel[$ - 1 .. $]), ".e") then
			rel = rel[1 .. $ - 2]
		end if
		for i = 1 to length(rel) do
			if rel[i] = '/' then
				rel[i] = '_'
			end if
		end for
		return "https://docs.euphoriamt.org/" & rel & ".html#" & anchor
	elsif pos_eu > 0 then
		sequence rel = norm[pos_eu + 9 .. $] -- `euphoria/info.e`
		if length(rel) > 2 and equal(text:lower(rel[$ - 1 .. $]), ".e") then
			rel = rel[1 .. $ - 2]
		end if
		for i = 1 to length(rel) do
			if rel[i] = '/' then
				rel[i] = '_'
			end if
		end for
		return "https://docs.euphoriamt.org/" & rel & ".html#" & anchor
	elsif pos_ext > 0 then
		sequence rel = norm[pos_ext + 13 .. $] -- `<ext>/file.e`
		integer slash = find('/', rel)
		if slash > 1 then
			sequence ext_name = rel[1 .. slash - 1]
			return "https://docs.euphoriamt.org/ext/" & ext_name & "/api.html#" & anchor
		end if
	end if

	return ""
end function

--**
-- Return 1 if symbol visibility is exported outside its own file (`public`, `export`, or `global`).
public function is_exported(sequence sym)
	return find(sym[parser:SYM_VISIBILITY], {"public", "export", "global"}) > 0
end function

--**
-- Resolve all `include` directives of `parsed_doc` (and 1 level of `public include` re-exports!).
-- Returns list of `{ns_name, alias, resolved_path, idx_entry}`.
public function resolve_imports(sequence parsed_doc, sequence from_file, sequence include_dirs)
	sequence out = {}
	sequence seen_keys = {}
	sequence incs = parsed_doc[parser:DOC_INCLUDES]

	for i = 1 to length(incs) do
		sequence inc = incs[i]
		sequence target_path = cfg:resolve_include(inc[parser:INC_PATH], from_file, include_dirs)
		if length(target_path) = 0 then
			continue
		end if
		sequence key = uri:path_key(target_path, -1)
		sequence rec = widx:get_or_load(target_path)
		if length(rec) = 0 then
			continue
		end if
		sequence alias = inc[parser:INC_ALIAS]
		sequence mod_ns = rec[widx:IDX_NAMESPACE]
		out = append(out, {mod_ns, alias, target_path, rec})
		seen_keys = append(seen_keys, key)

		-- Follow 1 level of `public include` re-exports (e.g., `ext/json/json.e` -> `doc.e`, `codec.e`)
		sequence sub_incs = rec[widx:IDX_INCLUDES]
		for j = 1 to length(sub_incs) do
			sequence sinc = sub_incs[j]
			if equal(sinc[parser:INC_VISIBILITY], "public") then
				sequence sub_path = cfg:resolve_include(sinc[parser:INC_PATH], target_path, include_dirs)
				if length(sub_path) > 0 then
					sequence skey = uri:path_key(sub_path, -1)
					if find(skey, seen_keys) = 0 then
						sequence srec = widx:get_or_load(sub_path)
						if length(srec) > 0 then
							-- Inherit parent module alias/namespace so `json:json_decode` resolves!
							out = append(out, {mod_ns, alias, sub_path, srec})
							seen_keys = append(seen_keys, skey)
						end if
					end if
				end if
			end if
		end for
	end for

	return out
end function
