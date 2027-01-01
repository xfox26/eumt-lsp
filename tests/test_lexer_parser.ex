include std/unittest.e
include std/io.e
include std/filesys.e
include lexer.e
include parser.e
include builtins_db.e

-- Lexer tests: literals, nested comments, docblocks, incomplete string recovery
sequence lex_src =
	"--** doc line\n" &
	"/* outer /* nested */ end */\n" &
	"integer a = #1A_2B\n" &
	"atom b = 0xFF + 0b1010 + 0t755 + 0d42 + 1.5e-2\n" &
	"sequence s = \"\"\"multi\nline\"\"\"\n" &
	"sequence h = x\"DEAD BEEF\"\n" &
	"sequence u = \"unterminated\n" &
	"return 1..10\n"

sequence toks = lexer:tokenize(lex_src, 1)
test_equal("lexer doc comment kind", lexer:TOK_DOC_COMMENT, toks[1][lexer:T_KIND])
test_equal("lexer nested block comment kind", lexer:TOK_COMMENT, toks[2][lexer:T_KIND])

integer found_slice = 0
integer found_hex = 0
integer found_doc_ident = 0
for i = 1 to length(toks) do
	if equal(toks[i][lexer:T_TEXT], "..") then
		found_slice = 1
	elsif equal(toks[i][lexer:T_TEXT], "#1A_2B") and toks[i][lexer:T_KIND] = lexer:TOK_NUMBER then
		found_hex = 1
	elsif equal(toks[i][lexer:T_TEXT], "return") and toks[i][lexer:T_KIND] = lexer:TOK_KEYWORD then
		found_doc_ident = 1
	end if
end for
test_equal("lexer slice operator ..", 1, found_slice)
test_equal("lexer #hex number", 1, found_hex)
test_equal("lexer recovers after unterminated string", 1, found_doc_ident)

-- Parser tests
sequence sample_code =
	"namespace mymod\n" &
	"include std/map.e as m\n" &
	"public include \"local/util.e\"\n" &
	"\n" &
	"--** Timeout in seconds.\n" &
	"public constant DEFAULT_TIMEOUT = 30,\n" &
	"\tMAX_RETRIES = 3\n" &
	"\n" &
	"export enum\n" &
	"\tMODE_DEV = 1,\n" &
	"\tMODE_PROD\n" &
	"\n" &
	"--** Connect to a remote endpoint.\n" &
	"-- Returns 1 on success.\n" &
	"public function connect(sequence host, integer timeout = 30, map:map opts = 0)\n" &
	"\tsequence url = \"http://\" & host\n" &
	"\tinteger ok = 1\n" &
	"\treturn ok\n" &
	"end function\n" &
	"\n" &
	"integer g_count = 0\n" &
	"public procedure incomplete(integer x = \n"

sequence parsed = parser:parse_source(sample_code)
test_equal("parser namespace", "mymod", parsed[parser:DOC_NAMESPACE])

sequence incs = parsed[parser:DOC_INCLUDES]
test_equal("parser include count", 2, length(incs))
test_equal("parser include 1 path", "std/map.e", incs[1][parser:INC_PATH])
test_equal("parser include 1 alias", "m", incs[1][parser:INC_ALIAS])
test_equal("parser include 2 quoted path", "local/util.e", incs[2][parser:INC_PATH])
test_equal("parser include 2 visibility", "public", incs[2][parser:INC_VISIBILITY])

sequence syms = parsed[parser:DOC_SYMBOLS]
function find_sym(sequence list, sequence name)
	for i = 1 to length(list) do
		if equal(list[i][parser:SYM_NAME], name) then
			return list[i]
		end if
	end for
	return {}
end function

sequence c_to = find_sym(syms, "DEFAULT_TIMEOUT")
test_true("parser found DEFAULT_TIMEOUT", length(c_to) > 0)
test_equal("parser constant doc", "Timeout in seconds.", c_to[parser:SYM_DOC])
test_true("parser found MAX_RETRIES", length(find_sym(syms, "MAX_RETRIES")) > 0)
test_true("parser found MODE_DEV", length(find_sym(syms, "MODE_DEV")) > 0)
test_true("parser found MODE_PROD", length(find_sym(syms, "MODE_PROD")) > 0)
test_true("parser found g_count", length(find_sym(syms, "g_count")) > 0)

sequence fn = find_sym(syms, "connect")
test_true("parser found connect", length(fn) > 0)
test_equal("parser connect visibility", "public", fn[parser:SYM_VISIBILITY])
test_equal("parser connect param count", 3, length(fn[parser:SYM_PARAMS]))
test_equal("parser connect param 2 default", "30", fn[parser:SYM_PARAMS][2][3])
test_equal("parser connect param 3 namespaced type", "map:map", fn[parser:SYM_PARAMS][3][1])
test_equal("parser connect end_line", 19, fn[parser:SYM_END_LINE])
test_equal("parser connect sig", "public function connect(sequence host, integer timeout = 30, map:map opts = 0)", fn[parser:SYM_SIGNATURE])
test_equal("parser connect doc", "Connect to a remote endpoint.\nReturns 1 on success.", fn[parser:SYM_DOC])

-- Resilient recovery on incomplete trailing declaration
test_true("parser recovered incomplete routine", length(find_sym(syms, "incomplete")) > 0)

-- Locals inside connect
sequence locs = parsed[parser:DOC_LOCALS]
integer found_url = 0
for i = 1 to length(locs) do
	if equal(locs[i][parser:LOC_NAME], "url") and equal(locs[i][parser:LOC_SCOPE], "connect") then
		found_url = 1
	end if
end for
test_equal("parser local var url in connect", 1, found_url)

-- Built-ins DB completeness
test_equal("builtins_db count (4 types + 95 subprograms)", 99, builtins:count())
test_true("builtins_db has find", length(builtins:lookup("find")) > 0)
test_true("builtins_db has sizeof", length(builtins:lookup("sizeof")) > 0)
test_true("builtins_db has poke_long", length(builtins:lookup("poke_long")) > 0)
test_equal("builtins_db rejects try", {}, builtins:lookup("try"))

-- Real file parse test: std/try.e
sequence try_path = "/home/doug/threadEU/include/std/try.e"
if file_exists(try_path) then
	integer tf = open(try_path, "r")
	sequence try_src = ""
	object ln = gets(tf)
	while sequence(ln) do
		try_src &= ln
		ln = gets(tf)
	end while
	close(tf)
	sequence try_parsed = parser:parse_source(try_src)
	test_equal("real std/try.e namespace", "try", try_parsed[parser:DOC_NAMESPACE])
	test_true("real std/try.e try_call", length(find_sym(try_parsed[parser:DOC_SYMBOLS], "try_call")) > 0)
	test_true("real std/try.e try_proc", length(find_sym(try_parsed[parser:DOC_SYMBOLS], "try_proc")) > 0)
	test_true("real std/try.e try_or", length(find_sym(try_parsed[parser:DOC_SYMBOLS], "try_or")) > 0)
end if

test_report()
