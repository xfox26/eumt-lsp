# INSIGHTS — Descobertas Técnicas Verificadas

Formato: `[INS-NNN] Título` — Data, Evidência (caminho/comando), Descoberta.

---

### `[INS-001]` `threadEU/source/keylist.e` é a fonte autoritativa de keywords e built-ins
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/keylist.e` (242 linhas)
- **Descoberta:** Contém todas as `SC_KEYWORD` e `SC_PREDEF` (incluindo `K_NUM_ARGS`, `K_CODE`, `K_DEF_ARGS` para argumentos padrão como `printf`, `find`, `match`, `open`, `system`, `head`, `tail`, `remove`, `replace`, `c_func`, `c_proc`, etc.). Ideal para gerar/conferir `eumt-lsp/src/builtins_db.e` e a gramática TextMate sem erros ou alucinações.

### `[INS-002]` `eu-web` faz hoist de `include` dentro de `<% ... %>`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/eu-web/include/ext/web/compiler.e` (linha 510)
- **Descoberta:** Templates `.eup` podem conter declarações `include ...` dentro de blocos `<% ... %>`; o `eup_virtual.e` e o `parser.e` devem extrair esses `include`s normalmente ao mascarar o HTML externo.

### `[INS-003]` `ext/json` (`eu-json`) oferece 3 camadas em `include ext/json/json.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/eu-json/include/ext/json/json.e`
- **Descoberta:** `namespace json` já está instalado em `/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/include/ext/json/`. Expõe API simples (`json_decode`, `json_get`, `json_encode`, `json_encode_map`), API completa com handles/RFC 6901/JSON5 (`doc.e`) e helpers threaded (`json_load_frozen` via `shared_freeze()`).

### `[INS-004]` Repositório legado `xfox26/language-Euphoria` no GitHub
- **Data:** 2027-01-01
- **Evidência:** `gh repo list xfox26 --limit 15`
- **Descoberta:** Existe um repositório antigo do próprio usuário (`xfox26/language-Euphoria`, atualizado há ~10 anos). Pode servir como referência histórica opcional para a gramática TextMate, se relevante.

### `[INS-005]` Ambiente Euphoria MT local é zero-config
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/bin/eu.cfg`
- **Descoberta:** `bin/eu.cfg` contém apenas `[translate] -arch X86_64 -gcc -con`. Os caminhos de `include`, `eudir` e `lib` são auto-resolvidos pelo binário (`[EINS-016]`). Em `eumt-lsp/src/config.e`, é importante inferir o `include/` relativo ao diretório pai do binário `eui` quando `eu.cfg` não listar `-i`.

### `[INS-006]` `namespace` e `as` são keywords contextuais em `threadEU/source/scanner.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/scanner.e` (linhas 626, 2210, 2271)
- **Descoberta:** Embora não estejam em `keylist.e`, `namespace` (declaração de módulo) e `as` (cláusula de `include foo.e as ns`) são reconhecidas contextualmente pelo scanner/parser. Incluir ambas na gramática TextMate (com escopo contextual quando apropriado) e no `lexer.e`/`parser.e`.

### `[INS-007]` Literais string/numéricos reais em `threadEU/source/scanner.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/scanner.e` (linhas 147, 1000–1015, 1159–1188, 1566–1575, 2104)
- **Descoberta:** Além de `#`/`0x`/`0b`/`0t`, o scanner suporta `0d` decimal explícito, separador `_`, strings raw `"""..."""` e `` `...` ``, e strings de bytes `x"..."` e `b"..."`. Já coberto em `euphoriamt.tmLanguage.json` e deve ser suportado também em `src/lexer.e` na Fase 3.

### `[INS-008]` Injection grammar necessária para `<%= ... %>` dentro de atributos HTML em `.eup`
- **Data:** 2027-01-01
- **Evidência:** `editors/vscode/scripts/validate-grammars.mjs` (teste em `<a href="<%= url %>">`)
- **Descoberta:** Sem uma injection grammar (`injectTo: ["text.html.eup"]`), o escopo de string `"..."` de `text.html.basic` captura `<%= url %>` antes das regras principais de `text.html.eup`. Resolvido com `syntaxes/euphoriamt-eup.injection.tmLanguage.json` e verificado via `vscode-textmate` + `vscode-oniguruma`.
