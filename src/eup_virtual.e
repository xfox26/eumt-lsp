--**
-- Virtual Euphoria source extractor for `.eup` (`eu-web`) templates ([ADR-005], [UP-IMP-003]).
--
-- Reuses `ext/web/compiler.e:web_tokenize_eup()` as the single source of truth for
-- the 4 real `eu-web` tags (`<%`, `<%=`, `<%==`, `<%@ include "..." %>`), including
-- accurate handling of `%>` inside Euphoria strings/comments inside tags.
--
-- Masks all HTML and tag delimiters with spaces `' '` while preserving every `\r` and `\n`
-- and the exact byte length, guaranteeing 1:1 `(line, character)` coordinates with the
-- original `.eup` document.

namespace eup

include ext/web/compiler.e as wc

public enum
	TAG_CODE = wc:EUP_TAG_CODE,
	TAG_EXPR_ESCAPED = wc:EUP_TAG_EXPR_ESCAPED,
	TAG_EXPR_RAW = wc:EUP_TAG_EXPR_RAW,
	TAG_DIRECTIVE = wc:EUP_TAG_DIRECTIVE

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

function offset_to_line_col0(sequence raw, integer pos)
	integer ln0 = 0
	integer col0 = 0
	integer lim = pos - 1
	if lim > length(raw) then
		lim = length(raw)
	end if
	for k = 1 to lim do
		if raw[k] = '\n' then
			ln0 += 1
			col0 = 0
		elsif raw[k] != '\r' then
			col0 += 1
		end if
	end for
	return {ln0, col0}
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
	for i = 1 to n do
		if raw[i] = '\n' or raw[i] = '\r' then
			v[i] = raw[i]
		end if
	end for

	sequence tok_res = wc:web_tokenize_eup(raw, "<memory>")
	sequence tokens = tok_res[2]

	sequence regions = {}
	sequence includes = {}

	for i = 1 to length(tokens) do
		sequence tok = tokens[i]
		integer kind = tok[wc:EUP_TOK_KIND]
		integer body_start = tok[wc:EUP_TOK_BODY_START]
		integer body_end = tok[wc:EUP_TOK_BODY_END]

		-- Upstream returns 1-based line/col; convert to 0-based LSP coordinates
		integer start_line0 = tok[wc:EUP_TOK_START_LINE] - 1
		integer start_col0 = tok[wc:EUP_TOK_START_COL] - 1
		integer end_line0 = tok[wc:EUP_TOK_END_LINE] - 1
		integer end_col0 = tok[wc:EUP_TOK_END_COL] - 1

		if kind = wc:EUP_TAG_DIRECTIVE then
			sequence extra = tok[wc:EUP_TOK_EXTRA]
			-- EUP_TOK_EXTRA for directive: {ok, path_or_err, path_start, path_end}
			if length(extra) >= 4 and extra[1] = 1 then
				sequence inc_path = extra[2]
				sequence lc0 = offset_to_line_col0(raw, extra[3])
				includes = append(includes, {inc_path, lc0[1], lc0[2], lc0[2] + length(inc_path)})
			end if
		else
			if body_start >= 1 and body_end >= body_start and body_end <= n then
				v[body_start .. body_end] = raw[body_start .. body_end]
			end if
			regions = append(regions, {kind, start_line0, start_col0, end_line0, end_col0})
		end if
	end for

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
