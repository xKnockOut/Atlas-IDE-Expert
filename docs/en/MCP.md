# MCP mode

*Deutsche Fassung: [MCP.md](../MCP.md)*

With `--mcp`, Atlas offers the symbol index of a project folder via the
Model Context Protocol (stdio, one JSON message per line). An AI assistant
can use it to answer questions about the project without reading source files in full.

```
claude mcp add delphi -- AtlasServer.exe --mcp --root C:\Projekte\App
```

`--root` is the folder with `atlas.json` or the .dproj; if omitted, the
current directory. `--log <Datei>` writes a log; stdout belongs solely
to the protocol.

Language (#1458): the descriptions of the tools and their parameters, notes and error messages
follow `--locale de|en`, otherwise `language` from the global `settings.json`, otherwise English.

If `--root` contains exactly one `.groupproj`, the server additionally indexes all
other projects of the group into the same index (`index.projectGroup`, on by default).
This way it also finds units contained only in another project of the group when
`project` in `atlas.json` points to a single project.

Path parameters (#99): relative to `--root` or absolute; they are normalised
(`..`, junctions, symlinks, subst drives resolved) and accepted only in the working folder
and in the project's search and library paths. Anything else
results in a tool error with a reason. Writing happens only in the working folder.

## Security (#99)

- Every tool is read-only, writing, or starts a process.
- `mcp.disabledTools` in `atlas.json` switches off tools individually, e.g.
  `"mcp": { "disabledTools": ["rename_symbol", "apply_code_action"] }`. Disabled
  tools are missing from `tools/list`; a call results in a tool error with a reason.
- With `--restricted` (#186) only read-only tools are available.
- Like the LSP server, the MCP server also reads the global file `%APPDATA%\Atlas\settings.json`
  (that is where `mcp.disabledTools` normally lives, as do index and hint settings). With
  `"mcp": { "globalSettings": false }` in `atlas.json` only the project file applies.
- Writing tools have `dryRun` with default `true`: they then only return the diff.
  With `dryRun: false` they write atomically: if a file has changed since it was read
  or has unsaved changes in the IDE (the IDE plugin reports this in
  `%LOCALAPPDATA%\Atlas\editor-dirty-<pid>.json`), nothing is written; if writing
  a file fails, the files already written are restored. Encoding and line endings
  are preserved (#121).
- If a file is open in an IDE with the Atlas plugin, the MCP server does not write it itself (#397):
  it puts the change into the plugin's inbox (`%LOCALAPPDATA%\Atlas\ide-edits\<pid>\`), which applies it
  to the buffer as one undo step and saves the file. The change appears
  immediately in the editor. If the plugin does not accept the job within 3 s, the MCP server writes
  the file itself as before; the IDE's reload then picks up the file.
- If such an open file has unsaved changes, the writing tools no longer refuse the change (#2605): the MCP
  server asks the plugin to hold it. With `assistants.editHoldModified` (default on) the IDE shows a notice
  “AI wants to change …” with “Save and apply”, “Open as comparison” and “Discard”; the Atlas status field counts
  waiting changes. The tool reports the file as “waiting for the user” and writes the other files; the assistant
  does not learn about the decision. If the change overlaps the human's changes, “Save and apply” opens the
  comparison instead of overwriting. With the setting off, the change is refused as before.
- Every job sent to the IDE (change, build, question, debugging) carries the assistant (#2616): `client` is the name
  from `initialize` (`clientInfo.name`), `session` a short id of the MCP process (4 characters, from process id and
  start time). This way the IDE tells two processes of the same client apart. The IDE shows older servers without
  these fields as “unknown assistant”. If the IDE refuses a build because it is building already, `build_project`
  names the assistant it is building for.
- Every writing call is logged with tool, parameters and changed files
  (`--log`).
- Findings after the change (#2603): with `dryRun: false`, `apply_code_action`, `fix_findings`, `format_code`,
  `extract_method` and `rename_symbol` check every changed file before and after writing like `get_diagnostics`
  and append “Findings after the change” to the answer: new findings with file:line, rule and text (at most 50,
  the rest counted), the number of fixed ones (the first ten with rule and line) and of unchanged ones; without
  new findings one line. Findings that only move because lines were inserted or deleted do not count as new (line
  offset from the diff); an equal finding in a changed line stays the same one. After writing, the text that is
  actually in the file or the editor buffer counts. If the IDE plugin refuses the change, the call fails as before
  without the section. Project-wide rules see the index before it is reloaded. Switch off:
  `"mcp": { "reportFindingsAfterEdit": false }`. `delphi://edits/last` returns the last evaluation.
- Questions before writing (#2620): when `rename_symbol` with `dryRun: false` finds inferred locations, Atlas asks
  whether to rename them too (“Rename all” / “Only certain locations”); `fix_findings` asks before writing to 5 or
  more files (“Write” / “Preview only”). If the client reported `capabilities.elicitation` at `initialize`, the
  question goes to it as `elicitation/create` (one required field `answer` with the answers as `enum`); otherwise
  it appears in the running IDE as with `ask_user`. Without either way the tools behave as before (only certain
  locations, or write without stopping). If the human declines or the time runs out, the careful outcome applies.
  Switch off: `"mcp": { "confirm": false }`.
- Protected files (#2608): `assistants.protected` in `atlas.json` lists files AI assistants must not change,
  each entry with a pattern (`path`, as in `architecture.exclude`: `*`, `**`, `?`, `/` or `\`, ignoring case,
  relative to the folder of `atlas.json`), a reason (`reason`) and the right way (`use`):
  ```json
  "assistants": { "protected": [
    { "path": "CHANGELOG.md", "reason": "Generated from fragments at release time",
      "use": "Add a fragment changelog.d/<issue>-<keyword>.md" },
    { "path": "**/*SchemaData.pas", "reason": "Generated by Tools/Update-ConfigDoc.ps1" }
  ]}
  ```
  If a change by `apply_code_action`, `fix_findings`, `format_code`, `extract_method` or `rename_symbol` hits a
  protected file, the call writes nothing, no other file either, and names all affected protected files with
  reason and way; `dryRun: true` names them in the preview already. `hook_check` reports an edit of a protected
  file with the assistant's own tools as an error (`"decision":"block"`) and refuses it beforehand as a
  PreToolUse hook with `mode: "pre"` (`"permissionDecision":"deny"`); the plugin `atlas` has both entries.
  `delphi://conventions` lists the files. Changes an assistant makes without Atlas and without hooks are not
  covered.

## Resources

| URI | Content |
|---|---|
| `delphi://conventions` | Project conventions as Markdown (#272): rule profile, format style, naming rules and every active check rule with severity and short text from the rule catalog, plus the protected files from `assistants.protected` (#2608). Read before writing, check with `check_code` afterwards |
| `delphi://stats` | Call statistics of this session (#2611): per tool, resource and prompt calls, errors, duration (median, longest) and response size (median, largest), conspicuous error rates with the last failed call and the history of the last 30 days (tools never called, often failed). See [Call statistics](#call-statistics-2611) |
| `delphi://build/last` | Result and compiler messages of the last build in the IDE, like `get_last_build` (#1357, with `mcp.prompts`) |
| `delphi://edits/last` | Findings after the last change by a writing tool of this MCP process (#2603): tool, time, files and the same section as in the answer; a notice before the first change |

Resource templates (#1357, `resources/templates/list`) are attached to a question in Claude Code with `@`, e.g. `@delphi:delphi://unit/UI.Auftrag`. The value in `{…}` may be %-encoded (`Source%2FA.pas`). Units and paths are treated like path parameters (#99): outside the working folder and its search and library paths, reading results in an error with a reason. The content is Markdown, at most 64 KB; beyond that it is truncated with a pointer to the tool for the full content.

| Template | Content |
|---|---|
| `delphi://unit/{name}` | Outline (`get_unit_outline`) and interface part of a unit; `name` is a unit name or a path |
| `delphi://form/{file}` | Component tree of a form (`get_dfm_info`); `file` is the .dfm/.fmx or the matching .pas |
| `delphi://findings/{file}` | Syntax errors and check rule findings of a file (`get_diagnostics`) |

The same rules as a short summary for the instruction file an AI assistant reads at start are written by `AtlasServer --write-instructions` (#2615, [Instructions for AI assistants](../features/en/Claude-Code.md#instructions-for-ai-assistants-2615)).

## Prompts

Prompts (#1357) are ready-made workflows. Claude Code shows them after `/` as commands `/mcp__delphi__<name>` with description and arguments. `prompts/get` returns a message with instructions and the results of the required tools; Claude does not have to ask for each one first, and every workflow is equally thorough every time. The tools run with the same rules as `tools/call`: disabled ones (`mcp.disabledTools`) are missing from the text with a reason; with `--restricted` the instructions offer no writing steps (no fixes, no `run_tests`, no commit; suggestions as a diff).

| Prompt | Arguments | What the message contains |
|---|---|---|
| `unit_review` | `unit` | Outline, findings (`get_diagnostics`), metrics above the limit (`get_metrics`), unused code (`find_unused_code`), `delphi://conventions`; instructions for a review by severity with suggestions and `check_code` before every change |
| `explain_form` | `file` | Component tree (`get_dfm_info`), event handlers with bodies from the unit (shared handlers once with all components), data bindings (`DataSource`, `DataField`, `Connection`, LiveBindings …); instructions for explaining the form |
| `write_tests` | `name` | Declaration (`get_declaration`), callers (`get_call_hierarchy`), impact with the existing tests (`get_impact`), the project's DUnitX conventions (`testUnits.pattern`, `.folder`, `.project`); instructions for new test methods in the matching test unit and a run with `run_tests` |
| `fix_finding` | `file`, `line`, optional `rule` | Explanation (`explain_finding`), code snippet ±8 lines with the line marked, available fixes (`apply_code_action` without `title`); instructions: first the cause, then the fix, then `check_code` |
| `prepare_commit` | optional `base` | Changed files according to Git or SVN (without `base` the uncommitted ones against HEAD, otherwise since branching off `base`), new findings only in changed lines (like `--changed-lines`), affected tests (with `get_affected_tests` from #1353, otherwise the pointer to `get_impact`), commit prefix of the current issue (`issues.commitPattern`, from the plugin in `<gitdir>/atlas-commit-prefix`); instructions for the check and the commit message |

Examples in Claude Code:

```
/mcp__delphi__unit_review UI.Auftrag
/mcp__delphi__explain_form Source\UI.Auftrag.dfm
/mcp__delphi__write_tests TAuftrag.Speichern
/mcp__delphi__fix_finding Source\UI.Auftrag.pas 42 empty-except
/mcp__delphi__prepare_commit main
@delphi:delphi://unit/UI.Auftrag Wo wird hier die Mehrwertsteuer berechnet?
```

The instructions are in German; with `"mcp": { "promptLanguage": "en" }` in English. `"mcp": { "prompts": false }` switches off prompts and templates: `prompts/list` and `resources/templates/list` are then empty, `delphi://build/last` is missing; the tools remain. Both keys are in the global `settings.json` (page *MCP*).

The project's own prompts are in `atlas.json` under `mcp.customPrompts`. Placeholders `{argument}` in the text are replaced (unknown ones remain), `include` appends results: `outline`, `diagnostics`, `metrics`, `unused`, `todos`, `form`, `impact`, `dependencies`, `conventions`, `lastBuild`. The contents take the argument `file`, `unit` or (for `impact`) `name`; for file contents a unit is resolved as in `unit_review`. The names of the built-in prompts are taken: a custom one with the same name is missing from the list.

```json
{
  "mcp": {
    "customPrompts": [
      {
        "name": "check_unit",
        "description": "Check a unit before the review",
        "arguments": [{ "name": "unit", "description": "Unit name", "required": true }],
        "text": "Check {unit}: findings first, then methods above the thresholds.",
        "include": ["diagnostics", "metrics"]
      }
    ]
  }
}
```

Prompts compared with the commands of the Claude Code plugin (`/atlas:bauen`): the plugin commands are workflows with hooks and tools on the machine (building, running tests); prompts are everything that gets its data from the server, and they work in every MCP program. They have no effect in the IDE plugin.

## Tools

| Tool | Parameters | Result |
|---|---|---|
| `batch` | `calls` (list of `{tool, args}`, at most 10), `format` (`markdown` or `json`) | Several read-only tool calls in one call (#2638): the comparison of the files with the index runs once before all calls, all see the same state. Header line “Indexstand hh:mm:ss · n Aufrufe · x ms” (index state, calls, time), then per call “## n tool” with the unchanged answer of the tool or “Fehler: …” (error). Writing and process tools, `batch` itself and switched-off tools (`mcp.disabledTools`, restricted mode) are refused per section; an error affects only its section. The calls run one after another; the time limit (`requestTimeoutMs`) and cancellation (`notifications/cancelled`) apply to the whole, finished sections stay, the rest is marked “nicht ausgeführt” (not run). More than 10 calls are a tool error. Above about 200 KB, sections that are too long are shortened and marked. `json`: `format`, `indexTime`, `elapsedMs`, `calls` with `tool`, `ok`, `result` or `error`, `skipped`, `truncatedFrom` |
| `find_symbol` | `name` or `signature`, `order` | Locations with kind, type, unit, file:line; without an exact hit, substring search. With `signature` instead of `name` routines and methods by signature (#2610): `fn(string, *, ...): Boolean` (`*` any type, `...` further parameters, without `: type` procedures too), matching exactly, via alias or type parameter, via ancestor; one line per hit with header, unit, file:line and closeness, at most 50. `order: "any"` = parameter order does not matter. Invalid pattern: message with column |
| `get_declaration` | `name` | Source text of the declaration, also from RTL/VCL; plus the section “Rationales:” (“Begründungen:” with German server texts, #1123) with `// WHY:`, `// HACK:`, `// NOTE:` … above the declaration and in the body of the implementation, per entry marker, line and text (off with `hints.rationale`) |
| `get_type_hierarchy` | `name` | Ancestors up to the root, descendants recursively |
| `get_component_info` | `name` | Published properties with type and default (explicit, implicit, `nodefault`, `stored`), events with signature, ancestor chain, palette page from `RegisterComponents`, package from `contains` of the .dpk; without sources a note instead of an empty list |
| `get_unit_outline` | `unit` | uses lists and symbols of a unit with line numbers |
| `find_references` | `name`, `access`, `unit`, `format` | Usages in the project with file:line and source line, grouped by access (#2994): “Schreibend” (writes: left side of an assignment, loop variable, `Inc`/`Dec`/`Include`/`Exclude`, `write` of a property), “Adresse oder Übergabe an var/out” (address: `@X`; `var`/`out` only with a resolved signature, otherwise “Art unbekannt”), “Aufrufe” (calls), “Lesend” (reads), “Typverweise” (type references); at most 200 per group. `access` (`read`, `write`, `call`, `address`, `type`, `unknown`, several with commas, default `all`) shows only these kinds and counts the rest (“Weitere: 8 mit access "read"”), `unit` only units whose file name contains the text, `format: "json"` gives `counts` and per hit `file`, `line`, `column`, `access`, `certain`, `reason`, `text`. In each group first the certain ones, then “Erschlossen, vor dem Umbenennen prüfen:” (inferred, check before renaming) with reason and explanation (interface, overridden method, unclear overload, unknown type, inactive branch, text), header line “n Verwendungen …, a sicher, b erschlossen” (#1119, `references` in atlas.json) |
| `find_value` | `value`, `systemColors` (default `false`), `unit` | Occurrences of a value in the project units in every notation (#2607): `value` is a number (`$00F0F0F0`, `0xFF`, `%1010`, `&17`, `1_000`, `-5`), a char (`#13`), `RGB(r, g, b)`, a named color (`clRed`), an index constant or a constant expression (`10 * 60 * 1000`). It finds numbers and chars with the same value (also as a 32-bit value: `$FFFFFFFB` = `-5`), constant expressions that give the value as a whole, constants with this value (notation "constant cName", also from other units; a name with different values does not count), `RGB(…)` and named colors; system colors only with `systemColors`. Comments, strings and library units do not count. Header "n occurrences of value ($hex) in m units:", per occurrence `file:line:column: text (notation) \| source line`, at most 200; `unit` only units whose file name contains the text. Unreadable value: error with reason |
| `get_call_hierarchy` | `name`, `direction` | Callers (`incoming`) and callees (`outgoing`), default both; inferred callers come after the certain ones with a reason (#1119); calls via an interface or a virtual method carry “[über Interface, n Umsetzungen]” or “[virtuell, n Umsetzungen]” (#1122) |
| `find_implementations` | `name` or `file`, `line`, `column`; `includeBody` (default `false`), `format` (`markdown` or `json`) | Implementations of an interface or virtual method (#2635): per implementation Class.Method, file:line of the body and the kind (implemented, overridden, abstract, reintroduce, hiding, method resolution `procedure IFoo.Bar = MyBar`, inherited from a class ancestor, delegated via `property … implements IFoo` to the class of the field, or only the property for an interface field), test units marked “(Test)” (`testUnits.pattern`, units of the test program). The same targets as “Go to implementation” in the editor and the same count as in `get_call_hierarchy`. For classes and interfaces the descendants or implementing classes. `includeBody` returns at most 20 lines per body, longer ones shortened with a note. `json`: `format`, `symbol`, `kind` (`interface`, `virtual`, `static`, `type`), `count` and `implementations` with `type`, `method`, `declaringType`, `kind`, `via`, `unit`, `file`, `line` (from 1), `hasBody`, `test`, with `includeBody` also `body`. Ambiguous name: list of matches with locations; unknown name: a note |
| `get_impact` | `name`, `depth` (1–5, optional), `format` (`text` or `json`) | Impact analysis (#1120): what is affected if the symbol changes. Callers and references, overrides, overridden base method, interface method and implementations, form bindings; as a tree by level and cause, inferred hits with a reason. Then the affected DUnitX tests and a line `run_tests tests: …` with the names for `run_tests`, at the end the limits reached (depth, 1000 places, 60 s). Without `depth`, `navigation.impactDepth` applies; `json` returns the same as `atlas/impact` |
| `search_meaning` | `query` (question or keywords, German or English), `limit` (1–100, default 20), `format` (`text` or `json`) | Search by meaning without AI (#2294): which routines and types of the project units match a question in words (“Where is the discount calculated?”)? One document per routine with a body and per type from the name (split by CamelCase, digits and runs of capitals, weight 3), XMLDoc (2), comments, string literals and context (class, unit; 1 each), umlauts folded, simple German and English word stems, filler words dropped. Ranking by BM25; synonyms (built-in list of German and English technical words, own ones in `navigation.meaningSynonyms`) count once per word and with 0.8; ties by name, file, line. Answer: header line with matches, documents and units, the words with their synonyms, per match rank, name, kind, file:line and reason (“Name: nachlass ≈ rabatt; Kommentar: preis”). The index is built on the first call and then updated per changed unit; library units do not count |
| `get_affected_tests` | `base` (Git ref or SVN revision; empty = `main` or `BASE`), `includeUncommitted` (default `true`), `depth` (1–5), `format` (`text`, `json` or `dunitx`; all optional) | Starts a process (git or svn, #1353): affected tests of a change. From the difference to the base (like `--changed`, according to `vcs.provider`) the changed routines, types and constants; changes in the interface count for the symbol, outside routines (uses, initialization) for the whole unit, `.dfm`/`.fmx` for the form class, `.inc` for the including units; empty lines and comments do not count. It traces their impact like `get_impact` up to the depth (default `tests.affectedDepth`, 3) and names the DUnitX tests as `Unit.Fixture.Methode` with a reason (changed place → path, inferred steps marked); if more than 80 % of a fixture is affected, the whole fixture. `json`: `run` fits directly into `run_tests.tests`, `all: true` with `reason` if all tests are needed (test program changed, analysis incomplete). `dunitx`: only the argument `--run:…` for the test EXE. Missing with `tests.affected = false` |
| `qualified_name` | `file`, `line`, `column`, `withParameters` (optional) | Fully qualified name of the symbol at the position, e.g. `Vcl.Controls.TControl.Paint`; with `withParameters`, for routines including parameter types |
| `get_diagnostics` | `file` (optional) | Syntax errors and rule findings of a file or of all project files |
| `hook_check` | `file`, `severity` (`error`, `warning`, `information`, `hint`; default `warning`), `mode` (`post`, default, or `pre`) | For Claude Code hooks: findings from `severity` upwards of a file just edited, as the output of a PostToolUse hook (`{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"…"}}`), so that Claude sees them right after Edit/Write. Empty (no notice) for files without the extension `.pas`, `.dpr`, `.dpk`, `.inc`, outside the workspace or without findings. Protected files (`assistants.protected`, #2608, any extension) are reported as an error (`"decision":"block"`); with `mode: "pre"` (PreToolUse) their edit is refused and nothing else is checked. The plugin `atlas` calls it via `hooks/hooks.json`; switch off with `"mcp": {"disabledTools": ["hook_check"]}` |
| `get_metrics` | `file` (optional), `format` (`markdown` or `json`) | Code metrics per method (#66): length in lines of code, nesting depth, cyclomatic and cognitive complexity, parameter count; report with the methods above a limit from `atlas.json` (rules `metric-*`, option `max`) or the metric data as JSON |
| `get_todos` | `file`, `unit`, `category`, `owner`, `keyword`, `includeDone` (all optional), `format` (`markdown` or `json`) | TODO overview (#68) of all files that the project model assigns to the project: `// TODO`, `// FIXME` and the format of the IDE's To-Do List `{ TODO 1 -oPerson -cKategorie : Text }` with priority, person and category, filtered by unit, category, person or marker; completed entries (`{ DONE … }`) only with `includeDone`. More markers via the option `keywords` of the rule `todo-comment`. Markdown with counts by category and person and one table per unit, or JSON (`format` 1, lines from 1) |
| `get_rationale` | `unit` or `name` | Rationale (#1123) of a unit (comments in the interface before the first type and all symbols with a location) or of a symbol (above the declaration and in the body of the implementation), per entry marker, line from 1 and text. Markers from `hints.rationaleMarkers` (default `NOTE`, `WHY`, `HACK`, `IMPORTANT`, `RATIONALE`); markers of the TODO overview never appear. Also works with `hints.rationale` off; can be switched off via `mcp.disabledTools` |
| `get_architecture` | `section` (`overview`, `central`, `subsystems`, `cycles`, `crossLinks`; default `overview`), `unit` (optional), `compareWith` (optional, path relative to the project), `resolution` (optional, 0.2 to 5.0; granularity of the subsystems for this call, otherwise `architecture.grouping.resolution`, #1366) | Architecture overview (#1118) from the uses graph: subsystems (Louvain groups of tightly connected units, oversized and loose ones subdivided and marked as “Teil von …” (part of), #1364; cross-cutting foundation units in the subsystem “Fundament” with a rule, #1365) with names, central units, cycles and cross links between subsystems, each with file:line of the uses entries; with `unit` the profile of a unit, with `architecture.explainAssignment` (default on, #1368) including the block “Assignment” (“Zuordnung” with German server texts): edges per subsystem (interface, impl., weighted sum; edges to the foundation “does not count”) and, for a close assignment, how many edges are missing for a switch; with `compareWith` (saved state from `AtlasServer --architecture <Datei.json>` or “Save state …”, #1121) the sections of the comparison: new and removed cycles, cross links and uses edges between subsystems, subsystem changes, grown central units, new and removed units and which kinds from `architecture.failOn` occur. Colours and names of the subsystems are aligned to the previous state as in the window (#1367, `architecture.grouping.keepPrevious`; line “Teilsysteme an Stand vom … angeglichen”). Scope (`architecture.scope`), library units and exclusions from `atlas.json`; the same numbers as the “Atlas architecture” window and `--architecture`. Not offered with `architecture.enabled` = false |
| `query_code` | `query` (query or `@name`; empty = short help with all sets, fields and predicates), `format` (`markdown` or `json`), `limit` (default 200) | Code queries over the index (#1351): `<Menge> where <Bedingung> [order by <Feld> [asc\|desc]] [limit n]` over `units`, `classes`, `records`, `interfaces`, `methods`, `routines`, `fields`, `properties`, `forms`; fields such as `name`, `unit`, `visibility`, `methods`, `lines`, `complexity`, `cognitive`, `nesting`, `params`, `callers`, `callees`, `overrides`, `uses`, `usedBy`, `ancestor`, `components`; predicates `inherits` (transitive), `implements`, `uses`, `calls`, `has attribute`, `signature matches 'fn(…)'` (routines and methods by signature as in `find_symbol`, #2610), comparisons, `like` with `*`/`?`, `and`, `or`, `not`, parentheses. Numbers as in `get_metrics` and `find_unused_code`; inferred calls (#1119) count and are marked. An error comes in German with column and suggestion. Saved queries from `queries` in `atlas.json` via `@name`. Read-only; missing with `query.enabled` off |
| `get_hotspots` | `level` (`unit` or `method`; default `unit`), `limit` (default 20), `months` (1–60; default `hotspots.months`), `section` (`hotspots` or `coupling`; default `hotspots`), `format` (`text`, `markdown`, `json`; default `text`) | Hotspots (#1354): units or methods that were changed often in the period and are complex at the same time (score = normalised changes × normalised cognitive complexity), with changes, authors, lines, trend of complexity compared with the state three months ago and last change from Git or SVN (`vcs.provider`, renames tracked); with `section` = `coupling` the change coupling: pairs with at least `hotspots.coupling.minCommits` shared commits and a share of at least 70 %, without a uses edge between them (without .pas/.dfm pairs, without commits with more than 50 files). Without version control a note instead of data; the same numbers as the “Atlas hotspots” window and `--hotspots`. Not offered with `hotspots.enabled` = false |
| `get_symbol_history` | `name` (routine, method or type, e.g. `TFoo.Bar`, `Bar` or `Unit.TFoo`), `limit` (1–200; default 20), `followMoves` (default `true`), `format` (`markdown` or `json`; default `markdown`) | History of a symbol (#2641): the commits that changed its lines (`git log -L` or `svn log --diff` over the range in the committed state), each with date, id, author, lines `+n −m`, first line of the message and issue ids (`#123`, `owner/repo#123`, `ABC-123` at the start of the message). With Git the search follows renames and moves into other units: if a commit introduces a routine, Atlas looks in the state before among the files of the same commit for a routine that is gone there afterwards and whose body is the same except for names (same short name from 80 %, other name from 95 % similarity), marks the commit as “renamed from …” or “moved from …” and continues with the predecessor (at most 10 times). Limits: `limit`, `requestTimeoutMs` and cancellation; the answer names a limit that was reached. Result remembered per state (HEAD). Without version control a note instead of an error; with SVN the line history only |
| `get_server_status` | `format` (`markdown` or `json`; default `markdown`) | Status of the Atlas server (#1356) with the same numbers as the IDE's “Atlas server” window: process, version, uptime, state (loading, ready, checking), memory per area (symbols, usages, library units, syntax trees, open documents, rest) against the budget, last check run with the 10 slowest units and rules, queue, cache hits and the slowest requests. The MCP process reads the last status of the IDE's server for the project folder from `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` (written by the server on every status query, at most 60 s old); if none is running, the status of this MCP process is returned. The first line or `source` names the source. Read-only; can be switched off via `mcp.disabledTools` |
| `find_unused_code` | `file` (optional), `format` (`markdown` or `json`) | Unused code (#64) of a file or of all project files with the index of all projects of the group, as in the editor: the findings of `unused-private-member`, `unused-public-member`, `unused-declaration` and `unused-unit` with line, column, rule and confidence, one section per file (at most 200 findings). Severity, `off`, options and `deadCode.keepAttributes`/`keepPatterns` from `atlas.json` apply. While projects are loading or the index is running, the project-wide rules stay silent; the report says so (JSON: `incomplete`) |
| `get_unit_dependencies` | `unit` (name or path), `direction` (`uses`, `usedBy`, `both`; default `both`), `transitive` (optional), `format` (`markdown` or `json`) | Dependencies of a unit from the uses graph (#64, #268): direct uses and the units that use it, each with section (`interface`/`implementation`), with `transitive` the closures in both directions, plus the cycles through the unit with the full path (pure interface cycles as compiler errors like F2047). Only units of the projects, without RTL/VCL |
| `find_path` | `from`, `to` (as for `find_symbol`: type, `TFoo.Bar`, routine, field, property or unit), `via` (optional: `uses`, `inherits`, `implements`, `hasField`, `parameter`, `result`, `calls`, `contains`, `library`; default all edge kinds, library units no pass-through), `maxSteps` (1–16, default 8), `all` (all equally short paths, at most 5) | Shortest path between two symbols or units (#1117) in one call: “Kürzester Weg (N Schritte):” (shortest path), per node symbol and file:line, per step edge kind (uses, inherits from, implements / implemented by, has field / of type, parameter of type, result of type, calls, contains) with location; only inferred edges (several implementations) carry `[erschlossen]`. Two stages: first over the index edges (bidirectional breadth-first search), call edges only for routines on candidate paths. Equally long paths sorted deterministically (ranking of edge kinds, then name). “Kein Weg in höchstens N Schritten.” (no path in at most N steps) is reliable; on time limit (`requestTimeoutMs`), cancellation (`notifications/cancelled`) or 20 000 nodes “Kein Weg gefunden in N Schritten (Suche nach X Knoten abgebrochen: Grund).”; ambiguous name: list of hits with locations. With `via: ["uses"]` the same result as the shortest path of the architecture map. Not offered with `navigation.symbolPath` = false |
| `split_unit` | `unit` (name or path), `maxLines` (optional; default the `unitLength` limit of the metrics), `format` (`markdown` or `json`) | Proposal to split a unit that is too large (#2154, stage 1 without changes): declarations (types, routines with their bodies, constants, variables) become nodes, references between them edges (inheritance threefold); Louvain groups of tightly connected declarations, small groups attached to the most connected one, groups with mutual references in the interface merged (no cycle in the interface). What many groups need goes into a group `<Unit>.Internals`. Per new unit the name, lines and members, the uses needed (interface or implementation), members that would have to become more visible than private/protected, and notes (merged, back references in the implementation part, over the limit); next steps via `refactor` (`moveClass`, `moveMember`) |
| `check_code` | `file`, `text`, `startLine`/`endLine` (optional) | Checks planned code without writing: syntax errors, rule findings, unresolvable identifiers. Without a range `text` is the whole unit, otherwise the replacement for lines `startLine`..`endLine` |
| `get_dfm_info` | `file` | Component tree of a text form with properties and events |
| `get_last_build` | `project` (optional) | Last build the user started in the IDE (via the IDE plugin, #556): result, kind, time, duration, project, configuration, platform, number of errors/warnings/hints and all messages with file, line, column (1-based), code and text; messages outside `--root` are left out. Without a build: “Noch kein Build …” (no build yet). Exchange via `%LOCALAPPDATA%\Atlas\build-*.json`, written by the LSP server |
| `get_current_issue` | `section` (`summary`, `checklist`, `body`, `comments`, `all`; default `summary`), `format` (`text` or `json`; default `text`) | Read-only (#2051): the started tracker issue of the working copy as the IDE plugin stores it after "Start" in `<gitdir>/atlas-current-issue.json` (next to `atlas-commit-prefix`, for worktrees in the worktree's folder). `summary`: key, title, tracker and project, state, milestone, branch, started and fetched time, checklist with done state, code references from the description (file, line, symbol) and only the length of the description; `body` the description as Markdown, `comments` the latest five comments. The file follows the cache of the issue preview: when someone ticks an item in the tracker, it shows here after the next refresh in the IDE. Without a started issue or with `issues.shareWithAssistants` off the file is missing and the tool says why. Never a token or attachment addresses; ticking and commenting are not possible |
| `get_last_tests` | `project`, `only` (`failed` (default), `flaky`, `slow`, `leaks`, `stale`, `all`), `max` (default 20, at most 500), `format` (`text`, `json`) (all optional) | Read-only (#2409): result of the last test run in the IDE without a new run. Test project, platform, configuration, time, duration and counts; per test message, file and line (at the failing statement when known), expected and actual, excerpt of the log per test and the marks newly red and green again (compared with the run before), flaky (red ones among the remembered runs), leak and stale (test unit saved since the run or modified unsaved in the IDE). Without `project` the newest run, preferably of a test project under `--root`; without a running IDE the last stored version with its time stamp. Beyond `max` only the count. Storage: `%LOCALAPPDATA%\Atlas\last-tests\<project>.json`, written by the plugin after every run (also partial runs and series; can be switched off with `tests.lastRun`). Afterwards `run_tests` with `tests` for the ones that matter |
| `get_ide_context` | `include` (list of `editor`, `selection`, `project`, `build`, `tabs`; default all), `ide` (process ID when several IDEs run; default newest state), `format` (`text`, `json`) (all optional) | Read-only (#2050): where the developer currently is in the IDE. The AI assistants module stores the state in `%LOCALAPPDATA%\Atlas\ide-context-<pid>.json`, written with a delay (500 ms quiet) only after a change of tab, method at the cursor, selection, active project or build, not while typing in the same method. Content: open file with line and column (from 1), unsaved yes/no, method from the outline; selection with range and text (shortened to `assistants.context.selectionMax`, without text when `assistants.context.selection` is off); active `.dproj` with configuration, platform and project group; last build with kind, counts and errors/warnings; tabs in their order; time and age of the state. Without an IDE "No IDE with the Atlas plugin found"; if an IDE runs without the module or with `assistants.context` off, the tool names the reason. Reading and checking code stays with the other tools |
| `ask_user` | `question`, `options` (at most 10; optional), `allowText` (default `false`), `timeoutSeconds` (10–3600, default 300) | Waits for the human (#2620): the question appears in the running IDE as a window “AI assistant asks” with the answers to choose from, a field for an own answer (with `allowText` or without `options`) and “Answer”, “Later”, “Cancel”. “Later” closes the window, the question stays in the Atlas status field (“AI: 1 question open”) and comes back with a click; further questions wait in turn. Result: the answer, declined (Cancel, pause for AI, IDE closed) or time ran out. If no IDE accepts the question within 3 s (no IDE with Atlas, AI assistants module not loaded or `assistants.questionsInIde` off), the tool tells the assistant to ask in the client. Exchange through `%LOCALAPPDATA%\Atlas\ide-questions\<pid>\` |
| `build_project` | `project`, `mode` (`make`, `build`, `check`; default `make`), `configuration`, `platform` (all optional) | Starts a process (#261): builds a project in the running RAD Studio IDE via the Atlas plugin (IOTAProjectBuilder), even without a command-line compiler (Starter Edition), and returns the result like `get_last_build`. The built project becomes the active project of the group (#2895); if no IDE with the Atlas plugin has it open but it lies under `--root`, the IDE whose active project lies under `--root` opens it according to `mcp.openProjects` (default `ask`: question through the client or in the window “AI assistant asks”; `always`, `never`); without `project` the active project if it lies under `--root`. Configuration and platform apply only to this build. Exchange via `%LOCALAPPDATA%\Atlas\ide-builds\<pid>\`; if the plugin does not accept the job within 5 s (switched off via “Builds for Claude Code”, debugger or another build active), the tool reports the reason |
| `run_tests` | `project`, `tests` (list of `Unit.Fixture` or `Unit.Fixture.Methode`), `build` (default `false`), `configuration`, `platform`, `timeoutSeconds` (default 600, at most 3600; all optional) | Starts a process (#69): runs the DUnitX tests of a test project. The test project is a `.dproj` under `--root` whose main file uses `DUnitX.TestFramework`; without `project` the only such one. The platform comes from the project (the file's default, otherwise the first enabled one; a Win64-only project runs as Win64), the test EXE from `DCC_ExeOutput` and the main file. An existing EXE runs without a compiler; with `build: true` it builds beforehand in the running IDE like `build_project` (without an IDE with the Atlas plugin it reports the reason; if the build fails, no tests run). Called with `--exitbehavior:Continue --xmlfile:<temp> [--run:…]`; the test program needs DUnitX's XML logger (`TDUnitXXMLNUnitFileLogger`, as in RAD Studio's template), otherwise `result: noReport` with the last lines of output. Result as JSON: `result` (`passed`, `failed`, `noTests`, `noReport`), project, configuration, platform, EXE, exit code, counts (`total`, `passed`, `failed`, `errors`, `skipped`, `durationMs`) and per failed test (at most 100) name, message, `expected`/`actual` (from “Expected … but got …”), file and line (1-based) of the method header. Runs via MCP do not appear in the project summary of the welcome page; only runs from the IDE do |
| `debug_start` | `project`, `configuration`, `platform`, `test` (`Unit.Fixture.Method`), `arguments`, `waitSeconds` (default 10, 0 to 300; all optional) | Starts a process (#1874): starts a project in the debugger of the running RAD Studio IDE via the Atlas plugin and waits for the first stop, the end or `waitSeconds`. Picks the IDE like `build_project`, makes the project the active project of the group and opens it according to `mcp.openProjects` when no IDE has it open (#2895); with `test` only this DUnitX test runs (`Unit.Fixture.Method`, `Fixture.Method` or `Fixture`), without `project` in the test project under `--root` that contains the fixture. Breakpoints that will not hit (#577) are not shown in a dialog for this start but reported once under `breakpointWarnings` (`file`, `line`, `reason`: `noCode`, `inactive`, `noDebugInfo`, `notInProject`, `unreadable`; `text`, `nextLine`); the IDE starts anyway. Result like `debug_state` with session id `session` and state `running`, `stopped` or `terminated`. Exchange via `%LOCALAPPDATA%\Atlas\ide-debug\<pid>\`; if the plugin does not accept the job within 5 s (“Debugging by AI assistants (MCP)” off, “Pause for AI”, the user is debugging), the tool reports the reason; if an earlier request is still unanswered there, it says so. Every accepted request gets an answer, also when it fails in the IDE or the start is cancelled |
| `debug_stop` | – | Starts a process (#1874): ends the program started by the AI assistant and removes its breakpoints (group `Atlas-KI`); breakpoints of the user stay |
| `set_breakpoint` | `file`, `line` (from 1), `condition`, `passCount` (default 0) | Starts a process (#1874): sets a breakpoint in the group `Atlas-KI` and returns `id`, `valid` (line with code, #577), file and line |
| `remove_breakpoint` | `id` or `all: true` | Starts a process (#1874): removes one or all breakpoints of the AI assistant; returns the number removed |
| `debug_continue` | `waitSeconds` (default 10, 0 to 300) | Starts a process (#1874): lets the stopped program run on and waits for the next stop, the end or `waitSeconds`; result like `debug_state` |
| `debug_step` | `kind` (`into`, `over`, `out`, `toLine`; default `over`), `file` and `line` (for `toLine`), `waitSeconds` | Starts a process (#1874): one step in the stopped program through the IDE's actions, then like `debug_continue` |
| `debug_state` | `frames` (default 20, 1 to 200), `locals` (default `true`) | Starts a process (#1874): state of the session (`state`: `none`, `running`, `stopped`, `terminated`); when stopped with `stop` (`reason`: `breakpoint`, `step`, `exception`, `pause`, `other`; for exceptions `exceptionClass` and `exceptionMessage`), `location` (file, line from 1), `frames` (per frame `file`, `line`, `header`, `own` for own code), `locals` (`name`, `type`, `value`) and `threads` (`id`, `name`, `current`); after a start once `breakpointWarnings` as with `debug_start` |
| `debug_evaluate` | `expression`, `sideEffects` (default `false`) | Starts a process (#1874): evaluates an expression in the current frame and returns `value` and `type`. Without `sideEffects` only fields and variables; the plugin refuses calls and assignments with a reason while the settings `debug.mcp.sideEffects` or `debug.mcp.modify` are off; a hint when access is missing (#840) |
| `get_profile` | `top` (default 10, at most 100), `unit`, `run`, `compareWith`, `format` (`text`, `json`), `ownCode` (default `true`) (all optional) | Read-only (#2057): profile of a run from “Run with profile” in the IDE. The most expensive methods by self share (samples in which they were computing) and total share (anywhere in the call stack), each with file and hottest line; with `ownCode` runs of RTL, VCL and other library frames count as the library routine that own code called. `unit` filters by unit or file name (part), `run` picks the run (empty = newest, `2` = second newest, or file name), `compareWith` compares with a second run (self share before → after, largest change first). Storage: `%LOCALAPPDATA%\Atlas\profiles\profile-<time>.json`, the last five runs are kept |
| `get_mutants` | `file`, `routine` (`TFoo.Bar` or `Bar`), `operators` (list of `boundary`, `equality`, `logical`, `not`, `arithmetic`, `increment`, `boolean`, `number`, `statement`, `exit`), `firstLine`, `lastLine` (from 1), `format` (`markdown`, `json`, `diff`; default `markdown`) | Mutants of a unit for mutation testing (#1460): one small change per place from the syntax tree (`<` ↔ `<=`, `=` ↔ `<>`, `and` ↔ `or`, remove `not`, `+` ↔ `-`, remove `+ 1`, `True` ↔ `False`, `0` ↔ `1`, remove a procedure call or assignment, `Exit(x)` → `Exit(Default(Type))`). Only active branches (symbols of the project), without `Assert`, logging calls, case labels and lines with `// atlas-ignore: mutation`. Does not build or test: for each mutant change the file, build with `build_project` and check with `run_tests`; `json` gives the offsets for that, `diff` one patch per mutant. The same mutants as `--mutate` |
| `suggest_test_cases` | `file`, `routine` (`TFoo.Bar` or `Bar`) or `line` (from 1, anywhere in the routine), `maxCases` (default 20, 1 to 200), `format` (`markdown`, `json`; default `markdown`) | Read-only (#2173): boundary cases of a routine as test cases. From the conditions on its parameters (comparison with a constant, `case` labels, `in [...]`, `SameText`/`StartsText`/`EndsText`/`ContainsText`/`Pos`, `Length`, `nil`, Boolean) values just before, on and after each condition (`>= 100` gives 99, 100, 101; a `case` with three of five enum values gives the three and one not named), with reason and line. In each case one parameter deviates, the others stay on a neutral value; `json` returns the values of all parameters per case. Values in DUnitX `[TestCase]` notation; `nil` cases fit no `[TestCase]` and are marked. Fields and function calls as a boundary yield nothing |
| `explain_compiler_message` | `code` (e.g. `E2010`; empty = from `message`), `message`, `file`, `line` (from 1), `column`, or `messages` (list of such messages, e.g. from `get_last_build`), `delphiVersion` (default from `atlas.json`, only for the DocWiki links), `format` (`text`, `json`; default `text`) | Read-only (#2621): explains compiler messages at their place. For each message the general explanation (name, cause, wrong/right example), the matching known Delphi pitfall with its mark in the code first (such as two method reference types of the same shape under Delphi 12, `TMonitor` from `Vcl.Forms`, `Exit([...])`, units Free Pascal does not require), the other pitfalls of the number as further causes, the Atlas rules that report the message while typing, and a fix: as a unified diff when Atlas knows it is safe (quick fixes of compiler messages, `System.` before `TMonitor`, missing unit in `uses`, `Exit([...])`), otherwise as text. Follow-up errors (`E2250` after `E2003`/`E2010`, `F2063`) are marked. If the file has shifted since the build, the tool looks for the name from the message nearby and gives the new line. Without `file` and `line` only the general explanation; an unknown number gives the DocWiki link. `get_last_build` and `build_project` carry `"explain": "explain_compiler_message"` on every message Atlas knows something about |
| `resolve_address` | `addresses` (required: hex numbers like `0045A1B2`, `$0045A1B2`, `0x…` or `module+$offset`, separated by spaces or commas), `map`, `exe`, `project`, `base` (all optional, one of `map`, `exe`, `project` needed) | Read-only (#74): resolves addresses from crash reports through the detailed linker map file (`DCC_MapFile=3`) into unit, routine, line and file in the project. Absolute addresses use the module base address (`base`, otherwise the preferred base from the EXE, otherwise from the map), `module+$offset` uses the offset; addresses of other modules and beyond the code stay open. With `exe` or `project` (EXE from the output folder, map next to it) it checks via the entry point that map and EXE belong to the same build and reports clearly otherwise |
| `analyze_report` | `text` or `file` (report), `map`, `exe`, `project`, `base` (optional, as for `resolve_address`) | Read-only (#74): analyzes a leak report (FastMM4/5 log, `ReportMemoryLeaksOnShutdown` message) or a crash report (madExcept, EurekaLog 6/7, JclDebug, exception message alone). Leaks: count per kind, with call stacks groups of equal stacks with creation site and file in the project. Crash: exception, crash address, affected location (first line with a file in the project, otherwise the first outside RTL and VCL), call stack of the exception thread and the other threads; with a map it resolves lines without debug information using the base addresses from the module list of the report |
| `explain_finding` | `file`, `line`, `rule` (optional) | Findings of a line as Markdown (#158): rule with description, code snippet with the line marked, before/after example from the rule catalog. |
| `search_atlas_docs` | `query` (question, keyword or id such as `method-order`, `editor.breadcrumbs`), `kind` (`rule`, `setting`, `window`, `feature`, `command`, `all`; default `all`), `language` (`de`, `en`; default `de`), `limit` (1–20, default 5), `format` (`text`, `json`; default `text`) | Read-only (#2376): searches the Atlas documentation, also without the repository (the index is embedded). Check rules with name, category, severity and the effective severity in the project with its origin (`rules`, group, `metrics`, profile); settings of both schemas with type, default, allowed values, page in the options dialog and, for server settings, the current value with its origin (atlas.json, settings.json, default); shortcuts (`command`) with their default; windows and sections of the feature pages with path, anchor and the settings they mention. The search weights id, name and heading above the body text, ignores case, umlaut spelling and filler words and finds German and English names. An exact id comes first and with the whole section (options, examples, sections that explain a setting); without hits the tool names similar ids. Values of plugin settings live in the IDE; the tool gives their default and an override from atlas.json |
| `rename_symbol` | `file`, `line`, `column`, `newName`, `dryRun` (default `true`) | Writing (#61): renames the symbol at the position project-wide, including `.dfm`/`.fmx` and automatically named event handlers; returns the diff of all files. Inferred places (via interface, overridden, unknown type, text) remain unchanged and are listed under “Nicht geändert, bitte prüfen” (not changed, please check, #1119) |
| `apply_code_action` | `file`, `line`, `title` (optional), `dryRun` (default `true`) | Writing (#61): without `title` lists the fixes of the line, with `title` (title or rule ID) applies the fix; returns the diff |
| `fix_findings` | `rules` (rule IDs or `all`), `file` (optional, otherwise all project files), `minConfidence` (`high`, `medium`; optional, never below `fix.minConfidence`), `dryRun` (default `true`) | Writing (#1352): applies all safe fixes of the rules, like `AtlasServer --check --fix`. Only findings from the confidence upwards whose fix is unambiguous and marked as safe (catalog field `safeFix`); overlapping fixes from back to front in up to 3 passes, files with new syntax errors remain unchanged. Returns a summary (fixes per rule, skipped items) and the diff; writes like `apply_code_action` (open files via the plugin, one undo step per file; files with unsaved changes are left untouched and are named) |
| `format_code` | `file`, `text` (optional), `startLine`/`endLine` (optional, from 1), `dryRun` (default `true`) | Writing (#1358): formats the unit according to the project's format rules (`format.*` in `atlas.json`, `.editorconfig`) like *Format document* in the IDE, entirely or only `startLine`..`endLine` (without `endLine` one line). With `text` (planned content of the whole unit, as for `check_code`) it returns the deviations and the formatted text and never writes; otherwise it shows the deviations (line and kind) and the diff, with `dryRun: false` it writes like `apply_code_action` (files open in the IDE via the plugin as one undo step, #397). It does not format files with syntax errors (tool error with line); `// atlas-format: off` … `on` remains unchanged. The file's line endings are kept; `format.endOfLine` is applied by `AtlasServer --check <Datei> --format-write` |
| `extract_method` | `file`, `startLine`, `endLine` (default `startLine`), `name` (default `ExtractedMethod`), `replaceDuplicates` (default `refactoring.extractMethodDuplicates`), `dryRun` (default `true`) | Writing (#2054): *Extract method* for the whole statements of the lines; parameters by data flow. With `replaceDuplicates` the same call also replaces textually equal places of the unit where the same method would result (same class, same meaning of the names, same parameter list); the report lists them. If the lines are not complete statements or extracting is not possible (Exit, `with`, Result …), the reason comes as a tool error. Writes like `apply_code_action` |
| `refactor` | `file`, `line`, `column` (from 1), `endLine`/`endColumn` (optional, selection), `kind`, `title`, `args` (object), `dryRun` (default `true`), `format` (`markdown`, `json`) | Writing (#2150): the refactorings of the editor's context menu. Without `kind` it lists the refactorings at the position with key, title and expected arguments with their defaults, blocked ones with the reason. With `kind` (key such as `changeSignature`, `extractInterface`, `safeDelete`, `moveMember`, `typeAlias`, `createOverload` … or the title) it runs the refactoring; `title` chooses among refactorings of the same kind, `args` replaces the plugin's questions (e.g. `name`, `scope`, `members` as ids or names, `parameters` as `[{origin?, name, type, modifier?, value?}]`); anything missing comes from the server's preparation. Unknown or wrongly typed arguments are a tool error with the expected form, as are failures of the refactoring. Actions with optional parts take `args.choices` (numbers from 1). Returns the diff of all files including new and deleted units and the notes of the refactoring; `format: json` returns the list or the changes as JSON. Writes like `apply_code_action`; new units are created as UTF-8 with BOM and added to the project as in the editor. Not included: disabling a warning (needs compiler messages) and refactorings that rename files |

## Call statistics (#2611)

Whether an AI assistant uses the Atlas tools and how well they help it, the MCP server counts per session (`mcp.statistics`, on by default). Every call of `tools/call`, `resources/read` and `prompts/get` is counted:

- Calls and errors: `isError` (domain error, switched-off tool) and exceptions (unknown resource, missing argument of a prompt).
- Duration and response size (bytes of the JSON answer), each as median over the last 1000 calls and maximum.
- The last failed call per name with its arguments (at most 500 characters per argument), so it can be reproduced in the MCP Inspector. Paths and text are marked as in the log; the anonymous diagnostic package replaces them.
- Resource templates count under their pattern (`delphi://unit/{name}`), not per unit. Offered tools are listed even without a call.
- An error rate above 20 % with at least 5 calls is conspicuous.

Where the numbers are:

| Place | Content |
|---|---|
| `delphi://stats` | Tables of the session, conspicuous tools, history |
| `get_server_status` | Section of the session (Markdown) or key `mcp` (JSON) |
| `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` | Section `mcp` of the MCP process's status file, renewed every 5 s (for AtlasMonitor and the "Atlas server" window) |
| `%LOCALAPPDATA%\Atlas\Status\mcp-stats.jsonl` | History: on exit one line per tool (also without calls) and per called resource or prompt with time, client, project folder and numbers, without arguments; lines older than 30 days are dropped on the next append |
| AtlasMonitor, tab "AI assistants" | All running MCP processes: on top per session client, process, start, project, calls and errors, below one table of all tools, resources and prompts with the same columns as `delphi://stats` and the last failed call; conspicuous error rates in red, on the right the details of the selected row with arguments and message in plain text. Renewed every 2 s |
| IDE window "Atlas server", tab "AI assistants" | The same table in the IDE (switchable with `server.statusWindow`), renewed every 5 s while the window is visible; at the bottom the full last failed call of the selected row. Only the status files are read, the IDE server need not run for it |
| Diagnostic package of the server | `server/mcp-<n>.json` per MCP process at the same folder; anonymous without paths, names and arguments |

Nothing of this goes to the network. What the assistant does outside Atlas (its own file search) is not visible to the server. With `"mcp": {"statistics": false}` in `atlas.json` nothing is counted and nothing is written; the setting applies from the next start of the MCP process. The tabs "AI assistants" then list such a process only as "does not count calls".

## Developing and testing tools

Test new or changed tools without Claude first (#1125). Two scripts, both under `pwsh` (Windows, Linux) and Windows PowerShell 5.1:

| Script | Purpose |
|---|---|
| `Tools/Start-McpInspector.ps1` | [MCP Inspector](https://modelcontextprotocol.io/docs/tools/inspector) against AtlasServer: tools, resources and input schemas as a client sees them, calls with your own arguments and the raw JSON-RPC messages |
| `Tools/Test-McpTools.ps1` | Trial run: every tool once with sample arguments in one server session, schema and response check, raw recording as JSON Lines |

This separates errors in the server from errors in the description or schema that merely cause Claude to call a tool incorrectly. Without `-Server`, the server is `Output\Win64\Debug\Bin\AtlasServer.exe`, under Linux `Output/Linux64/Bin/AtlasServer`, otherwise `AtlasServer` from the PATH. The Inspector needs Node.js 22.19 or later and is downloaded in a fixed version on the first call.

### MCP Inspector

```powershell
# UI in the browser: connect the server on the left, "Tools" on top, "Messages" on the right with every raw call
pwsh Tools/Start-McpInspector.ps1 -ProjectRoot Tests/Referenzprojekt

# UI in the terminal (SSH, cloud session)
pwsh Tools/Start-McpInspector.ps1 -Tui

# Command line, one call, result as JSON
pwsh Tools/Start-McpInspector.ps1 -Method tools/list -Strict
pwsh Tools/Start-McpInspector.ps1 -Method tools/call -Tool qualified_name -Arguments @{ file = 'Application/AtlasServer.dpr'; line = 1; column = 9; withParameters = $true }
pwsh Tools/Start-McpInspector.ps1 -Method resources/read -Uri delphi://conventions -Output conventions.json
pwsh Tools/Start-McpInspector.ps1 -Method prompts/get -Prompt unit_review -Arguments @{ unit = 'Shell.Mcp' }
pwsh Tools/Start-McpInspector.ps1 -Method resources/read -Uri delphi://unit/Shell.Mcp
```

- `-Strict` outputs the Inspector's schema check for `tools/list` (path, problem, suggestion) and ends with exit code 6 if a schema is not portable across clients.
- `-Arguments @{…}` only works from within PowerShell; from bash or cmd use `-ArgumentsJson '{…}'`, e.g. `pwsh Tools/Start-McpInspector.ps1 -ProjectRoot Tests/Referenzprojekt -Method tools/call -Tool get_impact -ArgumentsJson '{"name":"TKundenSuche.Suchen","depth":2}'`. Numbers, booleans, lists and objects arrive with their type either way (the Inspector converts according to the input schema).
- `-Restricted` starts the server with `--restricted` (read-only tools only), `-Log` with `--log`.
- The server starts via a generated session configuration (`--config`); switches like `--mcp` thus reach the server, not the Inspector. The Inspector keeps secrets only in memory (`MCP_INSPECTOR_SECRET_STORE=memory`); Atlas needs none.

Without PowerShell, e.g. in a cloud session with the Linux server:

```bash
npx -y @modelcontextprotocol/inspector@2.12.0 --cli AtlasServer --mcp --root . --method tools/call \
  --tool-name hook_check --tool-arg file=Application/Source/Shell/Shell.Mcp.pas
```

### Trial run of all tools

```powershell
pwsh Tools/Test-McpTools.ps1                       # all tools, folder Tests/Referenzprojekt
pwsh Tools/Test-McpTools.ps1 -Tool find_symbol -Arguments @{ name = 'TKundenSuche' }
pwsh Tools/Test-McpTools.ps1 -Tool run_tests -WithProcessTools -Arguments @{ tests = @('Unit.Fixture') }
pwsh Tools/Test-McpTools.ps1 -Tool batch -ArgumentsJson '{"calls":[{"tool":"find_symbol","args":{"name":"TKundenSuche"}}]}'
```

The script talks to the server directly via stdio. The index is built only once; the whole run takes a few seconds (the Inspector restarts the server for every command-line call). It checks:

- `initialize`, `tools/list`, `resources/list`, `resources/templates/list` and `prompts/list` answer without errors.
- Every tool has a description and an `inputSchema` of type `object`; every required parameter is in `properties`, every parameter has a description.
- Every tool answers its example without a JSON-RPC error, without `isError` and not empty, and the response contains the expected text.
- Every resource can be read.
- Every prompt has a description, every argument a description, and `prompts/get` with the example under `prompts` returns a non-empty message with the expected text; every template reads with the sample URI under `templates` (#1357). A prompt or template without an example makes the run fail.

The examples are in `Tools/Mcp/Werkzeug-Beispiele.json` and refer to the reference project (`Tests/Referenzprojekt`). Lines and columns are given there as placeholders (`{{zeile:procedure TRefAnzeige.SetStil}}`, `{{spalte:SetStil}}`) so that shifted lines do not break the examples. Tools with `"process": true` (`build_project`, `run_tests`) need the IDE or a test project and run only with `-WithProcessTools`. With `-Tool` and `-Arguments` (or `-ArgumentsJson`) the script calls one tool with your own arguments, including lists and objects, and prints the response. The reference project has its own `atlas.json` (`"project": "RefApp.dproj"`) so that the server loads a project there instead of taking over the repository's `atlas.json`.

The recording (`Output/Mcp/probe-<Zeit>.jsonl`) contains every message raw, one per line: `{"zeit":"…","richtung":"an Server"|"vom Server","nachricht":{…}}`. Exit code 0: everything fine, 1: findings, 3: server missing or not answering.

### Workflow for a new tool

1. Register the tool in `Shell.Mcp.pas`, logic in `Atlas.Common.Mcp.*` with DUnitX tests.
2. Add a row to the table above in the German [MCP.md](../MCP.md#werkzeuge); `TMcpShellTests.ToolsListMatchesDocumentation` checks it.
3. Enter an example in `Tools/Mcp/Werkzeug-Beispiele.json`; without an entry the trial run fails.
4. Build, then `pwsh Tools/Start-McpInspector.ps1 -Method tools/list -Strict` and `pwsh Tools/Test-McpTools.ps1`.
5. Edge cases in the Inspector by hand: missing required parameters, wrong types, unknown files, large results.

Things to watch:

- Description and parameter descriptions say when the tool helps and what it returns; Claude chooses based on these alone.
- Required parameters are listed in `required`; a missing required parameter returns an understandable error message (`EMcpToolError`), not an exception with a stack trace.
- Large results are limited (e.g. `MaxFindings`) and say how much was left out.
