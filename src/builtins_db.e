--**
-- Structured catalog of Euphoria MT built-in routines, primitive types, and keywords.
-- Authoritative source: `threadEU/source/keylist.e` (`[ADR-006]`, `[INS-001]`).

namespace builtins

public enum
	B_NAME = 1,
	B_KIND,        -- "function", "procedure", "type"
	B_SIGNATURE,   -- formatted signature string
	B_PARAMS,      -- list of {name, default_or_empty}
	B_DOC          -- concise summary documentation

-- Complete set of 4 built-in types + 95 built-in subprograms from `keylist.e`
constant ENTRIES = {
	-- Built-in types (4)
	{"atom",             "type",      "type atom(object x)",                                        {{"object x", ""}},                                        "True if x is a number (integer or floating-point)."},
	{"integer",          "type",      "type integer(object x)",                                     {{"object x", ""}},                                        "True if x is an integer value."},
	{"object",           "type",      "type object(object x)",                                      {{"object x", ""}},                                        "Accepts any Euphoria value (atom or sequence)."},
	{"sequence",         "type",      "type sequence(object x)",                                    {{"object x", ""}},                                        "True if x is a sequence."},

	-- Built-in subprograms (95)
	{"abort",            "procedure", "procedure abort(integer status)",                            {{"integer status", ""}},                                  "Terminate the program immediately with exit code status."},
	{"and_bits",         "function",  "function and_bits(object a, object b)",                      {{"object a", ""}, {"object b", ""}},                      "Bitwise AND of corresponding bits in a and b."},
	{"append",           "function",  "function append(sequence s, object x)",                      {{"sequence s", ""}, {"object x", ""}},                    "Return sequence s with x appended as its new last element."},
	{"arctan",           "function",  "function arctan(object x)",                                  {{"object x", ""}},                                        "Return the arctangent of x in radians."},
	{"c_func",           "function",  "function c_func(integer rid, sequence args = {})",           {{"integer rid", ""}, {"sequence args", "{}"}},            "Call a C function defined with define_c_func()."},
	{"c_proc",           "procedure", "procedure c_proc(integer rid, sequence args = {})",          {{"integer rid", ""}, {"sequence args", "{}"}},            "Call a C procedure defined with define_c_proc()."},
	{"call",             "procedure", "procedure call(atom addr)",                                  {{"atom addr", ""}},                                       "Execute machine code at memory address addr."},
	{"call_func",        "function",  "function call_func(integer rid, sequence args = {})",        {{"integer rid", ""}, {"sequence args", "{}"}},            "Call a Euphoria function by routine_id."},
	{"call_proc",        "procedure", "procedure call_proc(integer rid, sequence args = {})",       {{"integer rid", ""}, {"sequence args", "{}"}},            "Call a Euphoria procedure by routine_id."},
	{"clear_screen",     "procedure", "procedure clear_screen()",                                   {},                                                        "Clear the text console screen."},
	{"close",            "procedure", "procedure close(integer fn)",                                {{"integer fn", ""}},                                      "Close an open file or device handle."},
	{"command_line",     "function",  "function command_line()",                                    {},                                                        "Return the command-line arguments as a sequence of strings."},
	{"compare",          "function",  "function compare(object a, object b)",                       {{"object a", ""}, {"object b", ""}},                      "Return -1 if a < b, 0 if equal(a, b), or 1 if a > b."},
	{"cos",              "function",  "function cos(object x)",                                     {{"object x", ""}},                                        "Return the cosine of angle x (in radians)."},
	{"date",             "function",  "function date()",                                            {},                                                        "Return current local date/time {year-1900, month, day, hour, min, sec, wday, yday}."},
	{"delete",           "procedure", "procedure delete(object x)",                                 {{"object x", ""}},                                        "Invoke the delete routine attached to x via delete_routine()."},
	{"delete_routine",   "function",  "function delete_routine(object x, integer rid)",             {{"object x", ""}, {"integer rid", ""}},                   "Attach a destructor routine_id to object x."},
	{"equal",            "function",  "function equal(object a, object b)",                         {{"object a", ""}, {"object b", ""}},                      "Return 1 if a and b are structurally identical, else 0."},
	{"find",             "function",  "function find(object needle, sequence haystack, integer from = 1)", {{"object needle", ""}, {"sequence haystack", ""}, {"integer from", "1"}}, "Return first index of element needle in haystack starting at from, or 0."},
	{"find_from",        "function",  "function find_from(object needle, sequence haystack, integer from)", {{"object needle", ""}, {"sequence haystack", ""}, {"integer from", ""}}, "Return first index of needle in haystack starting at from, or 0."},
	{"floor",            "function",  "function floor(object x)",                                   {{"object x", ""}},                                        "Return the greatest integer less than or equal to x."},
	{"get_key",          "function",  "function get_key()",                                         {},                                                        "Return the next key code from keyboard buffer, or -1 if none."},
	{"getc",             "function",  "function getc(integer fn)",                                  {{"integer fn", ""}},                                      "Read the next byte from file handle fn, or -1 on EOF."},
	{"getenv",           "function",  "function getenv(sequence name)",                             {{"sequence name", ""}},                                   "Return environment variable value, or -1 if not set."},
	{"gets",             "function",  "function gets(integer fn)",                                  {{"integer fn", ""}},                                      "Read the next line from file handle fn, or -1 on EOF."},
	{"hash",             "function",  "function hash(object x, atom algo)",                         {{"object x", ""}, {"atom algo", ""}},                     "Compute a hash value of object x using the specified algorithm."},
	{"head",             "function",  "function head(sequence s, atom n = 1)",                      {{"sequence s", ""}, {"atom n", "1"}},                     "Return the first n elements of sequence s."},
	{"include_paths",    "function",  "function include_paths(integer convert)",                    {{"integer convert", ""}},                                 "Return the list of configured Euphoria include directories."},
	{"insert",           "function",  "function insert(sequence target, object what, integer idx)", {{"sequence target", ""}, {"object what", ""}, {"integer idx", ""}}, "Insert element what into target at position idx."},
	{"length",           "function",  "function length(sequence s)",                                {{"sequence s", ""}},                                      "Return the number of top-level elements in sequence s."},
	{"log",              "function",  "function log(object x)",                                     {{"object x", ""}},                                        "Return the natural logarithm of x."},
	{"machine_func",     "function",  "function machine_func(integer op, object args = {})",        {{"integer op", ""}, {"object args", "{}"}},               "Execute a low-level runtime machine function."},
	{"machine_proc",     "procedure", "procedure machine_proc(integer op, object args = {})",       {{"integer op", ""}, {"object args", "{}"}},               "Execute a low-level runtime machine procedure."},
	{"match",            "function",  "function match(sequence needle, sequence haystack, integer from = 1)", {{"sequence needle", ""}, {"sequence haystack", ""}, {"integer from", "1"}}, "Return first index where slice needle matches in haystack starting at from, or 0."},
	{"match_from",       "function",  "function match_from(sequence needle, sequence haystack, integer from)", {{"sequence needle", ""}, {"sequence haystack", ""}, {"integer from", ""}}, "Return first index where slice needle matches in haystack starting at from, or 0."},
	{"mem_copy",         "procedure", "procedure mem_copy(atom dest, atom src, integer len)",       {{"atom dest", ""}, {"atom src", ""}, {"integer len", ""}}, "Copy len bytes from memory address src to dest."},
	{"mem_set",          "procedure", "procedure mem_set(atom dest, integer val, integer len)",     {{"atom dest", ""}, {"integer val", ""}, {"integer len", ""}}, "Fill len bytes at memory address dest with byte val."},
	{"not_bits",         "function",  "function not_bits(object a)",                                {{"object a", ""}},                                        "Bitwise NOT (complement) of a."},
	{"open",             "function",  "function open(sequence path, sequence mode, integer cleanup = 0)", {{"sequence path", ""}, {"sequence mode", ""}, {"integer cleanup", "0"}}, "Open a file and return its integer file handle, or -1 on error."},
	{"option_switches",  "function",  "function option_switches()",                                 {},                                                        "Return active interpreter/translator option switches."},
	{"or_bits",          "function",  "function or_bits(object a, object b)",                       {{"object a", ""}, {"object b", ""}},                      "Bitwise OR of corresponding bits in a and b."},
	{"peek",             "function",  "function peek(object addr_or_pair)",                         {{"object addr_or_pair", ""}},                             "Read unsigned byte(s) from memory address (or {addr, count})."},
	{"peek2s",           "function",  "function peek2s(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read signed 16-bit integer(s) from memory."},
	{"peek2u",           "function",  "function peek2u(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read unsigned 16-bit integer(s) from memory."},
	{"peek4s",           "function",  "function peek4s(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read signed 32-bit integer(s) from memory."},
	{"peek4u",           "function",  "function peek4u(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read unsigned 32-bit integer(s) from memory."},
	{"peek8s",           "function",  "function peek8s(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read signed 64-bit integer(s) from memory."},
	{"peek8u",           "function",  "function peek8u(object addr_or_pair)",                       {{"object addr_or_pair", ""}},                             "Read unsigned 64-bit integer(s) from memory."},
	{"peek_longs",       "function",  "function peek_longs(object addr_or_pair)",                   {{"object addr_or_pair", ""}},                             "Read signed C long value(s) from memory."},
	{"peek_longu",       "function",  "function peek_longu(object addr_or_pair)",                   {{"object addr_or_pair", ""}},                             "Read unsigned C long value(s) from memory."},
	{"peek_pointer",     "function",  "function peek_pointer(object addr_or_pair)",                 {{"object addr_or_pair", ""}},                             "Read machine pointer(s) from memory."},
	{"peek_string",      "function",  "function peek_string(atom addr)",                            {{"atom addr", ""}},                                       "Read a NUL-terminated C string from memory address addr."},
	{"peeks",            "function",  "function peeks(object addr_or_pair)",                        {{"object addr_or_pair", ""}},                             "Read signed byte(s) from memory address (or {addr, count})."},
	{"platform",         "function",  "function platform()",                                        {},                                                        "Return the platform ID constant (e.g. WIN32, LINUX)."},
	{"poke",             "procedure", "procedure poke(atom addr, object val)",                      {{"atom addr", ""}, {"object val", ""}},                   "Write byte or sequence of bytes to memory address addr."},
	{"poke2",            "procedure", "procedure poke2(atom addr, object val)",                     {{"atom addr", ""}, {"object val", ""}},                   "Write 16-bit integer(s) to memory address addr."},
	{"poke4",            "procedure", "procedure poke4(atom addr, object val)",                     {{"atom addr", ""}, {"object val", ""}},                   "Write 32-bit integer(s) to memory address addr."},
	{"poke8",            "procedure", "procedure poke8(atom addr, object val)",                     {{"atom addr", ""}, {"object val", ""}},                   "Write 64-bit integer(s) to memory address addr."},
	{"poke_long",        "procedure", "procedure poke_long(atom addr, object val)",                 {{"atom addr", ""}, {"object val", ""}},                   "Write C long value(s) to memory address addr."},
	{"poke_pointer",     "procedure", "procedure poke_pointer(atom addr, object val)",              {{"atom addr", ""}, {"object val", ""}},                   "Write machine pointer(s) to memory address addr."},
	{"position",         "procedure", "procedure position(integer row, integer col)",               {{"integer row", ""}, {"integer col", ""}},                "Move the console cursor to row, col (1-based)."},
	{"power",            "function",  "function power(object base, object exp)",                    {{"object base", ""}, {"object exp", ""}},                 "Raise base to the power exp."},
	{"prepend",          "function",  "function prepend(sequence s, object x)",                     {{"sequence s", ""}, {"object x", ""}},                    "Return sequence s with x inserted as its new first element."},
	{"print",            "procedure", "procedure print(integer fn, object x)",                      {{"integer fn", ""}, {"object x", ""}},                    "Print the Euphoria literal representation of x to file fn."},
	{"printf",           "procedure", "procedure printf(integer fn, sequence fmt, object values = {})", {{"integer fn", ""}, {"sequence fmt", ""}, {"object values", "{}"}}, "Print formatted output to file fn (note: %s stops at NUL bytes)."},
	{"profile",          "procedure", "procedure profile(integer state)",                           {{"integer state", ""}},                                   "Enable or disable runtime profiling (1 or 0)."},
	{"puts",             "procedure", "procedure puts(integer fn, object text)",                    {{"integer fn", ""}, {"object text", ""}},                 "Write a byte or byte sequence directly to file handle fn."},
	{"rand",             "function",  "function rand(object n)",                                    {{"object n", ""}},                                        "Return a random integer from 1 to n."},
	{"remainder",        "function",  "function remainder(object a, object b)",                     {{"object a", ""}, {"object b", ""}},                      "Return the remainder of dividing a by b."},
	{"remove",           "function",  "function remove(sequence s, atom start, atom stop = start)", {{"sequence s", ""}, {"atom start", ""}, {"atom stop", "start"}}, "Remove elements start..stop from sequence s."},
	{"repeat",           "function",  "function repeat(object item, atom count)",                   {{"object item", ""}, {"atom count", ""}},                 "Return a sequence containing count copies of item."},
	{"replace",          "function",  "function replace(sequence target, object repl, integer start, integer stop = start)", {{"sequence target", ""}, {"object repl", ""}, {"integer start", ""}, {"integer stop", "start"}}, "Replace slice start..stop of target with repl."},
	{"routine_id",       "function",  "function routine_id(sequence name)",                         {{"sequence name", ""}},                                   "Return integer ID of named routine visible in current scope, or -1."},
	{"sin",              "function",  "function sin(object x)",                                     {{"object x", ""}},                                        "Return the sine of angle x (in radians)."},
	{"sizeof",           "function",  "function sizeof(integer c_type)",                            {{"integer c_type", ""}},                                  "Return byte size of a C type constant (e.g. C_INT, C_POINTER)."},
	{"splice",           "function",  "function splice(sequence target, object what, integer idx)", {{"sequence target", ""}, {"object what", ""}, {"integer idx", ""}}, "Splice elements of what into target at position idx."},
	{"sprintf",          "function",  "function sprintf(sequence fmt, object values)",              {{"sequence fmt", ""}, {"object values", ""}},             "Format values according to fmt and return the resulting string."},
	{"sqrt",             "function",  "function sqrt(object x)",                                    {{"object x", ""}},                                        "Return the square root of x."},
	{"system",           "procedure", "procedure system(sequence cmd, integer mode = 0)",           {{"sequence cmd", ""}, {"integer mode", "0"}},             "Run a shell command."},
	{"system_exec",      "function",  "function system_exec(sequence cmd, integer mode = 0)",       {{"sequence cmd", ""}, {"integer mode", "0"}},             "Run a command and return its exit code."},
	{"tail",             "function",  "function tail(sequence s, atom n = length(s) - 1)",          {{"sequence s", ""}, {"atom n", "length(s) - 1"}},         "Return the last n elements of sequence s."},
	{"tan",              "function",  "function tan(object x)",                                     {{"object x", ""}},                                        "Return the tangent of angle x (in radians)."},
	{"task_clock_start", "procedure", "procedure task_clock_start()",                               {},                                                        "Resume the cooperative task scheduler clock."},
	{"task_clock_stop",  "procedure", "procedure task_clock_stop()",                                {},                                                        "Pause the cooperative task scheduler clock."},
	{"task_create",      "function",  "function task_create(integer rid, sequence args)",           {{"integer rid", ""}, {"sequence args", ""}},              "Create a cooperative task for routine_id rid."},
	{"task_list",        "function",  "function task_list()",                                       {},                                                        "Return IDs of active cooperative tasks."},
	{"task_schedule",    "procedure", "procedure task_schedule(atom task_id, object sched)",        {{"atom task_id", ""}, {"object sched", ""}},              "Schedule a cooperative task."},
	{"task_self",        "function",  "function task_self()",                                       {},                                                        "Return the ID of the currently running cooperative task."},
	{"task_status",      "function",  "function task_status(atom task_id)",                         {{"atom task_id", ""}},                                    "Return status of a cooperative task."},
	{"task_suspend",     "procedure", "procedure task_suspend(atom task_id)",                       {{"atom task_id", ""}},                                    "Suspend a cooperative task."},
	{"task_yield",       "procedure", "procedure task_yield()",                                     {},                                                        "Yield control to other cooperative tasks."},
	{"time",             "function",  "function time()",                                            {},                                                        "Return seconds elapsed since program start (or midnight)."},
	{"trace",            "procedure", "procedure trace(integer mode)",                              {{"integer mode", ""}},                                    "Control the interactive Euphoria debugger/tracer."},
	{"warning",          "procedure", "procedure warning(sequence msg)",                            {{"sequence msg", ""}},                                    "Emit a compile-time warning message."},
	{"xor_bits",         "function",  "function xor_bits(object a, object b)",                      {{"object a", ""}, {"object b", ""}},                      "Bitwise XOR of corresponding bits in a and b."}
}

--**
-- Return the full catalog of built-in types and subprograms.
public function all_entries()
	return ENTRIES
end function

--**
-- Look up a built-in entry by exact name. Returns the entry or `{}` if not found.
public function lookup(sequence name)
	for i = 1 to length(ENTRIES) do
		if equal(ENTRIES[i][B_NAME], name) then
			return ENTRIES[i]
		end if
	end for
	return {}
end function

--**
-- Return the number of cataloged entries (expected: 4 types + 95 subprograms = 99).
public function count()
	return length(ENTRIES)
end function
