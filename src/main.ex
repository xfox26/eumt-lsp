--**
-- Entrypoint for `eumt-lsp` — Language Server Protocol 3.17 server for Threaded Euphoria.
--
-- CLI options:
--   --stdio         Communicate over stdin/stdout (default)
--   --log <path>    Write diagnostic logs to <path> instead of stderr
--   --cfg <path>    Optional explicit eu.cfg path
--   --version       Print server version and exit

include std/io.e
include json_adapter.e
include rpc.e
include uri.e
include config.e
include eup_virtual.e
include parser.e

constant SERVER_NAME = "eumt-lsp"
constant SERVER_VERSION = "0.1.0"

integer g_shutdown_requested = 0
integer g_initialized = 0
sequence g_workspace_root = ""
sequence g_explicit_cfg = ""
sequence g_include_dirs = {}

-- Simple open-document store: list of {uri, path, language_id, text, parsed, eup_meta}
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

procedure store_document(sequence doc_uri, sequence lang_id, sequence text)
	sequence file_path = uri:uri_to_path(doc_uri)
	sequence eup_meta = {}
	sequence parse_text = text

	if equal(lang_id, "euphoriamt-eup") or (length(file_path) >= 4 and equal(file_path[$ - 3 .. $], ".eup")) then
		sequence extracted = eup:extract_virtual(text)
		parse_text = extracted[1]
		eup_meta = {extracted[2], extracted[3]}
	end if

	sequence parsed = parser:parse_source(parse_text)
	sequence doc_entry = {doc_uri, file_path, lang_id, text, parsed, eup_meta}

	integer idx = find_doc_idx(doc_uri)
	if idx > 0 then
		g_docs[idx] = doc_entry
	else
		g_docs = append(g_docs, doc_entry)
	end if
end procedure

procedure remove_document(sequence doc_uri)
	integer idx = find_doc_idx(doc_uri)
	if idx > 0 then
		g_docs = g_docs[1 .. idx - 1] & g_docs[idx + 1 .. $]
	end if
end procedure

function build_initialize_result()
	return ja:obj({
		{"capabilities", ja:obj({
			{"textDocumentSync", ja:obj({
				{"openClose", ja:J_TRUE},
				{"change", 1}, -- Full sync initially (prepared for Incremental in Phase 4)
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
	g_include_dirs = cfg:collect_include_dirs("", g_workspace_root, g_explicit_cfg, "")
	rpc:log_msg(sprintf("initialized workspace=%s include_dirs=%d", {g_workspace_root, length(g_include_dirs)}))
	rpc:send_json(rpc:make_response(id, build_initialize_result()))
end procedure

procedure handle_message(object msg)
	if not ja:is_obj(msg) then
		return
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
		rpc:log_msg("client ready (providers attach in Phase 4)")
	elsif equal(method, "shutdown") then
		g_shutdown_requested = 1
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
				store_document(d_uri, lang, text)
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
		object text = ja:obj_get(params, "text")
		if ja:is_obj(td) and sequence(text) and not ja:is_null(text) then
			object d_uri = ja:obj_get(td, "uri", "")
			if sequence(d_uri) then
				integer idx = find_doc_idx(d_uri)
				sequence lang = ""
				if idx > 0 then
					lang = g_docs[idx][3]
				end if
				store_document(d_uri, lang, text)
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
	elsif equal(method, "workspace/didChangeConfiguration") or
		equal(method, "workspace/didChangeWatchedFiles") then
		g_include_dirs = cfg:collect_include_dirs("", g_workspace_root, g_explicit_cfg, "")
	elsif has_id then
		-- Return MethodNotFound for requests not yet wired (Phase 4 providers)
		rpc:send_json(rpc:make_error(id, -32601, "method not yet implemented: " & method))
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
		end if
		i += 1
	end while
end procedure

procedure main()
	parse_cli()
	rpc:init_stdio_binary()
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
