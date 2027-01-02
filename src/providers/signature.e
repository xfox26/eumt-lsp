--**
-- `textDocument/signatureHelp` provider for Euphoria MT and `.eup` templates.
--
-- Scans backwards from cursor tracking nested `()`, `[]`, `{}`, strings, and line
-- comments to locate the enclosing call and compute exact `activeParameter` even
-- inside nested expressions such as `foo(bar(1, 2), |)`.

namespace prov_sig

include std/text.e
include json_adapter.e
include parser.e
include builtins_db.e
include eup_virtual.e
include workspace_index.e
include providers/common.e

-- Convert `(line0, col0)` 0-based LSP coords to 1-based byte offset in `text`.
function offset_at(sequence text, integer line0, integer col0)
	integer cur_line = 0
	integer i = 1
	integer n = length(text)
	while i <= n and cur_line < line0 do
		if text[i] = '\n' then
			cur_line += 1
		end if
		i += 1
	end while
	integer off = i + col0 - 1
	if off > n then
		return n
	elsif off < 0 then
		return 0
	end if
	return off
end function

-- Scan backward from `cursor_off` to find `{ns_prefix, callee_name, active_param}`.
function find_active_call(sequence text, integer cursor_off)
	if cursor_off <= 0 then
		return {"", "", 0}
	end if

	integer paren_depth = 0
	integer bracket_depth = 0
	integer brace_depth = 0
	integer comma_count = 0
	integer i = cursor_off

	while i >= 1 do
		integer c = text[i]

		-- Skip double-quoted string backwards (ignore escaped quotes)
		if c = '"' then
			i -= 1
			while i >= 1 do
				if text[i] = '"' then
					integer bs = 0
					integer k = i - 1
					while k >= 1 and text[k] = '\\' do
						bs += 1
						k -= 1
					end while
					if remainder(bs, 2) = 0 then
						i -= 1
						exit
					end if
				end if
				i -= 1
			end while
			continue
		end if

		-- Skip single-quoted char literal backwards
		if c = '\'' then
			i -= 1
			while i >= 1 and text[i] != '\'' and text[i] != '\n' do
				i -= 1
			end while
			i -= 1
			continue
		end if

		if c = ')' then
			paren_depth += 1
		elsif c = '(' then
			if paren_depth = 0 and bracket_depth = 0 and brace_depth = 0 then
				-- Found the opening paren of the active call!
				integer name_end = i - 1
				while name_end >= 1 and (text[name_end] = ' ' or text[name_end] = '\t') do
					name_end -= 1
				end while
				if name_end >= 1 and prov_common:is_ident_char(text[name_end]) then
					integer name_start = name_end
					while name_start > 1 and prov_common:is_ident_char(text[name_start - 1]) do
						name_start -= 1
					end while
					sequence callee = text[name_start .. name_end]
					sequence ns = ""
					if name_start > 2 and text[name_start - 1] = ':' and prov_common:is_ident_char(text[name_start - 2]) then
						integer ns_e = name_start - 2
						integer ns_s = ns_e
						while ns_s > 1 and prov_common:is_ident_char(text[ns_s - 1]) do
							ns_s -= 1
						end while
						ns = text[ns_s .. ns_e]
					end if
					return {ns, callee, comma_count}
				end if
				return {"", "", 0}
			elsif paren_depth > 0 then
				paren_depth -= 1
			end if
		elsif c = ']' then
			bracket_depth += 1
		elsif c = '[' then
			if bracket_depth > 0 then
				bracket_depth -= 1
			end if
		elsif c = '}' then
			brace_depth += 1
		elsif c = '{' then
			if brace_depth > 0 then
				brace_depth -= 1
			end if
		elsif c = ',' and paren_depth = 0 and bracket_depth = 0 and brace_depth = 0 then
			comma_count += 1
		end if

		i -= 1
	end while

	return {"", "", 0}
end function

--**
-- Keep `signatureHelp` popups concise by stopping before `**Example`,
-- `**See Also`, or fenced code blocks (full examples stay in `hover`).
public function trim_for_signature(sequence doc)
	if length(doc) = 0 then
		return ""
	end if
	sequence out = ""
	integer start = 1
	integer n = length(doc)
	for i = 1 to n + 1 do
		if i > n or doc[i] = '\n' then
			sequence ln = ""
			if i > start then
				ln = doc[start .. i - 1]
			end if
			sequence trimmed = text:trim_head(ln)
			if (length(trimmed) >= 9 and equal(trimmed[1 .. 9], "**Example")) or
				(length(trimmed) >= 10 and equal(trimmed[1 .. 10], "**See Also")) or
				(length(trimmed) >= 3 and equal(trimmed[1 .. 3], "```")) then
				exit
			end if
			if length(out) > 0 then
				out &= "\n"
			end if
			out &= ln
			start = i + 1
		end if
	end for
	return prov_common:format_doc_markdown(text:trim(out))
end function

function make_sig_info(sequence sig_lbl, sequence doc, sequence param_labels, integer active_param)
	sequence p_objs = {}
	for i = 1 to length(param_labels) do
		p_objs = append(p_objs, ja:obj({
			{"label", param_labels[i]}
		}))
	end for
	object sig_obj = ja:obj({
		{"label", sig_lbl},
		{"parameters", ja:arr(p_objs)}
	})
	sequence short_doc = trim_for_signature(doc)
	if length(short_doc) > 0 then
		sig_obj = ja:obj_set(sig_obj, "documentation", ja:obj({
			{"kind", "markdown"},
			{"value", short_doc}
		}))
	end if
	integer ap = active_param
	if length(param_labels) = 0 then
		ap = 0
	elsif ap >= length(param_labels) then
		ap = length(param_labels) - 1
	end if
	return ja:obj({
		{"signatures", ja:arr({sig_obj})},
		{"activeSignature", 0},
		{"activeParameter", ap}
	})
end function

function format_sym_params(sequence params)
	sequence labels = {}
	for i = 1 to length(params) do
		sequence p = params[i]
		sequence lbl = p[1] & " " & p[2]
		if length(p[3]) > 0 then
			lbl &= " = " & p[3]
		end if
		labels = append(labels, lbl)
	end for
	return labels
end function

--**
-- Return LSP SignatureHelp JSON object, or `ja:J_NULL` if no active call signature found.
public function signature_help(sequence text, sequence parsed_doc, sequence file_path,
	sequence include_dirs, sequence eup_regions, integer line0, integer col0)
	if length(eup_regions) > 0 then
		if not eup:is_in_eup_code(eup_regions, line0, col0) then
			return ja:J_NULL
		end if
	end if

	integer off = offset_at(text, line0, col0)
	sequence call_info = find_active_call(text, off)
	sequence ns = call_info[1]
	sequence callee = call_info[2]
	integer active_param = call_info[3]

	if length(callee) = 0 then
		return ja:J_NULL
	end if

	-- 1. Namespace-qualified call: check matching imports only
	if length(ns) > 0 then
		sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
		for i = 1 to length(imports) do
			sequence imp = imports[i]
			if equal(imp[2], ns) or equal(imp[1], ns) then
				sequence syms = imp[4][widx:IDX_SYMBOLS]
				for s = 1 to length(syms) do
					sequence sym = syms[s]
					if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], callee) and
						find(sym[parser:SYM_KIND], {"function", "procedure", "type"}) > 0 then
						return make_sig_info(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], format_sym_params(sym[parser:SYM_PARAMS]), active_param)
					end if
				end for
			end if
		end for
		return ja:J_NULL
	end if

	-- 2. Current-file routine
	sequence doc_syms = parsed_doc[parser:DOC_SYMBOLS]
	for i = 1 to length(doc_syms) do
		sequence sym = doc_syms[i]
		if equal(sym[parser:SYM_NAME], callee) and find(sym[parser:SYM_KIND], {"function", "procedure", "type"}) > 0 then
			return make_sig_info(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], format_sym_params(sym[parser:SYM_PARAMS]), active_param)
		end if
	end for

	-- 3. Imported exported routines
	sequence imports = prov_common:resolve_imports(parsed_doc, file_path, include_dirs)
	for i = 1 to length(imports) do
		sequence syms = imports[i][4][widx:IDX_SYMBOLS]
		for s = 1 to length(syms) do
			sequence sym = syms[s]
			if prov_common:is_exported(sym) and equal(sym[parser:SYM_NAME], callee) and
				find(sym[parser:SYM_KIND], {"function", "procedure", "type"}) > 0 then
				return make_sig_info(sym[parser:SYM_SIGNATURE], sym[parser:SYM_DOC], format_sym_params(sym[parser:SYM_PARAMS]), active_param)
			end if
		end for
	end for

	-- 4. Built-in routine
	sequence bi = builtins:lookup(callee)
	if length(bi) > 0 then
		sequence labels = {}
		sequence bps = bi[builtins:B_PARAMS]
		for i = 1 to length(bps) do
			sequence lbl = bps[i][1]
			if length(bps[i][2]) > 0 then
				lbl &= " = " & bps[i][2]
			end if
			labels = append(labels, lbl)
		end for
		return make_sig_info(bi[builtins:B_SIGNATURE], bi[builtins:B_DOC], labels, active_param)
	end if

	return ja:J_NULL
end function
