--**
-- Resilient Euphoria MT lexer/tokenizer for LSP analysis.
--
-- Handles:
-- - Line comments (`--`), docblocks (`--**` / `--****`), nested block comments (`/* /* */ */`)
-- - Strings: `"..."`, `"""..."""`, `` `...` ``, `x"..."`, `b"..."`, and char literals `'a'`
-- - Numbers: decimal, float/scientific, `#hex`, `0x`, `0b`, `0t`, `0d` with `_` separators
-- - Identifiers, keywords (aligned to `threadEU/source/keylist.e` + contextual `namespace`/`as`)
-- - Multi-char operators (`..`, `+=`, `-=`, `*=`, `/=`, `&=`, `!=`, `<=`, `>=`)
-- - Never crashes on unterminated strings/comments while the user is typing.

namespace lexer

public enum
	TOK_IDENT = 1,
	TOK_KEYWORD,
	TOK_NUMBER,
	TOK_STRING,
	TOK_CHAR,
	TOK_OPERATOR,
	TOK_PUNCT,
	TOK_COMMENT,
	TOK_DOC_COMMENT,
	TOK_EOF

public enum
	T_KIND = 1,
	T_TEXT,
	T_LINE,
	T_COL,
	T_END_COL,
	T_START,
	T_END

-- Exact keyword list from `threadEU/source/keylist.e` (`[ADR-006]`) + contextual `namespace`/`as` (`[INS-006]`).
constant KEYWORDS = {
	"and", "as", "break", "by", "case", "constant", "continue", "deprecate",
	"do", "else", "elsedef", "elsif", "elsifdef", "end", "entry", "enum",
	"exit", "export", "fallthru", "for", "function", "global", "goto", "if",
	"ifdef", "include", "label", "loop", "namespace", "not", "or", "override",
	"procedure", "public", "retry", "return", "routine", "switch", "then",
	"to", "type", "until", "while", "with", "without", "xor"
}

public function is_keyword(sequence word)
	return find(word, KEYWORDS) > 0
end function

public function all_keywords()
	return KEYWORDS
end function

function is_alpha(integer c)
	return (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or c = '_'
end function

function is_digit(integer c)
	return c >= '0' and c <= '9'
end function

function is_alnum(integer c)
	return is_alpha(c) or is_digit(c)
end function

function is_hex_digit(integer c)
	return is_digit(c) or (c >= 'a' and c <= 'f') or (c >= 'A' and c <= 'F')
end function

function is_space(integer c)
	return c = ' ' or c = '\t' or c = '\r' or c = '\n'
end function

--**
-- Tokenize Euphoria MT source text.
-- If `include_comments = 0` (default), comments are omitted from the returned list.
-- Set `include_comments = 1` when extracting docblocks (`parser.e`).
public function tokenize(sequence src, integer include_comments = 0)
	sequence tokens = {}
	integer n = length(src)
	integer i = 1
	integer line = 1
	integer col = 1

	while i <= n do
		integer c = src[i]

		-- Whitespace
		if is_space(c) then
			if c = '\n' then
				line += 1
				col = 1
			else
				col += 1
			end if
			i += 1
			continue
		end if

		-- Shebang at start of file
		if i = 1 and c = '#' and n >= 2 and src[2] = '!' then
			integer start_i = i
			integer start_c = col
			while i <= n and src[i] != '\n' and src[i] != '\r' do
				i += 1
				col += 1
			end while
			if include_comments then
				tokens = append(tokens, {TOK_COMMENT, src[start_i .. i - 1], line, start_c, col, start_i, i - 1})
			end if
			continue
		end if

		-- Line comment (`--`, `--**`, `--****`)
		if c = '-' and i < n and src[i + 1] = '-' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			integer kind = TOK_COMMENT
			if i + 3 <= n and equal(src[i .. i + 3], "--**") then
				kind = TOK_DOC_COMMENT
			end if
			while i <= n and src[i] != '\n' and src[i] != '\r' do
				i += 1
				col += 1
			end while
			if include_comments then
				tokens = append(tokens, {kind, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			end if
			continue
		end if

		-- Nested block comment (`/* ... */`)
		if c = '/' and i < n and src[i + 1] = '*' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			integer depth = 1
			i += 2
			col += 2
			while i <= n and depth > 0 do
				if src[i] = '/' and i < n and src[i + 1] = '*' then
					depth += 1
					i += 2
					col += 2
				elsif src[i] = '*' and i < n and src[i + 1] = '/' then
					depth -= 1
					i += 2
					col += 2
				elsif src[i] = '\n' then
					line += 1
					col = 1
					i += 1
				else
					i += 1
					col += 1
				end if
			end while
			if include_comments then
				integer kind = TOK_COMMENT
				if i - start_i >= 3 and src[start_i + 2] = '*' then
					kind = TOK_DOC_COMMENT
				end if
				tokens = append(tokens, {kind, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			end if
			continue
		end if

		-- Triple-quoted raw string `"""..."""`
		if c = '"' and i + 2 <= n and src[i + 1] = '"' and src[i + 2] = '"' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 3
			col += 3
			while i <= n do
				if src[i] = '"' and i + 2 <= n and src[i + 1] = '"' and src[i + 2] = '"' then
					i += 3
					col += 3
					exit
				elsif src[i] = '\n' then
					line += 1
					col = 1
					i += 1
				else
					i += 1
					col += 1
				end if
			end while
			tokens = append(tokens, {TOK_STRING, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Backtick raw string `` `...` ``
		if c = '`' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 1
			col += 1
			while i <= n do
				if src[i] = '`' then
					i += 1
					col += 1
					exit
				elsif src[i] = '\n' then
					line += 1
					col = 1
					i += 1
				else
					i += 1
					col += 1
				end if
			end while
			tokens = append(tokens, {TOK_STRING, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Hex/binary byte string (`x"..."` / `b"..."`)
		if (c = 'x' or c = 'b') and i < n and src[i + 1] = '"' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 2
			col += 2
			while i <= n and src[i] != '"' and src[i] != '\n' do
				i += 1
				col += 1
			end while
			if i <= n and src[i] = '"' then
				i += 1
				col += 1
			end if
			tokens = append(tokens, {TOK_STRING, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Standard double-quoted string `"..."`
		if c = '"' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 1
			col += 1
			while i <= n do
				integer sc = src[i]
				if sc = '\\' and i < n and src[i + 1] != '\n' then
					i += 2
					col += 2
				elsif sc = '"' then
					i += 1
					col += 1
					exit
				elsif sc = '\n' then
					-- Unterminated string; recover cleanly at end of line
					exit
				else
					i += 1
					col += 1
				end if
			end while
			tokens = append(tokens, {TOK_STRING, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Character literal `'a'`
		if c = '\'' then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 1
			col += 1
			while i <= n do
				integer sc = src[i]
				if sc = '\\' and i < n and src[i + 1] != '\n' then
					i += 2
					col += 2
				elsif sc = '\'' then
					i += 1
					col += 1
					exit
				elsif sc = '\n' then
					exit
				else
					i += 1
					col += 1
				end if
			end while
			tokens = append(tokens, {TOK_CHAR, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Hex literal `#1A2B_3C`
		if c = '#' and i < n and is_hex_digit(src[i + 1]) then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			i += 1
			col += 1
			while i <= n and (is_hex_digit(src[i]) or src[i] = '_') do
				i += 1
				col += 1
			end while
			tokens = append(tokens, {TOK_NUMBER, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Numeric literals (`0x`, `0b`, `0t`, `0d`, decimal, float, scientific)
		if is_digit(c) or (c = '.' and i < n and is_digit(src[i + 1])) then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			if c = '0' and i < n and find(src[i + 1], "xXbBtTdD") > 0 then
				integer base_ch = src[i + 1]
				i += 2
				col += 2
				while i <= n do
					integer nc = src[i]
					if nc = '_' then
						i += 1
						col += 1
					elsif (base_ch = 'x' or base_ch = 'X') and is_hex_digit(nc) then
						i += 1
						col += 1
					elsif (base_ch = 'b' or base_ch = 'B') and (nc = '0' or nc = '1') then
						i += 1
						col += 1
					elsif (base_ch = 't' or base_ch = 'T') and (nc >= '0' and nc <= '7') then
						i += 1
						col += 1
					elsif (base_ch = 'd' or base_ch = 'D') and is_digit(nc) then
						i += 1
						col += 1
					else
						exit
					end if
				end while
			else
				while i <= n and (is_digit(src[i]) or src[i] = '_') do
					i += 1
					col += 1
				end while
				-- Fractional part (do NOT consume `..` slice operator!)
				if i <= n and src[i] = '.' and (i = n or src[i + 1] != '.') then
					i += 1
					col += 1
					while i <= n and (is_digit(src[i]) or src[i] = '_') do
						i += 1
						col += 1
					end while
				end if
				-- Exponent
				if i <= n and (src[i] = 'e' or src[i] = 'E') then
					integer save_i = i
					integer save_c = col
					i += 1
					col += 1
					if i <= n and (src[i] = '+' or src[i] = '-') then
						i += 1
						col += 1
					end if
					if i <= n and is_digit(src[i]) then
						while i <= n and (is_digit(src[i]) or src[i] = '_') do
							i += 1
							col += 1
						end while
					else
						i = save_i
						col = save_c
					end if
				end if
			end if
			tokens = append(tokens, {TOK_NUMBER, src[start_i .. i - 1], start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Identifier or keyword
		if is_alpha(c) then
			integer start_i = i
			integer start_l = line
			integer start_c = col
			while i <= n and is_alnum(src[i]) do
				i += 1
				col += 1
			end while
			sequence word = src[start_i .. i - 1]
			integer kind = TOK_IDENT
			if is_keyword(word) then
				kind = TOK_KEYWORD
			end if
			tokens = append(tokens, {kind, word, start_l, start_c, col, start_i, i - 1})
			continue
		end if

		-- Multi-character operators
		if i < n then
			sequence two = src[i .. i + 1]
			if find(two, {"..", "+=", "-=", "*=", "/=", "&=", "!=", "<=", ">="}) > 0 then
				integer kind = TOK_OPERATOR
				if equal(two, "..") then
					kind = TOK_PUNCT
				end if
				tokens = append(tokens, {kind, two, line, col, col + 2, i, i + 1})
				i += 2
				col += 2
				continue
			end if
		end if

		-- Single-character punctuation / operators
		if find(c, "()[]{},:;.") > 0 then
			tokens = append(tokens, {TOK_PUNCT, {c}, line, col, col + 1, i, i})
		else
			tokens = append(tokens, {TOK_OPERATOR, {c}, line, col, col + 1, i, i})
		end if
		i += 1
		col += 1
	end while

	return tokens
end function
