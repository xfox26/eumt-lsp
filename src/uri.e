--**
-- Cross-platform URI (`file:///`) <-> native filesystem path conversion.
-- Supports Linux/POSIX paths, Windows drive-letter paths (`C:\...`),
-- Windows forward-slash paths (`C:/...`), UNC paths, and RFC 3986 percent-encoding.

namespace uri

include std/text.e

constant HEX_DIGITS = "0123456789ABCDEF"

function hex_val(integer c)
	if c >= '0' and c <= '9' then
		return c - '0'
	elsif c >= 'a' and c <= 'f' then
		return 10 + c - 'a'
	elsif c >= 'A' and c <= 'F' then
		return 10 + c - 'A'
	end if
	return -1
end function

function is_unreserved_uri_char(integer c)
	if (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or (c >= '0' and c <= '9') then
		return 1
	end if
	return find(c, "-._~") > 0
end function

function is_windows_platform(integer force_windows)
	if force_windows >= 0 then
		return force_windows != 0
	end if
	ifdef WINDOWS then
		return 1
	elsedef
		return 0
	end ifdef
end function

public function is_windows_drive_path(sequence p)
	if length(p) < 2 then
		return 0
	end if
	integer c = p[1]
	if ((c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z')) and p[2] = ':' then
		if length(p) = 2 or p[3] = '/' or p[3] = '\\' then
			return 1
		end if
	end if
	return 0
end function

public function normalize_slashes(sequence path)
	sequence out = path
	for i = 1 to length(out) do
		if out[i] = '\\' then
			out[i] = '/'
		end if
	end for
	return out
end function

public function to_native_path(sequence path, integer force_windows = -1)
	sequence out = path
	integer win = is_windows_platform(force_windows)
	for i = 1 to length(out) do
		if win and out[i] = '/' then
			out[i] = '\\'
		elsif (not win) and out[i] = '\\' then
			out[i] = '/'
		end if
	end for
	return out
end function

public function percent_decode(sequence s)
	sequence out = ""
	integer i = 1
	integer n = length(s)
	while i <= n do
		if s[i] = '%' and i + 2 <= n then
			integer hi = hex_val(s[i + 1])
			integer lo = hex_val(s[i + 2])
			if hi >= 0 and lo >= 0 then
				out = append(out, hi * 16 + lo)
				i += 3
			else
				out = append(out, s[i])
				i += 1
			end if
		else
			out = append(out, s[i])
			i += 1
		end if
	end while
	return out
end function

public function percent_encode_path(sequence s, integer keep_colon = 0)
	sequence out = ""
	for i = 1 to length(s) do
		integer c = s[i]
		if is_unreserved_uri_char(c) or c = '/' or (keep_colon and c = ':') then
			out = append(out, c)
		else
			integer hi = floor(and_bits(c, #FF) / 16) + 1
			integer lo = and_bits(c, #0F) + 1
			out &= {'%', HEX_DIGITS[hi], HEX_DIGITS[lo]}
		end if
	end for
	return out
end function

--**
-- Convert a native filesystem path to a `file://` URI.
-- `force_windows`: `-1` auto-detect OS, `1` simulate Windows, `0` simulate POSIX.
public function path_to_uri(sequence path, integer force_windows = -1)
	sequence norm = normalize_slashes(path)
	if length(norm) = 0 then
		return ""
	end if

	-- UNC path: //server/share/path -> file://server/share/path
	if length(norm) >= 2 and norm[1] = '/' and norm[2] = '/' then
		return "file://" & percent_encode_path(norm[3 .. $], 0)
	end if

	-- Windows drive path: C:/Users/foo bar.e -> file:///C:/Users/foo%20bar.e
	if is_windows_drive_path(norm) then
		sequence drv = text:upper(norm[1 .. 1])
		integer drive = drv[1]
		sequence rest = norm[2 .. $]
		if length(rest) = 1 then
			rest &= '/'
		end if
		return "file:///" & drive & percent_encode_path(rest, 1)
	end if

	if norm[1] != '/' then
		norm = '/' & norm
	end if
	return "file://" & percent_encode_path(norm, 0)
end function

--**
-- Convert a `file://` URI to a native filesystem path.
-- Returns `u` unchanged if it does not start with `file://`.
public function uri_to_path(sequence u, integer force_windows = -1)
	if length(u) < 7 then
		return u
	end if
	if not equal(text:lower(u[1 .. 7]), "file://") then
		return u
	end if

	sequence rest = u[8 .. $]
	sequence decoded = ""
	integer win = is_windows_platform(force_windows)

	-- Strip optional "localhost" authority
	if length(rest) >= 9 and equal(text:lower(rest[1 .. 9]), "localhost") then
		if length(rest) = 9 or rest[10] = '/' then
			rest = rest[10 .. $]
		end if
	end if

	-- If authority is present (not starting with '/'), treat as UNC path
	if length(rest) > 0 and rest[1] != '/' then
		decoded = "//" & percent_decode(rest)
		return to_native_path(decoded, force_windows)
	end if

	decoded = percent_decode(rest)

	-- Handle file:///C:/... or file:///c%3A/... -> C:/... (or C:\... on Windows)
	if length(decoded) >= 3 and decoded[1] = '/' and is_windows_drive_path(decoded[2 .. $]) then
		decoded = decoded[2 .. $]
		sequence drv = text:upper(decoded[1 .. 1])
		decoded[1] = drv[1]
		if win then
			return to_native_path(decoded, 1)
		end if
		return normalize_slashes(decoded)
	end if

	return to_native_path(decoded, force_windows)
end function

--**
-- Canonical comparison key for paths/URIs (case-insensitive on Windows).
public function path_key(sequence path, integer force_windows = -1)
	sequence norm = normalize_slashes(path)
	if is_windows_platform(force_windows) or is_windows_drive_path(norm) then
		return text:lower(norm)
	end if
	return norm
end function
