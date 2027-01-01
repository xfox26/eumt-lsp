include std/unittest.e
include std/io.e
include std/filesys.e
include eup_virtual.e
include parser.e

-- Per eu-web/docs/ext/web/ARCHITECTURE.md §6.1-6.2, `--` comments run to `\n`,
-- so `%>` on the same line does not close the tag; use `<%-- comment\n%>` or `<% /* comment */ %>`.
sequence sample_eup =
	"<%@ include \"partials/header.eup\" %>\n" &
	"<%-- template comment\n" &
	"%>\n" &
	"<% /* single-line block comment */ %>\n" &
	"<%\n" &
	"\tsequence name = req_query(\"name\", \"World\")\n" &
	"%>\n" &
	"<h1>Hello, <%= name %>!</h1>\n" &
	"<div><%== raw_html %></div>\n" &
	"<p><%- not_a_tag %> <%# also_not_a_tag %></p>\n"

sequence res = eup:extract_virtual(sample_eup)
sequence v = res[1]
sequence regions = res[2]
sequence includes = res[3]

-- Exact length preservation (1:1 coordinates)
test_equal("eup exact length preserved", length(sample_eup), length(v))

-- Include directive extraction
test_equal("eup directive count", 1, length(includes))
test_equal("eup directive path", "partials/header.eup", includes[1][eup:INC_PATH])
test_equal("eup directive line0", 0, includes[1][eup:INC_LINE0])

-- Regions: `<%@ include %>` is excluded from code regions.
-- `<%--comment%>`, `<%-`, and `<%#` all match plain `<%` (`TAG_CODE`), matching eu-web compiler.e.
test_equal("eup code region count", 7, length(regions))
test_equal("eup region 1 is code (<%--comment\\n%>)", eup:TAG_CODE, regions[1][eup:REG_KIND])
test_equal("eup region 2 is code (<% /* ... */ %>)", eup:TAG_CODE, regions[2][eup:REG_KIND])
test_equal("eup region 3 is code (<% ... %>)", eup:TAG_CODE, regions[3][eup:REG_KIND])
test_equal("eup region 4 is escaped expr (<%=)", eup:TAG_EXPR_ESCAPED, regions[4][eup:REG_KIND])
test_equal("eup region 5 is raw expr (<%==)", eup:TAG_EXPR_RAW, regions[5][eup:REG_KIND])
test_equal("eup region 6 is plain code (<%-)", eup:TAG_CODE, regions[6][eup:REG_KIND])
test_equal("eup region 7 is plain code (<%#)", eup:TAG_CODE, regions[7][eup:REG_KIND])
-- Verify parser finds `name` at exact line 6 (1-based) in virtual source
sequence parsed = parser:parse_source(v)
integer found_name = 0
for i = 1 to length(parsed[parser:DOC_SYMBOLS]) do
	sequence sym = parsed[parser:DOC_SYMBOLS][i]
	if equal(sym[parser:SYM_NAME], "name") and sym[parser:SYM_LINE] = 6 then
		found_name = 1
	end if
end for
test_equal("eup preserves exact line of declared var", 1, found_name)

-- Cursor checks (0-based LSP coords)
test_equal("cursor inside HTML returns 0", 0, eup:is_in_eup_code(regions, 7, 2))
test_equal("cursor inside <%= name %> returns 1", 1, eup:is_in_eup_code(regions, 7, 16))
test_equal("cursor inside <%== raw_html %> returns 1", 1, eup:is_in_eup_code(regions, 8, 12))

-- Real eu-web file check
sequence real_eup_path = "/home/doug/eu-web/demo/ext/web/simple-server/pages/index.eup"
if file_exists(real_eup_path) then
	integer fn = open(real_eup_path, "r")
	sequence raw = ""
	object ln = gets(fn)
	while sequence(ln) do
		raw &= ln
		ln = gets(fn)
	end while
	close(fn)
	sequence real_res = eup:extract_virtual(raw)
	test_equal("real index.eup exact length", length(raw), length(real_res[1]))
	test_equal("real index.eup has 2 includes (header+footer)", 2, length(real_res[3]))
	test_equal("real index.eup header include", "partials/header.eup", real_res[3][1][eup:INC_PATH])
	test_equal("real index.eup footer include", "partials/footer.eup", real_res[3][2][eup:INC_PATH])
end if

test_report()
