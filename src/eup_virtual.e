--**
-- Virtual Euphoria source extractor for `.eup` (`eu-web`) templates ([ADR-005]).
--
-- Supports the exact 4 tags implemented by `eu-web/include/ext/web/compiler.e`:
-- - `<% code %>` — raw Euphoria code
-- - `<%= expr %>` — HTML-escaped expression
-- - `<%== expr %>` — raw unescaped expression
-- - `<%@ include "relative/path.eup" %>` — static include directive
--
-- Note: `<%--comment%>` is simply a `<% ... %>` tag containing a Euphoria `--` comment.
-- `<%-` and `<%#` are NOT part of `eu-web` and are intentionally not treated as tags.
--
-- Masks all HTML and tag delimiters with spaces `' '` while preserving every `\r` and `\n`
-- and the exact byte length, guaranteeing 1:1 `(line, character)` coordinates with the
-- original `.eup` document.

namespace eup

include std/text.e

public enum
	TAG_CODE = 1,
	TAG_EXPR_ESCAPED = 2,
	TAG_EXPR_RAW = 3,
	TAG_DIRECTIVE = 4

public enum
	REG_KIND = 1,
	REG_START_LINE0,
	REG_START_COL0,
	REG_END_LINE0,
	REG_END_COL0

public enum
	INC_PATH = 1,
	INC_LINE0,
	INC_COL0,
	INC_END_COL0

function parse_include_directive(sequence body, integer base_line0, integer base_col0)
	integer inc_pos = match("include", body)
	if inc_pos = 0 then
		return {}
	end if
	integer q1 = find('"', body, inc_pos + 7)
	if q1 = 0 then
		return {}
	end if
	integer q2 = find('"', body, q1 + 1)
	if q2 = 0 then
		return {}
	end if
	sequence inc_path = body[q1 + 1 .. q2 - 1]
	-- Track newlines before q1 in case directive spans lines
	integer ln = base_line0
	integer col = base_col0
	for k = 1 to q1 do
		if body[k] = '\n' then
			ln += 1
			col = 0
		else
			col += 1
		end if
	end for
	return {inc_path, ln, col, col + length(inc_path)}
end function

--**
-- Transform a `.eup` template into virtual Euphoria source with identical coordinates.
--
-- Returns `{virtual_source, code_regions, include_directives}`:
-- - `virtual_source`: sequence of exact same length as `raw`, with HTML and delimiters replaced by `' '`
-- - `code_regions`: list of `{kind, start_line0, start_col0, end_line0, end_col0}` (0-based LSP coords)
-- - `include_directives`: list of `{path, line0, col0, end_col0}` extracted from `<%@ include "..." %>`
public function extract_virtual(sequence raw)
	integer n = length(raw)
	sequence v = repeat(' ', n)
	-- Preserve all line endings across the entire file first
	for i = 1 to n do
		if raw[i] = '\n' or raw[i] = '\r' then
			v[i] = raw[i]
		end if
	end for

	sequence regions = {}
	sequence includes = {}

	integer i = 1
	integer line0 = 0
	integer col0 = 0

	while i <= n do
		integer open_pos = match("<%", raw, i)
		if open_pos = 0 then
			exit
		end if

		-- Advance (line0, col0) up to open_pos
		while i < open_pos do
			if raw[i] = '\n' then
				line0 += 1
				col0 = 0
			else
				col0 += 1
			end if
			i += 1
		end while

		-- Identify exact tag delimiter
		integer kind = TAG_CODE
		integer delim_len = 2
		if open_pos + 3 <= n and equal(raw[open_pos .. open_pos + 3], "<%==") then
			kind = TAG_EXPR_RAW
			delim_len = 4
		elsif open_pos + 2 <= n and equal(raw[open_pos .. open_pos + 2], "<%=") then
			kind = TAG_EXPR_ESCAPED
			delim_len = 3
		elsif open_pos + 2 <= n and equal(raw[open_pos .. open_pos + 2], "<%@") then
			kind = TAG_DIRECTIVE
			delim_len = 3
		end if

		integer body_start = open_pos + delim_len
		-- Advance position past opening delimiter (delimiters contain no newlines)
		integer start_line0 = line0
		integer start_col0 = col0 + delim_len
		i = body_start
		col0 = start_col0

		integer close_pos = match("%>", raw, body_start)
		integer body_end = n
		integer next_i = n + 1
		if close_pos > 0 then
			body_end = close_pos - 1
			next_i = close_pos + 2
		end if

		-- Advance (line0, col0) across body
		integer end_line0 = start_line0
		integer end_col0 = start_col0
		for k = body_start to body_end do
			if kind != TAG_DIRECTIVE then
				v[k] = raw[k]
			end if
			if raw[k] = '\n' then
				end_line0 += 1
				end_col0 = 0
			else
				end_col0 += 1
			end if
		end for

		if kind = TAG_DIRECTIVE then
			sequence inc = parse_include_directive(raw[body_start .. body_end], start_line0, start_col0)
			if length(inc) > 0 then
				includes = append(includes, inc)
			end if
		else
			regions = append(regions, {kind, start_line0, start_col0, end_line0, end_col0})
		end if

		if close_pos > 0 then
			line0 = end_line0
			col0 = end_col0 + 2
		else
			line0 = end_line0
			col0 = end_col0
		end if
		i = next_i
	end while

	return {v, regions, includes}
end function

--**
-- Return `{1, region_kind}` if 0-based LSP cursor `(line0, col0)` is inside a
-- Euphoria code/expression tag (`<%`, `<%=`, `<%==`), or `{0, 0}` if inside HTML/directive.
public function cursor_region(sequence regions, integer line0, integer col0)
	for i = 1 to length(regions) do
		sequence r = regions[i]
		integer sl = r[REG_START_LINE0]
		integer sc = r[REG_START_COL0]
		integer el = r[REG_END_LINE0]
		integer ec = r[REG_END_COL0]

		integer after_start = (line0 > sl) or (line0 = sl and col0 >= sc)
		integer before_end = (line0 < el) or (line0 = el and col0 <= ec)
		if after_start and before_end then
			return {1, r[REG_KIND]}
		end if
	end for
	return {0, 0}
end function

--**
-- Convenience predicate: return 1 if cursor is inside a Euphoria code region.
public function is_in_eup_code(sequence regions, integer line0, integer col0)
	sequence res = cursor_region(regions, line0, col0)
	return res[1]
end function
