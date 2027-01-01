# Prompt Inicial para o Antigravity — `eumt-lsp` + `eumt-vscode`

Você vai arquitetar e implementar o ambiente oficial de desenvolvimento para o **Euphoria MT 1.0.0** (com suporte também a OpenEuphoria 4.x vanilla), dividido em dois subprojetos desacoplados dentro de um monorepo:

1. **`eumt-lsp/` (Core neutro de OS, escrito em Euphoria MT):** servidor Language Server Protocol (LSP 3.17) multi-thread sobre `stdin`/`stdout` (JSON-RPC 2.0), responsável por análise léxica/sintática leve, resolução de `eu.cfg`/`EUINC`, indexação de símbolos (built-ins + includes + arquivo atual), suporte a templates `.eup` (`eu-web`), autocomplete, dicas de argumentos, hover, go-to-definition e diagnósticos.
2. **`eumt-vscode/` (Extensão leve para VS Code / VSCodium / Antigravity / Cursor, em TypeScript):** gramáticas TextMate precisas para Euphoria MT e `.eup`, client LSP fino que spawna o binário `eumt-lsp`, atalhos de execução/build e captura automática de `ex.err` com navegação direta para o arquivo e linha do erro.

O objetivo desta separação é manter toda a inteligência da linguagem em **Euphoria MT** (100% cross-platform Windows + Linux, reaproveitável no Neovim, Zed, Helix ou numa futura IDE nativa) enquanto entregamos imediatamente uma experiência completa de IDE no VS Code.

---

## 1. Ambiente, Restrições e Convenções

* **Runtime alvo:** Euphoria MT 1.0.0 (`eui`, `euc`), com compatibilidade para código OpenEuphoria 4.2 vanilla.
* **Plataformas obrigatórias:** Windows (x64) e Linux (x64/arm64). Todo caminho de arquivo deve normalizar separadores (`\` vs `/`) e URIs `file:///` corretamente nos dois sistemas.
* **Builds locais / WSL2:** sempre respeitar `-j2` e `USE_CCACHE=1` quando houver compilação C/translater (`euc`).
* **Bibliotecas do ecossistema disponíveis:** `eu-json` (para serialização/parse JSON-RPC), biblioteca padrão do Euphoria MT (`std/...`, `std/try.e`, threads nativas, channels, `shared_freeze()`). Evitar dependências externas pesadas no `eumt-lsp`.
* **I/O binário estrito no `eumt-lsp`:** no protocolo LSP, `Content-Length` conta **bytes**, não caracteres, e o separador é `\r\n\r\n`. No Windows, garantir que `stdin` e `stdout` operem em modo binário (`_setmode` / sem tradução automática de `\n` para `\r\n`) e nunca imprimir logs em `stdout` (usar apenas `stderr` ou arquivo de log quando `--log <path>` for passado).

---

## 2. Estrutura de Diretórios Esperada

```text
eumt-ide/
├── README.md
├── eumt-lsp/
│   ├── eu.cfg
│   ├── src/
│   │   ├── main.ex                 # CLI (--stdio, --log, --version) e loop JSON-RPC
│   │   ├── rpc.e                   # Leitura/escrita Content-Length + dispatch JSON-RPC 2.0
│   │   ├── uri.e                   # Conversão file:/// <-> path nativo (Windows e Linux)
│   │   ├── config.e                # Parser de eu.cfg, EUINC e diretórios de include
│   │   ├── eup_virtual.e           # Extrator de blocos <% %> de .eup preservando linha/coluna
│   │   ├── lexer.e                 # Tokenizador preciso de Euphoria MT (strings, comentários, hex/bin)
│   │   ├── parser.e                # Extração de AST/símbolos (procs, funcs, types, consts, enums, vars, includes, namespaces, docblocks)
│   │   ├── builtins_db.e           # Catálogo estruturado de built-ins do Euphoria MT (assinatura + docs)
│   │   ├── workspace_index.e       # Índice multi-thread (worker thread + snapshot seguro)
│   │   ├── providers/
│   │   │   ├── completion.e        # textDocument/completion (built-ins + includes + namespaces + local)
│   │   │   ├── signature.e         # textDocument/signatureHelp (dica de argumentos + activeParameter)
│   │   │   ├── hover.e             # textDocument/hover (assinatura + docblock --**)
│   │   │   ├── navigation.e        # textDocument/definition, references, documentSymbol
│   │   │   └── diagnostics.e       # Validação via `eui -test` com debounce/timeout + parser de saída
│   └── tests/
│       ├── test_rpc.ex
│       ├── test_lexer_parser.ex
│       ├── test_eup_virtual.ex
│       ├── test_completion_sig.ex
│       └── fixtures/               # Arquivos .e, .ex, .eup e eu.cfg de teste
└── eumt-vscode/
    ├── package.json                # Contributes: languages, grammars, commands, keybindings, settings, snippets
    ├── tsconfig.json
    ├── language-configuration.json # Auto-indentação, pares de blocos, comentários
    ├── syntaxes/
    │   ├── euphoriamt.tmLanguage.json
    │   └── euphoriamt-eup.tmLanguage.json
    ├── snippets/
    │   └── euphoriamt.code-snippets
    └── src/
        ├── extension.ts            # Ativação, cliente LSP (vscode-languageclient) e comandos
        ├── runner.ts               # Execução rápida (eui / euc), gerenciamento de processo e terminal
        └── exerr.ts                # Parser de ex.err + publicação de Diagnostics + salto automático ao erro
```

---

## 3. Especificação Técnica — Subprojeto 1 (`eumt-lsp`)

### 3.1. Protocolo LSP & Ciclo de Vida
Implementar sobre JSON-RPC 2.0 (`stdio`):
* `initialize` / `initialized` / `shutdown` / `exit`
* `textDocument/didOpen`, `textDocument/didChange` (Sync Full inicialmente, preparado para Incremental), `textDocument/didSave`, `textDocument/didClose`
* `workspace/didChangeConfiguration` e `workspace/didChangeWatchedFiles` (para recarregar `eu.cfg` ou arquivos alterados externamente)

### 3.2. Resolução de `eu.cfg` e `include`
* Ler arquivos `eu.cfg` na ordem de precedência padrão do Euphoria: pasta do arquivo atual, raiz do workspace, variável de ambiente `EUINC` e `eu.cfg` do diretório de instalação do `eui`.
* Suportar diretivas `-i <path>` e seções `[all]`, `[interpret]`, `[translate]`, `[windows]`, `[unix]` / `[linux]`.
* Resolver `include foo/bar.e` e `include foo/bar.e as fb` mantendo o mapeamento de namespaces locais e `namespace <nome>` declarado no topo dos módulos.

### 3.3. Parser de Símbolos e Docblocks
Extrair com precisão (sem travar em código incompleto enquanto o usuário digita):
* Declarações: `procedure`, `function`, `type` (com modificadores `public`, `export`, `global`, `override`), lista completa de parâmetros com tipos e valores padrão (`integer timeout = 30`).
* Declarações de dados: `constant`, `enum`, variáveis de módulo (`atom`, `integer`, `sequence`, `object`, tipos customizados) e variáveis locais dentro do escopo da rotina ativa.
* Diretivas `include ... [as ...]` e `namespace ...`.
* Comentários de documentação imediatamente acima da declaração (`--**`, `--` contíguos ou `/* ... */`) para exibição no `hover` e `completion`.

### 3.4. Indexação Multi-Thread
* Usar uma worker thread dedicada do Euphoria MT para indexar a stdlib e os diretórios `-i` do workspace em background logo após `initialized`.
* Responder imediatamente a requisições do editor sem bloquear na indexação inicial, publicando snapshots seguros do índice (via channel/mutex ou `shared_freeze()`).

### 3.5. Suporte Nativo a `.eup` (`eu-web`)
* Ao receber documentos com extensão `.eup` (languageId `euphoriamt-eup`), passar pelo módulo `eup_virtual.e`:
  * Substituir todo texto fora de `<% ... %>`, `<%= ... %>` e `<%- ... %>` por espaços (`' '`), preservando rigorosamente todas as quebras de linha (`\n`).
  * Substituir os próprios delimitadores `<%`, `<%=`, `<%-`, `%>` por espaços (ou expressão válida no caso de `<%=`) mantendo o mesmo comprimento em caracteres.
  * Resultado: o lexer/parser enxerga código Euphoria puro com **exatamente as mesmas coordenadas `(line, character)`** do arquivo `.eup` original, entregando autocomplete, dicas de argumentos, hover e go-to-definition dentro de templates web.
  * Se o cursor estiver fora de uma tag `<% ... %>`, não sugerir símbolos Euphoria (deixar o HTML limpo).

### 3.6. Provedores LSP Obrigatórios
1. **Autocomplete (`textDocument/completion`):**
   * Trigger characters: `:`, `.` (para namespaces e acesso futuro) + acionamento normal por prefixo.
   * Quando precedido por `ns:`, filtrar apenas símbolos `public`/`export`/`global` do módulo importado com aquele namespace.
   * Retornar `kind` correto (Function, Method/Procedure, Constant, EnumMember, Variable, Keyword, TypeParameter/Class), `detail` (assinatura) e `documentation`.
2. **Dicas de Argumentos (`textDocument/signatureHelp`):**
   * Trigger characters: `(`, `,`.
   * Rastrear profundidade de parênteses/colchetes/chaves e strings para calcular corretamente `activeParameter` mesmo em chamadas aninhadas como `foo(bar(1, 2), |)`.
   * Funcionar para built-ins, rotinas importadas via `include` e rotinas declaradas no próprio arquivo.
3. **Hover (`textDocument/hover`):**
   * Mostrar assinatura formatada em bloco de código `euphoriamt` + docblock extraído + arquivo de origem.
4. **Navegação (`definition`, `references`, `documentSymbol`):**
   * `F12` em chamada de rotina/constante/tipo pula para a declaração (mesmo em outro arquivo da stdlib ou lib do bundle).
   * `F12` sobre o caminho de um `include "foo.e"` abre diretamente `foo.e`.
   * `documentSymbol` popula o painel *Outline* do VS Code.
5. **Diagnósticos ao Vivo (`publishDiagnostics`):**
   * Ao abrir/salvar (configurável), executar `eui -test <arquivo>` (somente para `.e`/`.ex`/`.exw`/`.exu`, passando `-c <eu.cfg>` se aplicável) com timeout curto (ex.: 3s) em thread separada.
   * Parsear erros de sintaxe/compilação da saída do `eui` e publicar diagnósticos na linha/coluna exata.

---

## 4. Especificação Técnica — Subprojeto 2 (`eumt-vscode`)

### 4.1. Gramáticas TextMate (Syntax Highlight Preciso)
1. **`syntaxes/euphoriamt.tmLanguage.json` (`source.euphoriamt`):**
   * Extensões: `.e`, `.ex`, `.exw`, `.exu`.
   * Cobrir todas as keywords do OpenEuphoria 4.2 + extensões do Euphoria MT (`try`, `catch`, `finally`, `throw`, além de `if/then/elsif/else/end`, `for/to/by/do`, `while/loop/until`, `switch/case/fallthru`, `procedure/function/type/return`, `public/export/global/override/namespace/include/with/without`, `ifdef/elsifdef/elsedef`, `routine_id`, `and/or/xor/not`).
   * Tipos nativos (`atom`, `integer`, `sequence`, `object`, `enum`).
   * Strings com escapes (`"..."`), caracteres (`'a'`), raw strings (`"""..."""`, `` `...` ``).
   * Comentários de linha (`--`), docblocks (`--**`) e blocos aninhados (`/* ... */`).
   * Literais numéricos: decimais, floats científicos, hex (`#1A2B`, `0x1A2B`), binários (`0b1010`), octais (`0t755`), com separador `_`.
   * Destaque de namespaces (`web:get`, `std:sort`) e chamadas de rotina.
2. **`syntaxes/euphoriamt-eup.tmLanguage.json` (`text.html.eup`):**
   * Extensão: `.eup`.
   * Baseada em `text.html.basic` (herdando HTML, CSS e JS embutidos) com regras de embed para:
     * `<%# ... %>` -> comentário de template
     * `<%= ... %>` e `<%- ... %>` -> expressão Euphoria MT (`include: source.euphoriamt`)
     * `<% ... %>` -> bloco de código Euphoria MT (`include: source.euphoriamt`)

### 4.2. Execução Rápida e Captura Automática de `ex.err`
* **Comandos e atalhos:**
  * `eumt.runFile` (**`F5`** ou **`Ctrl+Shift+R`** quando o foco estiver em editor `euphoriamt`): executa o arquivo atual com `eui`.
  * `eumt.runInTerminal`: executa no Terminal Integrado (para scripts interativos que leem `stdin`).
  * `eumt.testFile`: roda `eui -test` no arquivo atual.
  * `eumt.translateFile`: roda `euc` no arquivo atual.
  * `eumt.openLastExErr`: abre/inspeciona o último `ex.err` do workspace.
* **Fluxo de captura do `ex.err` (`src/exerr.ts`):**
  1. Antes de executar `eui`, verificar se existe `ex.err` no diretório de execução e registrar seu `mtime` (ou removê-lo se `eumt.cleanExErrBeforeRun` estiver ativo).
  2. Executar `eui` capturando `stdout`/`stderr` no Output Channel `"Euphoria MT"`.
  3. Ao finalizar, se o código de saída for diferente de 0 ou se um novo `ex.err` tiver sido gravado:
     * Parsear o cabeçalho do `ex.err` (suportando caminhos Windows `C:\...\foo.e:42` e Linux `/.../foo.e:42`, erro de tempo de execução e erro de parse/compilação).
     * Extrair a mensagem de erro principal e **toda a call stack** (`... called from <file>:<line> in <routine>()`).
     * Publicar os diagnósticos na `DiagnosticCollection("eumt-exerr")` (aparecendo na aba *Problems* com link direto para cada arquivo envolvido).
     * Se `eumt.autoOpenExErr` for `true` (padrão), **abrir automaticamente o arquivo onde o erro ocorreu** (mesmo que seja outro arquivo de biblioteca/include), posicionar o cursor na linha/coluna exata, centralizar o editor (`revealRange`) e exibir uma notificação discreta com botão `"Ver ex.err completo"`.

### 4.3. Configurações (`contributes.configuration`) e Snippets
* Configurações:
  * `eumt.executablePath` (padrão `"eui"`)
  * `eumt.compilerPath` (padrão `"euc"`)
  * `eumt.lspPath` (caminho para `eumt-lsp`; fallback automático para binário empacotado em `bin/` ou `eui <path>/main.ex`)
  * `eumt.euCfgPath` (opcional, caminho explícito de `eu.cfg`)
  * `eumt.autoOpenExErr` (boolean, padrão `true`)
  * `eumt.cleanExErrBeforeRun` (boolean, padrão `true`)
  * `eumt.diagnosticsOnSave` (boolean, padrão `true`)
* Snippets (`snippets/euphoriamt.code-snippets`): `proc`, `func`, `type`, `try`, `thread`, `chan`, `eup` (`<% ... %>`), `eup=` (`<%= ... %>`).

---

## 5. Plano de Implementação em Fases (Entregáveis Incrementais)

Execute em fases sequenciais, validando cada fase antes de avançar:

* **Fase 1 — Gramáticas TextMate + Extensão Base (`eumt-vscode`):**
  * Criar `package.json`, `language-configuration.json`, `euphoriamt.tmLanguage.json`, `euphoriamt-eup.tmLanguage.json` e snippets.
  * Validar o highlight em arquivos de exemplo reais (`.e`, `.ex` com threads/`try`, e `.eup` do `eu-web`).
* **Fase 2 — Runner + Parser de `ex.err` (`eumt-vscode`):**
  * Implementar `runner.ts` e `exerr.ts` com testes unitários cobrindo exemplos reais de `ex.err` (Windows com drive `C:\`, Linux com `/`, erro em arquivo incluído com múltiplos níveis de call stack).
  * Confirmar abertura automática do arquivo de origem do erro e limpeza de diagnósticos em execuções bem-sucedidas.
* **Fase 3 — Core `eumt-lsp` (Transporte JSON-RPC + Lexer/Parser + `eu.cfg`):**
  * Implementar `rpc.e` (modo binário seguro), `uri.e`, `config.e`, `lexer.e`, `parser.e`, `eup_virtual.e` e `builtins_db.e`.
  * Criar suíte de testes em `eumt-lsp/tests/` validando parse de rotinas, parâmetros com default, namespaces, docblocks e mapeamento de linha/coluna de `.eup`.
* **Fase 4 — Provedores LSP + Indexação Multi-Thread:**
  * Implementar `workspace_index.e` com thread dedicada, `completion.e`, `signature.e`, `hover.e`, `navigation.e` (`definition`, `references`, `documentSymbol`) e `diagnostics.e` (`eui -test`).
  * Integrar `eumt-lsp` ao cliente LSP em `eumt-vscode/src/extension.ts`.
* **Fase 5 — Empacotamento e Testes End-to-End:**
  * Scripts de build para compilar `eumt-lsp` via `euc` (Windows + Linux) e empacotar a extensão `.vsix` via `vsce`.
  * Teste end-to-end completo: abrir projeto com `eu.cfg`, testar autocomplete de built-in + `include` + local + `.eup`, signature help, `F12`, `F5` com captura de `ex.err` abrindo arquivo incluído.

Comece pela **Fase 1** criando a estrutura do monorepo e apresentando um plano curto dos arquivos que vai criar antes de escrever o código.
