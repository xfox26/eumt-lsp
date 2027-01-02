--**
-- `textDocument/completion` provider for Euphoria MT and `.eup` templates.
--
-- Features:
-- - Skips suggestions outside `<% ... %>` / `<%= ... %>` / `<%== ... %>` in `.eup` files.
-- - Handles `ns:` namespace completion (only exported symbols of the matching module).
-- - Merges locals (active routine), current-file symbols, imported symbols, built-ins,
--   keywords, and known namespace prefixes.

namespace prov_comp

include std/text.e
include json_adapter.e
include lexer.e
include parser.e
include builtins_db.e
include eup_virtual.e
include workspace_index.e
include providers/common.e

-- LSP CompletionItemKind constants
constant
	CIK_FUNCTION = 3,
	CIK_VARIABLE = 6,
	CIK_CLASS    = 7,
	CIK_MODULE   = 9,
	CIK_KEYWORD  = 14,
	CIK_ENUM     = 20,
	CIK_CONSTANT = 21

function sym_to_cik(sequence kind)
	if equal(kind, "function") or equal(kind, "procedure") then
		return CIK_FUNCTION
	elsif equal(kind, "type") then
		return CIK_CLASS
	elsif equal(kind, "constant") then
		return CIK_CONSTANT
	elsif equal(kind, "enum") then
		return CIK_ENUM
	end if
	return CIK_VARIABLE
end function

function make_item(sequence lbl, integer kind, sequence detail = "", sequence doc = "")
	object item = ja:obj({
		{"label", lbl},
		{"kind", kind}
	})
	if length(detail) > 0 then
		item = ja:obj_set(item, "detail", detail)
	end if
	if length(doc) > 0 then
		item = ja:obj_set(item, "documentation", ja:obj({
			{"kind", "markdown"},
			{"value", prov_common:format_doc_markdown(doc)}
		}))
	end if
	return item
end function

function starts_with_ci(sequence s, sequence prefix)
	if length(prefix) = 0 then
		return 1
	end if
	if length(s) < length(prefix) then
		return 0
	end if
	return equal(text:lower(s[1 .. length(prefix)]), text:lower(prefix))
end function

-- Extract `{ns_prefix, partial_prefix}` immediately before 0-based cursor `(line0, col0)`.
function completion_context(sequence text, integer line0, integer col0)
	sequence line = prov_common:get_line(text, line0)
	integer n = length(line)
	integer pos = col0
	if pos > n then
		pos = n
	end if
	if pos <= 0 then
		return {"", ""}
	end if

	integer s = pos
	while s >= 1 and prov_common:is_ident_char(line[s]) do
		s -= 1
	end while
	sequence prefix = line[s + 1 .. pos]

	if s >= 2 and line[s] = ':' and prov_common:is_ident_char(line[s - 1]) then
		integer ns_e = s - 1
		integer ns_s = ns_e
		while ns_s > 1 and prov_common:is_ident_char(line[ns_s - 1]) do
			ns_s -= 1
		end while
		return {line[ns_s .. ns_e], prefix}
	end if

	return {"", prefix}
end function

function add_unique_item(sequence items, sequence seen_labels, sequence lbl, integer kind, sequence detail, sequence doc)
	if find(lbl, seen_labels) > 0 then
		return {items, seen_labels}
	end if
	return {
		append(items, make_item(lbl, kind, detail, doc)),
		append(seen_labels, lbl)
	}
end function

--**
-- Build LSP CompletionItem array for `(line0, col0)`.
public function complete(sequence text, sequence parsed_doc, sequence file_path,
	sequence include_dirs, sequence eup_regions, integer line0, integer col0)
	-- In `.eup` templates, do NOT emit Euphoria completions inside raw HTML
	if length(eup_regions) > 0 then
		if not eup:is_in_eup_code(eup_regions, line0, col0) then
			return ja:arr({})
		end if
	end if

	sequence ctx = completion_context(text, line0, col0)
	sequence ns_filter = ctx[1]
	sequence prefix = ctx[2]

	sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
	sequence items = {}
	sequence seen = {}
	sequence tmp = {}

	-- Namespace-qualified completion: `ns:`
	if length(ns_filter) > 0 then
		for i = 1 to length(imports) do
			sequence imp = imports[i]
			sequence mod_ns = imp[1]
			sequence alias = imp[2]
			sequence mod_path = imp[3]
			sequence rec = imp[4]
			if equal(alias, ns_filter) or equal(mod_ns, ns_filter) then
				sequence syms = rec[widx:IDX_SYMBOLS]
				sequence fname = prov_common:basename(mod_path)
				for s = 1 to length(syms) do
					sequence sym = syms[s]
					if prov_common:is_exported(sym) and starts_with_ci(sym[parser:SYM_NAME], prefix) then
						sequence doc = sym[parser:SYM_DOC]
						if length(doc) > 0 then
							doc &= "\n\n*Defined in `" & fname & "`*"
						else
							doc = "*Defined in `" & fname & "`*"
						end if
						tmp = add_unique_item(items, seen, sym[parser:SYM_NAME], sym_to_cik(sym[parser:SYM_KIND]), sym[parser:SYM_SIGNATURE], doc)
						items = tmp[1]
						seen = tmp[2]
					end if
				end for
			end if
		end for
		return ja:arr(items)
	end if

	-- 1. Local variables of the active routine
	sequence active_rt = prov_common:active_routine_at(parsed_doc, line0 + 1)
	if length(active_rt) > 0 then
		sequence locs = parsed_doc[parser:DOC_LOCALS]
		for i = 1 to length(locs) do
			sequence loc = locs[i]
			if equal(loc[parser:LOC_SCOPE], active_rt) and starts_with_ci(loc[parser:LOC_NAME], prefix) then
				sequence detail = loc[parser:LOC_TYPE] & " " & loc[parser:LOC_NAME]
				tmp = add_unique_item(items, seen, loc[parser:LOC_NAME], CIK_VARIABLE, detail, "Local variable in `" & active_rt & "()`")
				items = tmp[1]
				seen = tmp[2]
			end if
		end for
	end if

	-- 2. Current-file symbols
	sequence doc_syms = parsed_doc[parser:DOC_SYMBOLS]
	for i = 1 to length(doc_syms) do
		sequence sym = doc_syms[i]
		if starts_with_ci(sym[parser:SYM_NAME], prefix) then
			tmp = add_unique_item(items, seen, sym[parser:SYM_NAME], sym_to_cik(sym[parser:SYM_KIND]), sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC])
			items = tmp[1]
			seen = tmp[2]
		end if
	end for

	-- 3. Namespace prefixes & exported symbols from imported modules
	for i = 1 to length(imports) do
		sequence imp = imports[i]
		sequence mod_ns = imp[1]
		sequence alias = imp[2]
		sequence mod_path = imp[3]
		sequence rec = imp[4]
		sequence fname = prov_common:basename(mod_path)

		if length(alias) > 0 and starts_with_ci(alias, prefix) then
			tmp = add_unique_item(items, seen, alias, CIK_MODULE, "namespace alias (" & fname & ")", "")
			items = tmp[1]
			seen = tmp[2]
		end if
		if length(mod_ns) > 0 and starts_with_ci(mod_ns, prefix) then
			tmp = add_unique_item(items, seen, mod_ns, CIK_MODULE, "namespace (" & fname & ")", "")
			items = tmp[1]
			seen = tmp[2]
		end if

		sequence syms = rec[widx:IDX_SYMBOLS]
		for s = 1 to length(syms) do
			sequence sym = syms[s]
			if prov_common:is_exported(sym) and starts_with_ci(sym[parser:SYM_NAME], prefix) then
				sequence detail = sym[parser:SYM_SIGNATURE]
				sequence doc = sym[parser:SYM_DOC]
				if length(doc) > 0 then
					doc &= "\n\n*From `" & fname & "`*"
				else
					doc = "*From `" & fname & "`*"
				end if
				tmp = add_unique_item(items, seen, sym[parser:SYM_NAME], sym_to_cik(sym[parser:SYM_KIND]), detail, doc)
				items = tmp[1]
				seen = tmp[2]
			end if
		end for
	end for

	-- 4. Built-ins (4 types + 95 subprograms)
	sequence bis = builtins:all_entries()
	for i = 1 to length(bis) do
		sequence b = bis[i]
		if starts_with_ci(b[builtins:B_NAME], prefix) then
			tmp = add_unique_item(items, seen, b[builtins:B_NAME], sym_to_cik(b[builtins:B_KIND]), b[builtins:B_SIGNATURE], b[builtins:B_DOC])
			items = tmp[1]
			seen = tmp[2]
		end if
	end for

	-- 5. Keywords
	sequence kws = lexer:all_keywords()
	for i = 1 to length(kws) do
		if starts_with_ci(kws[i], prefix) then
			tmp = add_unique_item(items, seen, kws[i], CIK_KEYWORD, "keyword", "")
			items = tmp[1]
			seen = tmp[2]
		end if
	end for

	return ja:arr(items)
end function
