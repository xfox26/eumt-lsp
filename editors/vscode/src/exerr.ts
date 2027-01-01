import * as path from 'node:path';

export type DiagnosticSeverity = 'error' | 'warning';

export interface StackFrame {
  file: string;
  line: number;
  column: number;
  routine?: string;
}

export interface ParsedError {
  kind: 'runtime' | 'compile' | 'warning';
  severity: DiagnosticSeverity;
  code?: string;
  file: string;
  line: number;
  column: number;
  routine?: string;
  message: string;
  stack: StackFrame[];
  rawHeader: string;
}

// Matches a header or stack-frame location with Windows (C:\... or C:/...), UNC (\\...), Linux (/...), or relative paths.
const LOCATION_RE =
  /^\s*(?:\.\.\.\s*called from\s+)?(.+?):(\d+)(?:\s+in\s+(?:function|procedure|type)\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*\(\s*\))?\s*$/;

const CALLED_FROM_RE =
  /^\s*\.\.\.\s*called from\s+(.+?):(\d+)(?:\s+in\s+(?:function|procedure|type)\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*\(\s*\))?\s*$/;

const ERROR_CODE_RE = /^\s*<(\d{4})>::\s*(.+?)\s*$/;
const CARET_RE = /^(\s*)\^/;
const VARS_DUMP_RE = /^(?:Public\s*&\s*Export\s*&\s*)?Global\s*&\s*Local\s+Variables\b/i;
const SEE_EXERR_RE = /^\s*-->\s*See\s+ex\.err\b/i;
const PRESS_ENTER_RE = /^\s*Press\s+Enter\b/i;

// Matches Euphoria's multi-line Warning block: Warning { ... }:
const WARNING_HEADER_RE = /^\s*Warning\s*(?:\{\s*([^}]*)\s*\})?:\s*$/i;

/**
 * Resolve a file path from an ex.err or eui diagnostic against the execution cwd.
 * Preserves Windows drive-letter/UNC paths verbatim even when running tests on Linux.
 */
export function resolveErrorFilePath(rawFile: string, cwd?: string): string {
  const trimmed = rawFile.trim().replace(/^"(.*)"$/, '$1');
  if (!trimmed) {
    return trimmed;
  }

  // Absolute Windows drive path (e.g. C:\foo\bar.e or C:/foo/bar.e) or UNC (\\server\share\...)
  if (/^[a-zA-Z]:[\\/]/.test(trimmed) || /^\\\\[^\\]+\\[^\\]+/.test(trimmed)) {
    return trimmed;
  }

  // Absolute POSIX path
  if (trimmed.startsWith('/')) {
    return trimmed;
  }

  if (cwd) {
    if (/^[a-zA-Z]:[\\/]/.test(cwd) || /^\\\\[^\\]+\\[^\\]+/.test(cwd)) {
      return path.win32.resolve(cwd, trimmed);
    }
    return path.resolve(cwd, trimmed);
  }

  return trimmed;
}

function isLikelyFilePath(candidate: string): boolean {
  const s = candidate.trim();
  if (!s) return false;
  // Avoid matching timestamps or prose containing a colon like "Error: 123"
  if (/^(?:error|warning|syntax error|note|info|http|https)$/i.test(s)) {
    return false;
  }
  return (
    /\.[a-zA-Z0-9]+$/.test(s) ||
    s.includes('/') ||
    s.includes('\\')
  );
}

function parseLocation(line: string): { file: string; line: number; routine?: string } | null {
  const m = LOCATION_RE.exec(line);
  if (!m) return null;
  const [, rawFile, lineStr, routine] = m;
  const lineNum = Number.parseInt(lineStr, 10);
  if (!Number.isFinite(lineNum) || lineNum < 1) return null;
  if (!isLikelyFilePath(rawFile)) return null;
  return {
    file: rawFile.trim(),
    line: lineNum,
    routine: routine || undefined
  };
}

function parseCalledFrom(line: string): StackFrame | null {
  const m = CALLED_FROM_RE.exec(line);
  if (!m) return null;
  const [, rawFile, lineStr, routine] = m;
  const lineNum = Number.parseInt(lineStr, 10);
  if (!Number.isFinite(lineNum) || lineNum < 1) return null;
  if (!isLikelyFilePath(rawFile)) return null;
  return {
    file: rawFile.trim(),
    line: lineNum,
    column: 1,
    routine: routine || undefined
  };
}

/**
 * Parse Euphoria `ex.err` content or `eui` / `eui -test` stdout+stderr text.
 */
export function parseExErr(text: string, cwd?: string): ParsedError[] {
  if (!text || !text.trim()) {
    return [];
  }

  const lines = text.split(/\r?\n/);
  const results: ParsedError[] = [];
  let i = 0;

  while (i < lines.length) {
    const line = lines[i];

    // Stop reading once we hit the variable dump section of ex.err
    if (VARS_DUMP_RE.test(line)) {
      break;
    }

    if (
      !line.trim() ||
      SEE_EXERR_RE.test(line) ||
      PRESS_ENTER_RE.test(line) ||
      WARNING_HEADER_RE.test(line)
    ) {
      i++;
      continue;
    }

    const loc = parseLocation(line);
    if (!loc || CALLED_FROM_RE.test(line)) {
      i++;
      continue;
    }

    const resolvedFile = resolveErrorFilePath(loc.file, cwd);
    const headerLines: string[] = [line];
    let column = 1;
    let code: string | undefined;
    let severity: DiagnosticSeverity = 'error';
    let kind: ParsedError['kind'] = 'runtime';
    let message = '';
    const stack: StackFrame[] = [];

    let j = i + 1;
    let sawSourceLine = false;

    while (j < lines.length) {
      const cur = lines[j];

      if (VARS_DUMP_RE.test(cur) || SEE_EXERR_RE.test(cur) || PRESS_ENTER_RE.test(cur)) {
        break;
      }

      if (!cur.trim()) {
        // Blank lines can appear between message, local arg echo, and `... called from` frames.
        // Look ahead to see if another stack frame follows.
        let k = j + 1;
        while (k < lines.length && !lines[k].trim()) k++;
        if (k < lines.length && CALLED_FROM_RE.test(lines[k])) {
          j = k;
          continue;
        }
        // If we haven't seen a message yet, skip leading blank line
        if (!message) {
          j++;
          continue;
        }
        break;
      }

      const frame = parseCalledFrom(cur);
      if (frame) {
        stack.push({
          ...frame,
          file: resolveErrorFilePath(frame.file, cwd)
        });
        headerLines.push(cur);
        j++;
        continue;
      }

      // Check if a brand-new unrelated error header starts here (e.g., multiple warnings/errors from eui)
      if (message && !CALLED_FROM_RE.test(cur) && parseLocation(cur)) {
        break;
      }

      const codeMatch = ERROR_CODE_RE.exec(cur);
      if (codeMatch && !message) {
        code = codeMatch[1];
        message = codeMatch[2].trim();
        if (/^warning\b/i.test(message)) {
          kind = 'warning';
          severity = 'warning';
        } else {
          kind = 'compile';
          severity = 'error';
        }
        headerLines.push(cur);
        j++;
        continue;
      }

      if (!message) {
        message = cur.trim();
        if (/^warning\b/i.test(message)) {
          kind = 'warning';
          severity = 'warning';
        }
        headerLines.push(cur);
        j++;
        continue;
      }

      // Compile error format: source snippet line followed by caret line `   ^`
      if (kind === 'compile' || kind === 'warning') {
        if (!sawSourceLine) {
          sawSourceLine = true;
          headerLines.push(cur);
          j++;
          continue;
        }
        const caretMatch = CARET_RE.exec(cur);
        if (caretMatch) {
          column = caretMatch[1].length + 1;
          headerLines.push(cur);
          j++;
          continue;
        }
      }

      // Runtime local parameter echo lines (indented) or continuation
      if (/^\s+/.test(cur)) {
        headerLines.push(cur);
        j++;
        continue;
      }

      break;
    }

    if (message) {
      results.push({
        kind,
        severity,
        code,
        file: resolvedFile,
        line: loc.line,
        column,
        routine: loc.routine,
        message,
        stack,
        rawHeader: headerLines.join('\n')
      });
    }

    i = j;
  }

  return deduplicateErrors(results);
}

/**
 * Parse JSON Lines diagnostics emitted by `eui -json` / `EX_ERR_JSON=1` (`[UP-IMP-001]`).
 */
export function parseJsonDiagnostics(text: string, cwd?: string): ParsedError[] {
  if (!text || !text.trim()) {
    return [];
  }
  const results: ParsedError[] = [];
  for (const rawLine of text.split(/\r?\n/)) {
    const trimmed = rawLine.trim();
    if (!trimmed.startsWith('{')) continue;
    let obj: Record<string, unknown>;
    try {
      obj = JSON.parse(trimmed) as Record<string, unknown>;
    } catch {
      continue;
    }
    if (typeof obj.message !== 'string' || !obj.message) continue;
    const rawFile = typeof obj.file === 'string' ? obj.file : '';
    const file = resolveErrorFilePath(rawFile, cwd);
    const line = typeof obj.line === 'number' && obj.line >= 1 ? Math.floor(obj.line) : 1;
    const column = typeof obj.column === 'number' && obj.column >= 1 ? Math.floor(obj.column) : 1;
    const severity: DiagnosticSeverity =
      typeof obj.severity === 'string' && obj.severity.toLowerCase() === 'warning'
        ? 'warning'
        : 'error';
    const kind: ParsedError['kind'] =
      obj.kind === 'compile' || obj.kind === 'warning' || obj.kind === 'runtime'
        ? obj.kind
        : severity === 'warning'
          ? 'warning'
          : 'runtime';
    const code = typeof obj.code === 'string' && obj.code ? obj.code : undefined;
    const routine = typeof obj.routine === 'string' && obj.routine ? obj.routine : undefined;
    const stack: StackFrame[] = Array.isArray(obj.stack)
      ? obj.stack
          .filter((f): f is Record<string, unknown> => typeof f === 'object' && f !== null)
          .map((f) => ({
            file: resolveErrorFilePath(typeof f.file === 'string' ? f.file : '', cwd),
            line: typeof f.line === 'number' && f.line >= 1 ? Math.floor(f.line) : 1,
            column: typeof f.column === 'number' && f.column >= 1 ? Math.floor(f.column) : 1,
            routine: typeof f.routine === 'string' && f.routine ? f.routine : undefined
          }))
      : [];

    results.push({
      kind,
      severity,
      code,
      file,
      line,
      column,
      routine,
      message: obj.message,
      stack,
      rawHeader: trimmed
    });
  }
  return deduplicateErrors(results);
}

/**
 * Convenience wrapper for parsing combined stdout/stderr from `eui` or `eui -test`.
 * Prefers structured JSON Lines from `eui -json` (`[UP-IMP-001]`) when present.
 */
export function parseEuiOutput(stdout: string, stderr: string, cwd?: string): ParsedError[] {
  const jsonErrors = parseJsonDiagnostics(stderr, cwd);
  if (jsonErrors.length > 0) {
    return jsonErrors;
  }
  const combined = [stderr, stdout].filter(Boolean).join('\n');
  const combinedJson = parseJsonDiagnostics(combined, cwd);
  if (combinedJson.length > 0) {
    return combinedJson;
  }
  return parseExErr(combined, cwd);
}

/**
 * Merge errors from multiple sources (e.g., ex.err preferred over stderr) without duplicates.
 */
export function mergeErrors(primary: ParsedError[], secondary: ParsedError[]): ParsedError[] {
  return deduplicateErrors([...primary, ...secondary]);
}

function deduplicateErrors(errors: ParsedError[]): ParsedError[] {
  const seen = new Set<string>();
  const out: ParsedError[] = [];
  for (const err of errors) {
    const key = `${err.file.toLowerCase()}:${err.line}:${err.column}:${err.message}`;
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(err);
  }
  return out;
}
