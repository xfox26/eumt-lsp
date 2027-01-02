--**
-- Resilient symbol & AST extractor for Euphoria MT source code.
--
-- Extracts (without crashing on incomplete code while editing):
-- - `namespace <name>`
-- - `include <path> [as <alias>]` (with exact path range for Go-to-Definition)
-- - `procedure`, `function`, `type` (with visibility modifiers, typed/default params,
--   formatted signature, docblock, and closing `end_line`)
-- - `constant` and `enum` declarations (including multi-line comma lists)
-- - Module-level variables and routine-local variables
-- - Preceding docblocks (`--**`, contiguous `--` lines, or `/* ... */`)

namespace parser

include std/text.e
include lexer.e

-- Parsed document fields
public enum
	DOC_NAMESPACE = 1,
	DOC_INCLUDES,
	DOC_SYMBOLS,
	DOC_LOCALS

-- Include entry fields
public enum
	INC_PATH = 1,
	INC_ALIAS,
	INC_LINE,
	INC_COL,
	INC_END_COL,
	INC_VISIBILITY

-- Symbol entry fields
public enum
	SYM_NAME = 1,
	SYM_KIND,        -- "procedure", "function", "type", "constant", "enum", "variable"
	SYM_VISIBILITY,  -- "", "public", "export", "global", "override"
	SYM_SIGNATURE,   -- human-readable signature string
	SYM_PARAMS,      -- list of {type_str, name, default_expr}
	SYM_DOC,         -- markdown docblock string
	SYM_LINE,        -- 1-based declaration line
	SYM_COL,         -- 1-based name column
	SYM_END_COL,     -- 1-based name end column (exclusive)
	SYM_END_LINE     -- 1-based closing line (for routines)

-- Local variable entry fields
public enum
	LOC_NAME = 1,
	LOC_TYPE,
	LOC_SCOPE,       -- owning routine name
	LOC_LINE,
	LOC_COL,
	LOC_END_COL

constant VISIBILITY_MODS = {"public", "export", "global", "override"}
constant BUILTIN_TYPES = {"integer", "atom", "sequence", "object"}

function strip_comment_prefix(sequence txt)
	sequence s = txt
	if length(s) >= 4 and equal(s[1 .. 4], "--**") then
		s = s[5 .. $]
	elsif length(s) >= 2 and equal(s[1 .. 2], "--") then
		s = s[3 .. $]
	elsif length(s) >= 4 and equal(s[1 .. 2], "/*") and equal(s[$ - 1 .. $], "*/") then
		s = s[3 .. $ - 2]
		if length(s) > 0 and s[1] = '*' then
			s = s[2 .. $]
		end if
	end if
	if length(s) > 0 and s[1] = ' ' then
		s = s[2 .. $]
	end if
	return text:trim_tail(s)
end function

function collect_docblock(sequence all_tokens, integer decl_tok_idx)
	if decl_tok_idx <= 1 then
		return ""
	end if
	integer decl_line = all_tokens[decl_tok_idx][lexer:T_LINE]
	sequence lines = {}
	integer expected_line = decl_line - 1
	integer k = decl_tok_idx - 1
	integer skipped_blank = 0
	integer saw_doc_comment = 0
	integer crossed_gap = 0

	while k >= 1 do
		sequence tok = all_tokens[k]
		integer tk = tok[lexer:T_KIND]
		if tk != lexer:TOK_COMMENT and tk != lexer:TOK_DOC_COMMENT then
			exit
		end if
		sequence txt = tok[lexer:T_TEXT]
		-- Hard boundary: stop at section/module divider comments (`--****`)
		if length(txt) >= 6 and equal(txt[1 .. 6], "--****") then
			exit
		end if
		integer tl = tok[lexer:T_LINE]
		if tl < expected_line then
			-- Allow at most 1 blank line immediately above the declaration
			-- (kept only if the comment block above contains a `--**` marker).
			if length(lines) = 0 and tl = expected_line - 1 and not skipped_blank then
				skipped_blank = 1
				crossed_gap = 1
			else
				exit
			end if
		end if
		if tk = lexer:TOK_DOC_COMMENT then
			saw_doc_comment = 1
		end if
		sequence clean = strip_comment_prefix(txt)
		lines = prepend(lines, clean)
		expected_line = tl - 1
		k -= 1
	end while

	-- Do not attach ordinary `--` comments across a blank line
	if crossed_gap and not saw_doc_comment then
		return ""
	end if

	sequence out = ""
	for i = 1 to length(lines) do
		if i > 1 then
			out &= "\n"
		end if
		out &= lines[i]
	end for
	return text:trim(out)
end function

-- Join tokens cleanly into an expression/default value string
function join_tok_texts(sequence toks, integer i1, integer i2)
	sequence out = ""
	for i = i1 to i2 do
		sequence t = toks[i][lexer:T_TEXT]
		if i > i1 then
			sequence prev = toks[i - 1][lexer:T_TEXT]
			if not find(t, {",", ")", "]", "}", ":"}) and not find(prev, {"(", "[", "{", ":"}) then
				out &= " "
			end if
		end if
		out &= t
	end for
	return text:trim(out)
end function

function parse_param_list(sequence toks, integer lp_idx)
	sequence params = {}
	integer n = length(toks)
	integer i = lp_idx + 1
	if i > n then
		return {{}, lp_idx}
	end if
	if equal(toks[i][lexer:T_TEXT], ")") then
		return {{}, i}
	end if

	while i <= n do
		if equal(toks[i][lexer:T_TEXT], ")") then
			exit
		end if

		-- Collect type (may be namespaced: `map:map`) and parameter name
		sequence type_str = ""
		sequence name_str = ""
		sequence def_expr = ""

		if toks[i][lexer:T_KIND] = lexer:TOK_IDENT then
			type_str = toks[i][lexer:T_TEXT]
			i += 1
			if i + 1 <= n and equal(toks[i][lexer:T_TEXT], ":") and toks[i + 1][lexer:T_KIND] = lexer:TOK_IDENT then
				type_str &= ":" & toks[i + 1][lexer:T_TEXT]
				i += 2
			end if
		else
			-- Recover from unexpected token
			i += 1
			continue
		end if

		if i <= n and toks[i][lexer:T_KIND] = lexer:TOK_IDENT then
			name_str = toks[i][lexer:T_TEXT]
			i += 1
		end if

		-- Optional default value `= expr`
		if i <= n and equal(toks[i][lexer:T_TEXT], "=") then
			i += 1
			integer def_start = i
			integer depth = 0
			while i <= n do
				sequence tx = toks[i][lexer:T_TEXT]
				if find(tx, {"(", "[", "{"}) > 0 then
					depth += 1
				elsif find(tx, {")", "]", "}"}) > 0 then
					if depth = 0 then
						exit
					end if
					depth -= 1
				elsif equal(tx, ",") and depth = 0 then
					exit
				end if
				i += 1
			end while
			if i > def_start then
				def_expr = join_tok_texts(toks, def_start, i - 1)
			end if
		end if

		if length(name_str) > 0 then
			params = append(params, {type_str, name_str, def_expr})
		end if

		if i <= n and equal(toks[i][lexer:T_TEXT], ",") then
			i += 1
		elsif i <= n and equal(toks[i][lexer:T_TEXT], ")") then
			exit
		else
			-- Incomplete parameter list while editing; stop cleanly
			exit
		end if
	end while

	return {params, i}
end function

function format_routine_signature(sequence vis, sequence kind, sequence name, sequence params)
	sequence out = ""
	if length(vis) > 0 then
		out &= vis & " "
	end if
	out &= kind & " " & name & "("
	for i = 1 to length(params) do
		if i > 1 then
			out &= ", "
		end if
		sequence p = params[i]
		out &= p[1] & " " & p[2]
		if length(p[3]) > 0 then
			out &= " = " & p[3]
		end if
	end for
	out &= ")"
	return out
end function

-- Skip an initializer expression after `=` up to `,` at depth 0, or end of statement
function skip_initializer(sequence toks, integer start_idx)
	integer n = length(toks)
	integer i = start_idx
	integer depth = 0
	integer last_line = toks[start_idx - 1][lexer:T_LINE]

	while i <= n do
		sequence tok = toks[i]
		sequence tx = tok[lexer:T_TEXT]
		if depth = 0 then
			if equal(tx, ",") or equal(tx, "$") then
				return i
			end if
			-- New statement on a new line after a non-continuation token
			if tok[lexer:T_LINE] > last_line and i > start_idx then
				sequence prev = toks[i - 1][lexer:T_TEXT]
				if not find(prev, {"=", "+", "-", "*", "/", "&", "(", "[", "{", ",", "and", "or", "xor", "not"}) then
					return i
				end if
			end if
		end if
		if find(tx, {"(", "[", "{"}) > 0 then
			depth += 1
		elsif find(tx, {")", "]", "}"}) > 0 then
			if depth > 0 then
				depth -= 1
			end if
		end if
		last_line = tok[lexer:T_LINE]
		i += 1
	end while
	return i
end function

-- Map code-only token index back to all_tokens index for docblock lookup
function build_code_tokens(sequence all_tokens)
	sequence code = {}
	sequence map_idx = {}
	for i = 1 to length(all_tokens) do
		integer tk = all_tokens[i][lexer:T_KIND]
		if tk != lexer:TOK_COMMENT and tk != lexer:TOK_DOC_COMMENT then
			code = append(code, all_tokens[i])
			map_idx = append(map_idx, i)
		end if
	end for
	return {code, map_idx}
end function

function is_type_name(sequence toks, integer idx)
	sequence tx = toks[idx][lexer:T_TEXT]
	if toks[idx][lexer:T_KIND] != lexer:TOK_IDENT then
		return 0
	end if
	if find(tx, BUILTIN_TYPES) > 0 then
		return 1
	end if
	return 0
end function

--**
-- Parse Euphoria MT source text into `{namespace, includes, symbols, locals}`.
public function parse_source(sequence src)
	sequence all_tokens = lexer:tokenize(src, 1)
	sequence split = build_code_tokens(all_tokens)
	sequence toks = split[1]
	sequence all_map = split[2]

	sequence ns_name = ""
	sequence includes = {}
	sequence symbols = {}
	sequence locals = {}

	integer n = length(toks)
	integer i = 1
	integer in_routine = 0
	sequence active_routine = ""
	sequence active_routine_kind = ""
	integer active_routine_sym_idx = 0

	while i <= n do
		sequence tok = toks[i]
		sequence tx = tok[lexer:T_TEXT]
		integer decl_start_idx = i
		sequence vis = ""

		-- Optional visibility modifier (`public`, `export`, `global`, `override`)
		if tok[lexer:T_KIND] = lexer:TOK_KEYWORD and find(tx, VISIBILITY_MODS) > 0 then
			vis = tx
			if i < n then
				i += 1
				tok = toks[i]
				tx = tok[lexer:T_TEXT]
			else
				exit
			end if
		end if

		-- `namespace <name>`
		if equal(tx, "namespace") and length(vis) = 0 and i < n and toks[i + 1][lexer:T_KIND] = lexer:TOK_IDENT then
			ns_name = toks[i + 1][lexer:T_TEXT]
			i += 2
			continue
		end if

		-- `include <path> [as <alias>]`
		if equal(tx, "include") and i < n then
			sequence path_tok = toks[i + 1]
			sequence inc_path = path_tok[lexer:T_TEXT]
			integer pcol = path_tok[lexer:T_COL]
			integer pend = path_tok[lexer:T_END_COL]
			-- Unquote `"foo/bar.e"` while adjusting columns to inner path
			if length(inc_path) >= 2 and inc_path[1] = '"' and inc_path[$] = '"' then
				inc_path = inc_path[2 .. $ - 1]
				pcol += 1
				pend -= 1
			end if
			integer j = i + 2
			-- Unquoted include path like `std/try.e` gets split by `/` and `.` in lexer!
			if path_tok[lexer:T_KIND] != lexer:TOK_STRING then
				while j <= n do
					sequence nt = toks[j]
					if nt[lexer:T_LINE] != path_tok[lexer:T_LINE] then
						exit
					end if
					if equal(nt[lexer:T_TEXT], "as") then
						exit
					end if
					-- Stop if separated by whitespace
					if nt[lexer:T_COL] > pend then
						exit
					end if
					inc_path &= nt[lexer:T_TEXT]
					pend = nt[lexer:T_END_COL]
					j += 1
				end while
			end if
			sequence alias = ""
			if j + 1 <= n and equal(toks[j][lexer:T_TEXT], "as") and toks[j + 1][lexer:T_KIND] = lexer:TOK_IDENT then
				alias = toks[j + 1][lexer:T_TEXT]
				j += 2
			end if
			includes = append(includes, {inc_path, alias, path_tok[lexer:T_LINE], pcol, pend, vis})
			i = j
			continue
		end if

		-- Closing `end procedure` / `end function` / `end type`
		if equal(tx, "end") and i < n and in_routine then
			sequence next_tx = toks[i + 1][lexer:T_TEXT]
			if equal(next_tx, active_routine_kind) then
				if active_routine_sym_idx >= 1 and active_routine_sym_idx <= length(symbols) then
					symbols[active_routine_sym_idx][SYM_END_LINE] = toks[i + 1][lexer:T_LINE]
				end if
				in_routine = 0
				active_routine = ""
				active_routine_kind = ""
				active_routine_sym_idx = 0
				i += 2
				continue
			end if
		end if

		-- Routine declaration: `procedure` / `function` / `type`
		if find(tx, {"procedure", "function", "type"}) > 0 and i < n and toks[i + 1][lexer:T_KIND] = lexer:TOK_IDENT then
			-- Distinguish `type foo(` declaration from `type` keyword elsewhere
			sequence rkind = tx
			sequence name_tok = toks[i + 1]
			sequence rname = name_tok[lexer:T_TEXT]
			sequence params = {}
			integer next_i = i + 2
			if next_i <= n and equal(toks[next_i][lexer:T_TEXT], "(") then
				sequence pres = parse_param_list(toks, next_i)
				params = pres[1]
				next_i = pres[2] + 1
			end if
			sequence doc = collect_docblock(all_tokens, all_map[decl_start_idx])
			sequence sig = format_routine_signature(vis, rkind, rname, params)
			symbols = append(symbols, {
				rname, rkind, vis, sig, params, doc,
				name_tok[lexer:T_LINE], name_tok[lexer:T_COL], name_tok[lexer:T_END_COL],
				name_tok[lexer:T_LINE]
			})
			in_routine = 1
			active_routine = rname
			active_routine_kind = rkind
			active_routine_sym_idx = length(symbols)
			-- Register parameters as locals in the active routine scope
			for p = 1 to length(params) do
				locals = append(locals, {params[p][2], params[p][1], rname, name_tok[lexer:T_LINE], name_tok[lexer:T_COL], name_tok[lexer:T_END_COL]})
			end for
			i = next_i
			continue
		end if

		-- `constant` declaration list
		if equal(tx, "constant") then
			sequence base_doc = collect_docblock(all_tokens, all_map[decl_start_idx])
			integer j = i + 1
			while j <= n do
				if toks[j][lexer:T_KIND] != lexer:TOK_IDENT then
					exit
				end if
				sequence cname_tok = toks[j]
				sequence cname = cname_tok[lexer:T_TEXT]
				sequence cdoc = base_doc
				sequence item_doc = collect_docblock(all_tokens, all_map[j])
				if length(item_doc) > 0 then
					cdoc = item_doc
				end if
				sequence sig = ""
				if length(vis) > 0 then
					sig &= vis & " "
				end if
				sig &= "constant " & cname
				j += 1
				if j <= n and equal(toks[j][lexer:T_TEXT], "=") then
					integer val_start = j + 1
					j = skip_initializer(toks, val_start)
					if j > val_start then
						sequence val_txt = join_tok_texts(toks, val_start, j - 1)
						if length(val_txt) <= 40 then
							sig &= " = " & val_txt
						end if
					end if
				end if
				symbols = append(symbols, {
					cname, "constant", vis, sig, {}, cdoc,
					cname_tok[lexer:T_LINE], cname_tok[lexer:T_COL], cname_tok[lexer:T_END_COL],
					cname_tok[lexer:T_LINE]
				})
				if j <= n and equal(toks[j][lexer:T_TEXT], ",") then
					j += 1
					if j <= n and equal(toks[j][lexer:T_TEXT], "$") then
						j += 1
						exit
					end if
				else
					exit
				end if
			end while
			i = j
			continue
		end if

		-- `enum [by ...] ...` declaration list
		if equal(tx, "enum") then
			sequence base_doc = collect_docblock(all_tokens, all_map[decl_start_idx])
			integer j = i + 1
			-- Optional `by <step>` (e.g. `enum by *2 A, B, C`)
			if j <= n and equal(toks[j][lexer:T_TEXT], "by") then
				j += 1
				if j <= n and find(toks[j][lexer:T_TEXT], {"*", "+", "-", "/"}) > 0 then
					j += 1
				end if
				if j <= n then
					j += 1
				end if
			end if
			while j <= n do
				if toks[j][lexer:T_KIND] != lexer:TOK_IDENT then
					exit
				end if
				sequence ename_tok = toks[j]
				sequence ename = ename_tok[lexer:T_TEXT]
				sequence edoc = base_doc
				sequence item_doc = collect_docblock(all_tokens, all_map[j])
				if length(item_doc) > 0 then
					edoc = item_doc
				end if
				sequence sig = ""
				if length(vis) > 0 then
					sig &= vis & " "
				end if
				sig &= "enum " & ename
				j += 1
				if j <= n and equal(toks[j][lexer:T_TEXT], "=") then
					integer val_start = j + 1
					j = skip_initializer(toks, val_start)
					if j > val_start then
						sequence val_txt = join_tok_texts(toks, val_start, j - 1)
						if length(val_txt) <= 40 then
							sig &= " = " & val_txt
						end if
					end if
				end if
				symbols = append(symbols, {
					ename, "enum", vis, sig, {}, edoc,
					ename_tok[lexer:T_LINE], ename_tok[lexer:T_COL], ename_tok[lexer:T_END_COL],
					ename_tok[lexer:T_LINE]
				})
				if j <= n and equal(toks[j][lexer:T_TEXT], ",") then
					j += 1
					if j <= n and equal(toks[j][lexer:T_TEXT], "$") then
						j += 1
						exit
					end if
				else
					exit
				end if
			end while
			i = j
			continue
		end if

		-- Variable declarations (`integer x = 1`, `map:map cfg = ...`)
		-- Trigger at start of a line (or right after a visibility modifier).
		-- Note: Euphoria only short-circuits `and`/`or` inside `if`/`elsif`/`while`, not assignments.
		integer at_stmt_start = 0
		if length(vis) > 0 or i = 1 then
			at_stmt_start = 1
		elsif toks[i][lexer:T_LINE] > toks[i - 1][lexer:T_LINE] then
			at_stmt_start = 1
		end if
		if at_stmt_start and toks[i][lexer:T_KIND] = lexer:TOK_IDENT then
			integer is_typed_decl = is_type_name(toks, i)
			sequence type_str = tx
			integer var_idx = i + 1

			-- Namespaced custom type at line start: `map:map cfg = ...`
			if (not is_typed_decl) and i + 3 <= n and equal(toks[i + 1][lexer:T_TEXT], ":") and
				toks[i + 2][lexer:T_KIND] = lexer:TOK_IDENT and toks[i + 3][lexer:T_KIND] = lexer:TOK_IDENT then
				if toks[i + 3][lexer:T_LINE] = toks[i][lexer:T_LINE] then
					type_str = tx & ":" & toks[i + 2][lexer:T_TEXT]
					var_idx = i + 3
					is_typed_decl = 1
				end if
			end if

			if is_typed_decl and var_idx <= n and toks[var_idx][lexer:T_KIND] = lexer:TOK_IDENT and
				toks[var_idx][lexer:T_LINE] = toks[i][lexer:T_LINE] then
				sequence vdoc = collect_docblock(all_tokens, all_map[decl_start_idx])
				integer j = var_idx
				while j <= n do
					if toks[j][lexer:T_KIND] != lexer:TOK_IDENT then
						exit
					end if
					sequence vname_tok = toks[j]
					sequence vname = vname_tok[lexer:T_TEXT]
					if in_routine then
						locals = append(locals, {
							vname, type_str, active_routine,
							vname_tok[lexer:T_LINE], vname_tok[lexer:T_COL], vname_tok[lexer:T_END_COL]
						})
					else
						sequence sig = ""
						if length(vis) > 0 then
							sig &= vis & " "
						end if
						sig &= type_str & " " & vname
						symbols = append(symbols, {
							vname, "variable", vis, sig, {}, vdoc,
							vname_tok[lexer:T_LINE], vname_tok[lexer:T_COL], vname_tok[lexer:T_END_COL],
							vname_tok[lexer:T_LINE]
						})
					end if
					j += 1
					if j <= n and equal(toks[j][lexer:T_TEXT], "=") then
						j = skip_initializer(toks, j + 1)
					end if
					if j <= n and equal(toks[j][lexer:T_TEXT], ",") then
						j += 1
					else
						exit
					end if
				end while
				i = j
				continue
			end if
		end if

		i += 1
	end while

	return {ns_name, includes, symbols, locals}
end function
