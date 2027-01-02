include std/unittest.e
include std/io.e
include std/filesys.e
include json_adapter.e
include eup_virtual.e
include parser.e
include workspace_index.e
include providers/common.e
include providers/completion.e
include providers/signature.e
include providers/hover.e
include providers/navigation.e
include providers/diagnostics.e

function has_label(object arr_obj, sequence target_lbl)
	if not ja:is_arr(arr_obj) then
		return 0
	end if
	sequence items = arr_obj[2]
	for i = 1 to length(items) do
		if equal(ja:obj_get(items[i], "label", ""), target_lbl) then
			return 1
		end if
	end for
	return 0
end function

-- Fixture workspace in /tmp
sequence tmp_dir = "/tmp/eumt_lsp_p4_test"
create_directory(tmp_dir)

integer mf = open(tmp_dir & "/mathlib.e", "w")
puts(mf, "namespace mlib\n")
puts(mf, "--** Add two atoms together.\n")
puts(mf, "public function add_nums(atom a, atom b = 0)\n")
puts(mf, "\treturn a + b\n")
puts(mf, "end function\n")
puts(mf, "integer private_secret = 99\n")
close(mf)

-- Background indexer test (worker OS thread + channel snapshot)
widx:reset_for_test()
widx:start_background_index({tmp_dir})
widx:wait_worker()
test_true("widx indexed fixture dir", widx:entry_count() >= 1)

sequence main_src =
	"include mathlib.e as m\n" &
	"\n" &
	"--** Run demo.\n" &
	"procedure demo(integer count)\n" &
	"\tatom x = m:add_nums(find(1, {1, 2}), )\n" &
	"\t? m:\n" &
	"\t? add\n" &
	"end procedure\n"
sequence main_path = tmp_dir & "/main.ex"
sequence main_parsed = parser:parse_source(main_src)
sequence inc_dirs = {tmp_dir}

-- 1. Completion tests
object comp_ns = prov_comp:complete(main_src, main_parsed, main_path, inc_dirs, {}, 5, 5)
test_equal("comp ns: finds exported add_nums", 1, has_label(comp_ns, "add_nums"))
test_equal("comp ns: hides private_secret", 0, has_label(comp_ns, "private_secret"))

object comp_local = prov_comp:complete(main_src, main_parsed, main_path, inc_dirs, {}, 4, 1)
test_equal("comp local finds param count", 1, has_label(comp_local, "count"))
test_equal("comp local finds builtin length", 1, has_label(comp_local, "length"))

-- 2. `.eup` guard: no Euphoria completion outside `<% ... %>`
sequence eup_src = "<p>hello</p>\n<%= len %>\n"
sequence eup_ex = eup:extract_virtual(eup_src)
sequence eup_parsed = parser:parse_source(eup_ex[1])
object comp_html = prov_comp:complete(eup_ex[1], eup_parsed, tmp_dir & "/index.eup", inc_dirs, eup_ex[2], 0, 5)
test_equal("eup HTML completion is empty", 0, length(comp_html[2]))
object comp_eup_code = prov_comp:complete(eup_ex[1], eup_parsed, tmp_dir & "/index.eup", inc_dirs, eup_ex[2], 1, 7)
test_equal("eup code completion suggests length", 1, has_label(comp_eup_code, "length"))

-- 3. SignatureHelp nested call test: `m:add_nums(find(1, {1, 2}), |)` -> activeParameter = 1
object sig_outer = prov_sig:signature_help(main_src, main_parsed, main_path, inc_dirs, {}, 4, 38)
test_equal("sig outer not null", 0, ja:is_null(sig_outer))
test_equal("sig outer activeParameter = 1", 1, ja:obj_get(sig_outer, "activeParameter"))

-- Nested inner call: `find(1, |)` -> activeParameter = 1
object sig_inner = prov_sig:signature_help(main_src, main_parsed, main_path, inc_dirs, {}, 4, 29)
test_equal("sig inner not null", 0, ja:is_null(sig_inner))
test_equal("sig inner activeParameter = 1", 1, ja:obj_get(sig_inner, "activeParameter"))

-- 4. Hover test (`m:add_nums`)
object hov = prov_hover:hover(main_src, main_parsed, main_path, inc_dirs, {}, 4, 15)
test_equal("hover m:add_nums not null", 0, ja:is_null(hov))
object hov_contents = ja:obj_get(hov, "contents")
sequence hov_md = ja:obj_get(hov_contents, "value", "")
test_true("hover includes docblock", match("Add two atoms together.", hov_md) > 0)

-- Hover built-in (`find`)
object hov_bi = prov_hover:hover(main_src, main_parsed, main_path, inc_dirs, {}, 4, 22)
test_equal("hover builtin find not null", 0, ja:is_null(hov_bi))

-- 5. Definition tests (`m:add_nums` -> mathlib.e line 2 (0-based), `include mathlib.e` -> mathlib.e line 0)
object def_sym = prov_nav:definition(main_src, main_parsed, main_path, inc_dirs, {}, {}, 4, 15)
test_equal("def m:add_nums not null", 0, ja:is_null(def_sym))
test_true("def m:add_nums points to mathlib.e", match("mathlib.e", ja:obj_get(def_sym, "uri", "")) > 0)
test_equal("def m:add_nums line 2 (0-based)", 2, ja:obj_get(ja:obj_get(ja:obj_get(def_sym, "range"), "start"), "line"))

object def_inc = prov_nav:definition(main_src, main_parsed, main_path, inc_dirs, {}, {}, 0, 12)
test_equal("def include not null", 0, ja:is_null(def_inc))
test_true("def include points to mathlib.e", match("mathlib.e", ja:obj_get(def_inc, "uri", "")) > 0)

-- 6. Document symbols
object dsyms = prov_nav:document_symbols(main_parsed)
test_equal("documentSymbol finds demo", 1, length(dsyms[2]))
test_equal("documentSymbol name", "demo", ja:obj_get(dsyms[2][1], "name"))

-- 7. References
object refs = prov_nav:references(main_src, main_path, {}, {}, 3, 10) -- `demo`
test_true("references finds demo", length(refs[2]) >= 1)

-- 8. Diagnostics parser (JSON Lines from eui -json + legacy text fallback)
sequence json_diag_out = `{"severity":"error","kind":"compile","code":"0135","file":"/tmp/bad.ex","line":3,"column":4,"message":"Syntax error - expected to see an expression, not 'end'","source_line":"end procedure","stack":[]}` & "\n"
sequence jdiags = prov_diag:parse_eui_diagnostics(json_diag_out)
test_equal("json diag count = 1", 1, length(jdiags))
test_equal("json diag code = 0135", "0135", ja:obj_get(jdiags[1], "code"))
test_equal("json diag line0 = 2", 2, ja:obj_get(ja:obj_get(ja:obj_get(jdiags[1], "range"), "start"), "line"))
test_equal("json diag col0 = 3", 3, ja:obj_get(ja:obj_get(ja:obj_get(jdiags[1], "range"), "start"), "character"))

sequence diag_out =
	"/tmp/bad.ex:3\n" &
	"<0135>:: Syntax error - expected to see an expression, not 'end'\n" &
	"end procedure\n" &
	"   ^\n"
sequence diags = prov_diag:parse_eui_diagnostics(diag_out)
test_equal("diag count = 1", 1, length(diags))
test_equal("diag code = 0135", "0135", ja:obj_get(diags[1], "code"))
test_equal("diag line0 = 2", 2, ja:obj_get(ja:obj_get(ja:obj_get(diags[1], "range"), "start"), "line"))
test_equal("diag col0 = 3", 3, ja:obj_get(ja:obj_get(ja:obj_get(diags[1], "range"), "start"), "character"))

-- 9. GFM Alert normalization, docs.euphoriamt.org links, and signatureHelp trimming
sequence alert_in = "Intro\n> [!WARNING]\n> Watch out.\n> [!TIP]\n> Fast path.\n> [!NOTE]\n> Info."
sequence alert_out = prov_common:format_doc_markdown(alert_in)
test_true("alert WARNING normalized", match("> **⚠ Warning:**", alert_out) > 0)
test_true("alert TIP normalized", match("> **💡 Tip:**", alert_out) > 0)
test_true("alert NOTE normalized", match("> **ℹ Note:**", alert_out) > 0)

test_equal("docs anchor ?", "q_print", prov_common:docs_anchor("?"))
test_equal("docs url builtin", "https://docs.euphoriamt.org/builtins.html#append", prov_common:docs_url_for_builtin("append"))
test_equal("docs url std/thread.e", "https://docs.euphoriamt.org/std_thread.html#thread_create", prov_common:docs_url_for_path("/opt/eu/include/std/thread.e", "thread_create"))
test_equal("docs url std/net/socket.e", "https://docs.euphoriamt.org/std_net_socket.html#create", prov_common:docs_url_for_path("/opt/eu/include/std/net/socket.e", "create"))
test_equal("docs url euphoria/info.e", "https://docs.euphoriamt.org/euphoria_info.html#version_string", prov_common:docs_url_for_path("/opt/eu/include/euphoria/info.e", "version_string"))
test_equal("docs url ext/json", "https://docs.euphoriamt.org/ext/json/api.html#json_decode", prov_common:docs_url_for_path("/opt/eu/include/ext/json/codec.e", "json_decode"))
test_equal("docs url user file empty", "", prov_common:docs_url_for_path("/home/user/app/main.ex", "foo"))

sequence long_doc = "Short summary.\n\n**Parameters:**\n- `x`: value\n\n**Example:**\n```euphoria\n? x\n```\n\n**See Also:**\n`bar`"
sequence trimmed_sig = prov_sig:trim_for_signature(long_doc)
test_true("sig doc keeps summary", match("Short summary.", trimmed_sig) > 0)
test_equal("sig doc omits Example", 0, match("**Example", trimmed_sig))
test_equal("sig doc omits See Also", 0, match("**See Also", trimmed_sig))

-- Builtin hover includes docs link
test_true("hover builtin includes docs URL", match("https://docs.euphoriamt.org/builtins.html#find", ja:obj_get(ja:obj_get(hov_bi, "contents"), "value", "")) > 0)

-- Cleanup temp files
delete_file(tmp_dir & "/mathlib.e")
remove_directory(tmp_dir)

test_report()
