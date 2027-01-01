--**
-- Multi-thread background workspace & stdlib indexer for `eumt-lsp`.
--
-- Runs directory scanning and `parser:parse_source()` on a dedicated worker OS thread
-- via `std/thread.e`, publishing snapshots through a channel using **pure Euphoria
-- sequences** (zero `std/map.e` handles crossing thread boundaries, `[RISK-002]`).

namespace widx

include std/io.e
include std/filesys.e
include std/text.e
include std/thread.e
include uri.e
include eup_virtual.e
include parser.e

-- Indexed file record (pure sequence, thread-safe)
public enum
	IDX_PATH = 1,
	IDX_URI,
	IDX_KEY,
	IDX_NAMESPACE,
	IDX_INCLUDES,
	IDX_SYMBOLS,
	IDX_LOCALS

constant INDEX_EXTS = {".e", ".ex", ".exw", ".exu", ".eu", ".eup"}
constant SKIP_DIRS = {".git", "node_modules", "out", "build", ".eup_cache", ".vscode", ".vscode-test"}
constant MAX_FILES_DEFAULT = 800
constant MAX_DEPTH_DEFAULT = 6

atom g_snapshot_ch = 0
atom g_worker_tid = 0
sequence g_entries = {}
sequence g_entry_keys = {} -- parallel array of path_key strings for fast lookup

function has_index_ext(sequence name)
	sequence lower_name = text:lower(name)
	for i = 1 to length(INDEX_EXTS) do
		sequence ext = INDEX_EXTS[i]
		if length(lower_name) >= length(ext) and equal(lower_name[$ - length(ext) + 1 .. $], ext) then
			return 1
		end if
	end for
	return 0
end function

function read_text_file(sequence file_path)
	integer fn = open(file_path, "r")
	if fn < 0 then
		return {0, ""}
	end if
	sequence out = ""
	object ln = gets(fn)
	while sequence(ln) do
		out &= ln
		ln = gets(fn)
	end while
	close(fn)
	return {1, out}
end function

--**
-- Parse a single file from disk into an indexed entry `{path, uri, key, ns, includes, symbols, locals}`.
-- Returns `{}` if unreadable.
public function index_file_text(sequence file_path, sequence text)
	sequence norm_path = uri:to_native_path(file_path, -1)
	sequence parse_text = text
	if length(norm_path) >= 4 and equal(text:lower(norm_path[$ - 3 .. $]), ".eup") then
		sequence ex = eup:extract_virtual(text)
		parse_text = ex[1]
	end if
	sequence parsed = parser:parse_source(parse_text)
	return {
		norm_path,
		uri:path_to_uri(norm_path, -1),
		uri:path_key(norm_path, -1),
		parsed[parser:DOC_NAMESPACE],
		parsed[parser:DOC_INCLUDES],
		parsed[parser:DOC_SYMBOLS],
		parsed[parser:DOC_LOCALS]
	}
end function

public function index_file_disk(sequence file_path)
	sequence rf = read_text_file(file_path)
	if rf[1] = 0 then
		return {}
	end if
	return index_file_text(file_path, rf[2])
end function

function join_dir(sequence base, sequence name)
	sequence b = uri:normalize_slashes(base)
	while length(b) > 1 and b[$] = '/' do
		b = b[1 .. $ - 1]
	end while
	return uri:to_native_path(b & "/" & name, -1)
end function

function collect_files_rec(sequence root_dir, integer depth, integer max_depth, integer max_files, sequence acc)
	if depth > max_depth or length(acc) >= max_files then
		return acc
	end if
	object listing = filesys:dir(root_dir)
	if atom(listing) then
		return acc
	end if
	for i = 1 to length(listing) do
		if length(acc) >= max_files then
			exit
		end if
		sequence d = listing[i]
		sequence name = d[1]
		sequence attrs = d[2]
		if equal(name, ".") or equal(name, "..") then
			continue
		end if
		if find('d', attrs) > 0 then
			if find(name, SKIP_DIRS) = 0 then
				acc = collect_files_rec(join_dir(root_dir, name), depth + 1, max_depth, max_files, acc)
			end if
		elsif has_index_ext(name) then
			acc = append(acc, join_dir(root_dir, name))
		end if
	end for
	return acc
end function

--**
-- Synchronously index a list of directories (used both by the worker thread and tests).
public function scan_directories(sequence dirs, integer max_files = MAX_FILES_DEFAULT)
	sequence entries = {}
	sequence seen = {}
	for d = 1 to length(dirs) do
		if length(entries) >= max_files then
			exit
		end if
		sequence dir_path = dirs[d]
		if length(dir_path) = 0 or not filesys:file_exists(dir_path) then
			continue
		end if
		sequence files = collect_files_rec(dir_path, 0, MAX_DEPTH_DEFAULT, max_files - length(entries), {})
		for f = 1 to length(files) do
			sequence fp = files[f]
			sequence key = uri:path_key(fp, -1)
			if find(key, seen) > 0 then
				continue
			end if
			seen = append(seen, key)
			sequence rec = index_file_disk(fp)
			if length(rec) > 0 then
				entries = append(entries, rec)
			end if
		end for
	end for
	return entries
end function

function worker_main(sequence dirs)
	sequence entries = scan_directories(dirs, MAX_FILES_DEFAULT)
	-- Publish pure sequence snapshot to channel (thread-safe, zero std/map.e handles)
	chan_send(g_snapshot_ch, entries)
	return length(entries)
end function

--**
-- Start background indexing on a dedicated worker thread (non-blocking).
public procedure start_background_index(sequence dirs)
	if g_snapshot_ch = 0 then
		g_snapshot_ch = chan_create(4)
	end if
	if length(dirs) = 0 then
		return
	end if
	g_worker_tid = thread_create(routine_id("worker_main"), {dirs}, 1)
end procedure

procedure rebuild_keys()
	sequence keys = repeat("", length(g_entries))
	for i = 1 to length(g_entries) do
		keys[i] = g_entries[i][IDX_KEY]
	end for
	g_entry_keys = keys
end procedure

--**
-- Non-blocking poll for completed background index snapshot.
-- Returns 1 if a new snapshot was merged, else 0.
public function poll_updates()
	if g_snapshot_ch = 0 then
		return 0
	end if
	integer updated = 0
	while 1 do
		sequence res = chan_try_recv(g_snapshot_ch)
		if res[1] = 0 then
			exit
		end if
		sequence new_entries = res[2]
		if sequence(new_entries) then
			for i = 1 to length(new_entries) do
				sequence rec = new_entries[i]
				integer pos = find(rec[IDX_KEY], g_entry_keys)
				if pos > 0 then
					g_entries[pos] = rec
				else
					g_entries = append(g_entries, rec)
					g_entry_keys = append(g_entry_keys, rec[IDX_KEY])
				end if
			end for
			updated = 1
		end if
	end while
	return updated
end function

--**
-- Wait for an active background worker (useful in tests or clean shutdown).
public procedure wait_worker()
	if g_worker_tid != 0 then
		thread_join(g_worker_tid)
		g_worker_tid = 0
	end if
	poll_updates()
end procedure

--**
-- Insert or update a single file record in the main-thread index cache.
public procedure upsert_entry(sequence rec)
	if length(rec) = 0 then
		return
	end if
	integer pos = find(rec[IDX_KEY], g_entry_keys)
	if pos > 0 then
		g_entries[pos] = rec
	else
		g_entries = append(g_entries, rec)
		g_entry_keys = append(g_entry_keys, rec[IDX_KEY])
	end if
end procedure

--**
-- Look up a file in the index cache, falling back to parsing it on demand from disk.
public function get_or_load(sequence file_path)
	sequence key = uri:path_key(file_path, -1)
	integer pos = find(key, g_entry_keys)
	if pos > 0 then
		return g_entries[pos]
	end if
	sequence rec = index_file_disk(file_path)
	if length(rec) > 0 then
		upsert_entry(rec)
	end if
	return rec
end function

public function all_entries()
	return g_entries
end function

public function entry_count()
	return length(g_entries)
end function

public procedure reset_for_test()
	g_entries = {}
	g_entry_keys = {}
end procedure
