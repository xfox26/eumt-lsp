--**
-- Navigation providers: `textDocument/definition`, `textDocument/references`,
-- and `textDocument/documentSymbol`.

namespace prov_nav

include json_adapter.e
include uri.e
include config.e
include eup_virtual.e
include parser.e
include workspace_index.e
include providers/common.e

-- LSP SymbolKind constants
constant
	SK_VARIABLE = 13,
	SK_CONSTANT = 14,
	SK_ENUM     = 10,
	SK_FUNCTION = 12,
	SK_CLASS    = 5

function sym_to_sk(sequence kind)
	if equal(kind, "function") or equal(kind, "procedure") then
		return SK_FUNCTION
	elsif equal(kind, "type") then
		return SK_CLASS
	elsif equal(kind, "constant") then
		return SK_CONSTANT
	elsif equal(kind, "enum") then
		return SK_ENUM
	end if
	return SK_VARIABLE
end function

--**
-- `textDocument/definition`: jump to declaration, `include` file, or `.eup` `<%@ include %>`.
public function definition(sequence text, sequence parsed_doc, sequence file_path,
	sequence include_dirs, sequence eup_regions, sequence eup_includes, integer line0, integer col0)
	integer line1 = line0 + 1
	integer col1 = col0 + 1

	-- 1. Check `.eup` `<%@ include "rel/path.eup" %>` directive first
	for i = 1 to length(eup_includes) do
		sequence ei = eup_includes[i]
		if line0 = ei[eup:INC_LINE0] and col0 >= ei[eup:INC_COL0] and col0 <= ei[eup:INC_END_COL0] then
			sequence target = cfg:resolve_include(ei[eup:INC_PATH], file_path, include_dirs)
			if length(target) > 0 then
				return prov_common:make_location(target, 1, 1, 1, 1)
			end if
			return ja:J_NULL
		end if
	end for

	-- 2. Check Euphoria `include <path>` directive
	sequence incs = parsed_doc[parser:DOC_INCLUDES]
	for i = 1 to length(incs) do
		sequence inc = incs[i]
		if line1 = inc[parser:INC_LINE] and col1 >= inc[parser:INC_COL] and col1 <= inc[parser:INC_END_COL] then
			sequence target = cfg:resolve_include(inc[parser:INC_PATH], file_path, include_dirs)
			if length(target) > 0 then
				return prov_common:make_location(target, 1, 1, 1, 1)
			end if
			return ja:J_NULL
		end if
	end for

	-- Respect `.eup` code regions for symbol navigation
	if length(eup_regions) > 0 then
		if not eup:is_in_eup_code(eup_regions, line0, col0) then
			return ja:J_NULL
		end if
	end if

	sequence w = prov_common:word_at(text, line0, col0)
	sequence ns = w[1]
	sequence name = w[2]
	if length(name) = 0 then
		return ja:J_NULL
	end if

	-- 3. Namespace-qualified symbol (`ns:sym`)
	if length(ns) > 0 then
		sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
		for i = 1 to length(imports) do
			sequence imp = imports[i]
			if equal(imp[2], ns) or equal(imp[1], ns) then
				sequence syms = imp[4][widx:IDX_SYMBOLS]
				for s = 1 to length(syms) do
					sequence sym = syms[s]
					if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], name) then
						return prov_common:make_location(imp[3], sym[parser:SYM_LINE], sym[parser:SYM_COL], sym[parser:SYM_LINE], sym[parser:SYM_END_COL])
					end if
				end for
			end if
		end for
		return ja:J_NULL
	end if

	-- 4. Local variable / parameter in active routine
	sequence active_rt = prov_common:active_routine_at(parsed_doc, line1)
	if length(active_rt) > 0 then
		sequence locs = parsed_doc[parser:DOC_LOCALS]
		for i = 1 to length(locs) do
			sequence loc = locs[i]
			if equal(loc[parser:LOC_SCOPE], active_rt) and equal(loc[parser:LOC_NAME], name) then
				return prov_common:make_location(file_path, loc[parser:LOC_LINE], loc[parser:LOC_COL], loc[parser:LOC_LINE], loc[parser:LOC_END_COL])
			end if
		end for
	end if

	-- 5. Current-file symbol
	sequence doc_syms = parsed_doc[parser:DOC_SYMBOLS]
	for i = 1 to length(doc_syms) do
		sequence sym = doc_syms[i]
		if equal(sym[parser:SYM_NAME], name) then
			return prov_common:make_location(file_path, sym[parser:SYM_LINE], sym[parser:SYM_COL], sym[parser:SYM_LINE], sym[parser:SYM_END_COL])
		end if
	end for

	-- 6. Imported exported symbols
	sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
	for i = 1 to length(imports) do
		sequence imp = imports[i]
		sequence syms = imp[4][widx:IDX_SYMBOLS]
		for s = 1 to length(syms) do
			sequence sym = syms[s]
			if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], name) then
				return prov_common:make_location(imp[3], sym[parser:SYM_LINE], sym[parser:SYM_COL], sym[parser:SYM_LINE], sym[parser:SYM_END_COL])
			end if
		end for
	end for

	return ja:J_NULL
end function

--**
-- `textDocument/documentSymbol`: populate VS Code Outline panel.
public function document_symbols(sequence parsed_doc)
	sequence syms = parsed_doc[parser:DOC_SYMBOLS]
	sequence out = {}
	for i = 1 to length(syms) do
		sequence sym = syms[i]
		integer end_l = sym[parser:SYM_END_LINE]
		if end_l < sym[parser:SYM_LINE] then
			end_l = sym[parser:SYM_LINE]
		end if
		out = append(out, ja:obj({
			{"name", sym[parser:SYM_NAME]},
			{"detail", sym[parser:SYM_SIGNATURE]},
			{"kind", sym_to_sk(sym[parser:SYM_KIND])},
			{"range", prov_common:make_range(sym[parser:SYM_LINE], 1, end_l, sym[parser:SYM_END_COL])},
			{"selectionRange", prov_common:make_range(sym[parser:SYM_LINE], sym[parser:SYM_COL], sym[parser:SYM_LINE], sym[parser:SYM_END_COL])}
		}))
	end for
	return ja:arr(out)
end function

-- Find all whole-word identifier occurrences in `text` (skips inside line comments naively if needed).
function find_word_locations(sequence file_path, sequence text, sequence target)
	sequence locs = {}
	integer tlen = length(target)
	integer n = length(text)
	integer line1 = 1
	integer col1 = 1
	integer i = 1

	while i <= n do
		integer c = text[i]
		if c = '\n' then
			line1 += 1
			col1 = 1
			i += 1
			continue
		end if
		-- Skip `--` line comment
		if c = '-' and i < n and text[i + 1] = '-' then
			while i <= n and text[i] != '\n' do
				i += 1
			end while
			continue
		end if
		if i + tlen - 1 <= n and equal(text[i .. i + tlen - 1], target) then
			integer before_ok = 1
			if i > 1 and prov_common:is_ident_char(text[i - 1]) then
				before_ok = 0
			end if
			integer after_ok = 1
			if i + tlen <= n and prov_common:is_ident_char(text[i + tlen]) then
				after_ok = 0
			end if
			if before_ok and after_ok then
				locs = append(locs, prov_common:make_location(file_path, line1, col1, line1, col1 + tlen))
				i += tlen
				col1 += tlen
				continue
			end if
		end if
		i += 1
		col1 += 1
	end while
	return locs
end function

--**
-- `textDocument/references`: locate occurrences of symbol under cursor across `open_docs`
-- (each element is `{uri, file_path, lang_id, text, parsed, eup_meta}`).
public function references(sequence text, sequence file_path, sequence open_docs,
	sequence eup_regions, integer line0, integer col0)
	if length(eup_regions) > 0 then
		if not eup:is_in_eup_code(eup_regions, line0, col0) then
			return ja:arr({})
		end if
	end if

	sequence w = prov_common:word_at(text, line0, col0)
	sequence name = w[2]
	if length(name) = 0 then
		return ja:arr({})
	end if

	sequence out = {}
	sequence seen_keys = {}
	for i = 1 to length(open_docs) do
		sequence d = open_docs[i]
		sequence fp = d[2]
		sequence dkey = uri:path_key(fp, -1)
		seen_keys = append(seen_keys, dkey)
		sequence hits = find_word_locations(fp, d[4], name)
		for h = 1 to length(hits) do
			out = append(out, hits[h])
		end for
	end for

	sequence cur_key = uri:path_key(file_path, -1)
	if find(cur_key, seen_keys) = 0 then
		sequence hits = find_word_locations(file_path, text, name)
		for h = 1 to length(hits) do
			out = append(out, hits[h])
		end for
	end if

	return ja:arr(out)
end function
