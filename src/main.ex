--**
-- Entrypoint for `eumt-lsp` — Language Server Protocol 3.17 server for Threaded Euphoria.
--
-- CLI options:
--   --stdio         Communicate over stdin/stdout (default)
--   --log <path>    Write diagnostic logs to <path> instead of stderr
--   --cfg <path>    Optional explicit eu.cfg path
--   --eui <path>    Path to `eui` executable for live diagnostics (default: `eui`)
--   --version       Print server version and exit

include std/io.e
include std/text.e
include std/filesys.e
include std/thread.e
include json_adapter.e
include rpc.e
include uri.e
include config.e
include eup_virtual.e
include parser.e
include workspace_index.e
include providers/completion.e
include providers/signature.e
include providers/hover.e
include providers/navigation.e
include providers/diagnostics.e

constant SERVER_NAME = "eumt-lsp"
constant SERVER_VERSION = "0.1.0"

integer g_shutdown_requested = 0
integer g_initialized = 0
sequence g_workspace_root = ""
sequence g_explicit_cfg = ""
sequence g_eui_exe = "eui"
sequence g_include_dirs = {}

-- Open-document store: {uri, path, language_id, text, parsed, eup_regions, eup_includes}
sequence g_docs = {}

function find_doc_idx(sequence doc_uri)
	sequence target = uri:path_key(uri:uri_to_path(doc_uri))
	for i = 1 to length(g_docs) do
		if equal(uri:path_key(g_docs[i][2]), target) then
			return i
		end if
	end for
	return 0
end function

function is_eup_doc(sequence lang_id, sequence file_path)
	if equal(lang_id, "euphoriamt-eup") then
		return 1
	end if
	return length(file_path) >= 4 and equal(text:lower(file_path[$ - 3 .. $]), ".eup")
end function

function store_document(sequence doc_uri, sequence lang_id, sequence text)
	sequence file_path = uri:uri_to_path(doc_uri)
	sequence eup_regions = {}
	sequence eup_includes = {}
	sequence parse_text = text

	if is_eup_doc(lang_id, file_path) then
		sequence extracted = eup:extract_virtual(text)
		parse_text = extracted[1]
		eup_regions = extracted[2]
		eup_includes = extracted[3]
	end if

	sequence parsed = parser:parse_source(parse_text)
	sequence doc_entry = {doc_uri, file_path, lang_id, text, parsed, eup_regions, eup_includes}

	integer idx = find_doc_idx(doc_uri)
	if idx > 0 then
		g_docs[idx] = doc_entry
	else
		g_docs = append(g_docs, doc_entry)
	end if

	-- Keep workspace index cache synced with the live open buffer
	widx:upsert_entry({
		file_path,
		doc_uri,
		uri:path_key(file_path, -1),
		parsed[parser:DOC_NAMESPACE],
		parsed[parser:DOC_INCLUDES],
		parsed[parser:DOC_SYMBOLS],
		parsed[parser:DOC_LOCALS]
	})

	return doc_entry
end function

procedure remove_document(sequence doc_uri)
	integer idx = find_doc_idx(doc_uri)
	if idx > 0 then
		g_docs = g_docs[1 .. idx - 1] & g_docs[idx + 1 .. $]
	end if
end procedure

function get_doc_context(object params)
	object td = ja:obj_get(params, "textDocument")
	if not ja:is_obj(td) then
		return {}
	end if
	object d_uri = ja:obj_get(td, "uri", "")
	if not sequence(d_uri) or length(d_uri) = 0 then
		return {}
	end if
	integer idx = find_doc_idx(d_uri)
	if idx > 0 then
		return g_docs[idx]
	end if
	-- Fallback: load from disk if client queried a document not currently in g_docs
	sequence fpath = uri:uri_to_path(d_uri)
	integer fn = open(fpath, "r")
	if fn < 0 then
		return {}
	end if
	sequence txt = ""
	object ln = gets(fn)
	while sequence(ln) do
		txt &= ln
		ln = gets(fn)
	end while
	close(fn)
	return store_document(d_uri, "", txt)
end function

function get_position(object params)
	object pos = ja:obj_get(params, "position")
	if not ja:is_obj(pos) then
		return {0, 0}
	end if
	object ln = ja:obj_get(pos, "line", 0)
	object ch = ja:obj_get(pos, "character", 0)
	if not atom(ln) then ln = 0 end if
	if not atom(ch) then ch = 0 end if
	return {floor(ln), floor(ch)}
end function

function build_initialize_result()
	return ja:obj({
		{"capabilities", ja:obj({
			{"textDocumentSync", ja:obj({
				{"openClose", ja:J_TRUE},
				{"change", 1}, -- Full sync
				{"save", ja:obj({
					{"includeText", ja:J_TRUE}
				})}
			})},
			{"completionProvider", ja:obj({
				{"triggerCharacters", ja:arr({":", "."})},
				{"resolveProvider", ja:J_FALSE}
			})},
			{"signatureHelpProvider", ja:obj({
				{"triggerCharacters", ja:arr({"(", ","})}
			})},
			{"hoverProvider", ja:J_TRUE},
			{"definitionProvider", ja:J_TRUE},
			{"referencesProvider", ja:J_TRUE},
			{"documentSymbolProvider", ja:J_TRUE}
		})},
		{"serverInfo", ja:obj({
			{"name", SERVER_NAME},
			{"version", SERVER_VERSION}
		})}
	})
end function

function build_index_dirs()
	sequence dirs = {}
	if length(g_workspace_root) > 0 then
		dirs = append(dirs, g_workspace_root)
	end if
	for i = 1 to length(g_include_dirs) do
		dirs = append(dirs, g_include_dirs[i])
	end for
	return dirs
end function

function resolve_eui_dir(sequence eui_exe)
	sequence candidate = eui_exe
	if length(candidate) = 0 then
		candidate = "eui"
	end if
	-- If bare command name, search PATH
	if find('/', candidate) = 0 and find('\\', candidate) = 0 then
		object path_env = getenv("PATH")
		if sequence(path_env) then
			integer sep = ':'
			ifdef WINDOWS then
				sep = ';'
			end ifdef
			integer start = 1
			integer n = length(path_env)
			for i = 1 to n + 1 do
				if i > n or path_env[i] = sep then
					if i > start then
						sequence dir_p = path_env[start .. i - 1]
						sequence full = uri:to_native_path(dir_p & "/" & candidate, -1)
						if filesys:file_exists(full) then
							candidate = full
							exit
						end if
						ifdef WINDOWS then
							if filesys:file_exists(full & ".exe") then
								candidate = full & ".exe"
								exit
							end if
						end ifdef
					end if
					start = i + 1
				end if
			end for
		end if
	end if
	sequence canon = filesys:canonical_path(candidate)
	if length(canon) > 0 then
		candidate = canon
	end if
	sequence norm = uri:normalize_slashes(candidate)
	for i = length(norm) to 1 by -1 do
		if norm[i] = '/' then
			return norm[1 .. i - 1]
		end if
	end for
	return ""
end function

procedure handle_initialize(object id, object params)
	if ja:is_obj(params) then
		object root_uri = ja:obj_get(params, "rootUri")
		if sequence(root_uri) and not ja:is_null(root_uri) and length(root_uri) > 0 then
			g_workspace_root = uri:uri_to_path(root_uri)
		else
			object root_path = ja:obj_get(params, "rootPath")
			if sequence(root_path) and not ja:is_null(root_path) and length(root_path) > 0 then
				g_workspace_root = root_path
			end if
		end if
	end if
	-- Infer eui's install include/ dir even when running as an euc-compiled binary ([INS-014])
	sequence eui_dir = resolve_eui_dir(g_eui_exe)
	g_include_dirs = cfg:collect_include_dirs("", g_workspace_root, g_explicit_cfg, eui_dir)
	rpc:log_msg(sprintf("initialized workspace=%s eui_dir=%s include_dirs=%d", {g_workspace_root, eui_dir, length(g_include_dirs)}))
	rpc:send_json(rpc:make_response(id, build_initialize_result()))
end procedure

procedure handle_message(object msg)
	if not ja:is_obj(msg) then
		return
	end if

	-- Poll background indexer snapshot non-blockingly on every message
	if widx:poll_updates() then
		rpc:log_msg(sprintf("workspace index updated: %d files", {widx:entry_count()}))
	end if

	object method = ja:obj_get(msg, "method")
	object id = ja:obj_get(msg, "id")
	object params = ja:obj_get(msg, "params")
	integer has_id = ja:obj_has(msg, "id") and (not ja:is_null(id))

	if not sequence(method) then
		return
	end if

	if equal(method, "initialize") then
		handle_initialize(id, params)
	elsif equal(method, "initialized") then
		g_initialized = 1
		sequence idx_dirs = build_index_dirs()
		rpc:log_msg(sprintf("starting background index across %d dirs", {length(idx_dirs)}))
		widx:start_background_index(idx_dirs)
	elsif equal(method, "shutdown") then
		g_shutdown_requested = 1
		thread_join_all()
		rpc:send_json(rpc:make_response(id, ja:J_NULL))
	elsif equal(method, "exit") then
		rpc:close_log_file()
		if g_shutdown_requested then
			abort(0)
		else
			abort(1)
		end if
	elsif equal(method, "textDocument/didOpen") then
		object td = ja:obj_get(params, "textDocument")
		if ja:is_obj(td) then
			object d_uri = ja:obj_get(td, "uri", "")
			object lang = ja:obj_get(td, "languageId", "")
			object text = ja:obj_get(td, "text", "")
			if sequence(d_uri) and sequence(lang) and sequence(text) then
				sequence doc_rec = store_document(d_uri, lang, text)
				prov_diag:check_async(d_uri, doc_rec[2], g_explicit_cfg, g_eui_exe)
			end if
		end if
	elsif equal(method, "textDocument/didChange") then
		object td = ja:obj_get(params, "textDocument")
		object changes = ja:obj_get(params, "contentChanges")
		if ja:is_obj(td) and ja:is_arr(changes) and length(changes[2]) > 0 then
			object d_uri = ja:obj_get(td, "uri", "")
			object last_change = changes[2][$]
			object new_text = ja:obj_get(last_change, "text", "")
			if sequence(d_uri) and sequence(new_text) then
				integer idx = find_doc_idx(d_uri)
				sequence lang = ""
				if idx > 0 then
					lang = g_docs[idx][3]
				end if
				store_document(d_uri, lang, new_text)
			end if
		end if
	elsif equal(method, "textDocument/didSave") then
		object td = ja:obj_get(params, "textDocument")
		if ja:is_obj(td) then
			object d_uri = ja:obj_get(td, "uri", "")
			if sequence(d_uri) then
				object text = ja:obj_get(params, "text")
				sequence fpath = uri:uri_to_path(d_uri)
				if sequence(text) and not ja:is_null(text) then
					integer idx = find_doc_idx(d_uri)
					sequence lang = ""
					if idx > 0 then
						lang = g_docs[idx][3]
					end if
					sequence doc_rec = store_document(d_uri, lang, text)
					fpath = doc_rec[2]
				end if
				prov_diag:check_async(d_uri, fpath, g_explicit_cfg, g_eui_exe)
			end if
		end if
	elsif equal(method, "textDocument/didClose") then
		object td = ja:obj_get(params, "textDocument")
		if ja:is_obj(td) then
			object d_uri = ja:obj_get(td, "uri", "")
			if sequence(d_uri) then
				remove_document(d_uri)
			end if
		end if
	elsif equal(method, "textDocument/completion") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:arr({})))
		else
			sequence pos = get_position(params)
			object items = prov_comp:complete(doc[4], doc[5], doc[2], g_include_dirs, doc[6], pos[1], pos[2])
			rpc:send_json(rpc:make_response(id, items))
		end if
	elsif equal(method, "textDocument/signatureHelp") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:J_NULL))
		else
			sequence pos = get_position(params)
			object res = prov_sig:signature_help(doc[4], doc[5], doc[2], g_include_dirs, doc[6], pos[1], pos[2])
			rpc:send_json(rpc:make_response(id, res))
		end if
	elsif equal(method, "textDocument/hover") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:J_NULL))
		else
			sequence pos = get_position(params)
			object res = prov_hover:hover(doc[4], doc[5], doc[2], g_include_dirs, doc[6], pos[1], pos[2])
			rpc:send_json(rpc:make_response(id, res))
		end if
	elsif equal(method, "textDocument/definition") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:J_NULL))
		else
			sequence pos = get_position(params)
			object res = prov_nav:definition(doc[4], doc[5], doc[2], g_include_dirs, doc[6], doc[7], pos[1], pos[2])
			rpc:send_json(rpc:make_response(id, res))
		end if
	elsif equal(method, "textDocument/references") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:arr({})))
		else
			sequence pos = get_position(params)
			object res = prov_nav:references(doc[4], doc[2], g_docs, doc[6], pos[1], pos[2])
			rpc:send_json(rpc:make_response(id, res))
		end if
	elsif equal(method, "textDocument/documentSymbol") then
		sequence doc = get_doc_context(params)
		if length(doc) = 0 then
			rpc:send_json(rpc:make_response(id, ja:arr({})))
		else
			object res = prov_nav:document_symbols(doc[5])
			rpc:send_json(rpc:make_response(id, res))
		end if
	elsif equal(method, "workspace/didChangeConfiguration") or
		equal(method, "workspace/didChangeWatchedFiles") then
		g_include_dirs = cfg:collect_include_dirs("", g_workspace_root, g_explicit_cfg, resolve_eui_dir(g_eui_exe))
		widx:start_background_index(build_index_dirs())
	elsif has_id then
		rpc:send_json(rpc:make_error(id, -32601, "method not implemented: " & method))
	end if
end procedure

procedure parse_cli()
	sequence cmd = command_line()
	integer i = 3
	while i <= length(cmd) do
		sequence arg = cmd[i]
		if equal(arg, "--version") then
			puts(1, SERVER_NAME & " " & SERVER_VERSION & "\n")
			abort(0)
		elsif equal(arg, "--stdio") then
			-- Default transport
		elsif equal(arg, "--log") and i < length(cmd) then
			i += 1
			if not rpc:set_log_file(cmd[i]) then
				puts(2, "[eumt-lsp] warning: failed to open log file: " & cmd[i] & "\n")
			end if
		elsif equal(arg, "--cfg") and i < length(cmd) then
			i += 1
			g_explicit_cfg = cmd[i]
		elsif equal(arg, "--eui") and i < length(cmd) then
			i += 1
			g_eui_exe = cmd[i]
		end if
		i += 1
	end while
end procedure

procedure main()
	parse_cli()
	rpc:init_stdio_binary()
	rpc:init_locks()
	rpc:log_msg("started " & SERVER_NAME & " " & SERVER_VERSION)

	while 1 do
		sequence msg_res = rpc:read_message_from_fn(0)
		if msg_res[1] = 0 then
			exit
		elsif msg_res[1] < 0 then
			rpc:log_msg("read error: " & msg_res[2])
			rpc:send_json(rpc:make_error(ja:J_NULL, -32700, msg_res[2]))
			continue
		end if

		sequence parsed = ja:parse(msg_res[2])
		if parsed[1] = 0 then
			rpc:log_msg("JSON parse error: " & parsed[2])
			rpc:send_json(rpc:make_error(ja:J_NULL, -32700, parsed[2]))
			continue
		end if

		handle_message(parsed[2])
	end while

	rpc:close_log_file()
end procedure

main()
