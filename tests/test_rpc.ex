include std/unittest.e
include std/io.e
include std/filesys.e
include json_adapter.e
include rpc.e
include uri.e
include config.e

-- JSON adapter tests (Layer 2 typed round-trip)
sequence p_null = ja:parse("null")
test_equal("ja parse null ok", 1, p_null[1])
test_equal("ja parse null sentinel", 1, ja:is_null(p_null[2]))

sequence p_bad = ja:parse("{broken json")
test_equal("ja parse invalid returns 0", 0, p_bad[1])

sequence p_obj = ja:parse(`{"s":"","a":[],"o":{},"b":true,"f":false,"n":42}`)
test_equal("ja parse obj ok", 1, p_obj[1])
test_equal("ja empty string vs arr", "", ja:obj_get(p_obj[2], "s"))
test_equal("ja empty arr", 1, ja:is_arr(ja:obj_get(p_obj[2], "a")))
test_equal("ja empty obj", 1, ja:is_obj(ja:obj_get(p_obj[2], "o")))
test_equal("ja bool true", 1, ja:to_bool(ja:obj_get(p_obj[2], "b")))
test_equal("ja bool false", 0, ja:to_bool(ja:obj_get(p_obj[2], "f")))
test_equal("ja int 42", 42, ja:obj_get(p_obj[2], "n"))
test_equal("ja has existing key", 1, ja:obj_has(p_obj[2], "n"))
test_equal("ja has missing key", 0, ja:obj_has(p_obj[2], "missing"))

-- URI tests (Linux & Windows)
test_equal("uri posix path->uri", "file:///home/doug/my%20proj/main.ex", uri:path_to_uri("/home/doug/my proj/main.ex", 0))
test_equal("uri posix uri->path", "/home/doug/my proj/main.ex", uri:uri_to_path("file:///home/doug/my%20proj/main.ex", 0))
test_equal("uri win path->uri", "file:///C:/Users/dev/my%20app/foo.e", uri:path_to_uri("C:\\Users\\dev\\my app\\foo.e", 1))
test_equal("uri win uri->path encoded colon", "C:\\Users\\dev\\my app\\foo.e", uri:uri_to_path("file:///c%3A/Users/dev/my%20app/foo.e", 1))
test_equal("uri unc path->uri", "file://server/share/foo.e", uri:path_to_uri("\\\\server\\share\\foo.e", 1))
test_equal("uri unc uri->path", "\\\\server\\share\\foo.e", uri:uri_to_path("file://server/share/foo.e", 1))
test_equal("uri localhost strip", "/tmp/a.e", uri:uri_to_path("file://localhost/tmp/a.e", 0))

-- RPC framing tests (UTF-8 multibyte bytes & embedded NUL safety)
sequence utf8_body = `{"msg":"olá ação"}`
sequence framed = rpc:frame_message(utf8_body)
sequence expected_prefix = sprintf("Content-Length: %d\r\n\r\n", {length(utf8_body)})
test_equal("rpc frame prefix exact bytes", expected_prefix, framed[1 .. length(expected_prefix)])
test_equal("rpc frame body intact", utf8_body, framed[length(expected_prefix) + 1 .. $])

-- Embedded NUL byte safety (no sprintf %s truncation)
sequence nul_body = {'{', '"', 'a', '"', ':', '"', 0, '"', '}'}
sequence nul_framed = rpc:frame_message(nul_body)
test_equal("rpc frame preserves NUL byte length", length(sprintf("Content-Length: %d\r\n\r\n", {length(nul_body)})) + length(nul_body), length(nul_framed))

-- Header parser tests
test_equal("rpc parse content-length", {1, 128}, rpc:parse_content_length("Content-Type: application/vscode-jsonrpc; charset=utf-8\r\ncontent-length: 128"))
test_equal("rpc parse invalid content-length", {0, -1}, rpc:parse_content_length("Content-Length: abc"))

-- File round-trip of write_message_to_fn / read_message_from_fn
sequence tmp_path = "/tmp/eumt_lsp_test_rpc.bin"
integer wf = open(tmp_path, "wb")
test_true("rpc open tmp write", wf >= 0)
rpc:write_message_to_fn(wf, utf8_body)
rpc:write_message_to_fn(wf, `{"id":2,"result":null}`)
close(wf)

integer rf = open(tmp_path, "rb")
test_true("rpc open tmp read", rf >= 0)
test_equal("rpc read msg 1", {1, utf8_body}, rpc:read_message_from_fn(rf))
test_equal("rpc read msg 2", {1, `{"id":2,"result":null}`}, rpc:read_message_from_fn(rf))
test_equal("rpc read eof", {0, "eof"}, rpc:read_message_from_fn(rf))
close(rf)
delete_file(tmp_path)

-- eu.cfg parser tests (Linux vs Windows sections)
sequence sample_cfg =
	"-- comment\n" &
	"[all]\n" &
	"-i src\n" &
	"-i \"vendor/lib one\"\n" &
	"[translate]\n" &
	"-i should_ignore\n" &
	"[interpret]\n" &
	"-i extra_interp\n" &
	"[windows]\n" &
	"-i C:\\win\\inc\n" &
	"[linux]\n" &
	"-i /opt/linux/inc\n"

sequence linux_dirs = cfg:parse_eu_cfg_text(sample_cfg, "/proj", 0)
test_equal("cfg linux dirs", {"/proj/src", "/proj/vendor/lib one", "/proj/extra_interp", "/opt/linux/inc"}, linux_dirs)

sequence win_dirs = cfg:parse_eu_cfg_text(sample_cfg, "C:\\proj", 1)
test_equal("cfg win dirs", {"C:\\proj\\src", "C:\\proj\\vendor\\lib one", "C:\\proj\\extra_interp", "C:\\win\\inc"}, win_dirs)

test_equal("cfg parse euinc posix", {"/a", "/b"}, cfg:parse_euinc("/a:/b", 0))
test_equal("cfg parse euinc win", {"C:\\a", "D:\\b"}, cfg:parse_euinc("C:\\a;D:\\b", 1))

test_report()
