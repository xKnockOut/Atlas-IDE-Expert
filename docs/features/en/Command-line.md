# Command line

Back to the [README](../../../README.md)

## Logging and diagnostics

| Parameter | Meaning |
|---|---|
| `--log <file>` | log file, appended; paths, project, unit and user names and messages are replaced by IDs (`datei#3`, `name#2`, `wert#1`, #1478) |
| `--log-names` | write the log file and `--timings` with real paths and names (local debugging only) |
| `--log-level <level>` | `debug`, `info` (default), `warning`, `error`; applies to the log file and `window/logMessage` |
| `--trace <file>` | trace of all JSON messages (`-->` received, `<--` sent) |

- Values also work with `=` (`--log=server.log`).
- `--stdio` and `--clientProcessId`, appended by editors, are ignored.

## Index cache

- `AtlasServer.exe --clear-cache` deletes all index caches under `%LOCALAPPDATA%\Atlas` that no running instance uses.
- The folder is limited to 1024 MB anyway (`index.cacheMaxMb`); the caches unused longest go first.

## Linter mode

`AtlasServer.exe --check <target>` checks without an editor.

- The target can be:
  - a `.dproj` (main file and units)
  - a folder (all `.pas`, `.dpr` and `.dpk` below)
  - or a file
- `atlas.json` in the target's folder applies as in the editor.
- If it is missing, the former `delphi-lsp.json` applies (likewise `delphi-lsp-baseline.json` for the baseline).

### Symbol index (#1112)

- The linter loads the same symbol index as the editor:
  - the target's project
  - and, with `index.projectGroup`, the other projects of the group
  - from the index cache if it is current
- Rules that need types from other units (for example ownership of fields whose type is declared elsewhere, or `case` over an enumeration from another unit) therefore report the same findings as in the IDE.
- Without a project file the check runs without the index (stderr says so).
- The MCP server checks with the same index (`get_diagnostics`, `check_code`, `explain_finding`).
  - While it is still loading, `get_diagnostics` says that findings needing the index may be missing.

### Runtime

- **One evaluation per unit (#1322):** a check run evaluates each unit once and shares the result with all rules.
  - Before, rules that ask for the type of many expressions (ownership, casts, typed expressions) extracted the whole unit again for every question, so large units took quadratic time.
  - In the IDE this cost CPU on every change as well.
- **Token search (#1323):** the token at a position is found by binary search instead of a scan from the start of the file, which large constant arrays made quadratic as well.
- Measured with the Linux build (before → #1322 → #1323), findings unchanged:

  | Project | before | #1322 | #1323 |
  |---|---|---|---|
  | SynEdit | 353 s | 135 s | 113 s |
  | VirtualTreeView | 676 s | 93 s | 78 s |
  | HtmlViewer | 987 s | 708 s | 116 s |

- **Repeated searches (#1342):** searches that a check run repeats all the time no longer start from scratch:
  - project units and type lookups through the uses units are looked up in name tables and remembered per resolver
  - yes/no questions to the symbol index stop at the first match
  - token searches jump to the start of their range by binary search
- A check over the Atlas sources themselves (1,917 units, Linux build) went from 912 s to 594 s, on one core as before and with the same findings.
- **Several threads (#2952):**
  - `--threads <N>` (setting `checkThreads`, default 1) spreads the files of a check over N worker threads; 0 picks automatically (cores minus 1, at least 1), at most 64, never more than files. `--threads` overrides the setting.
  - The output does not depend on the number of threads: findings, metrics, todos, suppression statistics and baseline come in file order, as with one thread. Only the rules run in parallel per file; error messages, progress and everything that determines the output are taken over by one thread in file order. The worker threads run at most eight files per thread ahead of the last one taken over, so the texts and findings of a whole large check are not in memory at once.
  - Measured with the Linux build on four cores (package `Atlas.IDE.Tests`, without index build, same findings): 72 s with one thread, 40 s with four. The time per file rises with the number of threads (1.0 → 1.4 → 2.3 at 1, 2, 4 threads; partly shared cores, partly the Free Pascal heap), so more threads than cores do not help. The symbol index build is not affected.
  - In the IDE the same setting applies to the project check (Tools › Options › Atlas › Index): it checks several files at once. Typing, pauses (compiling, debugging) and foreground checks hold all threads or abort their files. A file that is queued again while it is being checked waits for that check to end. The number can also change during a running project check; surplus threads end after their file, missing ones start at once.
  - In AtlasMonitor the "Threads" selection on the check page picks the value: "from the setting", automatic or 2, 4, 8 (`--threads`, key `threads` in the target list).

### Parameters

| Parameter | Meaning |
|---|---|
| `--no-index` | check without the symbol index (faster, but rules that need other units stay silent) |
| `--index-cache <folder>` | folder for the index cache instead of `%LOCALAPPDATA%\Atlas`, e.g. a cache folder kept between CI runs (`linux-server.yml`, #2995); the message "Symbol index: N units in X s (M from the cache)" on stderr shows how much the cache saved |
| `--threads <N>` | worker threads of the check (#2952): 1 = one thread, 0 = automatic (cores minus 1), at most 64; overrides the setting `checkThreads`. The output does not depend on the number; invalid values report a warning and the setting applies |
| `--no-findings-cache` | check without the findings cache (#3957). Otherwise `--check` takes over the findings of every file from the last run (file `findings-<format>-<run>.atlasidx` beside the index cache) as long as server, settings (`settings.json`, `atlas.json`, profile) and project files (`.dpr`, `.dproj`, `.optset` …, also those outside the checked folder) are unchanged and the target is the same: a `.dproj` is checked with its defines and search paths, a folder and a single file without them, so none of them takes over the findings of another. Each target, each profile and each state of settings and project files has its own cache file, so a commit hook over a single file, for example, leaves the cache of the whole project alone; Atlas keeps the eight used last and deletes what has been unused for 30 days. The cache compares files by content, not by time stamp: the findings also stay valid after a fresh checkout (CI) or `git switch` there and back (`stamps-<format>.atlasidx` beside it remembers the hashes). For the rules on SBOM and licenses, the license and README files, checked-out commit and tags of the libraries count as well. Setting `check.cache`. Per unit the findings stay valid while the unit, its form, include and resource files (`{$R …}`) and the interface section of the units it sees through its uses (directly used units and, passed on through their interface uses, their units; library units count with their whole content) are unchanged. Project-wide rules re-check the other units only as far as they see the change: those that read only declarations of other units (`uses-cycle`, `unused-unit`, …) when an interface section, a uses clause or a declaration changes in the project; those that also read their statements (`unused-public-member`, `field-not-freed`, …) after any change. If their findings differ or the unit contains `lsp-ignore`/`/ignore`, the run checks the unit completely. Whole file texts that fixes carry (such as the `.dproj`) are stored only once in the file; files of older formats beside it are removed by the next write, as are the entries of deleted units. The cache does not follow links to folders (symlinks, junctions) when it looks for changed files. Only with the index; only the process that locked the index cache writes it; `--clear-cache` empties it as well |
| `--verify-findings-cache[=<N>]` | re-checks N files (default 20, spread evenly) whose findings come from the findings cache and reports every difference with file, rule and line on stderr; the run then uses the new result, corrects the cache and ends with at least 1 |
| `--format <kind>` | `text` (default, like compiler messages), `json` (with a symbol index, `indexUnits` gives the number of its units; 0 = no project found, rules that need other units then report nothing), `sarif` (SARIF 2.1.0 for GitHub code scanning, Jenkins Warnings NG); for CI without a SARIF reader (#1432, #1433): `github` (one workflow command `::error`/`::warning`/`::notice file=…,line=…,col=…,endLine=…,endColumn=…,title=<rule>::<message>` per finding, shown as an annotation on the line in the pull request; if `GITHUB_STEP_SUMMARY` is set, the run appends a Markdown summary: count per rule and severity, the first 100 findings with a link to the line), `gitlab` (GitLab Code Quality; fingerprint like `atlasBaseline/v1` in SARIF, severities critical/major/minor/info), `checkstyle` (Checkstyle XML), `junit` (JUnit XML: one `testsuite` per rule, one `testcase` with `failure` per finding from `--fail-on`, one passing `testcase` per checked file without such a finding in the suite `files`, one `testcase` with `error` there per unreadable file). Paths relative to `--source-root` with `/`; baseline, `--changed-lines`, `--fail-on` and exit code as with the other formats. Examples: [GitHub annotations](../../../docs/Beispiele/github-action-annotations.yml), [GitLab](../../../docs/Beispiele/.gitlab-ci.yml), [Jenkins](../../../docs/Beispiele/Jenkinsfile), [Azure Pipelines](../../../docs/Beispiele/azure-pipelines.yml) |
| `--output <file>` | result into a file instead of stdout |
| `--rules <a,b>` | only these rules, e.g. `syntax` |
| `--units <a,b>` | only these units: name or glob pattern for paths |
| `--min-severity <s>` | `hint`, `info`, `warning`, `error` |
| `--locale <de\|en>` | language of the texts (#1458); without it `language` from `%APPDATA%\Atlas\settings.json`, otherwise English |
| `--fail-on <s>` | which findings make the exit code 1: `error` (default), `warning` or `never`, so warnings in legacy projects do not break a pre-commit hook |
| `--source-root <folder>` | root of the paths in SARIF and the CI formats; defaults to the Git root above the target, otherwise the target's folder. Paths below it carry `uriBaseId` `%SRCROOT%`, files outside appear as absolute `file:` URIs |
| `--profile <name>` | rule profile (`standard`, `fast`, `strict`, `security`, `style` or one of your own from `profiles`); overrides `profile` in `atlas.json` |
| `--baseline <file>` | hide known findings; without it `atlas-baseline.json` next to `atlas.json` applies if present. The editor hides them as well |
| `--update-baseline` | rewrite the baseline from the current findings, exit code 0. stderr first lists entries without a file with their path (renamed, moved or deleted files; they drop out), then the counters: findings, files, added, removed, unchanged |
| `--changed [<base>]` | only files changed according to Git (or SVN, see below) against the merge base with `<base>` (default `main`); changed `.dfm`/`.fmx` check their unit, changed `.inc` all units including them, changed `.dproj`/`.dpk`/`.dpr`/`atlas.json` everything. Missing accompanying changes (`coChange`, #3921) are reported on files within the check target and `--units`, even if they are not sources |
| `--diff <ref>` | like `--changed`, but directly against `<ref>` |
| `--include-uncommitted` | with `--changed`/`--diff` also index, working tree and new files |
| `--changed-lines` | only findings in changed lines; together with the baseline only new findings in changed lines |
| `--fix <rules\|all>` | bulk fix (#1352): applies the safe fixes of the rules (confidence from `fix.minConfidence`, default high; only rules marked `safeFix` in the catalog, no fix with a choice), overlapping ones back to front in up to three passes (findings that only a fix creates get a pass too); a file that would then have more syntax errors stays unchanged, and so does one whose fixes cycle (two rules undo each other, #2612). Writes all changed files or none, keeping their encoding and line endings. `--units`, `--changed`, `--diff`, `--changed-lines` (only findings in changed lines), `--baseline` (its findings stay) and `--profile` apply. Summary on stderr (fixes per rule, skipped by confidence, unsafe, conflict, cycle: `Cycle in 1 file: A ↔ B (file), not fixed`); exit code 1 if findings reaching `--fail-on` remain |
| `--fix-dry-run` | with `--fix`: write nothing, print the unified diff instead (stdout or `--output`) |
| `--timings [<file>]` | time profile of the run (#1356): index time, the 10 slowest units and rules (sum of ms, calls) and memory per area, plus with the findings cache (#3957) the number of files it took over, for which only project-wide rules ran again and which the run checked completely, by reason (new, changed, used unit changed, suppression, different findings, sample; JSON `cache`), plus the heap at fixed points (#1480): when the index of the target project is ready, when the index of all projects of the group is ready, the peak over the whole run and at the end (JSON `memory.ready`, `memory.allProjects`, `memory.peak`, `memory.total`; `-1` = not measured; on Linux the resident memory of the process instead of the heap, because the Free Pascal heap counts per thread), as Markdown or, with the extension `.json`, as JSON; without a file on stderr. The findings on stdout or `--output` stay the same (named `--timings` because `--profile` selects the rule profile) |
| `--suppression-stats` | instead of findings: how often each rule is suppressed via `lsp-ignore` (most frequent first, including unused ones), as text or JSON; exit code 0 |
| `--suppression-patterns` | instead of findings (#2614): patterns in the suppressions (`lsp-ignore`, also with a reason after `--`) and in the baseline. Per rule, from `--min-pattern-size` cases (default 10), groups with common features from the syntax tree: the body of the handler and what the protected part does (reads a file, writes, parses text), the surrounding call with the argument position, number, reason, folder. Per group three example places and a suggestion: numbers into the option `allowed`, a path exception `exclude`, a new option of the rule or “report the pattern as a false alarm”. The findings behind the baseline only count when one is loaded (`--baseline` or `atlas-baseline.json`; the rules then run). Text or JSON; exit code 0 |
| `--min-pattern-size <N>` | with `--suppression-patterns`: smallest group in the report (whole number from 1, default 10) |
| `--baseline-report` | instead of findings (#2606): what is in the baseline (`--baseline` or `atlas-baseline.json`) and how it can be reduced. Per rule the number of entries, files and automatically fixable ones, per file and routine the line of the first finding; “automatically fixable” is computed like `--fix` (`fix.minConfidence`, rules with `safeFix`, one unambiguous fix) but changes nothing and ignores the baseline. Entries without a finding (code changed, rule switched off, file gone) are separate groups, compiler messages (#530) are counted apart. Only files with entries are checked, always all of them (`--changed` does not apply); without a baseline exit code 3. Text or JSON (`--format`), `--output`; exit code 0 |
| `--prune-baseline` | instead of findings (#2606): removes exactly the baseline entries without a finding (as `--baseline-report` lists them); all other entries, also those of files outside the run, stay unchanged in the file. Without such entries the file is not touched. The numbers go to stderr, with `--format json` the same counters as `atlas.updateBaseline` to stdout or `--output`; exit code 0, without a baseline 3 |
| `--metrics` | instead of findings: code metrics per method (length, nesting depth, cyclomatic and cognitive complexity, parameters, operands, local variables, exits; #66, #980) with the limits from `atlas.json` (`"max"` of the `metric-*` rules); `--format text` writes a Markdown report, `json` the metric data; exit code 0 |
| `--todos` | instead of findings: open TODO entries (#68) from `// TODO`, `// FIXME` and the IDE to-do format `{ TODO 1 -oOwner -cCategory : Text }` with priority, owner and category; more markers via the option `"keywords"` of the rule `todo-comment`; `--format text` writes a Markdown overview, `json` the data; exit code 0 |
| `--check-duplicates` | instead of findings: routines with an identical body in different units (compares the token sequence without comments, whitespace and case; name and parameters do not count; generated units and bodies under `minLines` lines, default 6, are left out) against the baseline `atlas-duplicates.json` beside `atlas.json` (or `--baseline`); options `minLines` and `exclude` of the rule `duplicate-routine-body`; `--update-baseline` rewrites it; `--format text` or `json`; exit code 1 for new copies and for baseline entries that no longer exist, otherwise 0 |
| `--check-duplicates=structure` | like `--check-duplicates`, additionally structurally identical bodies (#3922): copies with renamed local names and parameters (placeholders by first use) or other literals (only their type counts); calls of other routines, fields and types must be the same. A body that is only a literal list (`Result := [...]`, `TArray<string>.Create(...)` or concatenated literals, without declarations and further statements) is not a copy (#3989). Minimum size `minTokens` of the rule `duplicate-routine-body` (default 60); groups of only identical versions are reported by the identical part alone, unless they are shorter than its minimum length `minLines`. The output names for each version the mapping of names to the first one (`Names: AFileName -> APath`), JSON with `structure`, `tokens` and `names`. Same baseline: structural groups have a fingerprint starting with `s` and `minTokens` is stored in it; the identical run compares and writes only its part. `--check-duplicates=identical` is the default |
| `--check-file-format` | instead of the findings: file format of the Delphi files under the target (folder or file, #4055): `.pas`, `.dpr`, `.dpk` and `.dproj` without a UTF-8 BOM, `.inc` and `.dfm` and these with line breaks other than CRLF or mixed ones, invalid UTF-8 (with line), UTF-16/UTF-32 and binary content (binary forms, NUL bytes); `charset` and `end_of_line` from `.editorconfig` take precedence, for sources `format.endOfLine` from `atlas.json` over both (as with `--format-check`), `exclude` from `atlas.json` applies, other files (baseline JSONs, scripts) stay unchecked and unchanged, also when named individually (then with a note); `--format text` or `json`, `--output`; exit code 1 with findings, 3 if a file could not be read or written, otherwise 0. The same check as the MCP tool `check_file_format` |
| `--check-file-format=fix` | like `--check-file-format`, but adds the BOM and sets the line breaks; every other byte stays. Invalid UTF-8 (such a file gets no BOM), UTF-16/UTF-32 and binary content are only reported and keep the exit code at 1 |
| `--check-ci` | instead of the check, without `--check` (#3854): what the CI jobs `pruefen (k/3)` would report, in the Git repository of the current folder. For every plugin package (`Packages/Atlas.IDE.*`) affected by the changes since the base (including the working tree and new files), one check run like `Tools/Linux/Check-PluginPackages.sh --seit`: only findings outside the package baseline and only in changed files (changed `atlas.json` or `atlas-baseline.json` of a package: all; files outside docs, workflows, `Tools/` and the shared sources: all packages), grouped by rule with file:line and a hint for the fix. Plus the check scripts (`Tools/Check-*`) with their command, still to run for the kind of change (uses changed, new unit, source file, test, project file, setting, baseline, form; table `Tools/CI/check-ci.json`); Atlas does not run them. Plus the changed generated files with their generating script (#3855, list `Tools/CI/generated-files.json`); mixed files (`mixed`, e.g. `README.md` with generated rule counts) only if nothing but the generated numbers changed. This only applies against a branch `Prepare/**`; in a pull request to `main-merging` or `main` the generated files belong in it. `--since <ref>` branch, tag or commit whose branch point counts (default: the nearest branch point from any of the branches `Prepare/v*`, from `main-merging` or from `main`, at the same distance the highest version; branches under `origin` go before local ones), `--packages <a,b>` only these packages (full names; the report names those not affected), `--index-cache` as with `--check`, `--format text` (default) or `json`, `--output`. Exit code 0 without new findings, 1 with new findings or changed generated files, 3 on errors (no repository, no or unknown base, unknown package, check run failed, changed unit in no project file, changed file unreadable, list of generated files invalid, `--output` not writable) |
| `--architecture <file>` | instead of findings: architecture overview (#1118) of the `--check` target (without `--check` of the current folder) as `.html` (standalone map to zoom, with tables) or `.md`: subsystems, central units, cycles with locations, cross links and outliers; scope, library units and exclusions from `architecture.*` in `atlas.json` or `settings.json`; exit code 0, 3 if the overview is switched off; `.json` saves the state for a comparison (#1121) |
| `--compare <old.json>` | with `--architecture`: compares with a saved state (#1121) and prints the sections as text (or to `--output`); exit code 1 if a kind from `--fail-on newCycle,newCrossLink,subsystemChange,centralGrowth` occurs (default `architecture.failOn`), 3 if the state cannot be read |
| `--affected-tests [<base>]` | instead of findings: tests affected by the changes against the merge base with `<base>` (Git, default `main`) or the revision (SVN, default `BASE`), with `--include-uncommitted` also index, working tree and new files (#1353). The `--check` target is the test project or project group. `--format text` (tests with reasons), `json` (like `get_affected_tests`) or `dunitx` (only the `--run:…` argument for the test exe, summary on stderr); `--output` writes to a file. With `--units <A,B>` (unit names or paths) instead of a base, the test units that use these units directly or via `uses` (#4053); `--format fpclist` outputs them as lines for `Tools/Linux/FpcTests.txt` (entries from `FpcTestsOffen.txt` as comments). Exit code 0 with a list, 2 if all tests are needed (test program changed, analysis incomplete), 3 if `tests.affected` is off, a unit is unknown or `--units` is given next to a base |
| `--merge-risks [<target>]` | instead of findings: errors that only arise when the branch is merged with `<target>` (#3637), like the MCP tool [`get_merge_risks`](../../en/MCP.md) (Git 2.38 or later; working copy, Git index and branches stay untouched). Without `<target>` the main branch of the project from `.atlas`, else `vcs.projects`, applies (on the server before the local branch), else `origin/HEAD`, `origin/main`, `origin/master`, `main` or `master`. Index, rules and settings come from the `--check` target (default: current folder). `--format text` (default) or `json`, `--output`; exit code 0, 1 for new errors or text conflicts, 3 if the check is not possible or incomplete (no repository, unknown revision, Git too old, index not ready or without the RTL, more than 200 units). In a pipeline fetch the whole history (`fetch-depth: 0`), else the branch point is missing |
| `--branch <branch>` | with `--merge-risks`: own branch (default: current state) |
| `--depth <levels>` | with `--merge-risks`: levels of users of changed units, 0 to 3 (default 1) |
| `--query "<query>"` | instead of findings: code query (#1351) over the `--check` target (without a project over the folder's files), also `@name` of a saved query from `queries`; `--format text` (default), `json` or `csv`, `--output`; exit code 0, 3 for an error in the query (message with column on stderr), an unknown `@name` or `query.enabled` off; the field `findings` of the set `usages` counts the findings on the line without the baseline, with profile, `--rules` and `--min-severity` as for `--check` (#3924) |
| `--fail-on-match` | with `--query`: exit code 1 as soon as the query finds something (also for `@name` with `failIfAny`) |
| `--doc-coverage <path>` | instead of the check: documentation coverage (#2428) of a package, folder or unit with the symbol index as with `--check`: in total, per folder or unit and the 20 most important gaps by references (another number with `--doc-limit <number>`, `0` lists all, #4023; documentation at the body according to `hints.xmlDocAtBody`); counted are methods, constructors and properties of types and free routines in the interface section with the visibility from `--doc-visibility` (`published`, `public` (default) or `protected`, each with the more visible ones; `all` every visibility down to `strict private`, #4023) and every unit itself (kind `unit`, documented with a `///` block above `unit …;`, #4023), also units of the target that are in no project of the group; `--format text` (Markdown, default) or `json`, `--output`; with `--fail-on <percent>` (e.g. `80`) exit code 1 below the lower limit, otherwise 0; 3 on invocation errors |
| `--resolve-address <message>` | instead of the check: crash address to source line (#3856). Takes the text of the error dialog ("Exception ERangeError in module X.bpl at 0089CDC2") or an address (`0089CDC2`, `$…`, `0x…`, `module+$offset`) and prints through `--map <file>` (required, map "Detailed") segment 0001 and offset, routine, file and line; for `ERangeError`/`EIntOverflow` the runtime check (return address after `System.@BoundErr`, R+, or `@IntOver`, Q+). The number after "in module X at" and in "(offset …)" is the offset in the module; only absolute addresses use `--base <load address>` (hex, for BPLs and Win64), otherwise the preferred base of the map or `$400000`. Addresses outside the code segment are reported with a hint at module and load address; `--output`; exit code 0, 3 for usage errors. Read-only |
| `--coverage <output folder>` | instead of the check: test coverage from a report of `Tools/Linux/Measure-Coverage.sh` (#4054, like `get_test_coverage`): per area measured, floor from `Tools/Linux/CoverageBaseline.json` and gap; with `--area <area>` the units of the area, weakest first; with `--unit <unit>` the missing lines per routine. The repository is `--root`, otherwise the current folder. `--format text` (Markdown) or `json`, `--output`; exit code 0, 3 without report (with a hint how it is created), for an unknown area or unit. Read-only |
| `--measure-coverage` | with `--area <area>`, Linux with FPC and Valgrind only: partial test coverage measurement (#4052, like `measure_test_coverage`, but in the foreground): measures only the test units that use the units of the area with `Tools/Linux/Measure-Coverage.sh --area` (output folder `Output/Linux64/Coverage-Teil`, progress on stderr) and then lists the units of the area like `--coverage`. The repository is `--root`, otherwise the current folder. `--format text` or `json`, `--output`; exit code 0, 1 below the floor, 3 without `--area` or when the measurement fails |
| `--leak-gaps <report>` | instead of the check: leak replay (#3840). Reads the leak report of a test run (`ATLAS_LEAK_TRACE=1`, the text after the leak monitor's failure), maps the stacks to the create sites in the source of the `--check` target (preferably the test project) and lists per site blocks and bytes and whether a check rule reports there (a finding within 2 lines; also one that the baseline or `--min-severity` would take out of the report). Stacks without a site in the project are counted and reported. `--map <file>` resolves frames the report left unresolved; `--format text` (default) or `json`, `--output`; with `--fail-on-match` exit code 1 if there are sites without a finding, otherwise 0; 3 for usage errors. Read-only |
| `--rule-gaps <output>` | instead of the check: rule gaps (#3933). Reads the compiler output of a Delphi build (dcc or MSBuild), checks the `--check` target like `--check` and lists the messages for which no matching rule reports there: the rules of a message are those of `explain_compiler_message` (traps, including those of the project from `compiler.trapCatalog`, and `compilerCodes` of the rule catalog), the finding must be in the same file within 2 lines of the message or its moved site (W1035 also at the head of the function, W1033 and W1201 to W1208 anywhere in the file). The rules of the check apply, including `--profile`: what they do not report is a gap. The baseline and `--min-severity`, however, remove no finding. Codes without a rule are always gaps; follow-up errors, messages without a file and missing files, units or packages (F1026, F1027, F2039, F2613, E1026, E2202) and F2063 (“could not compile used unit”) are not. Messages in files the run does not check (outside the target, under `exclude`, left out by `--units` or `--changed`, unreadable) are not gaps either; stderr gives their number. If the output contains no message for a file, the text says that nothing was compared (on stderr with `json` and `markdown`). Relative paths refer to the target; if the path of a message does not exist here (build on another machine), the file name counts if it occurs only once among the checked files. `--format text` (default, per code with sites), `json` (format of the store) or `markdown` (issue draft per code), `--output`; `--rule-gaps-store <file>` merges the gaps into a local store (replaced per code and file, entries covered now or older than 90 days dropped); an unreadable file or one in another format is left unchanged (exit code 3). With `--fail-on-match` exit code 1 if there are gaps, otherwise 0; 3 for usage errors. Sends nothing |
| `--run-corpus <list>` | instead of the check: corpus run (#3857). Reads the corpus list (JSON: `projects` with `name`, exactly one of `folder` – relative to the list – and `repo` – `owner/name` on github.com –, `dproj` as project file relative to the project or `"generate"` or nothing for the whole folder as with `--check <folder>` – if it contains no project, there is no symbol index and rules that need it report nothing; the report says so for the project –, `memoryMb` estimated memory, default 1024; plus `parallel`, default 4, `memoryBudgetMb`, default 8192, and `samplePerRule`, default 5). Repositories are cloned shallow once into `.atlas-corpus/<name>` next to the list and reused afterwards (delete the folder to refresh); the next run fetches an interrupted copy (`<name>~unfertig` next to it) again. Each project runs in its own process like `--check --format json`, at most `parallel` at a time and with the sum of `memoryMb` below `memoryBudgetMb` (a larger project runs alone). The report lists projects, units and time per project, per rule the hits now and in the previous run, the change and the sample ("12 of 20 false"), new and dropped rules, false alarm peaks per project and the open ratings. The previous run is `--compare <file>` or the stored last run `<list>.run.json` (counts and locations only, no source or message texts). Only projects checked without error in both runs are compared, the report names the others ("Not compared"), as well as projects that had a symbol index in only one of the two runs; for a failed project the stored run keeps the last good state. The sample is appended as open to `bewertungen.csv` next to the list (columns as in `Tests/Referenzprojekt/bewertungen.csv`, rating `richtig`, `falsch` or `offen`); sites already there are not added again, `Tools/Get-RuleQuality.ps1 -Path` computes the rate. The run never rewrites existing lines, extra columns stay as well; the separator is comma or semicolon (as saved by Excel with a German locale), new lines use the same one. If the file is locked (open in Excel) or lines cannot be understood (the report gives their numbers), the report is still written and says that the new sample is missing, and the file stays unchanged; the next run adds it. An unknown rating (a typo such as "flasch") counts as open, the report gives its line. Only one corpus run per folder at a time, even with different lists: a second one says so and ends with exit code 3 (lock file `.atlas-corpus.lock` next to the list; it stays there empty and only locks while a run is active). If a project fails, the others continue. `--output`; exit code 0, 1 if a project failed (reason in the report), 3 for usage errors and if the report or the stored run could not be written |
| `--index-coverage [<file>]` | in addition to the check (#2993): gaps in the symbol index of the run, i.e. which units from `uses` clauses are missing (not on the search paths, only as `.dcu`, excluded, parse error), who uses them and which rules stay silent or check only partly because of them; Markdown, JSON with the extension `.json`; without a file on stderr, findings and exit code stay as without the option; not with `--no-index`, `--metrics` or `--todos`. With `--section resolution` (#3958) instead the resolution quality per project unit: how many usages are resolved uniquely, uncertainly or not at all, with reasons (like `get_index_coverage` with `section: "resolution"`) |
| `--index-verify <folder>` | in addition to the check (#2996): compares the symbol index with the XML output of dcc (`--doc`, `DCC_OutputXMLDocumentation`), for each `.xml` file in the folder (with subfolders) the unit of the same name: symbols only dcc or only the index knows, different kind, visibility, parameter count and types, different hints (`deprecated`, `platform`, `experimental`); variables and type aliases are not compared. Exit code 1 on deviations, 3 without an index or folder. The XML files are written on Windows with Delphi (`Tools/Probe-CompilerXml.ps1` shows the way through the build IDE); the comparison itself runs anywhere |
| `--index-verify-report <file>` | report for `--index-verify`: Markdown, JSON with the extension `.json` (per deviation unit, symbol, line, kind, dcc, index); without a file on stderr |
| `--doc-serve <path>` | instead of the check: documentation server (#2429) for a package, folder or unit with the symbol index as with `--check`: web pages at `http://127.0.0.1:<port>/` with coverage, units on the left, pages per unit, type (ancestors, interfaces, descendants, members) and member (documentation with resolved `<inheritdoc/>`, overloads) and a search over names and summaries (`/search?q=`); light and dark color scheme following the system. Listens on 127.0.0.1 only; after a file is saved the next page shows the new state. The address is printed on stderr, Ctrl+C stops; exit code 3 on invocation errors or a port in use |
| `--doc-port <port>` | with `--doc-serve`: fixed port (1 to 65535); without it or with `0` Atlas picks a free one |
| `--export-scip <file>` | instead of the check: SCIP export (#3959, stage 1). Writes the symbol index of the target from `--check` (default: current folder) as a SCIP file (Protobuf, `scip.proto` from Sourcegraph) for precise code navigation in Sourcegraph (`src code-intel upload -file=<file>`): per unit of the target one document with every identifier that name resolution maps to a symbol like `find_references` (so not `Self`), with the role definition (at the declaration), write or read; per symbol of the unit the signature and summary (XMLDoc) as hover text, for types the ancestor and interfaces as relationship "implementation", for methods every method they override or implement for an interface as "implementation" and "reference" (only what the ancestor chain yields for certain: same signature after inserting the type arguments, method resolution clauses respected; not interfaces delegated with `implements` and not inherited methods that only a descendant maps to an interface). Type parameters are symbols of their own behind the type or method (`TList#[T]`), units are symbols of kind namespace: definition at the name in the header, role import per entry in `uses` and `contains`, usage in front of `Unit.Name`; units the index does not know are named as written. Include files below the target folder in which units declare something become documents of their own with the definitions of all including units, but without usages inside the file (index and `find_references` read only declarations there). Targets in library units (RTL, VCL, library path) and in include files outside the folder become external symbols with name and kind only, without signature, documentation or source text. Symbol names: `atlas delphi . . <unit>/<type>#<method>(<disambiguator>).`, for overloads (class operators included) with the parameter types as disambiguator (`-` separates, `+` precedes the result type of class operators, `$` stands for other characters), stable across runs; parameters, local variables and `Result` (defined at the keyword `function`) are local symbols of the document. Types of a unit that differ only in their type parameters (`TList` and `TList<T>`) share one symbol. Paths are relative to the target folder and spelled as on disk; for Sourcegraph run it from the repository root. If the target is a `.groupproj`, the units of all its projects are exported. Conditional compilation: all branches, like `find_references`; declarations in an inactive branch have global names, but usages in other units do not find them. The memory limit `memoryBudgetMb` does not apply to the export. `--threads <N>` or the setting `checkThreads` spreads the units over worker threads; the file is byte-identical with any number. On stderr the number of documents, occurrences, symbols, size and duration. Exit code 0, 3 if the index does not finish (no partial index) or the file cannot be written |
| `--status-port <port>` | status page of all running Atlas servers (#1902) at `http://127.0.0.1:<port>/` (1 to 65535): number of servers, total memory, per server kind, target, state and progress (progress or longest request), memory, process and version; reloads every 5 s, the data is also available as `/status.json`. On its own only the page runs until Ctrl+C (machines without a screen: Linux, WSL, build machines); with `--mcp`, `--check` or the language server it runs next to the mode. Listens on 127.0.0.1 only, read-only, without log paths. The same permanently via the setting `server.statusPort`; `--status-port` takes precedence. Exit code 3 for an invalid or busy port |
| `--sbom <project>` | instead of the check: bill of materials (SBOM, #3613) of a project (`.dproj`; also `.dpr`/`.dpk` or a folder with exactly one project file) or one per project of a project group (`.groupproj`), from the uses hull of the project without a build (also runs on Linux and in CI): the Delphi installation per library group (version, "Embarcadero EULA"; bundled third-party libraries such as DUnitX, also as DCU only, Indy, Skia4Delphi, Box2D and DUnit as their own components with their own supplier and SPDX license, overridable via `sbom.components` with the name as `match`, #3894; GetIt packages under `CatalogRepository` count as libraries), libraries by their root folder (license from `LICENSE`/`COPYING` by text comparison, version from the Git tag or commit; `sbom.components` in `atlas.json` adds or corrects both, #3614), packages of the group and runtime files (DLLs, runtime packages) with version and SHA-256; the program carries the SHA-256 of the exe. The default is CycloneDX 1.6 (JSON) at `<output folder>\<project>.cdx.json`; `--output` names a file (a folder for a project group). stdout shows the summary (`--format text`, default) or the same facts as JSON (`--format json`). The same inputs give the same bytes (only `metadata.timestamp` changes). Exit code 0, 3 for call errors, an unreadable project or a target that cannot be written |
| `--sbom-format <format>` | with `--sbom`: `cyclonedx` (default) or `spdx` (SPDX 3.0.1 JSON, `<project>.spdx.json`) |
| `--config <name>` / `--platform <name>` | with `--sbom`: configuration (default `Release`) and platform (default `Win32`); if the project does not have them, exit code 3 with the existing ones. With `--build`: configuration and platform, without them the ones set in the project; a project that does not have them counts as not built |
| `--build <project>` | instead of the check: build a project (`.dproj`, `.cbproj`) or a project group (`.groupproj`) with low priority (#2303), in a group first what other projects need; if one fails, only the projects that need it are left out. It builds with MSBuild and the command line compiler or in a second IDE (`--build-way`). Progress and reasons are lines on stderr (with `--format json` one JSON object per line; notes on switches and settings stay text), the result per project with errors, warnings, hints, duration and messages is on stdout or in `--output`: `--format text` (default) or `json`. Exit code 0 if everything is built; 1 if at least one project was not built; 3 for call errors, without a possible way, while the same build is already running, if `--output` cannot be written (if its folder is missing, before the build starts), and when the build breaks off (stdout stays empty then). Only on Windows with Delphi |
| `--build-mode <mode>` | with `--build`: `build` (default, everything new) or `make` (only what changed) |
| `--build-way <way>` | with `--build`: `auto` (default: command line compiler where the Delphi installation allows it, otherwise the second IDE), `compiler` or `ide` |
| `--build-script <file>` | with `--build`: `Tools/Build-Ide.ps1` for the second IDE; without it that way does not exist |
| `--map <file>` | with `--sbom` and a single project: detailed linker map file; the units actually linked are reconciled with the uses hull (default: `<project>.map` next to the exe if it is newer than the sources) |
| `--vulnerabilities <osv\|off>` | with `--sbom` (#3616): query [OSV.dev](https://osv.dev) for known vulnerabilities of the components that have a package id and print them after the summary or, with `--format json`, as the object `vulnerabilities`; takes precedence over `sbom.vulnerabilities` of the `atlas.json` (default `off`). Libraries with a package URL from `sbom.components` have one, and so do bundled DLLs whose file version can be mapped (OpenSSL `libeay32.dll`/`ssleay32.dll`, `libssl`/`libcrypto` 1.1 and 3, `sqlite3.dll`, `libmysql.dll`, `libpq.dll`); per component the hits with severity and, even without hits, the end of life of known branches without public updates (OpenSSL 1.0.2, 1.1.1, MySQL 5.7, PostgreSQL up to 14 …). Only the package id and version leave the machine (package URL, Git repository and tag, or name of the package at Bitnami), no paths, project names or source code; the request goes through `curl` (honours `HTTPS_PROXY`). Without a network the report states the reason, the SBOM stays written and the exit code is 0. OSV.dev assigns the versions of OpenSSL imprecisely and also reports vulnerabilities fixed on the branch; Atlas therefore counts only hits whose tag OSV explicitly lists as affected and states how many others there are. For the DLLs Atlas asks two sources and merges the hits (OpenSSL two repositories, SQLite and PostgreSQL also Bitnami); for OpenSSL before 3.0 and for MySQL the report says that the answer is not reliable. “Checked” counts only components with an answer to all queries, the others are on a line of their own; for `pkg:github`, `pkg:gitlab` and `pkg:bitbucket` Atlas asks for the Git repository with the tag from the package URL; OSV.dev does not answer other types without a package registry (`pkg:generic`, `pkg:conan`), `pkg:apk/alpine` and `pkg:julia` without `uuid`; such libraries count as not checked. “No hits” is no proof of safety. All requests of a project share 20 seconds. Further DLLs come from `sbom.knownLibraries`; an answer applies for `sbom.vulnerabilityCacheHours` hours (default 24), without a network also longer with its date |
| `--write-instructions` | instead of the check: write the section with the rules from `atlas.json` into the instruction files for AI assistants (`assistants.instructions.file`, default `AGENTS.md`; #2615); one line per file on stderr, exit code 3 on write errors |
| `--check-instructions` | like `--write-instructions`, but writes nothing: exit code 1 when a section is missing or out of date |
| `--mutate <file.pas>` | instead of the check: mutants of the unit for mutation testing (#1460), without building, like `get_mutants`; `--routine <name>` only this routine, `--operators boundary,not,…` only these operators, `--check <project.dproj>` symbols of the project for the active branches (otherwise Win32, Delphi 13); `--format text` (Markdown, default), `json` (with offsets) or `diff` (one patch per mutant), `--output`; exit code 0, 3 for a missing file, unknown format or operator |

### Exit code

- 1 if a finding reaches `--fail-on` (default: at least one error), otherwise 0
- 3 for invocation or read errors, even if only one file could not be read (it is named on stderr and, in `json`, `checkstyle` and `junit`, as an error on the file)
- Findings hidden by the baseline never count.

### SCIP export: target and units with the same name (#3959)

- Paths in the SCIP file are relative to the target folder and never absolute or with `..`, as the format requires.
- Units of a project outside this folder (`..\Common\Shared.pas` with a `.dproj` as target) get no document:
  - Their symbols become external symbols, and a message on stderr gives their number.
  - With a common parent folder as target, preferably the repository root, they are included.
- Units in the target folder that belong to no project (tests, tools) refer to each other and to the units of the projects. They find include files only in their own folder or through a relative path.
- If several units have the same name (`Main` of two programs), their symbol names carry the path as package name: `atlas delphi App/Main.pas . Main/Run().`
  - Unique units and external symbols keep `atlas delphi . . <unit>/…`.
  - When a second unit of the same name is added, the symbol names of the first one change as well.
- Which of the units with the same name a file means:
  - first the one that is in one of its projects
  - for project files and library units otherwise the unit on the search path
  - otherwise the nearest one in the folder tree: the one with the most folders in common, then the one further up
- Limits:
  - Projects count only if the target folder contains a project or exactly one project group, or the target is a project; otherwise only nearness decides.
  - The path in the `uses` clause (`Main in '..\Old\Main.pas'`) does not count.
  - Units with the same name that are both outside the target folder share their external symbols.

### Baseline (#97)

- An entry in `atlas-baseline.json` records:
  - the file
  - the rule
  - the enclosing routine (fully qualified like `TFoo.Bar`, outside a routine the section such as `implementation`)
  - a fingerprint of the line without whitespace
  - a fingerprint of the code ±2 lines around it
- The same line in another routine therefore counts as new, as does a finding that moves to another routine.
- Re-indenting, moved lines and a renamed routine (same context, old name gone from the file) keep their entries.
- A renamed or moved file loses its entries: its findings show up as new until the baseline is updated.
- Older files without routines stay readable and are completed on the next update.
- Suppression comments for findings in the baseline never report `unused-suppression`.
- In editors the command `atlas.updateBaseline` (`workspace/executeCommand`, argument: URI of the project or folder) updates the baseline and answers with the counters.
  - It checks every file of the project and keeps the server busy meanwhile.
- In SARIF every result carries `partialFingerprints`:
  - `atlasBaseline/v1` from rule, routine and line
  - `atlasContext/v1` from the context
  - each with a running number `:n` for equal values in one file
- With a baseline `baselineState` is added: `new`, `unchanged` (as an external suppression) or `absent` (entry without a finding).
- Text, JSON and the exit code contain only new findings.

### Rule preview (#2602)

- The rule editor of the plugin calls two server commands (`workspace/executeCommand`, one argument as a JSON object); they change no settings file.
- `atlas.server.rulePreview` checks the project with a rule whose entry in `rules` is replaced:
  - Arguments: `rule` (rule name), `file` (`.dproj` or folder of the project), `entry` (the rule's new entry as under `rules`, as a JSON value; if absent or `null` the rule applies as without an entry), `from` (index of the first file) and `budgetMs` (time slice, default 2500, at most 5000)
  - Answer: `rule`, `total`, `from`, `next`, `done`, `checked`, `skipped`, `before` and `after` (each `findings` and `files`), `fixable`, `inTests`, `inBaseline` and up to three `samples` (`file`, `line`, `character`, `endLine`, `endCharacter`, `message`; lines and columns from 0)
  - A request checks at least one file and then as many as fit into the slice; the caller asks again with `from = next` until `done` is true and can stop in between. The server is never held longer than one slice.
  - `before` counts with the stored setting, `after` with the replaced one, both without subtracting the baseline; `inBaseline` is the part of `after` the baseline hides. `after.findings − inBaseline` is what `--check` reports for this rule.
- `atlas.baselineRule` rewrites the baseline for this rule only (arguments `rule`, `file`, `entry` as above; answer like `atlas.updateBaseline` plus `rule`). Its former entries are replaced by the findings under the given entry, all others stay. The plugin calls it for "Enable and create baseline".

### Rule from example (#2609)

- `atlas.server.ruleExample` (`workspace/executeCommand`) says what at a position in the code is suitable to make a rule from; it changes no file. The plugin calls it for "Rule from code …".
  - Argument: a JSON object `file` (path or URI), `line` and `character` (from 0)
  - Answer: `kind` (`symbol`, `uses` or `none`), `name` (qualified name as `forbidden-symbol` compares it, for `uses` the name of the unit), `written` (name as in the code), `symbolKind` (`routine`, `type`, `constant`, `field`, `property`, `enumValue` or empty), `firstArgument` (literal or `nil` as the first argument of the call, otherwise empty), `overloads` (number of declarations with the same name) and `unit` (unit of the declaration)
  - `symbol` is an entry for `forbidden-symbol`, `uses` a layer for `forbidden-uses` (the position is in the `uses` clause), `none` means: no symbol at the position, unknown file or not resolvable.
- The draft's finding count comes from `atlas.server.rulePreview` (see above) with an `entry` that contains only the draft.

### SARIF messages

- In SARIF, `message.text` is the rule's English catalog name without the confidence suffix.
- The confidence is in `properties.confidence`, the finding's German message in `properties.detail`.

### Confidence

- Every rule finding has a confidence (high, medium, low).
- It caps the severity even if `rules` sets it higher:
  - medium confidence at most warning
  - low at most hint
- Findings below `minConfidence` (default `medium`) are hidden.
- The confidence is never part of the message text. It is:
  - a separate column in the text output (`[confidence medium]`)
  - `confidence` in JSON
  - `data.confidence` in LSP
  - its own line in the plugin's tooltip

### SVN with `--changed`

- In an SVN working copy:
  - `--changed` without a base compares the working copy with BASE (`svn status`)
  - `--changed <rev>` and `--diff <rev>` compare with the revision (`svn diff -r`)
  - `--include-uncommitted` adds unversioned files
- The nearest working copy above the configuration folder wins (`.git` or `.svn`), Git on a tie.
- `vcs.provider` in `%APPDATA%\Atlas\settings.json` picks the kind (`auto`, `git`, `svn`) or turns it off (`off`).
- svn must be installed as a command-line tool (TortoiseSVN with command-line tools is enough).
- `vcs.git.path` and `vcs.svn.path` pick the program (as on the *Version control* page), `vcs.timeoutSeconds` the time limit per call.
- If the file under a custom path is missing, `--changed` stops with that cause.

### Examples

- Examples for a pre-commit hook and a GitHub Action that check only changes, and a GitHub Action that runs only the affected tests (all of them at night), are in [docs/Beispiele](../../../docs/Beispiele).

### Formatting without the IDE

- The same formatter as *Format document* in the plugin (#1358) runs without the IDE, for example in a pre-commit hook, in CI or for Claude Code.
- Target and selection as with `--check` (`.dproj`, folder or file, `--units`, `--changed`/`--diff`, `--include-uncommitted`, exclusions from `atlas.json`).
- The project's formatting rules apply: `format.*` from `atlas.json` over `.editorconfig` over `format.*` from the global `settings.json` over the defaults.
- The command line does not know the indentation from the IDE's editor options; to get the same everywhere, set `format.indentSize` and `format.useTabs`.

| Parameter | Meaning |
|---|---|
| `--format-check` | formats in memory and compares; per deviating file the first five deviations with line and kind (German text such as `Einrückung 3 statt 2` = is 3, should be 2); `--format json` lists all deviations (lines from 1, kind as an id such as `indent`), `--format diff` prints the unified diff. Exit code 1 on a deviation, a syntax error or unstable formatting, otherwise 0 |
| `--format-write` | writes the formatted files atomically (sibling file, then replace); encoding (UTF-8 with or without BOM, ANSI) and line endings stay, unless `format.endOfLine` asks for others. Exit code 1 only on syntax errors or unstable formatting, 3 if a file could not be written |
| `--changed-lines` | with `--format-check`/`--format-write`: formats only the changed lines like *Format selection* (`textDocument/rangeFormatting`); every other line stays byte for byte |

#### Behaviour

- Files with syntax errors are not formatted and are reported with line and message.
- Regions between `// atlas-format: off` and `// atlas-format: on` stay untouched including these lines, in the plugin as on the command line.
  - also as `{ … }` or `(* … *)`
  - without `on` up to the end of the file
- Every run formats the result a second time and reports files that still change.

#### Claude Code

- For Claude Code the MCP tool `format_code` formats a unit by the same rules:
  - with `text` planned code (returns the formatted text, writes nothing)
  - otherwise the file, whole or `startLine`..`endLine`
- `dryRun` (default `true`) shows the diff, `dryRun: false` writes like `apply_code_action` (files open in the IDE as one undo step).
- Switch it off via `mcp.disabledTools`.

#### Examples

- [pre-commit hook](../../../docs/Beispiele/pre-commit-formatierung.ps1) with `--format-check --changed HEAD --changed-lines --include-uncommitted` (with `ATLAS_FORMAT_WRITE=1` it formats itself)
- [GitHub Action](../../../docs/Beispiele/github-action-formatierung.yml) with the diff in the log

## Rules

- All rules are described in [docs/Regeln.md](../../../docs/Regeln.md).
- The single source is the rule catalogue `Packages/Atlas.Common/Katalog/regelkatalog.json` (English) with the translation `regelkatalog.de.json`.
- After changes run `pwsh Tools/Update-RuleCatalog.ps1`; CI checks with `-Check` that catalogue, implementation and documentation agree.
