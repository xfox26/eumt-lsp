import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { parseExErr, parseEuiOutput, resolveErrorFilePath } from '../src/exerr.ts';

describe('exerr parser', () => {
  it('parses real Linux multi-file runtime ex.err with call stack', () => {
    const sample = `/tmp/tmp.xJn1XKw5KE/helper.e:2 in function boom() 
attempt to divide by 0 
    x = 42'*'

... called from /tmp/tmp.xJn1XKw5KE/main.ex:3 in procedure run()  

... called from /tmp/tmp.xJn1XKw5KE/main.ex:5 


Public & Export & Global & Local Variables

 /tmp/tmp.xJn1XKw5KE/helper.e:
    y = 0
`;
    const errors = parseExErr(sample);
    assert.equal(errors.length, 1);
    const err = errors[0];
    assert.equal(err.kind, 'runtime');
    assert.equal(err.severity, 'error');
    assert.equal(err.file, '/tmp/tmp.xJn1XKw5KE/helper.e');
    assert.equal(err.line, 2);
    assert.equal(err.column, 1);
    assert.equal(err.routine, 'boom');
    assert.equal(err.message, 'attempt to divide by 0');
    assert.equal(err.stack.length, 2);
    assert.deepEqual(err.stack[0], {
      file: '/tmp/tmp.xJn1XKw5KE/main.ex',
      line: 3,
      column: 1,
      routine: 'run'
    });
    assert.deepEqual(err.stack[1], {
      file: '/tmp/tmp.xJn1XKw5KE/main.ex',
      line: 5,
      column: 1,
      routine: undefined
    });
  });

  it('parses real eui -test parse error with error code and caret column', () => {
    const sample = `/tmp/tmp.2bhYlUgQCP/bad_parse.ex:3
<0135>:: Syntax error - expected to see an expression, not 'end'
end procedure
   ^
`;
    const errors = parseEuiOutput(sample, '');
    assert.equal(errors.length, 1);
    assert.equal(errors[0].kind, 'compile');
    assert.equal(errors[0].severity, 'error');
    assert.equal(errors[0].code, '0135');
    assert.equal(errors[0].file, '/tmp/tmp.2bhYlUgQCP/bad_parse.ex');
    assert.equal(errors[0].line, 3);
    assert.equal(errors[0].column, 4);
    assert.equal(errors[0].message, "Syntax error - expected to see an expression, not 'end'");
  });

  it('parses real threadEU top-level type_check failure ex.err', () => {
    const sample = `/home/doug/.gemini/antigravity/brain/abc/test_http_loopback.ex:90
type_check failure, port is {1,38245} 


Public & Export & Global & Local Variables

 /home/doug/threadEU/include/std/memconst.e:
    DEP_really_works = 0
`;
    const errors = parseExErr(sample);
    assert.equal(errors.length, 1);
    assert.equal(errors[0].file, '/home/doug/.gemini/antigravity/brain/abc/test_http_loopback.ex');
    assert.equal(errors[0].line, 90);
    assert.equal(errors[0].routine, undefined);
    assert.equal(errors[0].message, 'type_check failure, port is {1,38245}');
  });

  it('parses Windows drive-letter paths and multi-level include stack', () => {
    const sample = `C:\\Users\\dev\\proj\\lib\\http.e:42 in function parse_header()
subscript value 5 is out of bounds, reading from a sequence of length 3
    line = "abc"

... called from C:\\Users\\dev\\proj\\server.ex:18 in procedure handle_req()

... called from C:\\Users\\dev\\proj\\main.ex:7

--> See ex.err
`;
    const errors = parseExErr(sample);
    assert.equal(errors.length, 1);
    const err = errors[0];
    assert.equal(err.file, 'C:\\Users\\dev\\proj\\lib\\http.e');
    assert.equal(err.line, 42);
    assert.equal(err.routine, 'parse_header');
    assert.equal(err.stack.length, 2);
    assert.equal(err.stack[0].file, 'C:\\Users\\dev\\proj\\server.ex');
    assert.equal(err.stack[0].line, 18);
    assert.equal(err.stack[1].file, 'C:\\Users\\dev\\proj\\main.ex');
    assert.equal(err.stack[1].line, 7);
  });

  it('parses Windows forward-slash paths and resolves relative paths against cwd', () => {
    const winFwd = parseExErr(`D:/work/app/main.ex:10\n<0074>:: Errors resolving the following references:\n`);
    assert.equal(winFwd.length, 1);
    assert.equal(winFwd[0].file, 'D:/work/app/main.ex');
    assert.equal(winFwd[0].line, 10);
    assert.equal(winFwd[0].code, '0074');

    const rel = resolveErrorFilePath('lib/helper.e', '/home/doug/proj');
    assert.equal(rel, '/home/doug/proj/lib/helper.e');

    const relWin = resolveErrorFilePath('lib\\helper.e', 'C:\\Users\\dev\\proj');
    assert.equal(relWin, 'C:\\Users\\dev\\proj\\lib\\helper.e');
  });

  it('parses warning codes with warning severity', () => {
    const sample = `/home/doug/proj/app.ex:12
<0228>:: Warning { unused }: local variable 'tmp' is never used
integer tmp = 1
        ^
`;
    const errors = parseExErr(sample);
    assert.equal(errors.length, 1);
    assert.equal(errors[0].kind, 'warning');
    assert.equal(errors[0].severity, 'warning');
    assert.equal(errors[0].code, '0228');
    assert.equal(errors[0].column, 9);
  });

  it('returns empty array for clean output without errors', () => {
    assert.deepEqual(parseEuiOutput('Hello, Euphoria MT!\nDone.\n', ''), []);
    assert.deepEqual(parseExErr(''), []);
  });

  it('parses structured JSON Lines emitted by eui -test -json ([UP-IMP-001])', () => {
    const jsonLine = JSON.stringify({
      severity: 'error',
      kind: 'compile',
      code: '0135',
      file: '/tmp/tmp.ewx5CKen92/bad.ex',
      line: 3,
      column: 4,
      message: "Syntax error - expected to see an expression, not 'end'",
      source_line: 'end procedure',
      stack: []
    });
    const errors = parseEuiOutput('', jsonLine + '\n');
    assert.equal(errors.length, 1);
    assert.equal(errors[0].kind, 'compile');
    assert.equal(errors[0].severity, 'error');
    assert.equal(errors[0].code, '0135');
    assert.equal(errors[0].file, '/tmp/tmp.ewx5CKen92/bad.ex');
    assert.equal(errors[0].line, 3);
    assert.equal(errors[0].column, 4);
  });
});
