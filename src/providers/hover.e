--**
-- `textDocument/hover` provider for Euphoria MT and `.eup` templates.
-- Shows formatted `euphoriamt` code block signature, extracted docblock, and origin file.

namespace prov_hover

include json_adapter.e
include parser.e
include builtins_db.e
include eup_virtual.e
include workspace_index.e
include providers/common.e

function make_hover(sequence sig, sequence doc, sequence origin, sequence docs_url = "")
	sequence md = "```euphoriamt\n" & sig & "\n```"
	if length(doc) > 0 then
		md &= "\n\n" & prov_common:format_doc_markdown(doc)
	end if
	if length(origin) > 0 or length(docs_url) > 0 then
		md &= "\n\n*"
		if length(origin) > 0 then
			md &= "Source: `" & origin & "`"
		end if
		if length(docs_url) > 0 then
			if length(origin) > 0 then
				md &= " · "
			end if
			md &= "[Docs ↗](" & docs_url & ")"
		end if
		md &= "*"
	end if
	return ja:obj({
		{"contents", ja:obj({
			{"kind", "markdown"},
			{"value", md}
		})}
	})
end function

--**
-- Return LSP Hover JSON object or `ja:J_NULL`.
public function hover(sequence text, sequence parsed_doc, sequence file_path,
	sequence include_dirs, sequence eup_regions, integer line0, integer col0)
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

	-- 1. Namespace-qualified lookup (`ns:sym`)
	if length(ns) > 0 then
		sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
		for i = 1 to length(imports) do
			sequence imp = imports[i]
			if equal(imp[2], ns) or equal(imp[1], ns) then
				sequence syms = imp[4][widx:IDX_SYMBOLS]
				for s = 1 to length(syms) do
					sequence sym = syms[s]
					if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], name) then
						return make_hover(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], prov_common:basename(imp[3]), prov_common:docs_url_for_path(imp[3], name))
					end if
				end for
			end if
		end for
		return ja:J_NULL
	end if

	-- 2. Local variable / parameter inside active routine
	sequence active_rt = prov_common:active_routine_at(parsed_doc, line0 + 1)
	if length(active_rt) > 0 then
		sequence locs = parsed_doc[parser:DOC_LOCALS]
		for i = 1 to length(locs) do
			sequence loc = locs[i]
			if equal(loc[parser:LOC_SCOPE], active_rt) and equal(loc[parser:LOC_NAME], name) then
				return make_hover(loc[parser:LOC_TYPE] & " " & name, "Local variable / parameter in `" & active_rt & "()`.", prov_common:basename(file_path))
			end if
		end for
	end if

	-- 3. Current-file symbol
	sequence doc_syms = parsed_doc[parser:DOC_SYMBOLS]
	for i = 1 to length(doc_syms) do
		sequence sym = doc_syms[i]
		if equal(sym[parser:SYM_NAME], name) then
			return make_hover(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], prov_common:basename(file_path), prov_common:docs_url_for_path(file_path, name))
		end if
	end for

	-- 4. Imported exported symbols
	sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
	for i = 1 to length(imports) do
		sequence imp = imports[i]
		sequence syms = imp[4][widx:IDX_SYMBOLS]
		for s = 1 to length(syms) do
			sequence sym = syms[s]
			if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], name) then
				return make_hover(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], prov_common:basename(imp[3]), prov_common:docs_url_for_path(imp[3], name))
			end if
		end for
	end for

	-- 5. Built-in catalog
	sequence bi = builtins:lookup(name)
	if length(bi) > 0 then
		return make_hover(bi[builtins:B_SIGNATURE], bi[builtins:B_DOC], "built-in", prov_common:docs_url_for_builtin(name))
	end if

	return ja:J_NULL
end function
