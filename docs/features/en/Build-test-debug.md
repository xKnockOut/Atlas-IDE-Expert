# Build, test, debug

Back to the [README](../../../README.md)

## Build

### Gate for hints and warnings

- A summary after each build ("succeeded, but 2 warnings, 1 hint")
- Optionally a build with warnings or hints counts as failed
- Known legacy messages go into the baseline

Settings: `build.zeroHints`, `build.warningsAsErrors`

### Comparison with the last build

- below the message of the summary stand the new warnings and hints since the last successful build ("new: W1001 Variable never used"; a double-click jumps to the place), with more than ten "… and 3 more new messages", and the ones that are gone ("gone: 2 hints")
- duration ("Duration 41 s (before 38 s)") and size of the output ("Kasse.exe 32.8 MB (+2.9 MB)") stand beside them; from an increase of 50 % (duration) or 10 % (size) the line starts with "!" and names the increase in percent
- the comparison is with the last successful build of the same configuration and platform: messages only build against build (make reports only the units it recompiled), the duration against the last build of the same kind (make or build), the size against the newest output with the same file name
- a message counts by kind, code, file name and text, not by line: if a warning only moves because of a change above it, it is not new
- the state is kept in the project summary (section `build`): up to 8 states per configuration, platform and kind with at most 200 messages; a build that `build.zeroHints` or `build.warningsAsErrors` fail is compared but not kept as the new state; the first build has nothing to compare with

Settings: `build.summary.compare`, `build.summary.sizePercent`, `build.summary.durationPercent`

### Steps of a build

- under the summary one line per step with a mark (✓ passed, ! carried on with a finding, ✗ cancelled, · not run), name, short result and time: stop the running program, project tasks before the build, check before compiling, release guard, compile
- on success folded under “Run: 5 steps, 47.8 s”, open on a finding or cancellation; with `build.summary` off only then
- if a step cancels the build, Atlas's message with the reason stands above it and the steps after it read “not run”; a double-click on a line with a location jumps there
- participants without feedback (tasks without `tasks.beforeBuild`, no running program) do not appear
- for AI assistants `get_last_build` returns the steps as `steps` with `cancelled` and `reason`, so they see why a build did not run

Setting: `build.summary`

### Delivery on one page

- the command “Check delivery” (`buildPipeline.delivery`, on by default) summarises for the active project what has to be right before a release, with one light per point in the message window, without building
- points: release options (release guard), version (options against tag or constant, #2642), manifest (DPI awareness), icon (the .ico holds 16, 32, 48 and 256 pixels), resources (no name twice with the same type in an .rc file), deployment (libraries and required files, #2659)
- lights: ok, hint (unchanged version, missing icon sizes, no DPI awareness), violation, unknown (not readable) and off
- `buildPipeline.delivery.checks` switches points on or off: `release, version, manifest, icon, resources, deployment`; only the named ones apply, `-icon` switches a point off, empty = all

### Build events at a glance

- the command “Show build events” (`buildPipeline.buildEvents`, on by default) shows the pre-build, pre-link and post-build event of the active project in the active configuration and platform in the message window, without building (#3950)
- the commands appear as the IDE evaluates them; if the IDE does not provide them, they come from the project options, and the last line names the source
- below them the findings as in the release guard: absolute path outside the project folder, file command without an error check, event set only in one of the configurations; compared with Debug, and in Debug with the release configuration
- a note stands at the event when an error does not stop the build

### Source state as include file

- with `build.sourceInfo` Atlas writes `<project>.BuildInfo.inc` next to the `.dproj` before `make` and `build` (not for background checks, syntax checks and jobs of AI assistants; name in `build.sourceInfo.file`) (#2628)
- constants: `cBuildVcs`, `cBuildCommit` (short Git commit or SVN revision), `cBuildBranch`, `cBuildDirty` (changed files), `cBuildDate` (UTC, ISO 8601), `cBuildConfig`, `cBuildPlatform`; the program includes the file with `{$I Project.BuildInfo.inc}` in the info dialog or a crash report
- `make` writes only when the state changed (nothing is recompiled for the date alone), `build` always; without version control the texts are empty and `cBuildDirty` is False
- `build.sourceInfo.versionKey` (for example `Comments`) carries “branch commit” for the build in the version information of the EXE and is reset afterwards; `build.sourceInfo.incrementBuild` raises the build number with every build (#532)
- the command *Create BuildInfo.inc* writes the file at once and names the line to include it
- the object `build.sourceInfo` in the `atlas.json` of the project (`enabled`, `file`, `versionKey`, `incrementBuild`) overrides the personal settings for this project
- the crash and leak report of the debugger (*Paste crash or leak report …*) names commit, branch, date, configuration and platform from the file of the last build

Settings: `build.sourceInfo`, `build.sourceInfo.file`, `build.sourceInfo.versionKey`, `build.sourceInfo.incrementBuild`

### Without a command-line compiler (Starter, Community)

- At startup Atlas looks for `dcc32.exe` or `dcc64.exe` in the installation folder (#1822); RAD Studio Starter and, depending on the version, Community have no command-line compiler
- the result is in the startup line of `atlas.log` ("command-line compiler: …")
- if it is missing, a notice with a *Settings* button appears once; the "Set up project for Atlas" card on the welcome page says so too
- builds for AI assistants (`build_project`) run through the IDE's compiler anyway and keep working
- project tasks that call `dcc32`, `dcc64`, another `dcc…` or `msbuild` do not start but give the reason; tasks that call the compiler through a script are not recognized

Setting: `diagnostics.editionCheck` (off = behaves as before)

### Disable a compiler warning in place

- A code action on a warning or hint of the last build:
  - wraps the line, the routine or the unit in `{$WARN SYMBOL_DEPRECATED OFF}` … `ON` (or `{$HINTS OFF}`), with an optional reason comment,
  - or turns the warning off in the project options.

Settings: `refactoring.disableWarning`

### Explain compiler messages at their place

- “Explain” in the hover of a message (and in “Atlas Findings”) reads the reported line and names under “Probably here” the pitfall that really applies there (such as two method reference types of the same shape under Delphi 12, or `TMonitor` hidden by `Vcl.Forms`); the other causes of the number follow below.
- If Atlas knows a safe fix, the dialog offers “Fix …” with a diff preview; nothing changes without confirmation, and one undo step reverts it.
- Follow-up errors (`E2250` after `E2003`/`E2010`, `F2063`) are marked.
- Your team's own pitfalls: `compiler.trapCatalog` names a JSON file (relative to `atlas.json`) with entries `{id, codes, names, line, lineAlso, lineNot, rule, title, reason, fix}`; they apply before the built-in pitfalls, in the IDE and in the MCP tool `explain_compiler_message`. An error in the file shows up as a note in the answer, never as an exception.

Settings: `hover.explainMessages`, `hover.explainAtLocation`, `compiler.trapCatalog`

### Quick fixes for compiler messages

| Message | Quick fix |
|---|---|
| H2443 | adds the missing unit |
| E2003 | offers the units declaring the identifier |
| H2077 | removes a dead assignment (keeping a call) |
| W1035 | inserts `Result := Default(T);` |
| W1057/W1058 | add an explicit string cast |
| E2003/E2018 `TMonitor` | writes `System.TMonitor` when `Vcl.Forms` hides the name |
| W1010 | adds `override` or `reintroduce` to the method |

- "Fix all in file" in one undo step

Settings: `refactoring.compilerFixes`

### Safe fixes for all compiler messages

- In "Atlas Findings" a compiler message with exactly one fix and no choice carries a light bulb before the message text; after the last build Atlas asks the server once for all messages (`atlas.server.fixCompilerMessages`), reading only the files of the messages.
- "Apply safe fix …" in the context menu fixes the message, "Fix all safe findings of H2443 …" all messages of the same number in all files. Both show the changes per file as a diff first (files can be cleared), one undo step per file, one entry in the change log.
- "Safe" means exactly one fix without a choice. Messages with several options (such as E2003 with several units) stay for "Explain" and the choice in the editor. Identical changes apply once, two entries in the same `uses` list are set one after the other; a file that would get a syntax error from it is rejected.
- The line of a message is found even if the file has moved since the build.

Settings: `fix.compilerBulk`

### Unit not found

- On F2613/F1026 Atlas searches:
  - the project folder
  - the project group
  - the other configurations
  - the libraries of other platforms
  - the index
- It offers:
  - to add the folder to the search path of this or all configurations (relative to the `.dproj`)
  - or to add the unit to the project
- Otherwise "only for Win32, Win64" or the searched places

Settings: `refactoring.missingUnit`

### Check before compiling

- The units changed since the last successful compile are checked for syntax errors and rule errors before each build
- Report or cancel the build
- **Accompanying changes before the compile:** the same check reports what `coChange` in `atlas.json` requires to be changed as well and what is missing in the uncommitted changes and the unsaved files, e.g. the README without its translation (`build.gateCoChange`, on by default)
  - reported in the Atlas group of the messages window, again only when something changes; the steps of the build name the number every time
  - a warning (the default) never holds up a build; with `co-change-missing` as an error `build.gate` applies
- **Strictness per branch:** `build.gateByBranch` maps branch patterns to a level, for example `main=block; release/*=block; claude/*=off`.
  - the first matching line applies; without a match, without version control or with a detached HEAD `build.gate` applies
  - Git: name of the branch; SVN: folder below `branches/` or `trunk`
  - check and release guard use the same level; the message names branch and level ("build.gate = block for branch main")
  - in a team as the object `build.gateByBranch` in the `atlas.json` of the project; it replaces the personal mapping
  - the Atlas status field shows "Gate: block (main)" while a mapping applies; a click opens the setting
  - for the branch the compile never waits for git or svn: it comes from the project summary, which is kept fresh in the background
- **Build once anyway:** when the check or the release guard blocks a build (`build.gate` = block), Atlas asks after the cancel in the dialog "Build blocked" (`build.gateOverride`, on by default).
  - the dialog names the kinds of findings ("metric-method-length (2), unused-uses (1)") and asks for a reason; "Build once anyway" stays disabled without one
  - "Build once anyway" starts the same build again without a cancel; the gate stays on, the next build checks again
  - "Show findings" opens the Atlas group of the messages window, the build stays cancelled
  - the note (with the reason) goes to the messages window and to the project summary (section `gate`: time, branch, commit, kinds of findings, reason; the last ten), to the log without the reason
  - jobs without a user (Claude Code, quick actions) get no dialog, the cancel stays
  - the dialog replaces the silent override within 10 s; without the setting it works as before

Settings: `build.gate`, `build.gateCoChange`, `build.gateByBranch`, `build.gateOverride`

### Release build guard

- Checks the project options before a release build (DEBUG symbol, debug information, …)
- Optimization (expected on), “Use debug DCUs” (expected off) and “Link with runtime packages” (expected as in Debug, can be set to off or on; message e.g. “Runtime packages are on, in Debug off”)
- Units for development only in the `uses` of the `.dpr` without `{$IFDEF DEBUG}` (also `{$IFNDEF RELEASE}`): `TestInsight.*` by default, masks with `*` in `build.releaseDebugUnits`; `FastMM4` only when `FullDebugMode` is among the conditional symbols of the release configuration; the message jumps to the line in the `.dpr`
- Every check can be switched off individually in the “Release build” area; with `build.gate` = block the new findings cancel the build like the others
- `versionMatches`: the version of the project options against the version the program carries: a text constant (`build.releaseVersionSource = App.Version.cProduct`, text literals also with `+`) or the tag at HEAD (`tag`; Git: state of the last version control query, SVN: path `tags/2.2.1`); the parts both have are compared (`2.4.0` matches `2.4.0.17`). Without a source, or when it cannot be determined, Atlas checks nothing and says so once per session
- `dpiAware`: the program carries a manifest that does not declare PerMonitorV2 (the IDE template with the DPI mode from the project options, or an own manifest); packages and programs without a manifest are not reported
- `sbom` (rule `release-sbom`, only effective with `build.sbom = afterRelease`): libraries of the bill of materials without a version or license, and licenses matching `sbom.licenses.deny` (not allowed) or `sbom.licenses.review` (review before delivery); the message points at the `uses` entry of the `.dpr` that reaches the library first (double-click jumps there) and names the fix in `sbom.components`. With `sbom.vulnerabilities = osv` also components with known vulnerabilities or without updates and, if OSV.dev does not answer, the reason (#3616). Without a running server the check is skipped with one notice per session; if a running server gives no usable answer within 5 seconds, the guard reports “Bill of materials not checked” and the build continues
- `mapFile`: the map file is not detailed (target `publics`: not at least publics); crash reports and `resolve_address` cannot resolve addresses otherwise
- `buildEvents` (rule `release-build-events`, #3950): pre-build, pre-link and post-build event of the configuration with an absolute path outside the project folder (macros like `$(OUTPUTPATH)` allowed), with `copy`, `xcopy`, `del`, `erase`, `move` or `robocopy` without an error check (no errorlevel in the same or the next line, no `||`; the last command only when “Cancel on error” is off), or set only in Release or only in Debug. The server performs the same check with the rule `release-build-events` for CI and release builds

### Bill of materials after the release build

With `build.sbom = afterRelease` (#3617) the server writes the bill of materials next to the exe in the background after every successful release build (`<program>.cdx.json`; format `build.sbomFormat`: `cyclonedx` = CycloneDX 1.6 or `spdx` = SPDX 3.0.1). The “Atlas” message group names the file and the number of components; the project summary (section `release`) remembers file, format and count per configuration and platform. This needs `build.releaseGuard`; if the build fails or writing fails, the message group says so. Default `off`.

### Known vulnerabilities of the components

With `sbom.vulnerabilities = osv` in the `atlas.json` or `settings.json` (#3616; default `off`) Atlas compares the libraries with a package URL and the bundled DLLs (OpenSSL, SQLite, MySQL client, libpq) with [OSV.dev](https://osv.dev) and names the end of life of versions without updates (OpenSSL 1.0.2, 1.1.1 …).

- Where it appears: `AtlasServer --sbom`, the MCP tool `get_sbom`, the rule `component-known-vulnerability` in `AtlasServer --check` (warning, error from severity “high”; at the `uses` entry of the `.dpr` that includes the component or the loading unit; the DLLs of all enabled Windows platforms of the project are checked) and the release guard (check `sbom`)
- **Privacy:** only the package id (package URL, Git repository and tag, or name of the package at Bitnami) and the version go to `api.osv.dev`, no paths, project names or source code. Atlas asks only when the setting is on, and never while typing. Like any web server the service sees the IP address, and it learns which versions of these libraries you use
- OSV.dev is asked by `--sbom`, `get_sbom`, `--check` and the release guard. The check tools for AI assistants (MCP) and the editor never ask; they only report what a remembered answer contains
- An answer applies for 24 hours (`sbom.vulnerabilityCacheHours`, file `%LOCALAPPDATA%\Atlas\sbom-vulnerabilities.json`); without a network the last one continues to apply: the report names its date, `--check` warns on stderr and the release guard reports it
- If OSV.dev does not answer: all requests of a project share one time limit (`--sbom` and `get_sbom` 20 seconds, `--check` 5, release guard 2), and the same run or running server does not ask again for a minute, not for the next project either. `--check` names the components it could not check on stderr, the report counts them separately, and the release guard reports it but never cancels the build because of it
- Package URLs from `sbom.components`: those of package registries (`pkg:nuget`, `pkg:npm` …) are sent as they are, without qualifiers and subpath (these may contain addresses of your own network). For `pkg:github`, `pkg:gitlab` and `pkg:bitbucket` Atlas asks for the Git repository; the version has to be the tag (`pkg:github/madler/zlib@1.3.1`), with or without a leading `v`. If the tags look different, enter the whole tag (`pkg:github/curl/curl@curl-8_4_0`). The address of such a repository therefore goes to OSV.dev, that of a private one too: if you do not want that, do not enter a package URL. `pkg:julia` needs the qualifier `uuid`, the only one sent along. Other types (`pkg:generic`, `pkg:conan` …), Alpine (`pkg:apk/alpine`, where OSV.dev knows only the source packages), Julia without `uuid` and a commit as version are listed as “not checked”
- OSV.dev does not list every version for the source repository of a library. For the bundled DLLs Atlas therefore asks two sources and merges the hits (the same vulnerability counts once, with the CVE id and the higher severity): SQLite and PostgreSQL also at Bitnami, which knows patch releases such as SQLite 3.45.1, OpenSSL also in the repository `kzalewski/openssl-1.1.1`. If one of the two queries stays without an answer, the component does not count as checked; hits of the other one are still in the report, with the note “comparison incomplete”
- For OpenSSL before 3.0 and for MySQL OSV.dev gives no reliable answer: for OpenSSL 1.0.2 and 1.1.x vulnerabilities are missing and fixed ones are listed as open; for MySQL newer versions are missing almost completely. Report and finding say so, with and without hits. For old versions the end of life is what counts
- For `libpq.dll` and `libmysql.dll` OSV.dev names the vulnerabilities of the whole product, mostly those of the server. Report and finding say so (`wholeProduct` in JSON), and the rule reports them only as a warning, even from severity “high”
- Further DLLs: `"sbom": { "knownLibraries": [{ "file": "zlib1.dll", "product": "zlib", "repository": "https://github.com/madler/zlib", "tag": "v{version}" }] }`
- A hit that does not apply (such as a backported fix) is suppressed with a reason: `// lsp-ignore: component-known-vulnerability -- fixed in our own build`. That applies to the check rule; in the release guard “Build once anyway” lets it through. OSV.dev assigns the versions of OpenSSL imprecisely: Atlas counts only hits that list the tag explicitly and says so in the message; the report states how many hits do not list the version. No hits are no proof of safety

### SDK and deployment before the build

- Two steps before the compile for platforms other than Win32 and Win64 (`buildPipeline.sdkCheck`, `buildPipeline.deploymentCheck`)
- SDK: no SDK set up for the platform, none assigned as the default, or its folder is missing; when the IDE gives no answer (Starter edition) Atlas reports nothing. The level is that of `build.gate` (also per branch, `build.gateByBranch`)
- Deployment: libraries the source loads at runtime (`external` declarations, `LoadLibrary` with a literal, FireDAC driver units) and the files from `deployment.required` in `atlas.json` against the Deployment Manager files in the `.dproj` (`sqlite3` matches `sqlite3.dll`, `libfoo.so.1` matches `libfoo.so`); the check needs the running server and reads only names that appear as a literal in the source. Own level `buildPipeline.deploymentCheck` (off, warn, block; default warn)
- Under Windows after the build: the same files next to the EXE; nothing is left to cancel, the message is enough
- One message per finding with rule ID (`delivery-sdk`, `delivery-files`), a location in the source to jump to and a hint where to change it; at level block the build is cancelled, overridable once like the other checks
- The deployment files come from the `.dproj` on disk: changes in the Deployment Manager are seen after saving

Settings: `buildPipeline.sdkCheck`, `buildPipeline.deploymentCheck`

### Build once on opening

- As soon as the IDE is idle
- Optionally always with the same configuration and target platform (say Debug/Win64) whatever the project is set to
- Afterwards the project is back as it was

### Stop the running program before the build

- If the exe is still running outside the debugger, Atlas asks before compiling “AtlasDemo.exe is still running. Stop it and build?” (Yes, No, Always) instead of letting the build fail with F2039 at the end
- Stops politely first, after 2 s forcibly; programs in the debugger stay untouched
- For a package, a notice names the programs that still have the BPL loaded (`build.stopRunningProgram`: ask, always, never)

<a id="window-atlascompilerswitches"></a>
### Compiler switches at the cursor

- A dockable window lists the effective `R`, `Q`, `O`, `C`, `I`, `A`, `HINTS`, `WARNINGS`, disabled warnings and active symbols at the cursor position
- Each with its origin: project option, compiler default, include file or directive with line, e.g. `R−, set in line 10`
- Plus platform and configuration
- Values that differ from the .dproj are highlighted
- Double-click jumps to the directive or opens the project options
- Optionally the deviations stand in the status bar (`R− Q− HINTS OFF`)
- Command `Atlas.CompilerSwitches`

Settings: `build.compilerSwitches`, `build.showSwitchesInStatusBar`

<a id="window-atlasprojectoptions"></a>
### Compare project options

"It runs in Debug but not in Release" is often a difference in the options. The dialog puts the options of all configurations and platforms side by side.

- One row per option (compiler, linker, search paths, defines, output, version info, other), one column per configuration and platform; the cell shows the effective value
  - The values come from the `.dproj` with inheritance (base › configuration › platform); macros such as `$(Platform)` are resolved
  - Over a cell you see the value and its origin (e.g. "Set in: configuration Release, platform Win64"), and for lists the entries only this column has
- Differing cells are bold in the warning colour; "Only differences" shows only the rows where the columns differ, so a define set only in Release is easy to see
- The search box filters by option name and value
- "Show base column" adds the base column (valid for all configurations) per project
- "Compare with" puts a second project of the project group in the same table; the columns then carry the project name
- Editable (#3875): double-click or `F2` changes a cell, by kind (yes/no and enumerations as a choice, lists and search paths with one entry per line, paths with a folder picker). The value is set on exactly the level of the column; if it is only inherited there, it is set there anew. Empty input sets an empty value
  - Context menu: "Move to base", "Copy to all columns", "Reset to inherited value" and, with two projects, "Take value from the other project"
  - Writing goes through the Open Tools API; the project is then modified in the IDE. Changed, unsaved cells are marked; the hint says "changed, not saved"
  - The Open Tools API has no undo for project options: "Discard" restores the original values per level, "Save" saves the project through the IDE. Unsaved changes stay in the IDE project after closing
- Command `Atlas.ProjectOptions` (Atlas menu › Build › Compare project options…); the server computes the table (`atlas.server.projectOptions`)

<a id="window-atlasruntimefiles"></a>
### Determine runtime files

“Does the program also run on the customer's machine?” The window lists which files the built program needs at run time and where they are on this machine.

- Sources: runtime packages of the project file (with their own dependencies) and DLLs that units load later (`midas.dll` unless `MidasLib`, OpenSSL, FireDAC drivers, WebView2, Skia); own entries go in `atlas-runtimefiles.json` in the project folder (`{"companions":[{"unit":"…","files":["…"],"unless":"…","platform":"Win32","reason":"…"}]}`).
- Per file the place: next to the program, in the system, on the search path, only in the Delphi installation, or not found. “Only in the installation” means the file is missing on a machine without Delphi.
- “Copy list” puts the rows on the clipboard. “Copy next to the exe” asks first and copies what is still missing next to the program; existing files stay untouched, system files are never copied.
- With `build.runtimeFilesAfterRelease` (off) a successful Release build by the user reports in one line of the message view how many files are missing or only in the installation.
- The server computes the list (`atlas.server.runtimeFiles`, core in `Atlas.Common.RuntimeFiles` and `Core.RuntimeFiles`).
- Command `Atlas.RuntimeFiles` (Atlas menu › Build › Determine runtime files…)

<a id="window-atlasexesize"></a>
### Exe size by unit

“Why is the exe so big?” The window shows how much each unit adds to the size, big before small.

- The source is the detailed map file of the last build (*Project Options › Linker › Map file: Detailed*). If it is missing or not detailed, the window names exactly that way.
- Per unit code, data, BSS and TLS as one sum, plus the origin: project, library (by the bill of materials) or installation. The sums per origin are on top. Linked object files (`.obj`) show up under one entry of their own.
- Small units (under 64 bytes, adjustable) are marked, with the addition “probably only for its initialization” when the unit has an initialization section: such a unit is often in the program only for that.
- The comparison with the previous build of the session is in the “Change” column; the biggest growth is on top in the message line. The state lives only in the memory of the IDE session.
- With `build.analyzeExeSize` (on) a successful build by the user reports the size and the biggest growth in one line of the message view; without a detailed map file the hint comes once per project and session.
- The server computes it (`atlas.server.exeSize`, core in `Atlas.Common.ExeSize` and `Core.ExeSize`, origin from the bill of materials of #3613).
- Command `Atlas.ExeSize` (Atlas menu › Build › Exe size by unit…)

<a id="setting-buildreloadpackages"></a>
### Reload design packages when building

Building an installed design package otherwise means restarting the IDE to get the new components. With `build.reloadPackages` (off by default) Atlas does the unloading and loading.

- Before the build Atlas unloads the package from memory (it stays in the list of installed packages) and loads the same package again afterwards, even if the build fails (then the old version, with a note).
- This is for builds whose output is a `.bpl` that is installed as a package. IDE packages and Atlas itself are left out; after a successful build of Atlas a note says once that the new version is active after the IDE restarts.
- If open forms use components from the package, Atlas asks whether to close them. With “Build without replacing”, in builds for the assistant (never a question) or when a form stays open, the build runs as before.
- If unloading or loading fails, the reason is in the message view; the IDE loads the package at the next start.
- Atlas only reloads packages it unloaded itself and never changes the package list.

<a id="window-atlasprojectchanges"></a>
### Show project changes

"Who switched off range checking?" The window lists in plain words what changed in the project file (`.dproj`), instead of a diff of the XML.

- Compared with the last commit of the project file (Git or SVN); without version control, with the state when the project was opened
  - The file on disk is compared: a project with unsaved changes in the IDE is flagged in the window, and those changes appear after saving
- One line per change, with its scope in brackets: "Conditional symbol `TRACE` removed (Release, all platforms)", "Search path `..\Common` added (Debug, Win64)", "Version info build: `41` → `42` (all configurations and platforms)", "Unit `Orders.pas` added to the project", "Platform `Win64` added (Debug, Release)"
  - Lists (conditional symbols, search paths, namespaces, unit aliases, runtime packages) count entry by entry; values (output folder, optimisation, version info) show old and new value
  - The same change in several configurations and platforms is one line with its scope ("Release, all platforms", "all configurations, Win64")
- What changes no effective value stays out and is counted ("3 changes without effect hidden"): reordered unit references (the IDE reorders on saving), whitespace, settings that equal what is inherited anyway
- "Undo" takes a change back in the IDE project options, on the level where the option is set (project, configuration or platform); the project is changed but not saved, so you can still check it. If not every level or entry is found, the message says "only partly undone"
  - Not offered for units, packages, configurations and platforms: they stay with the project manager
- Read only until you press "Undo"; the server computes the lines (`atlas.server.projectChanges`, core in `Lsp.Internals.ProjectChanges`)
- Command `Atlas.ProjectChanges` (Atlas menu › Build › Show project changes…)

<a id="window-atlascomponents"></a>
### Atlas Components (bill of materials)

“What is inside my program?” The window shows the bill of materials (SBOM) of the active project; the server writes the same data as CycloneDX or SPDX (`atlas.server.sbomComponents`, `atlas.server.sbom`).

- Groups: Embarcadero (Delphi installation), libraries, project group, runtime files; each row has version, license, supplier and the number of units of the project that include the component.
  - What is missing reads “missing”; “Only missing details” shows only components without version or license, the search finds name, version, license and supplier, the origin narrows to one group.
- Below the list the selected component (supplier, users, folder; scrolls when space is short, gives way before the list), then the status line (“11 components · 3 details missing · Kasse (Release, Win64) · checked with Kasse.map 21:40”) and the keys.
- “Save SBOM …” (Ctrl+S in the list, also in its context menu) lets the server write the file next to the exe and reports it in the messages window; the format is `build.sbomFormat`. Outside the list Ctrl+S saves the file in the editor as usual.
- “Complete details …” (F2) for libraries with a folder: name, version, license (SPDX identifier; for a typo the dialog suggests the spelling of the SPDX list), supplier and package URL; “Save in” project (`atlas.json`) or all projects (global file) writes the entry under `sbom.components` with the folder as mask, then the window reloads.
  - The server delivers the new text of the `atlas.json` (`atlas.server.sbomDetails`, checks the license), the IDE writes the file; the plugin does not include `Atlas.Common`.
- “Export CSV …” (Ctrl+E, also in the context menu of the list; #3886) writes the shown rows – with filter and search, in the order of the list – as CSV; it suggests `<project>-komponenten.csv` next to the project.
  - Columns: origin, name, version, license, supplier, used by; folder or file, package URL and missing details only if a row has them.
  - For Excel: UTF-8 with BOM, line end CRLF, fields with separator, quote or line break in `"`. Separator from `build.componentsCsvSeparator` (one character or `\t`), empty = list separator of the system (`;` in German Windows).
  - Afterwards the status line names the file and the number of rows; if the file cannot be written, the reason appears there and in the messages window.
- Enter and double click open the folder of the component in Explorer, F5 reloads.
- States: no project, “Reading the bill of materials …”, server not reachable or no answer, “No component matches the filter”.
- Settings `build.componentsWindow` (default on; off = neither window nor command) and `build.componentsCsvSeparator` (default empty); command `Atlas.Components` (Atlas menu › Build › Atlas: Components (bill of materials) …, View › Atlas).
- Limits: entries cannot be removed here (edit the `atlas.json` for that); the server detects the version from Git (`git describe`), never guessed, for GetIt components only by assumption.

<a id="window-atlasdeprecatedusages"></a>
### Replace deprecated calls (#568)

"Which calls will break with the next library update?" The window lists every use of a `deprecated` symbol in the project and replaces them in one go where the replacement is clear.

- One row per symbol with the number of uses, the replacement and its state; the second list shows the places (file, line, source "index" or "build")
- Sources: the W1000/W1001/W1006 messages of the last build of the project, plus the deprecated uses the index finds without any build (rule `deprecated-symbol`); the same place counts once
- The replacement comes from the `deprecated '…'` text of the declaration; only an unambiguous one (a single identifier or qualified name) is offered. Otherwise the row says "no unambiguous replacement" and has no "Replace all"
- "Replace all …" shows a preview (file, line, before and after); after confirming, each file is changed in one step, so Ctrl+Z undoes only that file. Files open in the editor are changed there, others by the policy of the setting for unopened files
- "Go to" jumps to the selected place; after replacing, the window checks again
- The server computes the groups (`atlas.server.deprecatedUsages`, core in `Lsp.Adapters.DeprecatedUsages`); the plugin sends the files of the active project and the deprecated messages of the last build
- Command `Atlas.DeprecatedUsages` (Atlas menu › Build › Replace deprecated calls…)
<a id="window-atlasversioninfo"></a>
### Version info of all configurations

"Does Release Win32 still carry the old version number or an empty company name?" The window shows the version info of the whole project in one table, instead of clicking through the project options for every configuration and platform.

- Rows: version (major, minor, release, build), "include version info", "auto increment build (IDE)", locale, and every entry of `VerInfo_Keys` (CompanyName, FileDescription, FileVersion, InternalName, LegalCopyright, LegalTrademarks, OriginalFilename, ProductName, ProductVersion, Comments, and any other the project has)
- Columns: the base and each configuration with its platforms (a configuration without platforms stands alone)
  - Inherited values are gray, the cell of a configuration that differs from the base is bold in the warning colour; hovering a cell names the entry, the column and where the value comes from
- Edit in the cell: double-click, `F2` or `Enter` opens the field over the cell, `Enter` applies, `Esc` discards; arrow keys move between cells
  - Numbers must be whole numbers, switches `true` or `false`; the message names what is missing and the field stays open
  - A value equal to the inherited one is not written (no needless own value); an empty value of a number or switch is "remove deviation"; for `VerInfo_Keys` entries, empty is a valid value
  - An entry of `VerInfo_Keys` is written as the whole list of the level (the IDE stores the list as one option); a list equal to the inherited one is removed again
- "Set for all" writes the value of the selected cell to the base and removes the deviations of that row in all configurations and platforms; "Remove deviation" makes the selected cell inherit again (not available for the base)
- The window changes the IDE project options (not saved until you save the project) and shows unsaved changes, too; it never touches the `.dproj` file directly
- Build number: `dialogs.versionInfo.autoIncrement` is `off` (default), `release` (after a successful build of a configuration whose name contains "release") or `always` (after every successful build); Atlas raises `VerInfo_Build` in the project options where the value is set (the base if no configuration sets it) and reports "build number of App.dproj increased to 42". Only builds started by you or by an AI assistant count, not the matrix, test runs, build on open or other builds started by Atlas
  - Not for Atlas' own background checks, for Code Insight and for "build on open"
  - If the IDE counts itself (`VerInfo_AutoGenVersion`), Atlas does not increase in addition and says so once per project
- Command `Atlas.VersionInfo` (Atlas menu › Build › Version info (Atlas)…); with `dialogs.versionInfo` off the window and the increment are off; the IDE page in the project options stays as it is
- Core without VCL and IDE: `Atlas.IDE.Build.VersionInfo.Providers.View` (table, inheritance, plans for edit, set for all, remove, increment) and `Atlas.IDE.Build.VersionInfo.Internals.Keys` (parse and compose `VerInfo_Keys`)

<a id="window-atlascompilermessages"></a>
### Group and compare compiler messages (#518)

With many warnings the IDE message view is hard to read. The window shows the messages of the last build grouped, filtered and compared with the build before.

- The source is the messages of every build you start in the IDE (build project, make, build); the history lives until the IDE closes and is not saved
- Grouped by unit, number (`W1036`, `H2164`) or severity; errors, warnings and hints can be hidden one by one, and the search looks at file, number, text and platform
- The same message from several platforms appears once, with the list of platforms ("Win32, Win64"); if the configurations differ as well, they are named too ("Win32 Debug, Win32 Release")
- "new" marks what the previous build of the same target (platform and configuration) did not have; what is missing now stands as "fixed" in a group of its own at the end. "Only changes" shows just these two
  - Messages are compared by file, number and text, not by line: a warning that only moves because lines were added above it is neither new nor fixed. If the same message occurs several times in a file, the occurrences are counted
  - The first build of a target has nothing to compare with; the summary under the list says so
- "Go to place" (or double-click, Enter) closes the window and jumps to the message in the editor; messages without a file and fixed messages have no place
- Hovering a message shows the explanation of its number (#54: name and cause) and whether it is new or fixed
- Follow-up errors (#560): after a syntax error the compiler often reports many more errors that are only consequences of the first. Such probable follow-up errors are shown grey and italic, the column "Status" says "follow-up", the hover names the cause (line and number, with the file name if it is another file), and the summary counts them separately. The cause stays highlighted
  - The first error of each file is a cause. A later error counts as a follow-up if it stands in the same routine as the cause (Atlas recognises a routine by a line that starts unindented with `procedure`, `function`, `constructor`, `destructor` or `operator`; nested, indented routines belong to the outer one), or if the cause breaks the structure of the unit (E2029, E2066, for example a missing `end;`) and the error is a typical consequence (E2029, E2066, E2033)
  - Two independent errors in different routines both stay causes. F2063 ("Used unit cannot be compiled") follows the first error of the named unit, over several levels down to the root
  - Only errors count; warnings and hints stay as they are. The detection looks at all messages of the build, including those hidden by the filter, so a hidden cause is not missing
  - The checkbox "Dim follow-up errors" in the window switches the marking; the default is in the options under *Atlas › Compiler* (`build.dimFollowUpErrors`, on). The dimming only applies in this window, not in the "Atlas findings" window
  - The detection is a hint, not a proof: Atlas only sees the source through the routine headers. If a file cannot be read, the error number alone decides
- History: per build time, target, duration, result and the number of errors, warnings and hints, the last 20 builds per project (up to 8 projects). Atlas keeps the messages themselves only for the last two builds of each target
- The plugin groups and compares itself; only the explanation in the hover comes from the server catalog
- Command `Atlas.CompilerMessages` (Atlas menu › Build › Group and compare compiler messages…); it works on demand and has no permanent UI, so it has no switch of its own

<a id="window-atlasrulegaps"></a>
### Rule gaps after a build (#3933)

The compiler warns, but Atlas does not? Such messages are templates for new check rules. Atlas collects them by itself after each build.

- When: After each build by the user, the running Atlas server compares the messages of the compiler with the findings of the check rules at the same place (same file, line ±2, code → rule as in `explain_compiler_message`). The compiler reports W1035 at the end of the function; a finding at its head counts there as well. For W1033 (implicitly imported unit) and W1201 to W1208 (XML comments), one finding of the rule in the file is enough. It remembers what no rule reports; once a rule covers the message, the entry disappears with the next build. If no server is running, Atlas does not start one for this; the build then stays uncompared, and the dialog says so. The check in the background after saving does not count
- What does not count: follow-up errors, messages without a file, missing units, files or packages and messages in third-party libraries (RTL). Messages whose rules are switched off in the file are not compared either, nor is any message with a rule while the index is still loading; codes without a rule are always gaps. A finding suppressed with `lsp-ignore` does not cover its message
- If there are gaps, a line appears in the message view after the build. *Atlas › Build › Rule gaps …* opens the dialog "Atlas rule gaps": at the top, per compiler code, the count, last time, Delphi version and an example, below it the places of the selected code and the source line with the name marked
- Enter or a double-click on a place jumps to the editor, Del removes the place or, in the upper list, all places of the code, "Clear" deletes everything after a question
- "Copy as issue draft" puts a finished draft for a new rule on the clipboard. "Create minimal case …" reduces the unit of the selected place to a small example (types of other units become stubs, names, strings and comments of the project are replaced, including conditional symbols and file names in directives) and shows it for shortening and copying. If part of that cannot be replaced without losing the place, the dialog warns and names it. "Copy issue draft with case" takes only the compiler code, count, Delphi version and the case, not the original message, files and source lines; those are only in the draft without a case. The case is unchecked: only a build with Delphi shows whether the message remains. If the line has moved since the build, Atlas finds it again by its text; if it is gone, there is no case
- Store: `regelluecken.json` in the data folder of Atlas (`%LOCALAPPDATA%\Atlas`), the same format as with `AtlasServer --rule-gaps-store`; entries stay for 90 days. Atlas sends nothing
- Setting `build.ruleGaps` (options › Compiler, default on): off = no comparison, no line, and the command disappears. The dialog remembers its size
- Command `Atlas.RuleGaps` (Atlas menu › Build › Rule gaps …); the server does the work (`atlas.server.ruleGaps`, core in `Atlas.Common.Compiler.RuleGapScan`)
- Limit: the entry in the context menu of the message view of the IDE is still missing (#3949)

### Detect false Error Insight messages (#567)

The built-in Error Insight of the IDE sometimes reports errors the compiler does not know (red squiggles under valid code, especially in large projects, with generics or include files). After a build Atlas compares them with the compiler and shows which errors of Error Insight are not confirmed.

- When: If a compiler run ends without errors (a build by the user or the check in the background after saving, #548), Atlas reads the errors of Error Insight in the open files of the project and compares them with the messages of the compiler. An Error Insight error counts as confirmed if the compiler reports an error in the same file and line. Where the compiler has no error, the Error Insight error stands as unconfirmed
- Where: The status bar shows "Error Insight: n unconfirmed"; a click (or the command `Atlas.ErrorInsightCheck`, Atlas menu › Build › Compare Error Insight with the compiler…) opens the list with file, line and message; double-click, Enter or "Go to place" jumps to the editor. Without unconfirmed errors the field stays away
- If the run ends with errors, Atlas does not judge: the compiler has not seen all files then, an Error Insight error in an untouched file would be no proof
- The one-time offer: on the first finding Atlas shows the dialog once by itself and offers to switch the built-in Error Insight off, with the reason that the compiler message is reliable and Atlas provides its own check of the source. The switch only changes the value of the IDE (value "Error Insight" of the IDE in the registry), takes effect at the next start of the IDE and can be reverted at any time in the same dialog (or through the command). After that Atlas does not ask by itself again (marker `build.errorInsightOffered`, not visible in the options)
- Readability of Error Insight: Atlas reads it like the window "Atlas check" (source "IDE", Open Tools API `IOTAModuleErrors`). If the source is switched off (`problems.ideErrors`) or the IDE answers too slowly, Atlas shows no number; the command then explains that Atlas cannot read the messages and still offers the switch
- Setting `build.errorInsightCheck` (options › Compiler, default on): off = no comparison, no status field, no offer, and the command disappears

### Marks on the editor tabs (#563)

Whether a unit has errors or warnings shows up only in the editor or in the message view. Atlas therefore puts a thin strip on the lower edge of the tab: red for errors, yellow for warnings without errors.

- What counts: messages of the compiler (from the last build or the check in the background, #548) and findings of Atlas (syntax, check rules with severity error or warning). Not counted are errors of the IDE Error Insight, failed tests, findings of project tasks and inactive regions. A finding the compiler confirms counts once
- Hint: If the IDE shows a hint for the tab (the path of the file), Atlas appends the numbers: "Errors: 2, Warnings: 3"
- When the marks change: with the state of the findings. Findings of Atlas follow typing and checking; messages of the compiler stay until the next build or the check in the background replaces them. Files with the same name in different folders are assigned to the tabs in order, like "Continue" on the welcome page
- How it draws: The IDE draws its tabs unchanged; after every paint Atlas lays the strip on top (the Open Tools API has no way to decorate tabs). The tab control is not documented. Atlas therefore checks before the first paint that it has the property `Tabs` and the method `ItemRect`; if one is missing Atlas draws nothing, the tabs stay as they are, and a line in the diagnostic log names the reason
- Setting `build.tabMarkers` (Options › Compiler, default "Compiler and Atlas"): `compiler` counts only messages of the compiler, `off` draws nothing, unhooks and lets the timer rest

### Help with internal compiler errors (#566)

When the compiler stops with "F2084 Internal error" (also "interner Fehler" in Delphi with a German interface) or with "Out of memory", the cause is almost never the source code but stale intermediate files (DCUs), the compiler, or the full address space of the 32-bit IDE. Atlas recognises this and offers the steps that usually help after the build.

- Detection: a message of severity error or fatal error with "Internal error", "interner Fehler" or "Out of memory" in the text. Other errors, warnings and hints trigger nothing; neither does a unit that merely has "Internal" in its name
- The dialog names the affected unit (from the file name of the message) and three steps; on "Out of memory" it explains that the 32-bit IDE fills its address space in large projects and that the restart frees the memory:
  1. Delete the DCUs of the unit and of all units that depend on it (from the unit relations of the server, all levels), then rebuild quickly (Make). Only `.dcu` files with exactly these unit names are deleted, in the output folder of the project (project option "Unit output directory" with platform and configuration substituted, otherwise next to the sources and in the project folder, last `Platform\Configuration` under the project folder); message "N .dcu files deleted". If the server is not running Atlas deletes only the DCU of the unit itself and says so
  2. Clean the project (the IDE's "Clean" command) and rebuild everything (Build)
  3. Restart the IDE: Atlas asks if there are unsaved files, saves them, closes the IDE and starts it again with the same project through a small script in the temp folder, which deletes itself afterwards
- Atlas remembers per project (`%LOCALAPPDATA%\Atlas\internal-fixes.txt`) which step helped and shows it first the next time with the note "helped last time". A step counts as having helped when the user's next build succeeds without an internal error (it survives the restart of the IDE because Atlas notes the step as "pending" beforehand); if the error comes back Atlas forgets the step
- After a step by Atlas the dialog does not open again at once; a message appears instead ("The internal compiler error persists"); the command "Help with an internal compiler error…" (Atlas menu, visible only while an internal error exists) opens it at any time. Only builds of the user and Atlas's own rebuilds count; background checks (#548), "Clean", "Link" and requests of others (build on open, Claude Code) do not count
- Error report: "Prepare an error report …" creates a file `report.txt` (message, code, unit, Delphi version, project, configuration, platform; without source code and without folder paths, in English) and a copy of the project file (`.dproj`) under `%LOCALAPPDATA%\Atlas\reports\InternalError-<unit>-<time>` that can be given to the vendor, and opens the folder
- Setting `build.internalErrorHelp` (Options › Compiler, default on): off = no detection, no dialog and no command
<a id="window-atlasprojectoptionsearch"></a>
### Search project options

"Where do I switch on range checking?" The window finds an option by name, compiler switch or value, shows its page in the project options and its effective value per configuration, and opens that page.

- Search by display name (English or German), compiler switch (`$R`, `-$Q`, `{$R+}` or the long name `$RANGECHECKS`) or value; every word of the input must match
  - Typing starts the search after a short pause; an empty field lists the options the project sets
  - A compiler switch shows exactly that option; otherwise hits are ranked by how well the name fits (exact, beginning, word start, inside), then matches in the page name, then matches in the value
- A hit shows the option, its page in the project options ("Building › Delphi Compiler › Compiling") and the effective value; the lower list has one line per configuration and platform with the value and where it is set (project, configuration)
  - The values come from the `.dproj` with inheritance (base › configuration › platform), as in "Compare project options"; differing values are bold in the warning colour
  - An option no configuration sets reads "not set (compiler default)"
- `Enter` closes the window and opens the project options on the page of the hit; `Ctrl+C` copies name, page, switch and the value per column; the arrow keys move between hits
- Page selection is unofficial: the Open Tools API opens the project options without choosing a page, so Atlas looks for the page tree in the open dialog and selects the node. If that fails in an IDE version, the dialog opens on the page used last and a message names the page
- The option catalog sits in Atlas (`Lsp.Internals.ProjectOptions.Catalog`): name in the `.dproj`, display name in both languages, page, kind, compiler switch and the Delphi versions that offer the option (e.g. DPI awareness since 10.4); options the installed IDE does not have stay out unless the project sets them. Options Atlas does not know are found by name and value, without page
- In the command palette: `option: range` lists the hits as rows (page, value, switch); `Enter` opens the page, `Ctrl+C` copies
- Command `Atlas.ProjectOptionSearch` (Atlas menu › Build › Search options…); the server computes the hits (`atlas.server.projectOptionSearch`)

Setting: `dialogs.projectOptionsSearch`

### Cost of an interface change (#2636)

When you save a unit Atlas shows in the status field what the change costs: “Recompile: 41 units (~38 s)”. A change in the interface part of a unit makes every unit that uses it (also indirectly) recompile; a change in the implementation part does not.

- Comparison: Atlas builds a fingerprint of the interface part from the words of the unit, without comments and whitespace, and compares it with the state “last compiled”. Atlas cannot come closer than the first time it saw the file and the state after every successful build without reading the `.dcu` (an approximation). For `inline` routines and generic types every change of the bodies counts as an interface change, because the compiler inserts them into the callers
- Set: the units of the uses graph that are recompiled; changes of several files since the last build are united (each unit once). The tooltip names the first ones. While the server is still building the graph the field says “calculating …”
- Time: after every successful build Atlas keeps the duration and the recompiled units (the `.dcu` files created during the run; the last 20 builds in `%LOCALAPPDATA%\Atlas\change-cost.json`). From that Atlas estimates the time per line or per unit; if the measurements vary too much it names only the level low, medium or high instead of seconds. Before the first measured build there is no time
- The field disappears after the next build. Not implemented: a column “estimated time per change” in the ranking of units and the change frequency from version control
- Setting `build.interfaceChangeCost` (Options › Compiler, default on): off = no request to the server, no field
- Server command `atlas.interfaceChange` (files with their fingerprint at the last build, measurements; answer: kind of change per file, set, estimate)

<a id="window-atlaspatheditor"></a>
### Edit the search and library path

"Why can the compiler not find the unit?" The window shows every entry of the path list with its resolved path and state and edits the list without touching the long line in the project options by hand.

- Two commands: *Atlas › Build › Edit search path …* (search path of the active project, option `DCC_UnitSearchPath`) and *Edit library path …* (library path of the IDE per platform)
- One tab per level: for the search path the base, every configuration (Debug, Release …) and each platform; for the library path the platforms of the IDE. The active configuration and platform opens first
  - Each level shows its own list as it stands in the `.dproj`; the entry `$(DCC_UnitSearchPath)` stands for the list of the level above, it is kept and counts as "inherited"
- The table shows per entry: number, text as stored, resolved path (macros such as `$(Platform)` and `$(BDS)` substituted, relative to the project folder), number of `.pas` and `.dcu`/`.dcp` files in the folder, state and "Present in"
  - States: present, missing (error colour), only `.dcu`/`.dcp`, empty (no units), macro unknown, inherited and duplicate (same path as no. n, also when spelled differently like `..\Common` and `..\common\`; warning colour)
  - "Present in" tells whether the entry is in all counterparts of the level (Debug and Release, the platforms of the library path), only here (bold) or in x of y
- Editing: `Add …` (folder picker; the entry goes before the reference to the level above), `Edit` (`F2`, double click), `Remove` (`Del`), `Alt+↑/↓` or drag to reorder, `Make relative` (relative to the project folder, also with `..`; not for macros, already relative paths and another drive)
  - `Ctrl+V` inserts a list from the clipboard as single entries (`a;b;c` or one path per line), `Ctrl+C` copies the selected entries, all without a selection, separated by `;`
  - "Apply to all configurations" (for the library path "Apply to all platforms") brings an entry that exists only in Debug into Release with one click; "Remove from all …" takes it out everywhere
- The footer sums up before and after ("2 added, 1 removed"). `Apply` writes all changed levels in one step, `Cancel` and `Esc` discard everything
  - Search path: the own value of every changed level goes into the project options of the IDE; the project counts as modified afterwards (`Ctrl+S` saves the `.dproj`)
  - Library path: it lives per platform in the IDE registry; Atlas writes there and also sets the value in the IDE options when they still hold it in memory
  - A message names what changed
- Every folder is checked once when the window opens and after each change; opening can take a moment with slow network folders

Setting: `dialogs.pathEditor`

<a id="window-atlasunitsources"></a>
### Search path doctor

"Which version of the unit does the compiler actually build?" If a unit or its `.dcu` lies twice on the paths, Delphi takes the version it finds first. That is not always the one you edit: an old copy under `$(BDS)\source`, a `.dcu` from an earlier output folder, a second version in another project folder. The search path doctor shows who wins.

- Command *Atlas › Build › Search path doctor …* (and in the command palette) for the active project; the server searches like the compiler: folder of the using file, project folder, search paths of the project, DCU output, library paths, plus namespaces and unit aliases; `in 'path'` and units of the project are unambiguous and never count as found twice
- Only units the project really uses (from the index) are checked; "Also units without findings" shows all of them
- Per unit one row per find in the order of the compiler (the first, bold, wins): role, folder, `.pas` and `.dcu` with modification time (UTC) and size
  - Findings (column "Note"): found more than once on the paths; `.dcu` without `.pas` on the path although the unit belongs to the project or the project group (leftovers after renaming or moving); `.dcu` older than a `.pas` found later (changes do not arrive)
  - Units of the installation without source (only `.dcu` on the library path) do not count as a finding
  - Folders with an open macro (`$(Unknown)\Src`) are not read; the report then says "uncertain" instead of showing wrong finds
- Actions for the selected row: *Open folder*; *Remove from search path* (with a confirmation), *Move to front* and *Move to back* move the entry in every level of the project (base, configurations) where it stands; the change goes into the project options of the IDE (undoable, the project is not saved afterwards); *Delete .dcu …* after a confirmation; *Refresh* reads the report again
  - Finds on the library path of the IDE cannot be changed here; use *Edit library path …* for that
- The MCP tool `get_unit_sources` (one unit or the whole project) gives an AI assistant the same data to look things up with mysterious build errors
- Open: an intended shadowing (an own, patched version of an RTL unit before the installation) cannot be marked as "intended" yet; where to store that (`atlas.json` of the project) is still to be decided

Setting: `build.searchPathDoctor`

<a id="window-atlasconditionalsymbols"></a>
### Conditional symbols

"Why is this branch never active?" `{$IFDEF DEBGU}` is no error for the compiler: the symbol is set nowhere, the branch simply never runs. The window shows all symbols of a project with their tests and definitions and finds such typos before anyone notices.

- Command *Atlas › Build › Conditional symbols …* (and in the command palette) for the active project; it reads the project file, the source files of the project and their include files
- One row per symbol: *Symbol*, *Finding*, *Tests* (number of `{$IFDEF}`, `{$IFNDEF}` and `Defined(…)` in `{$IF}`/`{$ELSEIF}`) and *Set by*
  - Finding *unknown*: the symbol is tested but set nowhere (in its own file and its include files neither by `{$DEFINE}` nor in the project options nor from outside); the window shows the place of the first test
  - Finding *never tested*: the symbol is set (project option or `{$DEFINE}`) but no test in the project asks for it (a leftover after a refactoring; a symbol from `conditionals.external` does not count)
  - *Set by*: compiler (defaults such as `MSWINDOWS` or `VER370`), project options (all configurations or "n of m", for example Release only), `{$DEFINE}` with the number of places, or `conditionals.external`
  - "Also symbols without a finding" shows all of them; compiler symbols appear only when they are tested
- A double click or *Go to first test* opens the place in the editor, *Go to definition* the first `{$DEFINE}`; a symbol that only comes from the project options has no place in the source code and says so
- If an include file cannot be read, the window shows a warning ("Uncertain"): symbols in it are unknown and are not reported there
- The rule `undefined-conditional` (find bugs, warning) reports the same unknown tests right in the editor and suggests the most similar known symbol ("did you mean DEBUG?"); the quick fix replaces the symbol. A symbol that is set only in Release also counts as known when checking Debug; a `{$DEFINE}` in another unit does not count, because Delphi does not pass definitions from unit to unit
- Symbols the build sets from outside (for example on the command line or a build server) go into Settings › Check rules as `conditionals.external` (case-insensitive, in the `atlas.json` of the project); they count as known and appear as "set by conditionals.external"
- The MCP tool `get_conditional_symbols` gives an AI assistant the same data; the server command is `atlas.server.conditionalSymbols`
- Limits: the server reads the project options from the saved `.dproj`; what is changed in the IDE but not saved yet it sees only after saving. Definitions count per file (include files included), not from unit to unit

Setting: `build.conditionalSymbols`

<a id="window-atlasobsoletebranches"></a>
### Obsolete version branches

"Does this still run on Delphi 7?" If the file says `{$IF CompilerVersion < 20}` and the project only supports Delphi 12 and newer, the branch is dead weight. Atlas finds such branches and resolves them.

- The rule `obsolete-version-branch` (information) reports every branch (`{$IF}`, `{$IFDEF}`, `{$IFNDEF}` up to `{$IFEND}` or `{$ENDIF}`, with `{$ELSEIF}` and `{$ELSE}`) whose condition has the same value for every supported Delphi version: `{$IF CompilerVersion < 20}` is never true, `{$IFDEF UNICODE}` always, `{$IFDEF VER150}` never
- Supported is everything from `versions.minimum` in `atlas.json` (`"12"`, `"10.4"`, `"XE7"`, `"2009"` or, as in the registry, `"23.0"` for Delphi 12), otherwise from `minDelphiVersion`, otherwise from Delphi 12. A far future version is added: `{$IF CompilerVersion < 40}` does not count as always true only because Atlas knows no newer version
- Symbols that depend on the compiler (`VER…`, `UNICODE`, `CONDITIONALEXPRESSIONS`) are evaluated per version. Every other symbol (`MSWINDOWS`, `DEBUG`, your own) may be set differently by each project and is tried with both values: `{$IF (CompilerVersion < 20) or Defined(MYLIB)}` stays, `{$IF (CompilerVersion < 20) and Defined(MYLIB)}` is never true. Whatever the rule does not know (constants of the code, `Declared`, `{$IFOPT}`) leaves the branch alone
- Quick fix *Resolve obsolete version branch*: the directives and the part that is never chosen disappear, the chosen part stays without a directive (a directive alone on its line takes the line with it); nested obsolete branches are resolved with it
- Command *Atlas › Build › Resolve obsolete version branches …* (and in the command palette) for the active project: the server searches all source files of the project and shows the changes in the same preview as renaming (per file line, before and after); *Resolve* applies them, each file with its own undo step (Ctrl+Z in one file undoes only its changes)
- The server command is `atlas.server.obsoleteBranches`; open files are computed with the state in the editor
- Limits: the command does not search include files; project options of the IDE that are not saved yet are not known to it

Settings: `build.obsoleteBranches` (command), `versions.minimum` (oldest supported version, Settings › Rules)
### Build all configurations and platforms (#553)

The command “Build all combinations …” (Atlas menu › Build, also in the command palette) builds the active project one after another in every combination of configuration and platform the project knows (e.g. Debug|Win32, Release|Win64). An error in one combination does not stop the run.

- Flow: Atlas builds with “Make” and waits for each build to finish. Atlas restores the IDE's configuration and platform after every build. If a build is already running the command does not start and says so
- Selection: setting `build.matrix` (Options › Compiler), e.g. `Debug|Win32, Release|Win64`; empty = all. What the project does not know is shown as “not built” with the reason
- Progress: status field “Build all: 2/6 Release|Win64”; a click (or the command again) cancels after the running build, the remaining combinations are then shown as “cancelled”. A running IDE build cannot be stopped midway
- Result: a dialog with one row per combination (result, duration, number of errors, warnings and hints) and below it the messages of the chosen combination; a double click jumps to the place
- “only here”: messages that occur in exactly one of the built combinations (same code, same file and line, same text) are marked. This shows `{$IFDEF}` branches that are compiled only in one configuration or platform. Hints do not count; with only one combination built there is no marking
- Project group: the command “Build all combinations of the project group …” builds every project of the group (in group order) in all combinations from `build.matrix` that the respective project knows. The table names the project before the combination (“App: Debug|Win32”); “only here” applies within one project and only once that project has been built in at least two combinations
- Not implemented: a setting per project instead of global, cancelling in the middle of a build

<a id="window-atlasbuildtwin"></a>
### Build twin (#2303)

The command “Start build twin …” (Atlas menu › Build) builds the project group in the background while you keep working in your own IDE: with the command line compiler or, for Community and Starter, in a second IDE.

- Way (`build.twin.way`): `auto` (default) takes the command line compiler where the Delphi installation allows it, otherwise the second IDE; `compiler` and `ide` fix the way. For every target Atlas starts its server (`AtlasServer --build`, also usable without the IDE) with low priority. The head line of the window shows which way runs (“MSBuild” or “profile AtlasBuild”). If none works, the run names the reason
- Command line compiler: one MSBuild run per project with `rsvars.bat` of the installation the symbol index uses as well (`delphiVersion`, else the version of the project, else the newest). What other projects of the group need comes first: according to the `.groupproj` or because a package uses it (requires, runtime packages). If one fails, only the projects that need it are left out. MSBuild builds C++ projects (`.cbproj`) as well. No setup is needed. Call and log of the last run are in the temp folder under `Atlas\build-…`, per target and project
- Second IDE: the script `Tools/Build-Ide.ps1` (#1904), an IDE of its own with the registry profile `AtlasBuild` and a fixed copy of the plugin that builds the group project by project; your own IDE is never touched. The server starts it with pwsh (else Windows PowerShell). Atlas looks for the script in `build.twin.script` or in `Tools\Build-Ide.ps1` in the project folder and above. Set up once: `pwsh Tools/Build-Ide.ps1 -Setup <Bpl folder>`. Only one build IDE builds per registry profile: if a second IDE of yours starts a twin as well, that one ends with the reason
- Targets: `build.twin.targets`, e.g. `Win64/Debug, Win32/Debug`; empty = platform and configuration set in the project
- Working state (`build.twin.snapshot`, default on): before the first target Atlas brings a copy under `%LOCALAPPDATA%\Atlas\twin` up to date in the background and builds there. It copies the whole working copy (Git or SVN, without administration folders and ignored folders; files ignored one by one that the compiler reads, such as `*.res`, are copied; without version control the project folder without outputs), from the second run on only what changed; the `.dcu` files of the copy stay for the next make. Unsaved text from the editor and the designer takes precedence over the file. A line in the message window says how many files were copied, how many were unsaved and what is missing in the copy (locked files, links to folders, unsaved files outside the copied folder); messages and jumps point to the files in the working folder. If the project names a path that is not valid in the copy (relative out of the working copy, or fixed into it, such as an output folder with a drive), the twin builds in the working folder and names the path; the same goes for a project without version control directly in the root folder of a drive. A project group that was never saved does not count, the twin then builds the active project. Atlas deletes copies that were not used for 30 days
- Limits of the copy: unsaved project options (`.dproj`, `.groupproj`) and unsaved forms with an ancestor (inherited, embedded frame) count in their saved state; it does not follow links to folders; build events that call `git` or `svn` find no working copy there; packages without an output folder of their own still write their `.bpl` and `.dcp` to the shared folder of the IDE; if a project names a fixed output folder outside the working copy (such as `D:\Bin` in `DCC_ExeOutput` or `DCC_DcuOutput`), the twin and your own IDE write the same files there, and a line in the message window names the folder (a folder that starts with a variable such as `$(BIN)\…` is not named); outputs inside submodules are copied too; a path in the copy can be longer than the original and so reach the limit of 260 characters
- Flow: while a build runs in your own IDE the twin waits before every target until it ends (two builds never start side by side); a build of your own that begins during a target runs next to it. The window and the status field (“Twin: 3/7 Atlas.Search”) show what is running: copy, waiting, target, project or tests, with duration and progress. In the second IDE only the new script together with the plugin of the build IDE names the project, an older one counts just the targets. “Cancel” in the window (or the command again) ends only the build process with everything it started (MSBuild or the build IDE); if it cannot be ended, a line in the message window names the reason, and “Cancel” tries again. If your own IDE closes or crashes, the build ends with it. After a cancel, finished projects keep their result
- Two IDEs of yours with the same working copy: from the update to the end of the run a copy belongs to one twin. If you start a second one by hand in the other IDE, it ends with the reason; one started by a trigger waits and tries again every 30 s. If an IDE crashes, the copy is free again at once. The lock is an empty file `….atlas-lock` next to the folder of the copy
- Window “Atlas build twin”: dockable, opens with the start, from the status field, *View › Atlas* or the command “Build twin” (Atlas menu › Build), which does not build. The upper part has one row per project and platform (result as errors/warnings/hints, duration), the lower part the messages of the selected row; the head line names project, revision, changed files and the way, the status line time, duration and total of the last run. “Only problems” and the search (project or message) narrow the list. Keys: F5 builds, Enter or a double click jumps to the place in your own IDE, Ctrl+C copies the messages of the row. In a narrow window the buttons wrap; in a very low one the messages give way first
- Result in the status field: “Twin ✓ · 5 min ago” or “Twin ✗ 2 · 5 min ago”; a click opens the window
- Tests after the build (`build.twin.tests`, default empty = none): test projects by name, also with `*`, e.g. `Atlas.Tests` or `*.Tests`. When a target built a named project without errors, Atlas starts its DUnitX program in the background and reads the XML report; every run becomes a row of its own (“8,913 of 8,914 passed”), every failed test a message with a jump to its method. A run may take 30 minutes; without a report or with an empty one the row names the reason. When the second IDE builds, its plugin supplies the path of the program: run `pwsh Tools/Build-Ide.ps1 -Setup <Bpl folder>` once after this update
- If a project of the group fails, the twin goes on with the others; it skips what depends on the failed one according to the project group (“Skipped” with the missing project)
- Trigger (`build.twin.trigger`): `manual` (default) only through the command; `commit` builds as soon as branch or revision of the working copy change (commit, pull, branch switch; Git and SVN, never without a working copy). Housekeeping such as `git gc` or `svn cleanup` does not count: after every change of the administration data Atlas asks for the revision in the background; if `git` or `svn` does not answer three times, the change itself counts as a new state; `idle` builds after saving once there was no input for one minute. Atlas checks every 5 s; starting the IDE and opening, switching or closing a project trigger nothing, a state built by hand is not built again, and while a build, a compiler check or the debugger runs in your own IDE the trigger waits. In the build IDE itself it rests. If a new state arrives while the twin builds, Atlas cancels the run and starts over from the first target. An automatic run does not open the window; progress and result are in the status field, a click on it opens the window
- Limits with the command line compiler: it builds with the output folders of the project; without the copy of the working state (`build.twin.snapshot`) the twin therefore writes to the same folders as your own IDE. If the project is in no version control, the copy starts at its folder: an `atlas.json` above it does not apply there (`delphiVersion`, choice of the compiler).
- Settings `build.twin.enabled` (default on), `build.twin.way`, `build.twin.script`, `build.twin.targets`, `build.twin.trigger`, `build.twin.snapshot`, `build.twin.tests` (Options › Compiler)

### Build tool for Claude Code

- `build_project` builds open projects with the IDE's compiler, even in the Starter edition

## Test

### DUnitX tests

- Run from the editor
- A single test starts in the debugger (code lens on `[Test]` and `[TestFixture]`)

### Outdated test results (#1770)

- If a test was changed since its run, its code lens mark shows the old result grey and italic with “(outdated)”, e.g. “Run test · passed (outdated)”.
- Only whitespace or comments changed: not outdated. Undoing the change makes the result current again.
- The class mark is outdated as soon as one of its tests is; the count “3/4 passed” does not count outdated results as passed.
- Optionally changes in the units the test unit uses (and that belong to the test project) make the result outdated too.
- “Run outdated tests” (*Atlas* menu, command palette) runs exactly these tests.

Settings: `tests.stale`, `tests.stale.units`

### Tested by (#1778)

- Behind the header of every public method of a normal unit Atlas shows which DUnitX tests cover it, e.g. “3 tests · passed”.
- Colours as in the test code lens: green only once every one of these tests passed, yellow for a partial result (“3 tests · 1/3 passed”), red on a failure. If a test was changed since its run, the old result shows grey and italic with “(outdated)”. Without a test it shows a grey “no test · create test”.
- Atlas looks for the tests in the background, backwards like “Run affected tests”: depth 1 finds only tests that call the method directly, a larger depth also goes through intermediate callers. If the search hits a limit, “(incomplete)” is added.
- A click runs exactly these tests; Ctrl+click lists them and an entry jumps to the test. Without a test the click opens or creates the test unit.
- Test units themselves get no marks; private and protected methods only on request. Hide per method or file via the “Hide” menu.

Settings: `codeLens.coveredBy`, `tests.coveredBy.depth`, `tests.coveredBy.private`

### Untested methods (#1783)

- On the unit line of a normal unit with a test unit Atlas shows “7 of 12 methods tested”: how many of its methods at least one test calls (depth and private methods as for “tested by”). Below `tests.untested.warnPercent` percent (default 50) the mark is yellow, otherwise grey. Units without a test unit get no mark.
- A click shows a menu with the untested methods; an entry jumps to the method header, “Create test” opens or creates the test unit.
- It counts calls from tests and does not replace a coverage measurement; the menu says so.
- Command “Untested methods of the project” (Atlas menu and command palette, `Atlas.ListUntestedMethods`): for the project of the unit in the editor one line per unit in the message view, the unit with the most untested methods first, below one line per method that jumps there on double-click. Units without a test unit are listed with all their methods. The server limits itself to 60 s; a last line names what it did not reach.
- Hide per file via the “Hide” menu.

Settings: `codeLens.untested`, `tests.untested.warnPercent`

### What runs through this test? (#2627)

- Command “What runs through this test?” (command palette, `Atlas.ShowTestProfile`): with the caret in a test method, Atlas shows in the message view which units and methods it reaches up to the depth `tests.coveredBy.depth`. It is the reverse of “Tested by”: the server follows the calls forward from the body of the test, level by level.
- One line per unit with the number of methods touched, below it a clickable line per method that jumps to its header. Methods the test does not call itself carry their level (“level 3”). At most 25 methods per unit are listed, the rest as “… and 12 more”.
- Mark “wide”: if the test touches at least `tests.profile.wideUnits` units (default 8), Atlas says so: more an integration test than a narrow unit test, often the reason for a slow or flaky test. Test units, RTL and VCL (everything without source in the index) do not count; helper routines of the test units are walked through so that a test that calls the application through a helper still touches it.
- The analysis is static and needs no run: through virtual methods and interfaces it also counts what does not run; the output says so. If the server reaches the maximum number of methods (2000) or the time limit (10 s), a note is added.
- Not included yet: the measured variant (DelphiCodeCoverage for just this test, lines in the gutter) and the display in the details of the “Atlas tests” window.

Settings: `tests.run` (command visible), `tests.coveredBy.depth`, `tests.profile.wideUnits`

### Affected tests on save (#1775)

- After a unit is saved (also a form or include file) Atlas finds the tests that the changes of this file since the last commit reach and runs only those in the background. It builds as with “Build before the tests”.
- No window pops up: the Atlas status field shows “Tests: 3 affected · running …”, then “Tests: 3/3 passed” or red “Tests: 1 of 3 failed”. Clicking the line in the status window shows the output of the run in the message view.
- Code lens and Atlas problems follow the run as after “Run tests”.
- Saving during a run does not cancel it; afterwards at most one more run follows with all files saved until then.
- No run during a debug session, a build or another test run. More affected tests than `tests.onSave.max` or all tests needed: no run, only a hint in the status field.
- If a test unit belongs to several test projects, the background run takes the choice made once with “Run tests”.

Settings: `tests.onSave` (default off, quick toggle), `tests.onSave.max`

### Failure at the assert line (#1771)

- A failed test no longer sits at the method header but at the statement that failed: wavy line under the statement, followed by a grey “expected 4, got 3”.
- The line comes from the stack trace in the report (DUnitX with JclDebug or madExcept). If the test stops with an exception, it is the statement that raised it.
- Without lines in the stack trace Atlas looks for the one assert in the body whose expected value matches the report (`Assert.AreEqual(4, …)` for “Expected 4 but got 3”); if the body has only one assert, that one counts. If several match, the method header stays.
- The entry moves with inserted lines like any finding; the line in the messages view jumps to the statement.
- The short text appears like the error text at the end of the line (`editor.inlineDiagnostics`).

Settings: `tests.failureAtAssert`, `tests.failureInline`

### Compare expected and actual (#1779)

Available from the *Atlas* menu, the command palette and the context menu of a test unit (*Atlas › Tests*), and with the “Compare” button:

- in the hover over the failure (before “Explain”),
- on the test mark of a failed test (after “Debug”),
- on the “Test results” tile of the welcome page for the selected failure of the local run.

The button only appears when the failure has an expected and an actual value.

- Shows the failure of the test at the cursor (for a `[TestCase]` the first failed case), otherwise the last one reported, in two columns: expected on the left, actual on the right.
- Differing characters have a red or green background; lines that exist on one side only are marked as a whole, with a grey gap opposite.
- Line ends (`↵`, `␍↵`, `␍`), tabs (`→`) and trailing spaces (`·`) are visible, so a difference only there stands out.
- If both values are JSON or XML, Atlas indents them the same way first; the difference then sits in a line of its own.
- Values ending in “...” show “(truncated)” in the column header.
- “Copy actual” puts the actual value on the clipboard, e.g. to update the expected value in the test; Esc closes.
- Only for failures whose report names an expected and an actual value.

Settings: `tests.compare`, `tests.compare.format`

### Test coverage in the editor (#275)

- “Load test coverage…” (*Atlas* menu, command palette) reads a report of [DelphiCodeCoverage](https://github.com/DelphiCodeCoverage/DelphiCodeCoverage) without a new build: `CodeCoverage_Summary.xml` (with `-xml -xmllines`) or `jacoco.xml` of newer versions.
- The gutter then shows a narrow bar at every line with code: green run, red not run. The tooltip names the hits, the coverage of the file and the report.
- If the file was saved after the report, the tooltip says that lines may have moved.
- **Branch coverage (#2617, `tests.coverage.branches`)**: Next to the bar, the gutter shows which side of a condition never ran. For every `if`, `case`, `while` and `repeat`, Atlas determines the targets from the syntax tree (first statement of the `then` and `else` branch or of the statement after it, each `case` branch and `else`, the loop body) and derives from the line report whether the target's line ran. A **half-filled** mark on the line of the condition says “then branch”, “else branch” or “loop body never reached in tests”; a **hollow** mark on a `case` branch says that branch never ran. The tooltip names the side and warns, as for line coverage, when the source was saved after the report.
- The derivation only reports what can be said for sure: if the targets are on the same line as the condition (`if … then Exit;`), the mark stays off instead of reporting wrongly. If the condition itself never ran, the red line already shows it. Short-circuit expressions (`A and B`) per sub-condition and branch counters from a measuring run of their own come later.
- A new run overwrites the report: Atlas reads it again on the next switch or after a typing pause. “Hide test coverage” forgets it.
- **Changed code without a test (#2405)**: The command “Changed code without a test” (command palette, `Atlas.ShowPatchCoverage`, visible with `tests.coverage`) answers before the commit whether a test ran the lines you just changed (like Codecov's “patch coverage”). The server (new request `atlas/changedLines`, Git and SVN as with `--changed`) reports the changed lines of the new version per source file; Atlas intersects them with the loaded report. Only lines with code count (comments, blank lines and an `end;` without code are not in the report); deleted lines do not count, a moved block counts at its new place. The message view shows the summary (“Changed code against main: 41 lines in 3 units, 33 covered (80 %)”) and a line per unit with the uncovered line ranges; a click jumps to the first gap. Files the report does not know are named and do not count towards the percentage.
- What counts as “changed” is chosen by `problems.newCode.base`: `branch` (default) everything since the branch point from the main branch (`mainBranch` from `vcs.projects` or the team file `.atlas`, otherwise `main` or `master`; the one of `origin` first), `uncommitted` only what is not yet committed, `days` everything of the last `problems.newCode.days` days (default 30); uncommitted changes count with `branch` and `days`. SVN has no branch point: with `branch` the uncommitted changes apply there, and the output says so. The working copy of the file in the top editor is compared. “New code only” in the Atlas check (#2374) uses the same choice.
- If a changed file was saved after the report, “Coverage out of date” appears: the lines in the report may no longer match. Atlas does not run coverage itself; the message says to run the tests with coverage again and to reload the report with “Load test coverage …”.
- Example (test program with a detailed map file; full paths for `-e` and `-m`, `-ife` before `-u` for unit names with dots):

  ```
  CodeCoverage.exe -ife -e C:\Project\Bin\Tests.exe -m C:\Project\Bin\Tests.map -u Calc.Core Calc.Helpers -sp C:\Project\Source -od C:\Project\Coverage -xml -xmllines -a ^-^-exit:Continue
  ```

Setting: `tests.coverage`

### Mutation testing (#1460, experimental)
A mutation run checks whether the tests notice faults in the code at all: Atlas changes the code in small places (`>=` becomes `>`, `+` becomes `-`, a constant grows by one, a statement is dropped …) and runs the tests for every change (“mutant”).
- Commands (command palette, *Atlas* menu, context menu of a unit under *Atlas › Tests*): “Mutation-test method” (method at the cursor or at the gutter line last right-clicked), “Mutation-test unit”, “Mutation-test changed methods” (only methods without a valid result) and “Cancel mutation run”.
- Atlas picks the test project as for “Run tests”. For the run it creates a shadow project with its own dpr/dproj and output folders under `.atlas-local\mutation\<project>` next to the test project and adds it to the project group for the run; the original, its DCUs and the active project stay untouched. The text of the unit comes from the editor, unsaved changes included.
- First the tests run against the unchanged copy; if they already fail, the run stops. Then for every mutant: build, run the tests with a time limit. A failing test (or a crash, or the time limit) **kills** the mutant, all green means it **survived**; mutants that do not compile or cannot be applied do not count.
- If the environment ends the run after the tests without mutation (build refused because the debugger or another build is running; no test executable; copy not writable), everything checked so far counts as after "Cancel mutation run". A test executable that cannot be started kills no mutant; it ends the run.
- The Messages view lists the outcome of every mutant, at the end the totals and the mutation score, and a clickable line for every surviving mutant.
- **Only the reaching tests per mutant** (#2399): before the run Atlas asks which tests reach the mutated methods (“tested by”, depth of at least 3, private methods included) and starts the test executable for each mutant with those tests only (`--run`). The line for each mutant names the number of tests and fixtures that ran (“14 tests (2 fixtures)”). If no test reaches the method, the mutant is neither built nor run and counts as **no coverage**: it counts as not killed in the mutation score, the gutter shows it red, and “Mutation-test changed methods” takes such methods up again later because a new test can reach them. If no mutant of a method is reachable, the run without mutation and the shadow project are skipped as well. A closing line gives the duration and the estimated time saved.
- When in doubt all tests run (better too many than too few): a routine the answer does not know (local routines count with the outer method, destructors are missing), an answer that hit a limit (time, number of places), a loaded coverage report that shows hits in the method although the mapping found no test, and too many names for a command line. The run without mutation always takes all tests. With `tests.mutation.tests` = `all` all tests always run as before.
- The gutter shows a dot on every line with mutants: green all killed, red one survived, grey not rated; the tooltip names original, replacement and the killing test. Results are stored in `.atlas-local\mutation\results.json` of the test project and stay valid as long as the method is unchanged (indentation and comments do not count). Hide them per file or everywhere from the gutter context menu.
- **Suggest a test for a surviving mutant** (#2406): “Suggest a test for the surviving mutant …” (context menu of the line, command palette) takes the mutant of the line that survived – if there is none, one without coverage – and asks the server for values for which the original and the mutant decide differently (`>=` by `>`: a value exactly on the bound; `=` by `<>`: one hit, one miss; `and` by `or`: one side true and false each; `not` removed: both sides; `+` by `-`: operand not 0; `Inc` by `Dec`: step not 0). The window is the one of the boundary cases (preview, name, expected); a `[TestCase]` is added to the test unit. If no value can be found (a field or constant as operand, statement removed, number changed), Atlas gives a scaffold with neutral values and says why in the window. After adding, Atlas saves the test unit and checks the routine again; the dot in the gutter changes once a test kills the mutant. The expected value stays open or comes from “Today’s result”.

Settings: `tests.mutation` (off), `tests.mutation.timeoutSec` (60), `tests.mutation.operators` (empty = all), `tests.mutation.tests` (`reaching` = only the reaching tests, `all` = all), `tests.mutation.suggest` (on; the command “Suggest a test for the surviving mutant”)

### Approval files for tests (#1881)
For exports, reports, generated code or JSON a test checks the result against a stored file instead of one assert per line (“approval”). The helper unit `Atlas.Testing.Approval` ships in `Setup\Vorlagen` (MIT licence, RTL and DUnitX only); copy it into the test project or add its folder to the search path. Example: [approval-tests.pas](../../Beispiele/approval-tests.pas).
- `TApproval.Verify(Result, 'TFixture.Method')` compares with `TFixture.Method.approved.txt`; a custom extension (`'.json'`) and a normalizer for dates or GUIDs are possible.
- Line ends (CRLF, LF, CR) are no difference; files are UTF-8.

Instead of a fixed `Sleep(300)` before the assert, the helper unit `Atlas.Testing.Wait` (also in `Setup\Vorlagen`) waits for a condition: `TWait.ForCondition(Condition, 5000, 'check settles')` polls at short intervals, lets main-thread calls run and reports after the timeout what was waited for. The check rule `dunitx-fixed-sleep` reports fixed waits in test methods; Sleep in loops and anonymous methods stays silent, deliberate waiting (timers, deadlines) gets `// lsp-ignore: dunitx-fixed-sleep -- reason`.
- If the result differs, `….received.txt` is written next to it and the test fails with “Approval: difference from line 3, see …” (German by default); without an approved file with “new, please review”.
- Approving means renaming received to approved and committing the approved file; `.received.*` belongs in the ignore list.
- Folder: `tests.approvalFolder` of the nearest `atlas.json` above the test program (default `Tests\Erwartet`, relative to its folder); without `atlas.json` next to the nearest `.dproj`. `TApproval.Folder` sets it in code.
- Messages are German, English with `TApproval.English := True`.
In the IDE (Tests module, `tests.approvalFiles`):
- If a test fails with this message, its test mark shows “Difference · Compare”, without an approved file “New · Compare”. The same “Compare” button appears in the hover of the failure and on the *Test results* card.
- The comparison shows the approved file on the left and the received file on the right (lines matched as for expected and actual, #1779). *Accept as new expectation* replaces the approved file with the received file and deletes it; the next run is green. *Go to test* jumps to the method header.
- *Delete leftover .received files* (Atlas menu, command palette) looks in the approval folder of the test project that ran last (without a run, the active project), deletes all `*.received.*` there after asking and offers to add `*.received.*` to the nearest `.gitignore` if it has no line for them yet.
- `tests.approvalFiles` off: no special mark, no command; the helper unit keeps working, its failures show as ordinary failures.
Settings: `tests.approvalFolder` (atlas.json), `tests.approvalFiles` (plugin)
### Test duration and slow tests (#1772)

- After a run every mark of the test lens shows the duration: “Run test · passed · 12 ms”, from one second on in seconds with one decimal (“1.2 s”). The class mark shows the sum of its tests, a `[TestCase]` method the sum of its cases.
- If the slowest test of a mark takes longer than `tests.slowMs` (default 500 ms), “· slow” follows and the mark turns yellow, even if the test passed. Failed stays red, outdated grey.
- The *Test results* card on the welcome page lists the five slowest tests of the last run below the failures; double-click opens the test.
- *Show slowest tests* (Atlas menu, command palette): all tests of this session with their duration, slowest first (at most 50); double-click or Enter jumps to the test.
- `tests.showDuration` off: no duration, no colour, no list on the welcome page, no command.

Settings: `tests.showDuration`, `tests.slowMs`

<a id="window-atlastestsexplorer"></a>
### “Atlas Tests” window (#1776)

Open it with *View › Atlas › Atlas Tests*, the Atlas menu or the command palette. The window can be docked and comes back with the desktop.

- At the top the test project (a choice when the project group has several, the active one preselected), below it the tree of all tests: test unit › fixture › test › case. Atlas reads the test units of the test project like the test lens does, without the server; again after every run, after saving a test unit and with *Reload*.
- Every row has a dot with its state: green passed, red failed, yellow only partly run, grey not run, grey ring passed but outdated (#1770). After it the counter “passed/all” (outdated results do not count as passed) and the duration. Tests with `[Ignore]` are listed with “(ignored)” and do not count.
- *Run all* builds the test project and runs all tests. *Run selected* (Ctrl+R) runs exactly the selected rows (multiple selection with Ctrl and Shift, also whole fixtures or test units) with `--run` and their names. *Debug selected* (Ctrl+D) starts them in the debugger like “Debug test”; the one-time breakpoint at the start applies only to a single test.
- The filters *Failed*, *Not run*, *Outdated* and *Slow* (above `tests.slowMs`) apply at once, several together with “or”; the search box searches the full name (Unit.Fixture.Method.Case). The path to every match stays visible.
- Double-click or Enter goes to the test, for a case to its `[TestCase]`. Below, the selected test shows message, expected and actual value and the stack trace; lines naming a unit of the test project open on double-click.
- Results are kept for this session, per test project; changes to a test unit show up after saving.
- It opens by itself when tests fail (#2467): if at least one test fails after a run, or the run aborts with an error (no report, time limit), the window opens, comes to the front and shows the test project of the run. This applies to every way of running tests: run tests, re-run failed tests, tests after the build, affected tests on save, series, test lists, test lens and debug test. The focus stays where it was, so a run on save does not interrupt your typing. Nothing happens after a green or cancelled run. Turn it off with `tests.window.openOnFailure`.
- `tests.window` off: no menu entry, the window is not restored.

Settings: `tests.window`, `tests.window.openOnFailure`

### Test lists in the “Atlas Tests” window (#2167)

Open them with the tabs at the top of the “Atlas Tests” window; “+” creates a list.

- Next to “All” there is a tab per list. On a list's tab the tree shows only its tests; filters and search still apply. The header shows the rules, “12 of 340 tests” and the storage, next to it *Run list*.
- **Fixed lists** name tests, fixtures or whole test units: select them in the tree, context menu *Add to list ▸* (a fixed list or *New list …*); on the tab of a fixed list *Remove from “…”* removes the selection again.
- **Dynamic lists** consist of rules that must all apply: *category is / is not* (on the fixture or the test), *unit/fixture matches / does not match* a pattern with `*` and `?` (e.g. `*.Slow.*`), *state is / is not* failed, not run or outdated. New tests that match belong to the list without further steps.
- Right-click a tab: *Rename …*, *Edit rules …* (dynamic lists), *Duplicate*, *Delete*.
- Storage per list: **in the project** it is kept in `atlas.json` next to the .dproj under `testLists` and applies to the team (tab marked with ◆); **only for me** it is kept in `%LOCALAPPDATA%\Atlas\test-lists.json`. Atlas changes only this key in `atlas.json`; comments and order stay.
- Running: *Run list* on the tab, “Run test list: <name>” in the command palette, Ctrl+Alt+R (`tests.lists.runKey`) for the last used list. Category rules go to DUnitX as `--include`/`--exclude`, Atlas evaluates all other rules and names the tests with `--run`, combined into fixtures and namespaces where possible. If the list does not fit on one command line, the messages view says so.
- `tests.lists` off: no tabs, no context menu, no command; `testLists` in `atlas.json` is not read.

```json
"testLists": [
  {"name": "Before commit", "rules": [{"category": "Benchmark", "exclude": true}, {"unit": "*.Slow.*", "exclude": true}]},
  {"name": "Parser", "tests": ["Atlas.Common.Pascal.Tests"]}
]
```

Settings: `tests.lists`, `tests.lists.runKey`

### Run tests repeatedly or in random order (#1782)

Open it from the context menu of a test unit (*Atlas › Tests*), the command palette, or in the “Atlas Tests” window by right-clicking the selection.

- *Run test at cursor N times …* asks for the count (preset from `tests.repeat.count`, 2 to 1000) and starts the test program that many times in a row with the same tests. The first start builds like “Build before tests”, the others reuse the same EXE. The mark then reads “run 20× · 18 passed, 2 failed”, yellow for a mixed result; during the series “Tests running … 7/20”.
- *Run class tests in random order* shuffles the tests of the fixture at the cursor with a seed and starts the program once per test or case in that order. This reveals a test that only passes after another one, or that depends on files, a database or the registry left behind by another. The message view names seed and order (“order 48213”); *Run again in the same order* repeats exactly that order.
- Why several starts: with `--run`, DUnitX runs a repeated name only once and ignores the order of the names (fixtures sorted, tests in declaration order).
- *Cancel test series* stops the running process at once; the message view says how many starts ran.
- At the end: one line with the counts, for each failing test “2 of 20 failed” and the last message. Every start reports like a normal run (problems, test lens, window). The mark shows the series result until the next run.

Setting: `tests.repeat.count`

### Benchmarks with repetitions, median and spread (#2622)

Open it with the *Measure benchmark* button of the test lens, from the context menu of a test unit (*Atlas › Tests*), the command palette, or in the “Atlas Tests” window by right-clicking the selection (*Measure benchmark*).

- A benchmark is a test with the category from `tests.benchmark.category` on it or on its fixture (default `Benchmark`, per project). The button shows only there; on a fixture it measures all of its benchmarks, in the “Atlas Tests” window the benchmarks of the selection.
- A measurement is a test series: the first start builds like “Build before tests”, the others reuse the same EXE; *Cancel test series* cancels the measurement too. Atlas starts once to warm up (not counted) and then `tests.benchmark.runs` times (default 7, 3 to 50). The durations come from the DUnitX report, not from the process time.
- **Median** is the middle of the sorted durations, **spread** the mean deviation of the kept values from the median (“median 2.12 s ±0.05”, as on the mark). **Outliers** (from four runs: outside Q1 − B to Q3 + B, B = 1.5 times the interquartile range, at least 5 % of the median) are dropped and named in the window; median, spread and range exclude them.
- The “Benchmark” window shows per test the median, spread, smallest and largest value, runs (“6 of 7”) and the change against the baseline (“12 % faster”). Notes below the table: outliers, failed runs, basis of the comparison.
- The **baseline** is the last measurement of a *different* commit (Git/SVN of the working copy; a “*” after the commit means uncommitted changes). Without version control it is the last measurement, and the window says so. “reliable” appears only where the ranges (smallest to largest value) of both measurements do not overlap or the Mann–Whitney rank test (from four values per measurement) is below 5 %; otherwise “not reliable”, even with a large difference of the medians.
- Results are stored per test and commit, on this machine only (`%LOCALAPPDATA%\Atlas\projects\tests-benchmarks\<key>.json`, the last 20 measurements per test), and only if all runs passed. A comparison across machines means nothing, so the files do not belong in the project.

Settings: `tests.benchmark.runs`, `tests.benchmark.category`

### Traces of the tests outside the test folder (#2625)

Open it from the command palette and the context menu of a test unit (*Atlas › Tests › Run tests and look for traces*), and in the “Atlas Tests” window by right-clicking the selection (*Run with trace search (per fixture)* or *(one run)*).

- It looks for what tests leave behind outside their test folder: files and registry keys that a test creates, changes or deletes without cleaning up. The search only reads.
- A run is a test series (*Cancel test series* applies here too): before the first start, after every start and at the end Atlas records the state of the watched places in the background. *per fixture* starts each fixture on its own and assigns the differences to the fixture that caused them; *one run* only compares the start and end of the whole run.
- Watched are folders (default: `%APPDATA%`, `%LOCALAPPDATA%`, `%USERPROFILE%` and the project folder, `{project}`) and registry paths (default `HKCU\Software`); `tests.traces.folders` and `tests.traces.registry` replace the default, environment variables and `{project}` are resolved. The plugin looks for the nearest `atlas.json` above the test unit.
- Always allowed, so never a trace: Temp, the folders of Atlas and the IDE (`Embarcadero`), the folder of the approval files (`tests.approvalFolder`), the output folders of the project (`Win32`, `Win64`, `Win64x`, `Linux64`, `__history`, `__recovery`) and `HKCU\Software\Embarcadero`. `tests.traces.allow` adds your own places (patterns with `*` and `?`; a pattern covers the place and everything below it).
- A file counts as changed when its size or time stamp changes; a registry key when one of its values changes. The search stops after 200,000 entries or 30 seconds; the window says so, because traces may be missing then.
- The “Traces of the tests” window lists per fixture: `+` created, `~` changed, `-` deleted. A double click, the Enter key and *Go to fixture* jump to the fixture. *Remove traces …* asks with the list and then deletes only what the tests **newly created** (files and registry keys, keys from the inside out; folders stay). Changed and deleted entries stay, and so does `HKCU\Software` itself and everything that is not new.
- The registry search exists on Windows only; it reads in the view of the IDE process.

Settings (project, `atlas.json`): `tests.traces.folders`, `tests.traces.registry`, `tests.traces.allow`

### Property tests with random inputs (#2629)

Fixed examples only find what someone thought of. A property test states what must hold for **all** inputs (“formatting twice gives the same as formatting once”), generates many random inputs and shrinks a violation to the smallest case that still fails.

The helper unit `Atlas.Testing.Properties` lives in `Setup\Vorlagen` (MIT license, RTL and DUnitX only, Delphi 12 and newer, no dependency on Atlas); copy it into the test project or add its folder to the search path:

```pascal
procedure TTestFormatter.FormatIsIdempotent;
begin
  TProperty.Check<string>(Gen.UnitText, 200,
    function(const ASource: string): Boolean
    begin
      Result := Format(Format(ASource)) = Format(ASource);
    end);
end;
```

- **Generators** (`Gen`): `Int`, `Bool`, `OneOf` (choice from a list), `Text` (printable ASCII), `Unicode` (including characters outside the BMP), `Controls` (with control characters), `ArrayOf<T>`, `Custom<T>` for your own types and, for Pascal source, `PascalIdent`, `Expression` and `UnitText` (from a small grammar, with comments, directives and long lines in unusual places). Every generator knows its shrinker.
- **Run:** `TProperty.Check<T>(generator, runs, property[, seed])`. The property holds if it returns `True` and raises nothing. Inputs grow with the number of the run (small ones first). On a failure `Check` shrinks the case (at most `MaxShrinkTries` attempts and `ShrinkLimitMs` milliseconds) and calls `Assert.Fail` with the smallest case and the seed. The same seed with the same runs and generator produces the same cases.
- **Seed:** the parameter, else `TProperty.Seed`, else the environment variable `ATLAS_PROPERTY_SEED`, else random. In CI always give a fixed seed and a fixed number of runs, or CI itself turns flaky; free runs only locally. `TimeLimitMs` limits the runs per property.
- **Message:** it ends with the line `##atlas-property seed=… runs=… shrinks=… pinned=… type=… case=…` (seed, runs, shrinking steps, whether the case was already pinned, the generator's type and the smallest case as a Pascal expression). With `TProperty.English := True` the rest of the text is English.

**Keeping a case:** select a failed test in the “Atlas Tests” window whose message names a **new** shrunk case, and the *Details* tab shows the button *Keep as [TestCase]*. Atlas adds a method `<Name>Pinned` next to the property's test method; it pins the case with `TProperty.Pin<T>(<case>)` and then runs the property once more with only that case:

```pascal
procedure TTestFormatter.FormatIsIdempotentPinned;
begin
  TProperty.Pin<string>('unit A; var B: (*{*) Integer; end.');
  FormatIsIdempotent;
end;
```

The change is one undo step in the test unit. A case that `TProperty.Pin` already pins does not offer the button again; Atlas refuses a case over 900 characters or with a line break and says why. The way runs through the server command `atlas.server.propertyCase` (read-only, concurrent, like the TestCase table).

**In Atlas itself:** `Editing.Properties.Tests` checks, with a fixed seed and 150 runs, the formatter (formatting twice gives the same as once, the tokens stay), the tokenizer (the tokens reassemble the text without gaps) and the parser (no crash on any text, error positions lie inside the text, generated units read without syntax errors in at least 90 % of the cases). The rule `dunitx-test-without-assert` counts `TProperty.Check` as an assertion.

### Flaky tests (#1773)
A test is flaky when it is sometimes green and sometimes red without a change to its body (time, threads, order, files).
- After every run from the IDE, Atlas keeps the last results of each test (`tests.flaky.runs`, default 10) with the checksum of the method body, as for “outdated” (#1770). A test with `[TestCase]` counts as red in a run if one of its cases was red; skipped only does not count.
- “Flaky”: among the results with the current body there is green, then red, then green again. Red, then fixed in the body and green, is not flaky.
- The mark of the test lens turns yellow: “Run test · passed · flaky (3 of 10 red)”; the class mark gives the number of its flaky tests (“· 2 flaky”).
- In the *Atlas Tests* window the test shows “· flaky”, and the filter *flaky* shows only these tests. The details show the history as a row (✓ green, ✗ red, oldest first) with “2 of 10 red”, since when the body is unchanged and the last failure message.
- *Show flaky tests* (Atlas menu, command palette) opens the window with exactly this filter.
- If a test that was red in the run before is green now but flaky (for example after *Run failed tests again*), the messages view says “Test TRechnerTests.Summe passed, but it is flaky (3 of 10 runs red).”
- The history is kept per test project in `%LOCALAPPDATA%\Atlas\projects\tests-history\<key>.json` (same key as the project summary) and survives a restart of the IDE.
- `tests.flaky` off: Atlas writes no history, no mark, no command.
Settings: `tests.flaky`, `tests.flaky.runs`
### Test status in the status bar (#1777)
- The Atlas status bar shows “Tests 41/42” (passed/run, skipped tests do not count) with a traffic-light dot after the status, for the test project of the current file: in a test unit its test project, otherwise the active test project or the first one in the project group. During a run “Tests running …”, before the first run of the session “Tests –”. Without a test project there is no field.
- Traffic light: red with failures, yellow during a run and with outdated results (when the “Atlas Tests” window shows this test project), green when everything passed.
- Click: run the failed tests again; when all are green, all tests. Right-click: *Run all*, *Run failed again*, *Run affected*, *“Atlas Tests” window*, *Results on the welcome page*.
- Tooltip: test project, time and duration of the last run, passed, failed, skipped and outdated.
- Without the *Status* item in the bar the field appears as text in the IDE status line (without dot and right-click).
Setting: `editor.statusBar.tests`
### Test results from the build server (#763, #1435)

Below the last local run, the *Test results* tile of the welcome page also shows the last finished build on the server: “Jenkins #482 · 2 failed · 40 min ago · main”. “green locally, red on server” is highlighted, failures from the server appear with the badge “Server” in the same list, *In browser* opens the page of the run.

| `provider` | What goes into the `.atlas` | Test report | Access |
|---|---|---|---|
| `jenkins` | `url`, `job` (folders with `/`) | JUnit plugin | user and API token |
| `github` | nothing, or `job`: workflow (`ci.yml`) or `owner/repo/ci.yml`; `url` only for GitHub Enterprise | JUnit or NUnit files in the artifact of the run | token; without an entry of its own the one of the issue tracker |
| `gitlab` | nothing, or `job`: `group/project`; `url` only for a server of your own | `artifacts:reports:junit` of the pipeline | token with `read_api` |
| `teamcity` | `url`, `job`: ID of the build configuration | tests of the build | user and password or only an access token |

- Example for GitHub Actions, using the branch of the working copy: `"ci": {"provider": "github", "job": "ci.yml", "multibranch": true}`. If `url` and repository are missing, Atlas takes them from `origin`, but only if `origin` points to github.com or gitlab.com or to the host in `url`. Without any `ci` section, `welcomePage.tests.ci.provider` in the settings is enough; the current branch applies then. With a `ci` section but without `multibranch`, the last run of any branch counts. Runs from forks never count. If the branch has no completed run yet, the tile shows “no finished run yet” instead of a result.
- If `job` names no workflow for GitHub, Atlas looks at the newest commit, takes the last finished run of each workflow and shows the worst of them with the name of its workflow: “GitHub Actions #57 (Tests) · failed”. Skipped and neutral runs do not count. A workflow that is still running counts only once it has finished, and Atlas looks at the last 20 runs. The test numbers come only from the run shown; to always use the same workflow, set `job` to it.
- GitHub has no test report. Atlas therefore downloads the artifacts of the run whose name contains `junit`, `nunit` or `dunitx`, otherwise those with `test-results` or `test-report`, otherwise those with `test` (`latest` and `attestation` do not count), and adds up all XML reports in them, for example one per platform. After a re-run only the newest one per name counts. If one of them cannot be loaded (expired, over 8 MB, more than ten), the tile shows no test numbers instead of a partial sum. GitHub hands out artifacts only with a token; without one, public repositories still show the result of the run without test numbers. For private repositories GitHub answers “not found” without a token. Without a token GitHub accepts only 60 requests per hour and internet address; after that the tile shows “request limit reached”, and a token raises the limit.
- *Store build server access …* asks only for what the provider needs. The access is kept in the Windows Credential Manager, never in a file. It is sent only via https to the registered server (for github.com to api.github.com); Atlas downloads the archive of an artifact without sign-in from the storage GitHub refers to.
- Queries run only with `welcomePage.tests.ci`, in the background with a time limit of 5 s and at most every `welcomePage.tests.ci.intervalMinutes` minutes per job.

Settings: `welcomePage.tests.ci`, `welcomePage.tests.ci.provider`, `welcomePage.tests.ci.intervalMinutes`, `welcomePage.tests.ci.notify`

### Log per test (#2168)
What a test writes while it runs (DUnitX `Log`/`Status`, `WriteLn` in the test class, `WriteLn` of the classes under test) appears in the “Atlas Tests” window on the *Log (n)* tab next to *Details*, for exactly the selected test.
- The DUnitX XML report holds no log lines. That is what the helper unit `Atlas.Testing.Log` in `Setup\Vorlagen` is for (MIT license, RTL and DUnitX only): add it to the test project and insert `runner.AddLogger(TAtlasTestLogger.Create);` after `TDUnitX.CreateRunner`. The logger only works in runs started by Atlas: before the start Atlas puts an empty side file next to the report; only then does the logger write to it and put marks around every test into the console output.
- Every line shows the time since the test started (`01.190`), then the text; warnings and errors with “Warning:” or “Error:”, console lines with “Console:” (without a time, at the place between the log messages where they came). Start and end of the test are listed too.
- Fixture setup and teardown belong to no test: their lines are shown on the fixture. Lines between two tests (from a thread that outlives its test, for example) go to the previous test, marked “(after the test ended)”. A test with `[TestCase]` shows the lines of all cases, each headed by the case name.
- References like `Kunden.pas:42`, `Kunden.pas(42)`, stack trace lines and `Unit.Class.Method` open on double-click or Enter when the unit belongs to the test project.
- Also available for passed tests; *Copy* or Ctrl+C puts the whole log on the clipboard.
- Without the logger the tab explains how to turn it on and shows the output of the whole run below.
- At most `tests.log.maxLines` lines per test (default 2000); the rest is cut off with a note. `tests.log` off: no tab, no side file.
Settings: `tests.log`, `tests.log.maxLines`
### Time limit per test (#2397)
DUnitX has no time limit per test, and the test EXE writes its report only at the end: a test that hangs (endless loop, waiting for an event, deadlock) used to hold the whole run until the limit of ten minutes and took all results with it. While the run goes on, Atlas reads the side file of the Atlas logger (`tests.log`, see "Log per test").
- This needs the Atlas logger in the test project in the current version (renew `Setup\Vorlagen\Atlas.Testing.Log.pas`, log format 2 or newer): it writes marks around every test, around the setup and teardown of the fixture and the result of every finished test into the side file at once. Without the logger or with the old format the limit of the whole run applies; Atlas says so when results are lost because of it.
- If the same test stays open longer than `tests.testTimeoutSec` (default 60 seconds, 0 = off), Atlas ends the test application. The results of all tests that had finished before are kept (partial report from the side file); the message view names the test and the seconds ("Tests: Rechnung.Tests.TRechnungTests.Summe hangs for 61 s (time limit per test), test application ended."). If the setup or teardown of a fixture hangs, the fixture is named; the same if it hangs before a test began.
- The *Atlas Tests* window shows the test (or fixture) with a violet dot and "· hangs for 61 s", not a red "failed": it has no result, the application was ended. The status line names the first one ("… · TRechnungTests.Summe hangs for 61 s, ended"); the *Failed* filter shows it too. A run with a hung test counts as gone wrong: series stop, the window opens with `tests.window.openOnFailure`, tests on save report it like any failure.
- In the context menu of the tree: *Run the rest without the hanging test* runs all other tests without the hanging one (also with several hung tests and with thousands of fixtures, the name list always fits the command line; if a hung test is in no test unit of the project, Atlas does not start, because it would run along). If another test hangs then, it joins the list. *Run the hanging test again in the debugger and pause* starts the selected hung test (otherwise the first) in the debugger and pauses the application after the time limit: the stack shows what it waits for. Atlas pauses only once and only while the test runs; a stop (breakpoint, user) restarts the time.
- A hung test stays marked until the test has a result again (green or red in a later run). Until then it is also red at the linked items of an issue checklist: the last run failed on it, even if it was green before.
- Applies to every run from Atlas: run tests, re-run failed, series, test lists, tests on save, test lens. Not to runs in the debugger (there the user pauses) and not to the mutation run (own limit `tests.mutation.timeoutSec`).
Settings: `tests.testTimeoutSec`

### Run the tests that failed last time first (#2401)
With a test suite that runs for minutes, after a fix you only want to know whether the tests that were red are green now. With `tests.failedFirst` (default off) “Run all tests” first runs only the tests that failed in the last run, and then the rest.
- The result of the short first run appears at once in the *Atlas Tests* window and in the message view (“Tests: Tests that failed last time: 3 now green, 1 still red.”), then the rest runs without a new build (“The rest is running …”). Both runs make one combined state: marks, status bar, summary and problems show the whole, and the history for flaky tests counts every test once.
- The detour only pays off when the last run of all tests took at least 20 seconds (measured in this IDE session); below that everything runs in one run, as it does when no test was red or a red test no longer exists (renamed, deleted).
- *Cancel test series or rest* (context menu of the tree and command palette) ends the second run; the results of the first part stay, the message view says “rest cancelled”.
- In the context menu of the tree the entry *Failed first* (with a check mark) switches the same setting. Runs of single tests, series, test lists and “Tests on save” stay one run.
Settings: `tests.failedFirst`

### Comparison with the last run (#2404)
After a run, what changed counts first: which tests are newly red, which are green again? With `tests.runChanges` (default on) Atlas classifies every test after a run against the run before in which the test ran (a partial run counts too, such as “Re-run failed” or “Failed first”).
- *Newly red*: was green, is red now. *Green again*: was red, is green now. *Still red* and *unchanged green* change nothing about the result.
- When the body of the test changes (checksum as for “stale”, #1770) it is called *changed* instead of claiming “newly red”, a test without an earlier run is *new*, a flaky test (#1773) is *flaky*: it does not report “newly red” all the time.
- The *Atlas Tests* window shows a header row with numbers below the filters: “2 newly red”, “5 green again”, “1 still red”, “40 unchanged green”, “3 changed”. Each number is a filter like *failed*; the filters can be hidden through “Customize bar”. Without a comparison (first run, `tests.runChanges` off, after an IDE restart until the next run) there is no header row.
- Behind the test in the tree stands “· newly red”, “· green again”, “· changed” or “· new”; the details state the classification with the time: “Since the previous run: newly red, was green at 11:02” (with the date when it was another day). The test mark in the editor appends the same to its caption (“… · newly red, was green at 11:02”).
- The Atlas status bar shows “· 2 newly red” after the test state when tests are newly red; the tooltip gives the number.
- The classification is kept per test project for the running IDE session; runs that contain only part of the tests complete it test by test. It rests on the history of the runs per test (`tests.flaky.runs`, #1773), which Atlas also keeps with `tests.flaky` off as long as `tests.runChanges` is on.
- `tests.runChanges` off: no header row, no marks, nothing added to details, test mark and status bar.
Setting: `tests.runChanges`

### Group failures by cause (#2402)
When a shared helper routine breaks, 40 tests in twelve fixtures turn red, and the tree by unit shows 40 single red rows. With `tests.groupByCause` (default off) the *Atlas Tests* window shows the failures per cause instead: a header row “38 tests · EAccessViolation in TSymbolIndex.Lookup (Atlas.Common.Index.pas:413)” with the tests of that cause below it as “Fixture.Method”.
- Cause: the exception class (from the start of the message) and the topmost own stack line, that is the first line of the stack trace in a unit of the test project. What was expected and received does not count: assert failures on different lines stay apart, on the same line (shared helper routine) they belong together.
- Without an own stack line (no stack provider in the test project) the message counts, cleaned of numbers, addresses, paths and names in quotation marks: “Expected 3, got 4” and “Expected 5, got 6” are one cause. The header row then names only the message, without a place.
- The causes come with the most tests first. Filters and search apply to the tests; a cause without a visible test has no header row. Selection, details and running work as usual: with a header row selected, run executes all tests of the cause, the details show the first one, a double click jumps to the place of the header row (without a stack line to the first test).
- Without a run, without a failure or with `tests.groupByCause` off the window shows the tree by unit as before. In the tree's context menu the entry *Group by cause* (with a check mark) switches the same setting; it is kept.
Setting: `tests.groupByCause`

### Tests that became slower (#2398)
The duration display (#1772) knows only the fixed limit `tests.slowMs`. A test that jumps from 40 ms to 400 ms stays below it and nobody notices, although that is often the first hint of an accidentally quadratic loop or a missing cache. With `tests.slowdown` (default on) Atlas compares the duration of every test with its own history.
- The history of the runs per test (`tests.flaky.runs`, #1773) now also keeps the duration in milliseconds (all cases together for a test with `[TestCase]`) and the configuration of the run (“Debug|Win32”). The history file thus has format 2; older files (format 1) are still read, their duration is unknown.
- The last run is compared with the **median** of the runs before it that have the same body checksum (as for “stale”, #1770) and the same configuration, passed and have a known duration. A changed body or a switch between Debug and Release starts over; red runs do not count, nor does a red last run.
- “Became slower” applies from three runs with the same checksum and configuration (the last one included) when the duration exceeds the median by at least `tests.slowdown.factor` (default 3) **and** is at least `tests.slowdown.minMs` (default 50 ms) longer. The minimum difference prevents reports for very short tests.
- The mark “3.1× slower” appears on the test mark in the editor (“Run test · passed · 412 ms · 3.1× slower”), behind the test in the test tree (“Teilt · 412 ms · 3.1× slower”) and in the *Show slowest tests* list.
- The *Slowest tests* list has the columns *before (median)* and *History* (a small row of bars for the last runs, the last one on the right, followed by the mark) and the check box *Only tests that became slower (n)*. The columns apply per test; the cases of a `[TestCase]` stand without a comparison because the history is kept per method.
- “Slower” is not a failure: state, counters, color and filters stay as they are.
- With `tests.slowdown` the history is also written when `tests.flaky` and `tests.runChanges` are off. With `tests.slowdown` off there is no mark and there are no columns.
Settings: `tests.slowdown`, `tests.slowdown.factor`, `tests.slowdown.minMs`

### Time for setup, test and teardown shown separately (#2619)
The duration DUnitX reports per test hides where the time goes: often it is not the test that is slow but `[Setup]`, which runs again before every test of the fixture (building an index, creating files), or `[SetupFixture]`, which runs once and shows up in no test duration. Atlas therefore shows the time separately.
- This needs the Atlas logger in the test project with **log format 3** (renew `Setup\Vorlagen\Atlas.Testing.Log.pas`, see “Log per test”, `tests.log` on): it writes its own marks for the setup and the teardown of every test (with the name of the test, also for a test in a thread of its own) and separates SetupFixture and TearDownFixture, which shared one mark in format 2. The side file grows by two pairs of lines per test.
- **“Atlas Tests” window, details:** for a fixture, SetupFixture, Setup, Test, TearDown and TearDownFixture are listed (Setup, Test and TearDown as the sum of all tests, with the number of tests); for a test (the sum of its cases for `[TestCase]`) “Times: Setup 12 ms · Test 3 ms · TearDown 1 ms”. “Test” is the time of the test without its setup and teardown as far as DUnitX calls them inside the test; if they come before or after it, Atlas subtracts nothing.
- **Note:** if setup or teardown is more than half of the time of a fixture with several tests, “Note: Setup is 92 % of the time of this fixture. If the same runs for every test, it belongs in [SetupFixture].” follows (or TearDown and `[TearDownFixture]`). From 100 ms of fixture time; below that, “setup is the biggest part” at zero milliseconds per test is no finding. Exactly half is not enough.
- **The *Show slowest tests* list:** with format 3 it has the extra columns *Setup*, *Run* and *TearDown* per test (from the runs of this session). “Slow” (`tests.slowMs`) stays tied to the duration DUnitX reports for the test.
- Without a side file (`tests.log` off) it stays at the total time as before. With an older template (format 1 or 2) the details tell you to renew the template; Atlas does not split anything then.

### Find the cause of an order-dependent failure (#2400)

A test is green on its own and red in the full run because a test before it leaves state behind (a unit variable, a singleton, a file). By hand that means excluding tests, restarting, excluding again. Atlas halves the predecessors itself.

- **Start:** *Find the cause of the failure …* in the command palette (for the test or fixture at the cursor), in the Atlas submenu of the editor and in the context menu of the tree in the *Atlas tests* window (for the chosen tests). The target is the first of the tests that was red in one of the last five runs of this session; its predecessors are the tests before it in the run in which the most of them ran before it (the newest on a tie). With `tests.failedFirst` (#2401) the two parts of a full run count as two runs; the one with the most predecessors is useful for the search, best a run of all tests in the order of the IDE. Without a remembered red run Atlas says the tests must run first.
- **The order need not be forced:** DUnitX runs every subset in the same fixed order (fixtures by name, tests in declaration order). So each run names only a set of predecessors and the target; only the target's result counts.
- **Pre-checks:** The target alone must be green (otherwise the failure does not depend on the order: “also red alone”) and red with all predecessors (“stays green” means the failure depends on files, the time or chance). If the order in the report is not the one of the run (DUnitX writes it fixture by fixture), Atlas adds the tests after the target once and says so.
- **Halving:** If the first half of the candidates with the target is red, it stays; otherwise the second half counts as the half of the single cause, without running it. That is about log₂ N runs (11 for 2,000 predecessors) and a check run that confirms the one remaining test. If it comes back green, several tests work together: Atlas then searches the **smallest group** (subsets and their complements, ever finer, with all results so far; this takes more runs) and confirms it with one more run. If the group fails the check, the search counts as not stable.
- **Repeats:** `tests.bisect.repeats` (1 to 3, default 1) runs every step up to that many times; a step is red as soon as one run was red. So the search also finds a cause that only works sometimes.
- **In the background and without traces:** The runs go through the process runner, only the first one builds. They change neither results, history, comparison, problems nor messages; a run with a subset of the tests must not distort those states. Each run writes a line to the message view (“Run 4 of about 13: 128 tests before and the target …”). *Cancel test series or rest* (palette, context menu of the window) ends the search at once; it leaves nothing behind but a line. If a run ends without a report (build refused, time limit, hanging test), the search ends too, with the reason.
- **Result:** A line (“Cause found: … turns red when … runs before it (11 runs, 3:40 min)”) and a window with the causes: *Go to the cause* jumps to the method head of the chosen one, *Both tests in the debugger* starts the target and the causes in one run (breakpoint at the start of the target, as with *Test in the debugger*; test names with a comma do not work there).
- **Long lists:** Names with a comma and lists over 24,000 characters are given to the test EXE with `--runlist:<file>` (one name per line, a file next to the report that disappears after the run); otherwise the EXE would run all tests.

Settings: `tests.bisect`, `tests.bisect.repeats`

### Find the commit that turned a test red (#3932)

A test was green at the last release and is red now. Atlas halves the commits in between like `git bisect`, without touching the open files.

- **Start:** *Find the breaking commit* in the command palette and in the Atlas submenu of the editor (for the test or fixture at the cursor) and in the context menu of the tree in the *Atlas tests* window (for the chosen tests). The search is for the first of the tests that was red in this session; without a red run in this session for the chosen one if it is only one. No dialog comes first: the good state is the last tag before `HEAD`.
- **How it works:** The search runs in a server process of its own and in a working copy of its own in the temporary folder. It builds the test project for each state, only one at a time, and runs only this test. Without a command line compiler (Community, Starter) the running IDE builds; it opens the project of the working copy briefly for that.
- **Progress:** “Step 3 of about 5 · 4 min” is shown in the status bar and at the bottom of the *Atlas tests* window, each step writes a line to the message view.
- **Cancel:** Right-click on the status field or *Cancel test series or rest* in the context menu of the window or in the palette. Build and test run end, the working copy disappears. If the IDE is building, the search ends after that build. If you do not want to wait for that, choose *Do not wait for the clean-up* on the status field; the server then cleans up in the background.
- **Result:** A window names commit, title and PR, the changed symbols on the call path of the test (or the reason why they are missing) and, for each step, commit and outcome. *Go to commit* shows the changed files of the commit in the *Atlas results* window (double-click opens the place), *Compare* the differences to the commit before (the first 100 files).
- **Without a find:** If the test was already red in the good state or that state does not build, the window offers *Choose good state …* (tag, branch or commit). If the test is green on `HEAD`, uncommitted changes are the reason; the search below is for that. If only states that do not build are left, the window names the range.

Setting: `tests.breakingCommit`

### Find the cause among your own changes (#4003)

After a refactoring in many places a test is red. Atlas takes back change blocks in a copy until only the cause is left.

- **Start:** *Find the cause among my changes* in the same places as the search for the commit. Atlas compares with `HEAD`; the saved files count.
- **How it works:** Blocks that only compile together (declaration and call) are only taken back together. The blocks the test reaches come first. A selection that does not compile counts as unresolved. Your own files stay untouched.
- **Progress and cancelling** work as in the search for the commit.
- **Result:** The window shows file, line and change for each block, for forms and project files for each changed place. If the encoding, BOM or line endings of a file have changed as well, Atlas checks them like a block of their own and names them with the old and the new format if they are the cause. If that is not possible on its own, for example because the new text does not fit the old encoding, Atlas says that they can be the cause as well. If the test stays red after the fix, there is another, independent cause; search again then. *Compare* shows before and after. *Revert block* first shows a preview, takes the block back in the editor and can be restored with *Undo last Atlas change*. If the file has changed since the search, it stays and Atlas says so. New and deleted files, files changed as a whole (such as resources) and encoding, BOM and line endings are not taken back; they can only be compared. The line *File* in the Atlas status field changes the encoding and line endings.
- **Without a clear cause:** If the test is already red on `HEAD`, the window offers *Choose good state …*. If the search ends at the limit of 30 runs, it names the blocks it has narrowed the cause down to; after a cancellation they are listed in the message view.

Both searches need Git and return the same result as the MCP tools `find_breaking_commit` and `find_breaking_change`.

Setting: `tests.breakingChange`

### Debug to the failure (#2403)

*Debug test* stops at the first statement of the method. With a `[TestCase]` of twelve cases or a test with 30 asserts you step your way to a place Atlas already knows from the report. *Debug to failure* stops right there.

- **Where:** On the test mark of a red test, next to *Debug*, there is the button *Debug to failure (line 20)*; in the context menu of the tree in the *Atlas tests* window the same entry for the chosen red test or case (one node only). With a `[TestCase]` method the first red case counts. Both follow *Debug test* (`tests.debug`).
- **Target line:** For a failure it is the assert line (like the squiggle, #1771: stack trace of the report, otherwise the assert that matches “expected/actual”). If the test aborts with an exception it is the **topmost own stack line**, also in another unit of the test project (the breakpoint is then in that file; lines in DUnitX and the RTL do not count).
- **Only this test:** Atlas starts only the red test or case (`--run` with its name) in the debugger and sets a one-time breakpoint on the target line. This breakpoint applies regardless of `debug.testBreakAtStart`; if the user already has one there, it is left alone. Atlas removes its breakpoint after the first stop, at the end of the run and on abort (terminate the program, unload the IDE).
- **If the line runs several times** (a loop), the breakpoint stops the first time; Atlas sets no pass counter.
- **Out of date:** If the test was changed since the run (#1770), the line is no longer right. The button then reads *Debug to failure* without a line, Atlas stops at the first statement and says so in the message view. The same applies if the report names no line and the body has several asserts. If the test is no longer in the unit or no longer red, Atlas says so and starts nothing.

Settings: `tests.debug` (button and entry), `debug.testBreakAtStart` (does not apply here)

### Leaks per test (#1774)

- With a leak monitor in the test project (`DUnitX.MemoryLeakMonitor.FastMM4` or `FastMM5`), DUnitX reports a test that does not free memory as a failure (“40 bytes were leaked in the test method”). Atlas shows it as passed with a leak: the mark turns yellow, “Run test · passed · leak: 40 bytes”.
- *Atlas problems* gets a warning at the method header, “Test TKontoTests.Bucht does not free memory: 40 bytes (leak)”, source DUnitX.
- After the run the messages view says how many tests passed with a leak and how many bytes were not freed in total.
- A leak in setup or teardown counts for the test in which it happened.
- Leaks at program end that belong to no test (objects the test program only reports as not freed when it exits) get one line in the messages view: “Tests: Leaks at program end, not tied to a test: 3 blocks (TStringList x 2, TKonto x 1).” Atlas reads the FastMM report (`<program>_MemoryManager_EventLog.txt` next to the EXE, if the run wrote it), otherwise the program's output.
- If the test program has no leak monitor, the rule `dunitx-leak-monitor` reports a hint at the `DUnitX.TestFramework` entry of the .dpr. The quick fix adds `DUnitX.MemoryLeakMonitor.FastMM4` (it also works with the RTL memory manager, without `FastMM4.pas`), or `DUnitX.MemoryLeakMonitor.FastMM5` with FastMM5. “Set up leak check…” sets up the memory manager itself.
- `tests.leaks` off: the result stays as DUnitX reports it (failure, red), and the line about leaks at program end is left out.

Setting: `tests.leaks`

### Folder of new test units (#274, #2800)

- Atlas creates new test units (*Create DUnitX test unit*, test case from the unit) in `testUnits.folder`; empty: in the folder of the test project.
- `{path}` in the folder mirrors the layout of the main project: with `testUnits.folder` = `Tests/{path}` and `testUnits.sourceRoot` = `Source`, `Source/Core/Foo.pas` gets the test unit `Tests/Core/Foo.Tests.pas`. Atlas creates missing folders, `.dpr` and `.dproj` get the path.
- `{namespace}` inserts the unit's namespace as folders (`Atlas.Core.Net.Http` → `Atlas/Core/Net`).
- Separate several source folders with `;`, the longest matching one applies; units outside land directly in the base folder. Without placeholders everything stays as before.

Settings: `testUnits.folder`, `testUnits.sourceRoot`

### Create a test case from the unit (#1226)

Available as a code action (Alt+Enter) on a method or routine, in its body or at its declaration; in the body also as `/test`.

- Atlas finds the test unit (pattern `testUnits.pattern`) and adds a draft test method to the test class; the tested unit goes into the uses clause.
- The draft prepares a variable with a placeholder per parameter (`0`, `''`, `False`, `nil`, `Default(T)`), calls the method on the test class's object (a field of the class type), on the class (class methods) or on a local object with `try … finally`, and checks the result and `var`/`out` parameters with placeholders that fit the type (`Assert.AreEqual`, with a tolerance for floating point, `Assert.IsTrue`, `Assert.IsNotNull`).
- An `Assert.Fail` at the end keeps the draft red until the expected values are right.
- Without a test unit, Atlas creates one like *Create DUnitX test unit* (fixture, setup/teardown, entries in `.dpr` and `.dproj`) and puts the draft in place of the empty test.
- Private, protected and implementation-only routines cannot be called from the test unit; for them you only get the test with `Assert.Fail`.

### Create a test from a debug stop (#1873)

Use: button *Create test …* in the exception bar, editor context menu › Atlas › Tests while debugging, or the command palette (*Create test from debug stop …*). Settings on the Debugging page: `tests.fromDebugStop` (default on), `tests.fromDebugStop.fields` (on), `tests.fromDebugStop.properties` (off), `tests.fromDebugStop.maxArray` (20).

- Atlas takes the frame of the stop: for an exception in the RTL or VCL the first frame in your own code, otherwise the topmost frame with source.
- If that frame is the current one, the debugger evaluates the parameters and the fields of the class (`Self.FUnit`) without side effects; getters only with `tests.fromDebugStop.properties`. In a deeper frame the parameters come from the call stack line.
- The debugger texts become Delphi literals: numbers (decimal comma becomes a point), strings with `''` and `#nn`, Boolean, enumeration values, sets and dynamic arrays up to `tests.fromDebugStop.maxArray` elements. Atlas does not guess objects, pointers, interfaces, records or anything unclear: the test gets a TODO there.
- The dialog lists the values to uncheck (unchecked ones stay placeholders; private fields and objects start unchecked), the kind (*Should work* or *Should raise EConvertError* when the program stopped at an exception), the expected result for functions and the name (`ParseWith12_5Kg`, `ParseWith12_5KgRaisesConvertError`).
- *Create test* adds the test to the test unit like *Create a test case from the unit* (creating the unit with its `.dpr`/`.dproj` entries if needed), with a comment line "From debug stop 2026-11-13 10:42, EConvertError"; an exception is checked with `Assert.WillRaise`. Without an expected result the test stays red with `Assert.Fail`. Everything is one undo step, then Atlas jumps to the test.
- Without the Debugger module the button and the command are missing.

### Slash commands for tests and debugging (#305)

Type the command on an empty line and press Enter.

- `/mock IKundenRepo` at unit level creates `TKundenRepoMock = class(TInterfacedObject, IKundenRepo)` with every method of the interface (inherited ones too): each method counts its calls (`LadenCalls`), functions return a settable field (`LadenResult`). Inside a routine of a unit that uses `Delphi.Mocks` you get a local `TMock<IKundenRepo>` variable with its `Create` instead.
- `/testcase 'a', 2, True` above a test method writes `[TestCase('Case1', 'a,2,True')]`, numbered consecutively; if a value contains a comma, `;` separates. The number of values must match the parameters of the method below.
- `/dump` inside a routine prints all parameters and local variables of simple types on one line (`OutputDebugString` or the routine from `slashCommands.logCall`).
- `/assert` below an assignment checks the assigned variable to fit its type (`Assigned`, not empty, not negative, `True`); in test units with `Assert.IsNotNull`, `Assert.AreNotEqual` and `Assert.IsTrue` from DUnitX.

### Run affected tests (#1353)

Available from the *Atlas* menu and the command palette.

- Atlas compares the working copy with the base:
  - Git: merge base with `main`
  - SVN: `BASE`
  - uncommitted changes included
- It finds the changed routines, types and constants:
  - interface changes count for the symbol
  - uses and initialization for the whole unit
  - `.dfm` for the form class
  - `.inc` for the including units
  - comments not at all
- It follows their impact up to the depth and runs only the DUnitX tests they reach, each with its reason in the messages view.
- If more than 80 % of a fixture is affected, the whole fixture runs.
- Optionally a Git hook offers the tests before every commit.
- The same selection is available on the command line (`--affected-tests`) and for Claude Code (`get_affected_tests`).

Settings: `tests.affected`, `tests.affectedDepth`, `tests.affectedBeforeCommit`

### Launch profiles

- For parameters, working folder, environment and host application

<a id="window-atlasselftest"></a>
### “Atlas Self-test” window (#3638)

Open it with *Atlas › Self-test* or the command palette. The window can be docked and comes back with the desktop. It plays scenarios that describe what a person would do and see in the IDE: open a file, place the caret, press a key, run a command, check what Atlas shows. It is meant for Atlas development and for teams that check their plugin against the real IDE. The module belongs to the test profile and is not part of the default set.

- The scenarios are `*.json` files under `Tests\Ide\Scenarios` next to the project group (up to three levels above; the environment variable `ATLAS_SELFTEST_FOLDER` can name the folder). The *Scenario set* list chooses a set; the tree shows area › scenario with the duration in milliseconds.
- Every row has a dot with its state: green passed, red failed, yellow invalid, grey not run, hand for scenarios that are checked by hand. Below, the selected scenario shows the step that failed with checkpoint, expected and actual value and, if an exception was in the log, the excerpt from `atlas.log`.
- *Run all*, *Run failed* and *Run selected* (Ctrl+R) start the run, *Stop* ends it after the current step. *Only failed* and the search box filter at once. If Atlas is not ready yet (server starting, index being built), the run waits and the status line names the reason.
- A scenario fails if a step fails, a checkpoint returns another value or is not ready in time, the time budget is exceeded, or an exception appears in `atlas.log` during the scenario. An exception in one scenario ends only that scenario.
- *Save report …* writes the result as JSON; without manual work the same file is written to `%LOCALAPPDATA%\Atlas\selftest\<timestamp>.json`.
- Key presses go to the editor window of the IDE as real keyboard input; the IDE must be in the foreground, otherwise the step fails with a message.

More on scenarios, checkpoints and the report: [docs/Selbsttest.md](../../Selbsttest.md).

## Debug: values and display

### Values in the hover while debugging

- See [Understanding](Understanding.md)

### Visualizers for common types

- One-line summaries instead of raw object dumps in the hover, Watches and Local Variables, e.g.:
  - `TObjectList<TKunde> · Count = 3 · [Meier, Schulz, Öztürk]`
  - `TFDQuery · dsEdit · 3/10 · Name = Meier, Ort = Berlin`
  - `clWebDodgerBlue · $1E90FF`
- The magnifier opens a viewer with a table, hex view, JSON tree, image or color swatch.
- Lists, dictionaries, datasets, bytes and streams, JSON, colors, TGUID, TPoint/TRect/TSize and bitmaps, each switchable
- Evaluation with a time limit and without side effects unless allowed (`debug.visualizers.evaluation`)
- Other objects show their class name and name instead of the first field (`TCustomerForm · CustomerForm`, fields from `debug.visualizers.nameFields`), also in the values in the editor, in the call stack and after the value in the “Evaluate” window (there, without a known type, only with “Allow side effects”)

Settings: `debug.visualizers`

### Custom value display per type

- Put `// atlas-debug: '{Name}, {City} (No {No})'` or `[AtlasDebugDisplay('…')]` (bundled unit `Atlas.Debug.Attributes`) above a class
  - `TCustomer` then shows as `Miller, Berlin (No 4711)` in the hover, Watches and Local Variables
- Descendants inherit the rule.
- Third-party classes such as `TFDConnection` get one via `debugDisplayRules` in the `.atlas` project file.
- Placeholders:
  - with format (`{Amount:0.00}`)
  - `{?Field}` instead of losing the whole value when something cannot be evaluated
  - getters and calls only with `debug.displayRules.allowCalls`
- `// atlas-debug-children: Name, City` limits the children in the viewer ("All fields" stays available).
- The editor completes placeholders, rule `debug-display-placeholder` flags unknown ones.

Settings: `debug.displayRules`

### Inline values while debugging

- While the process is stopped, the values of local variables, parameters, loop variables and fields of `Self` stand dimmed at the end of the lines of the current routine (`Count = 3, Name = 'Meier'`)
- Values changed since the last step are highlighted
- `TDateTime` shows as a date
- Only plain names are evaluated, never calls or properties
- In small time slices so F8 stays fast

Settings: `debug.inlineValues`, `debug.inlineValuesPerLine`

### Why am I here?

- When stopped, the end of the header lines of the enclosing `if`, `while`, `repeat … until`, `for` and `case` shows the values of their conditions, dimmed like the inline values: `(1200 > 1000) and True → True`, `I = 3 of 7`, `Art = paRabatt → paRabatt`, in an `else` branch `(4 = 0) → False, else branch`
- Short-circuit as in the program: if `A = False` already decides `A and B`, B shows “not needed”
- Calls and getters are not evaluated on their own (`‹call›`); a click on the text of the line asks and then runs them
- Only in files with source, up to the routine, at most `debug.whyHere.depth` blocks (default 3); the values disappear with the next step

Settings: `debug.whyHere`, `debug.whyHere.depth`

### Break down the condition at a stop

Which part of the condition is false?

- When the program stops on `if`, `while`, `until`, `case` or `Assert`, a small window below the condition shows the result and one line per part: the part, its result and, for comparisons, the values of the sides (`mItem.Count > 0`, `False`, `mItem.Count = 0`). For `case` and for a single comparison the header line is enough, for a plain value (`if mDone then`) no window appears
- Parts that the program skips because of short-circuit evaluation are gray and read “not needed”; with `{$B+}` every part runs
- On its own, Atlas evaluates only what is certain to have no side effect. Calls and getters read “Call, not evaluated”; a click on “evaluate” runs exactly this part, without asking. Atlas does not wait for a call that runs longer than 2 seconds: the window disappears, and the end of the call counts as a new stop. If the call itself stops (exception, breakpoint inside it), that is a new stop as well
- A click on the text of a line opens the expression in “Atlas: Evaluate” if that window is on. From 13 lines on, “Show … more parts” shows the rest
- The header line collapses and expands the tree (kept until the IDE closes), ✕ closes it until the next stop. The window never takes the focus, scrolls with the source and disappears with the next step
- While the tree is there, “Predict upcoming conditions” shows no hint on this line
- There is no window without source and in files changed since the program was started

Setting: `debug.conditionBreakdown`

### Run time between breakpoints

- When stopped, the end of the line of the execution point shows, dimmed, how long the program ran since the last stop: `+124 ms`, from 10 s on `+12 s`
- Only running time counts: time spent paused, stops that Atlas resumes on its own and evaluations do not
- Always at a breakpoint, for single steps and pauses only from 1 ms on
- A click on the time shows the last 20 measurements with start and target line. The time includes debugger overhead (debug build, events) and is a rough guide only

Setting: `debug.showElapsed`

### Return values *(experimental)*

What did the function just return, without watching `Result` beforehand?

- After “Step over” (F8) on a line that calls your own functions, the end of that line shows, dimmed, `→ CalculateNet = 109.16`; if the line calls several functions, all of them appear in the order they returned
- After “Run until return” (Shift+F8) inside your own function, its result appears at the calling line where the program stops afterwards
- A click on the text shows “Recently returned”: the last 20 results with function, value, `end` line and time
- To do this Atlas sets temporary breakpoints on the `end` lines of the functions before the step, evaluates `Result` there and continues the step; the other displays do not notice these stops. After the step the breakpoints are gone. Your own breakpoint inside the function stops as usual, recursive calls do not stop in deeper frames
- Only your own code with source and only functions (local ones and operators too); procedures and library code are left out. With optimization (`$O+`) `Result` often cannot be evaluated at the `end` line, then it shows ‹no access›
- Works for the IDE commands (key, menu and toolbar) once Atlas knows the calls of the line; pressing very quickly after the stop gets no values for that step

Setting: `debug.returnValues` (default off)

### Predict upcoming conditions

- When stopped, the next `if`, `while` and `case` of the same routine (up to `debug.predictConditions.lines` lines ahead, default 20) show their predicted result, marked as a forecast: `‹= False · FOnline›` (the deciding part), for `case` `‹→ smManual›`
- The branch that will be skipped is drawn pale, for `case` all other branches; the text stays readable (`debug.predictConditions.dimSkipped`)
- Only what follows from the current state is predicted: no assignment to a variable involved in between (also `var`/`out` arguments, `Inc`/`Dec`), no call in between for fields and global variables, no `Exit`, `raise`, `goto`, `Break` or `Continue`
- The forecast never evaluates calls and getters in the condition; it only counts when the short-circuit decides without the call
- A click on a hint opens the menu “Turn off the forecast for this session”. Hints and dimming disappear with the next step

Settings: `debug.predictConditions`, `debug.predictConditions.dimSkipped`, `debug.predictConditions.lines`

### Change values

- The debug hover shows “Change …” below the value, for `True`/`False` also “Set to False” or “Set to True”. In the editor F2 (or “Atlas: Change value” in the context menu under Debugging) changes the identifier at the cursor; without a stopped program F2 goes to the IDE
- The input fits the type: numbers with range check (`Byte` 0..255, also `$FF`), floating point with comma or dot, characters and strings without quotes, enumerations as a list (with type prefix under `{$SCOPEDENUMS ON}`), sets with one check box per value, `TColor` with “Choose colour …” (also `#RRGGBB`). Invalid input appears in red below the field and “Change” is disabled; Enter applies, Esc cancels
- A property with a setter is changed only after confirmation (“Setter SetBetrag will be called”), by calling the setter. The dialog rejects read-only properties
- Changed values stay at the end of the line in the warning colour with the old value until the next step: `Betrag = 150 (was 125)`. “Undo (was 125)” in the hover or “Atlas: Reset changed value” sets the old value as long as the program has not continued

Settings: `debug.editValues`

### Expandable debug hover

- Objects, records and arrays show ▸ before the expression in the debug hover; a click expands them. The rows are indented as `Name = value` (fields, elements with index `[0]`); structured children and objects expand further. Each level is evaluated only when expanded; if the debugger answers late (Win64), the row says “evaluating …” until the value arrives and the IDE stays responsive
- Properties from the Atlas index show “evaluate”: getters may have side effects and run only after the click
- Expressions with a call (`FCustomers.FieldByName('Name').AsString`) are evaluated in the hover when “Allow side effects” is ticked in the “Evaluate” window. Otherwise it shows “‹needs calls›”; “Evaluate with calls” below evaluates once for this word.
- At most 100 children per level (`debug.hoverMaxChildren`), then “100 more …”. If an array is too long for one debugger answer, Atlas evaluates the visible elements one by one
- Values changed since the previous stop (same thread, same method) are highlighted with the old value dimmed behind: `Umsatz = 1250,00 ← 980,00`. This applies to expanded children too; the end of the debug session clears the memory
- With the mouse over the tooltip, ↑ and ↓ select a row, → expands, ← collapses. The actions below the value (Copy, with Shift `expression = value`; Pin; Change …; Watch opens “Evaluate” with the expression) apply to the selected row; a right click on a row offers them as a menu
- More than 12 rows scroll inside the tooltip

Settings: `debug.hoverExpand`, `debug.hoverMaxChildren`, `debug.hoverChanges`

### Pinned values

- The debug hover shows “Pin” below the value. From then on the expression appears at every stop as a framed field `Summe = 125 ✕` at the end of its line, after the inline values
- Values changed since the previous stop are shown in the warning colour
- Pinned expressions belong to the project and survive debug sessions; a click on ✕ unpins them for good
- Evaluation has no side effects: expressions with calls stay `?`. At most 100 per project

Setting: `debug.pinnedValues`

### "No access to value" explained

- When the debugger only says "Inaccessible value" or "... inaccessible here due to optimization" for a variable, the hover and the inline values show `‹no access›`.
- The hover names the cause:
  - started in Release
  - `$D-`/`$L-`
  - `$O+` with a register
  - the variable's lifetime
  - `inline`
  - RTL/VCL without debug DCUs
- It names where the switch comes from.
- It offers fixes with a preview:
  - restart with Debug
  - `{$OPTIMIZATION OFF}`/`ON` around the routine
  - `{$O-}` at the start of the unit
  - use debug DCUs
- Without a match it lists what was checked.

Settings: `debug.explainUnavailable`

### Completion in debugger dialogs

- In Evaluate/Modify (Ctrl+F7), in a watch expression and in the condition and eval expression of a breakpoint, the Atlas popup offers names from the right scope:
  - locals, parameters, fields of `Self`
  - units and globals
  - members after `.`
- The scope is:
  - the execution point while the program is stopped
  - the breakpoint's line in the breakpoint dialog
  - otherwise the editor's cursor line
- Down in an empty field shows the last 20 expressions of the project.

Settings: `debug.completionInDialogs`

<a id="window-atlasevaluate"></a>
### Evaluate window

- A dockable window "Atlas: Evaluate" with several expressions that are evaluated again at every stop
- Values that changed since the last stop are highlighted.
- Objects, records and arrays expand into their fields (taken from the Atlas index, each evaluated on its own).
- The selected value shows as text with visible control characters, as the lines of a `TStrings`, as formatted JSON or as hex.
- While the values come in one by one the window stays responsive: the tree is only changed where something changed instead of being rebuilt every time; expanded rows, the selection and the scroll position stay put. Tree and value view fill the window at any size, the key help wraps to the width.
- "Allow side effects" (off) permits function calls and getters.

| Key / command | Action |
|---|---|
| "Modify …" | sets a new value |
| Ctrl+Enter | pins an expression for the project |
| Down in the empty field | shows the last 50 expressions |
| Ctrl+F7 | opens the window and evaluates the expression under the cursor or the selection right away; inside a with statement with the with variable in front when the name belongs to it (`Form1.Caption`) |
| Shift+Ctrl+F7, or command "Evaluate/Modify (IDE dialog)" | opens the IDE dialog |

Settings: `debug.evaluateWindow`, `debug.evaluateWindow.replaceCtrlF7`

<a id="dataset-table"></a>
#### Data set as table

If the selected expression is a `TDataSet` (query, table, client data set …), the button "Table …" shows its records in a separate, larger window (#3024).

- A header with expression, state and "record x of y"; the current record is marked with ▶, NULL shows as "(NULL)".
- Records are read page by page ("Load n more") in small steps, so the IDE stays responsive; "Cancel" stops.
- Without help Atlas reads only the current record. For more it has to move the cursor (`BeforeScroll`, `AfterScroll` and `OnCalcFields` run), so it asks first; afterwards the cursor is back on the starting record.
- Faster and without visible cursor movement with the optional unit `Atlas.Debug.DataSets` from `Setup/Vorlagen`, best in debug builds only: `{$IFDEF DEBUG} Atlas.Debug.DataSets, {$ENDIF}`. It detaches scroll events and bound controls while reading and restores the record.
- "Go to record" moves the program's cursor, "Edit value …" sets a field (Edit, Post); both only after asking.
- "Copy as CSV", "Copy as JSON" and Ctrl+C for the selected rows.
- Data sets in edit mode and unidirectional ones are never moved.

Settings: `debug.evaluateWindow.dataSetTable`, `debug.evaluateWindow.dataSetTable.pageSize`, `debug.evaluateWindow.dataSetTable.moveCursor` (`never`, `ask`, `always`)

<a id="window-atlasvariables"></a>
### Variables window

- A dockable window "Atlas: Variables" (Atlas menu) with three tabs, evaluated again at every stop:
  - **Autos:** variables, fields and simple expressions of the current statement and, after a step, of the previous one, taken from the syntax tree. Calls (also functions and getters without parentheses) are left out, only their arguments and the object in front remain: for `Betrag := LeseBetrag(S);` these are `Betrag` and `S`.
  - **Locals:** `Self`, parameters, `Result`, local variables and inline variables already declared at the line.
  - **Watch:** your own expressions, stored per project; they come back with the project.
- Values are evaluated without side effects, expand into their fields like in the evaluate window, and values that changed since the last step are highlighted.
- Search in the shown tab by name or (with "In values") by value. With "Children" Atlas expands nodes itself up to `debug.variablesWindow.searchDepth` levels and stops after `debug.variablesWindow.searchLimit` evaluations. It shows the matches (bold), their path and their children; the footer shows the number of matches. Only simple values count: searching for "Berlin" matches `Kunde.Adressen[1].Ort`, not `Kunde`.
- Autos and Locals need the Atlas server; Watch works without it.
- Watched expressions per class or unit (#2550): in the context menu of a row on the Watch tab, “Show only in this class” or “Show only in this unit” binds the expression to the class or unit the program is stopped in; “Show everywhere” removes the binding. At the next stop in the class (also in descendants, as far as the Atlas index knows the inheritance) the expression appears by itself, matching bound ones first; elsewhere it is neither evaluated nor shown. The row says what it applies to (“· applies to TAuftragsLauf”), above the list “3 more hidden – show”. Class, unit and ancestors come from the Atlas server; without it Atlas reads class and unit from the top frame, without inheritance. Evaluation always happens in the top frame with source because the ToolsAPI does not select another frame.

| Key / command | Action |
|---|---|
| Ctrl+F | go to the search field |
| Ctrl+W | add the row's expression as a watch |
| Ctrl+C | copy value |
| Ctrl+Shift+C | copy expression |
| F2 | change the value (with `debug.editValues`, like “Change …” in the debug hover) |
| Del (Watch tab) | remove the watch |
| Enter in the field of the Watch tab | watch the expression |

Settings: `debug.variablesWindow`, `debug.variablesWindow.searchDepth`, `debug.variablesWindow.searchLimit`, `debug.variablesWindow.scopedWatches`

### Marked objects (#839)

Following an object through the code no longer means comparing addresses. At a stop, “Mark object …” (editor context menu, Debug submenu) labels the object under the cursor; class and name are suggested (“Kunde Meier”). Wherever the same address shows up again, the label is next to it: in front of the value in the editor (“‹Kunde A› (FNr: 4; …)”), behind the value in the debug hover and in the Evaluate window. Each mark gets one of eight colors.

- The “Marked objects” window (Atlas › Debug or View › Atlas › Debug) shows label, class, address, where the object was last seen (expression and file:line) and the state. Del removes, F2 renames the label, Space changes the color.
- Atlas reads the address via `Pointer(expression)` without side effects and the class from the VMT in the program's memory; nothing is called in the program.
- If another class sits at a marked address at a stop, the object counts as “probably freed”: the window shows it in gray and the label no longer appears anywhere.
- Marks last for the running debug session; when the process ends, the list is empty.
- Not covered: IDE windows (Watches, Local Variables), visualizer replacement texts and call stack parameters show no labels.

Setting: `debug.objectMarks`

## Debug: stepping and breaking

### Smart step into

- Shortcut Ctrl+Alt+F7
- On `Save(Customer.Name, Format(…))` Atlas lists the calls of the paused line in execution order:
  - `1 TCustomer.GetName (Getter)`
  - `2 Format`
  - `3 Save`
- It steps straight into the one you pick by digit or Enter, without walking through the others.
- Virtual calls follow the runtime type.
- Calls without source or debug DCUs are greyed out.
- A single call acts like F7.

Settings: `debug.stepIntoTarget`

### Break on next event

Run menu and command palette. "Which code runs when I click here?"

- Pick event kinds (mouse, keyboard, timer, window, database, actions, other) and optionally one form or only the visible ones.
- Atlas sets temporary breakpoints on all matching handlers from the forms and from assignments in code (`Btn.OnClick := …`).
- It stops in the next one that runs, removes them all and shows `Stopped: btnOk.OnClick → TfrmCustomer.btnSaveClick` (shared handlers resolved via `Sender.Name`).
- "Keep watching" arms them again.
- Frequent events (`OnPaint`, `OnMouseMove`, `OnUpdate`, timers under 100 ms) only when chosen explicitly (`debug.breakOnNextEvent.excluded`).

Settings: `debug.breakOnNextEvent`

### Break on data access

Run menu and command palette, before starting or while running. "Where does the program write to the Customers table?"

- Atlas finds the calls of `Open`, `ExecSQL`, `Execute` (FireDAC, dbExpress, ADO, Zeos) and `Get`, `Post`, `Put`, `Delete` (`THTTPClient`, `TNetHTTPClient`, `TIdHTTP`, `TRESTRequest.Execute`) in the project, also on descendants, and sets temporary breakpoints there (group `Atlas.Datenzugriff`).
- In the dialog: SQL and/or HTTP, one pattern each with `*` (`*FROM Customers WHERE*`, `POST */api/order*`, empty = any access), ignore case, stop or only log.
- On a stop Atlas evaluates the SQL text and parameters or method and URL; if the pattern does not match, the program keeps running silently.
- The bar shows place and text: "Keep watching", "Only log" (lines `[SQL] Customer.pas:43 · …` in the messages), "Stop watching" (removes the breakpoints).
- Own classes in `debug.dataBreaks.classes` with `=sql` or `=http` (`TMyQuery=sql`).

Settings: `debug.dataBreaks`, `debug.dataBreaks.classes`

<a id="window-atlasstepfilter"></a>
### Step filters

- F7 no longer stops in:
  - one-statement property getters and setters
  - trivial routines (one assignment to Result or a field)
  - class operators or constructors that only call `inherited`
- It skips every routine that matches a pattern such as `*.Log*` or `TBaseForm.*`.
- Right-click a method and choose “Skip when stepping into” to add it.
- A breakpoint inside a skipped routine still stops; Shift+F7 steps in once anyway.
- The dockable window “Step filters” shows how many routines of the project each kind and pattern matches.

Settings: `debug.stepFilters`

<a id="window-atlasmemorytimeline"></a>
### Memory timeline

Open it from the Atlas menu › Memory timeline or with the command `Atlas.DebugMemory`.

- The window “Atlas: Memory” shows the program's private bytes, working set, handles, GDI and USER objects as a line over the debug session.
- Atlas samples from outside at a fixed interval (default 1 s); the program does not stop for it.
- Every stop adds a mark, an exception a red one; “Add mark” adds your own.
- Drag a range with the mouse to see the growth of every value below, e.g. `Private bytes +38.0 MB · Handles +12`. Double-click clears the range.
- “Copy CSV” puts the timeline with its marks on the clipboard, “Clear” starts over.
- Limit: in the 32-bit IDE, Windows caps memory values of a 64-bit program above 4 GB.
- Experimental (`debug.memoryTimeline.objectCount`, default off): below the line is the section “Count objects”. In the paused program Atlas searches its memory for references to classes and shows count and size of live objects per class. Every further count is compared with the previous one; growth is on top (`+10` for a class created ten times and never freed). The field “Filter classes” narrows the table.
- The count does not depend on the memory manager and is an approximation: class references in fields (`TClass`) count too, freed objects drop out once the memory manager overwrites their start (FastMM does).

Settings: `debug.memoryTimeline`, `debug.memoryTimeline.intervalMs`, `debug.memoryTimeline.objectCount`

<a id="window-atlasconsoleoutput"></a>
### Docked console output

Experimental, off by default. Start with F9 as usual, or Run menu › “Run without debugger with console output”, or the commands `Atlas.ConsoleRunNoDebug` and `Atlas.ConsoleOutput`.

- For a Win32 or Win64 console program without a host application, the output appears in the dockable window “Atlas: Console output” instead of a separate console window. The IDE starts other projects as usual.
- With the debugger, Atlas starts the program suspended and attaches the IDE debugger. The program only runs once the IDE has taken it over, so breakpoints on the very first line are hit. If the IDE does not take over within 10 s, the program runs anyway and Atlas says so.
- Error output (stderr) is red, input blue, notes from Atlas grey. Type input into the field at the bottom (Enter sends, “End input” sends end of file for `Readln`).
- Locations such as `Main.pas(12)` or `Src/Main.pas:12:5` are underlined; a click opens the file at that line (looked up in the working folder, then the project folder).
- Parameters, working folder and environment come from the project's run options, including an active start profile.
- After the program ends, the output stays with the exit code. The window keeps at most 20,000 lines; older ones are dropped with a note.
- “Stop” ends the program, through the IDE when debugging.

Setting: `debug.captureConsole`

<a id="window-atlasprofiler"></a>
### Profiler

Experimental. Open it from the Atlas menu › Run with profile, Start/stop profile or Profile (commands `Atlas.DebugProfileRun`, `Atlas.DebugProfileToggle`, `Atlas.DebugProfile`).

- “Run with profile” builds the active project if needed, starts it without the debugger with its run parameters and samples it.
- “Start/stop profile” samples the program being debugged or stops a running profile.
- The Atlas server samples: at a fixed interval (default 10 ms) it takes the call stacks of all threads without stopping the program and resolves them through the map file. Set Project options › Linker “Map file = Detailed”, otherwise the profile shows modules only.
- When the program ends, sampling ends too. Atlas keeps the last five runs.
- When the Atlas server ends in an orderly way during a run (restart server, settings, closing the IDE), it stops sampling first and writes the run.
- For each sample the server suspends one thread of the program for a fraction of a millisecond. If the server is killed at exactly that moment (AtlasMonitor “Stop server”, Task Manager, IDE crash), Windows does not resume that thread and the program appears frozen. AtlasMonitor therefore warns before stopping a server that is sampling. Remedy: end and restart the program, or without restarting use Resource Monitor (`resmon`) › CPU › right-click the process › “Resume Process”. Better choose “Start/stop profile” first.
- The window “Atlas: Profile” lists the methods by self share (the program was exactly there) with total share (anywhere in the call stack) and the hottest line. “Own code only” folds library frames into the RTL or VCL routine your code called, “Compare with previous run” shows the change per method. Double-click or Enter opens the line.

Settings: `debug.profiler`, `debug.profiler.intervalMs`

<a id="window-atlasbreakpoints"></a>
### Breakpoints window

The dockable window “Breakpoints” (Atlas menu, “Breakpoints (Atlas)”) shows the same breakpoints as the IDE’s list, plus:

- search across file name, method, condition and tag; several words must all match
- filter chips “active”, “with condition”, “never hit” (in this session) and “not effective”
- hit count of this debug session; “Reset hit counts” sets it to 0
- tags such as `Import` or `Bug 4711`, several per breakpoint, completed from the ones already used; they are personal and survive a restart
- grouping by tag, file or group, with collapsible groups
- enable, disable, tag or delete several breakpoints at once (undo with Ctrl+Z)
- columns “Set” (breakpoint sets) and “Rules” (hit condition, thread filter, dependent on another breakpoint), such as “from hit 3 · main thread”
- double-click goes to the location, Enter opens the IDE’s properties
- show and hide columns from the context menu; the window remembers width and order

Settings: `debug.breakpointsWindow`

### Breakpoints that will not be hit

Before every debug session starts, Atlas checks all active source breakpoints, open files as they are in the editor:

- line without code (comment, blank line, declaration), with the next code line of the same routine
- inactive branch of conditional compilation, with its condition (`{$IFDEF RELEASE}`)
- code without debug information (`{$D-}` in the unit or in the project options)
- unit of another project in the group, not of the one being started

If anything is found, the dialog “Breakpoints that will not be hit” lists it before the start; double-click jumps to the spot. “Move to next code line” moves the breakpoints together with condition, pass count and group and starts, “Start anyway” starts unchanged, “Cancel” does not start. The command “Check breakpoints” (Atlas menu, command palette) checks at any time. Without a server, or without an answer within 3 seconds, the IDE starts without a message.

Settings: `debug.checkBreakpoints`

### Breakpoints on methods by pattern

The command “Breakpoint on methods …” (Atlas menu, command palette, editor context menu under “Debug” and the context menu of the breakpoint list) sets breakpoints on all methods that match a name or pattern, without opening each one. The starting pattern comes from the word at the cursor: in a method header `TCustomer.Save`, on a type `TCustomer.*`, on a call `FCustomer.Save` the name `Save`; a single-line selection is taken as is. Without a word, the last pattern is shown.

- `TCustomer.Save`, `TCustomer.*` (all methods of the class), `*.Validate*` (all matching methods and routines), `Customer.Import.*` (whole unit), `IOrder.Check` (all classes implementing the interface member, also through method resolution clauses)
- with parameter types, only one overload: `TCustomer.Save(Integer)`
- “Overrides” adds the override methods of descendants, “Overloads” all overloads of a name (both on by default)

The preview lists the matches with file and line to deselect, methods without source greyed out. “Set” places the breakpoints on the first executable statement of each method, in the breakpoint group named after the pattern, optionally with a condition or “Do not break, log only”. With “Grow”, Atlas adds breakpoints for new matching methods at the next debug start and names them in the messages. “Method breakpoint groups …” enables, disables or removes the groups of the project together with their breakpoints. Atlas keeps the groups personally per project.

Settings: `debug.methodBreakpoints`

### Run to here by clicking

Editor margin while paused, context menu Atlas › Debug, command palette. Instead of placing the cursor and pressing F4, click next to the line.

- When the program is paused, a narrow column appears to the right of the line numbers; on executable lines it shows ▶ under the mouse pointer, with a tooltip.
- Clicking ▶ runs to that line (like F4); Ctrl+click does so without stopping at other breakpoints.
- Skipped breakpoints are back in their old state after the next stop, even if the program ends first. If the IDE crashes in between, Atlas restores them when the next debug session starts.
- Right-click in the margin: “Run to here”, “Run to here, skip breakpoints” (also Ctrl+F4, only while paused) and “One-time breakpoint”. The one-time breakpoint is in the group `Atlas.Einmalig` and disappears after its first stop; it can also be set while no program is running.
- Executable lines are those between `begin` and `end` of a body, without blank and comment lines and without lines that only contain `begin`, `end`, `try`, `finally`, `except` or `else`.

Settings: `debug.runToClick`

### Drag the execution point *(experimental)*

Editor margin while paused, context menu Atlas › Debug › “Set next statement here”, command palette. Run a line again or skip a block without switching to the CPU window.

- When the program is paused, a narrow column to the right of the line numbers shows an arrow at the line of the execution point.
- Drag the arrow to another line of the same routine: a tooltip names the effect, e.g. “Lines 117–119 run again” or “Lines 121–124 are skipped”. Releasing sets the next statement there without executing anything; F7 or F8 continues from there.
- Blocked (the mouse pointer shows a no-entry sign, the tooltip the reason): lines outside the routine, lines without executable code, the head of a counted `for` loop and targets in another part of a `try` block (`try`, `finally`, `except`) or of an anonymous method.
- “Set next statement here” works like dragging, for the line of the caret or of the last right-click in the margin.
- Atlas only moves the instruction pointer; stack, registers and variables stay as they are. A notice asks the first time. Win32 and Win64 only; Atlas refuses other platforms.

Setting: `debug.dragNextStatement` (default off)

### Breakpoint only for one object

A breakpoint in `TKunde.Speichere` stops 500 times for 500 customers. While the program is paused, with the caret on the breakpoint line, the editor context menu offers under Debug:

- “Breakpoint only for this object”: Atlas evaluates `Pointer(Self)` and writes `Pointer(Self) = Pointer($0A3F1C20)` into the condition. The address is only valid in this session.
- “Breakpoint only if …”: choose one of the fields of `Self` with a simple value, such as `FNr = 4711`; the condition also holds in later sessions.

An existing condition is kept and combined with `and`. Both are available only in methods, not in plain routines or class methods. Before the next start, Atlas asks about address conditions from the last session: remove them, replace them with a field condition, or keep them.

Settings: `debug.instanceBreakpoints`
### Breakpoint sets

Atlas menu and command palette. When you work on several bugs, switch between named sets of breakpoints instead of deleting and setting them again.

- “Save breakpoints as set …” takes all source breakpoints with condition, pass count, group, actions and on/off; optionally coupled to the current branch.
- “Switch breakpoint set …” creates missing breakpoints of the set and disables the breakpoints of other sets (nothing is deleted). Breakpoints that belong to no set stay as they are.
- “Add breakpoint set …” adds the breakpoints of a set without disabling others; “Delete breakpoint set …” removes only the set.
- When loading, Atlas finds the line again by method and line text, even after lines were inserted above; breakpoints that can no longer be found are listed in the messages.
- Sets are stored per project in `.atlas/breakpoints/<Name>.json` and can be shared in the repository.
- With `debug.breakpointSetPerBranch`, a coupled set becomes active as soon as the working copy switches to its branch (Git and SVN).
- The IDE's breakpoint groups stay untouched: they switch breakpoints through actions but are tied to line numbers in the `.dsk`; a set remembers each breakpoint's group.

Settings: `debug.breakpointSetPerBranch`

## Debug: event log

<a id="window-atlasdebugeventlog"></a>
- Dockable window “Atlas: Event log” with debug output (`OutputDebugString`), breakpoint messages, modules, threads, logpoints, lines from log files and start and end of the session
- Columns time (relative to the start), kind, thread, text, site
- Filter by kind and text: words (each must occur) or `/regular expression/`; “Remember filter” keeps it per project in the list
- Colors by pattern, for example `[FEHLER]` red, `[WARN]` yellow
- Double-click or Enter jumps to `File.pas(123)`, `File.pas:123` or `Unit.Routine`
- Context menu: copy line, save as text file, clear

**“Site” column** (#4002): when debug output or a line from a log file does not name a place itself, the Atlas server searches the project for the call that writes the text, even if it is built with `Format` or `+`.

- Double-click jumps to the site, even if the text names a routine; with several equally good ones it shows “2 sites ▾” and the double-click lists them with their source lines, five at most; if there are more, column and list say so
- Equal text wins over patterns with placeholders
- Atlas asks only for visible lines, one request at a time; equal texts are asked once per session
- While the server is still reading the project or is not running, Atlas asks again every five seconds; until then a site is provisional
- `OutputDebugString` always counts; name your own loggers in `debug.eventLog.outputRoutines`, for example `TLogger.Info; TLogger.Warn; Log`

**Follow log files** (#4002): the button “Follow log file …” in the bar opens the list of log files for the active start profile, without a profile for the project.

- One path per line, relative to the project folder (for profiles from `.atlas` to that file's folder) or full; macros as in the project options, plus `$(OUTPUTDIR)`, `$(OUTPUTPATH)`, `$(OUTPUTFILENAME)`, `$(OUTPUTNAME)` and `$(OUTPUTEXT)`; the dialog names an unknown macro at once
- Profiles in `.atlas` name the files in the key `logFiles`, for example `"logFiles": ["Logs\\app.log"]`; only relative paths and macros are allowed there
- If the list changes during a session, Atlas goes on reading unchanged files without interruption
- Atlas reads from the start of the session and only what is added from then on; each line appears with kind “Log” and has filters, colors and the “Site” column like debug output
- A file that does not exist yet is read from the moment it is created; after rotation or re-creation reading continues at the beginning of the new file
- The file is opened only when its size or write time has changed, and then briefly and shared, so the program can go on writing, renaming and deleting it. A program that opens its log exclusively can still fail at that moment and is not suitable for following; each file has its own reading thread, so a stuck network file does not hold up the others
- Limits: UTF-8 or ANSI, no UTF-16; lines written to the old file within the last 500 ms before a rotation may be missing; if the program rewrites the same file at startup with the same beginning and the file is already longer than before at the next read, that beginning is missing (start lines with a time avoid this)

Settings: `debug.eventLog`, `debug.eventLogColors`, `debug.eventLog.findOutputSite`, `debug.eventLog.outputRoutines`

## Debug: logpoints

- Shift+F5 or “Atlas: Set logpoint” (Atlas menu, editor context menu) at the cursor line, or after a right-click in the gutter at that line
- Text with placeholders: `x={x}`, `total {Total:0.00}`; formats `d` (integer), `x` (hexadecimal), patterns with `0` or `#` (`FormatFloat`), otherwise as in `Format` (`.2f`); `{{` and `}}` are literal braces
- Condition (`{Total} > 1000`) and “only the first N hits”; the dialog shows errors in the text with their position
- An ordinary breakpoint on the line becomes a logpoint; “Remove” deletes it
- One line of kind logpoint in the event log with prefix and place, for example `[LOG] x=42 · Unit1.pas:12`; double-click jumps to the line
- Diamond in the gutter with text and condition in the tooltip
- “Disable/Enable/Delete all logpoints” only touch the breakpoint group `Atlas.Logpunkte`

Settings: `debug.logpoints`, `debug.logpointPrefix`

<a id="window-atlaslogpointvalues"></a>
### Logpoint history

Open: Atlas menu › Debug › Logpoint history, or command `Atlas.DebugLogpointValues`.

- Tick “Record number” in the logpoint dialog, optionally with a series name; this needs exactly one placeholder (`Open: {FOpen.Count}`).
- The window “Atlas: Logpoint history” shows the values of every recording logpoint as a line over the time since the session started, on the same chart as the memory timeline.
- Numbers are read in German and English notation (`48`, `-3,5`, `1.234,5`, `1,234.5`); text values such as `nil` are a gap in the line, not 0.
- At the top the series (name and place) and the thread (“all” or one); below it hits, minimum, maximum and last value.
- Clicking the line shows the hit and jumps to its line in the event log; dragging selects a range.
- “Copy CSV” puts `time_s,thread,value` for each hit of the chosen series and thread on the clipboard.
- At most `debug.logpoints.recordLimit` hits per series (default 10000); the oldest drop out. Starting a session clears all series.
- Atlas remembers “Record number” like the text with placeholders while the IDE is running.

Settings: `debug.logpoints.recordValues`, `debug.logpoints.recordLimit`

## Debug: no source

- When the debugger stops in a routine without source (the IDE shows the CPU window), a small window without focus appears at the top right: routine, module, address, unit and reason
- Reasons: debug DCUs off (Delphi library), unit compiled with `{$D-}`, only DCU/BPL available, source not in the search path, system code (Windows)
- Ways out depending on the reason: “Turn on debug DCUs and rebuild” (only in the Debug configuration, with confirmation; the session ends, then Atlas builds and starts), “Back to my code” (runs until it returns to own code), “Find source …” (the folder is remembered for the project, the unit opens), “Keep CPU window”
- “Do not show for this unit again” extends `debug.noSourcePage.ignoredUnits`
- With “Just my code” (`debug.justMyCode`) the window only appears for exceptions

Settings: `debug.noSourcePage`, `debug.noSourcePage.ignoredUnits`

## Debug: restart

- “Atlas: Restart” with Ctrl+Shift+F2, in the Atlas menu or in the command palette
- Steps: stop (only while the program runs), build (only when something changed since the last build), start, back to the place in the editor
- A small bar without focus at the top right shows the steps and their duration, for example “Stop 0.3 s ✓ · Build 2.1 s ✓ · Start …”
- If a step fails, the run stops and the bar names the reason
- With `debug.restart.reenableBreakpoints` Atlas turns breakpoints back on before the start that were on when the still running session started

Settings: `debug.restart`, `debug.restart.reenableBreakpoints`

## Debug: debug note (#582)

- “Capture debug state” in the Atlas menu and in the command palette, only while the debugger is paused
- The Markdown note holds time, project, location with source line, call stack, local variables, the project's watches, the exception and the last lines of the event log
- Values are cut to one line and 200 characters; values that are still missing or cannot be read say so; after 5 seconds the note is finished without the missing values
- Passwords and keys in the event log and variables with such names appear masked
- The note goes to the clipboard and, with `debug.note.saveFile`, into a file under `debug-notes` (German IDE: `debug-notizen`) next to the project

Settings: `debug.note`, `debug.note.saveFile`

## Debug: close files opened by the debugger (#842)

- Atlas remembers which files the debugger opened during a session: the location of a stop (F7 into `System.pas`, `Vcl.Controls.pas` …), but not files you open yourself while paused
- After the session (`debug.closeOpenedFiles`):
  - `ask` (default): notice “The debugger opened N files” with “Close”, “Keep open” and “Always automatically”
  - `auto`: Atlas closes them and reports “Closed N files opened by the debugger” with “Reopen”
  - `off`: nothing happens
- Files stay open if they were open before the session, are modified, have a breakpoint or bookmark, or were kept with “Keep file opened by the debugger” (Atlas menu, command palette)
- Preview tab (`debug.previewTab`): when the debugger stops in another such file, Atlas closes the previous one if it is untouched; the status line names the preview tab (the IDE does not offer italic tab titles)

Settings: `debug.closeOpenedFiles`, `debug.previewTab`

## Debug: leak and crash reports (#74)

- Copy a report, then Atlas > “Paste crash or leak report …” (also in the command palette): Atlas reads FastMM logs (FullDebugMode), the `ReportMemoryLeaksOnShutdown` message, reports from madExcept, EurekaLog 6/7 and JclDebug, and an exception message on its own (“Access violation at address … in module …”)
- The tab “Atlas runtime report” of the message view shows the call stack of the crashed thread and the other threads, or the stack of each leak group (same class, same stack); lines in the project jump to the source on double-click
- The editor shows diagnostics at the locations: a warning at the creation site of each leak group (“Leak: TStringList × 2 (40 bytes) is created here”), for a crash a warning at the crash site and hints at the other own lines of the stack; the source is the tool (FastMM, madExcept, …)
- Stack lines without debug information are resolved through the map file next to the EXE of the Debug configuration (linker option “Map file: Detailed”); if the map does not match the EXE (different entry point or code size), Atlas says so
- “Remove runtime report markers” removes the diagnostics again; a new report replaces the old one
- AI assistants get the same analysis as the MCP tools `analyze_report` and `resolve_address`
- “Create issue …” (#2643, `issues.create.fromCrash`): below the stack of the crashed thread and below each leak group with a location in the project, a double-click opens the “Create issue” dialog with a prefilled bug issue (see [IDE comfort](IDE-comfort.md#create-start-finish)). The line exists only while the issue tracker module is running; the tab follows at once when it comes or goes.
- Issue draft (#2643): `analyze_report` with `issueDraft: true` also returns the title and Markdown of a bug issue – exception class, topmost own routine and message without addresses and paths in the title, the own frames as `File.pas:line`, the full stack folded, Atlas version and a template for steps, expected and actual; paths, user and computer names are left out

## Debug: reattach to process

- When the IDE attaches to a running process (Run › Attach to Process …), Atlas remembers path and name of the EXE for the project group
- “Reattach to <name>” in the Run menu, in the command palette and with Shift+Alt+P:
  - exactly one running process with the same path: attached at once, without a dialog
  - several, or only the same name in another place (another version): choice with PID, start time and command line
  - none: offer to wait for the start
- “Attach when started …” in the Run menu and in the command palette: choose the EXE (default: the last remembered one, otherwise the output file of the active project); Atlas polls the process list in the background and attaches as soon as it starts
- While waiting the status field shows “Waiting for … (Cancel)”; a click cancels, so does closing or switching the project group
- When an attached process ends, the status field offers to reattach on its next start
- Waiting misses the first milliseconds of the program (initialization); start it via the project's run parameters or a host application if you need them
- Local processes only; processes of other users and services need an IDE with administrator rights

Settings: `debug.reattach`, `debug.reattach.key`, `debug.reattach.waitIntervalMs`

## Debug: several programs together

- Launch groups are stored in the project file `.atlas` under `launchGroups`, paths from its folder:

```json
"launchGroups": [{"name": "Server + Client", "items": [
  {"project": "Server\\Server.dproj", "profile": "Local", "wait": "port", "value": 8080, "timeout": 20},
  {"project": "Client\\Client.dproj", "debug": false}]}]
```

- per project: launch profile (`profile`, otherwise the project's run options), with debugger (`debug`, default yes) and the wait condition before the next one (`wait`: `seconds` for `value` seconds, `port` until `localhost:value` accepts connections, `window` until the program shows a main window; at most `timeout` seconds, default 30)
- “Atlas: Launch groups …” in the Atlas menu and in the command palette shows the groups with their projects, sets the active group (per project group, personal) and starts it; “Edit in .atlas” opens the project file
- F9 without a running session starts the active group, otherwise the IDE starts as usual
- Atlas first builds the changed projects and then starts one after the other; a bar at the top right shows the run, for example “Server ✓ · Client starting …”
- If a build or start fails or a wait times out, the run halts and asks “Continue anyway” or “Stop all”
- Ctrl+F2 or “Atlas: Stop launch group” ends all programs of the group
- The status field shows “running”, “paused” or “ended” per program; a click makes the next process of the group the IDE's current one; when the debugger pauses, the message names the process
- The [event log](#debug-event-log) follows the log files of every program started with the debugger, those of the profile named in the group; during the session “Follow log file …” shows the list of the first program
- Limits: Atlas does not follow the log files of programs started without the debugger; programs started with the debugger use the parameters of the launch profile, but working folder and environment from the IDE's run options; only projects of the open project group

Settings: `debug.launchGroups`
### Breakpoints move with the code

Runs on its own; commands in the Atlas menu and the command palette. After `git pull`, a branch switch or a formatter, the IDE's breakpoints otherwise sit on wrong lines because they are tied to line numbers.

- Atlas remembers an anchor for each source breakpoint: routine, distance from the start of the routine, line text and neighbouring lines (the same search as for breakpoint sets).
- When a file changes from outside (reloaded, branch switch, different from when the IDE was last closed, or five or more lines at once as with a formatter or code action), Atlas moves each breakpoint to the matching line, with condition, pass count, group, actions and on/off. While you type, the IDE moves its breakpoints itself; Atlas only remembers the new anchor.
- A line in the messages names each move and “3 moved, 1 orphaned”.
- Breakpoints that cannot be matched stay where they are and go to the list “Orphaned breakpoints …” with a suggestion (same distance within the routine) and the buttons “Apply suggestion” and “Delete”. Nothing is deleted on its own.
- “Move breakpoints back to their old lines” undoes the last move.
- Anchors are stored in `%LOCALAPPDATA%\Atlas\breakpoint-anchors.json`.

Settings: `debug.breakpointAnchors`

### Breakpoint rules: dependent, hits, thread, caller

Editor context menu (Atlas › Debug › “Breakpoint rules …”, also in the margin), Atlas menu, command palette; on the line of a breakpoint. A breakpoint in a busy routine otherwise stops a hundred times before you get to the place that matters.

- “Active only after”: the breakpoint is off at the start of every debug session and is switched on as soon as the chosen other breakpoint has stopped. “until the session ends” keeps it on, “only once” switches it off again after its stop until the triggering one stops again. After the session it is on again.
- “Stop”: on every hit, exactly on hit n, from hit n on or on every n-th hit; counted per session.
- “Thread”: all, name contains (from `TThread.NameThreadForDebugging`), one thread ID or the main thread only. A stop in another thread does not count as a hit.
- “Only if on the stack”: the breakpoint stops only when a given routine is on the call stack, for example `TKundenImport.LeseZeile`. Allowed are `Unit.Class.Method`, `Class.Method`, a whole unit or class and `*` as wildcard (`Kunden.*`, `*.LeseZeile`); case does not matter. “direct caller only” checks only the frame directly below the breakpoint. While the program is stopped, the list suggests the routines of the current stack. Stops without a matching caller do not count as hits, so “exactly on hit 2” means the second call from that routine. If the stack cannot be read, Atlas rather stops. Frames without debug information sometimes have no name, and inline routines or optimised code do not show up as a frame of their own. Breakpoints with a caller carry a hook (↳) in the Atlas column of the gutter; its hint names the caller.
- The IDE condition, hit condition, thread filter and caller apply together. For hits, threads and callers the debugger stops briefly, Atlas checks and continues right away; in hot loops this costs time. After 1000 skipped stops in a session a line in the messages says so.
- If the triggering breakpoint is missing at start, the dependent one stays on as usual and a line in the messages says so.
- Rules are stored in `%LOCALAPPDATA%\Atlas\breakpoint-rules.json` and move along when “Breakpoints move with the code” moves a breakpoint.

Settings: `debug.breakpointRules`

## Debug: exceptions

<a id="window-atlasdebugexceptions"></a>
### Exception history

- Dockable window “Atlas: Exceptions” with every exception of the debug session:
  - time, class, message from the IDE's dialog
  - count of equal exceptions at the same place
  - location, thread
- Filter by class and text
- Enter jumps to the line
- Ctrl+C copies class, message and call stack
- “Ignore class from now on” continues silently on that class

Settings: `debug.exceptionHistory`

### Just my code

- After an exception in library code Atlas jumps to the first line of your own code in the call stack and marks it.
- F7 into code without source runs on until it returns.
- The exception history shows library frames faded and collapsed to “… 7 library frames”.
- Own code = project folders plus `debug.ownCodeFolders`

Settings: `debug.justMyCode`

### Exception bar instead of the dialog

- When the debugger stops on an exception, a bar at the top of the editor shows:
  - class, message, thread
  - how often it came at this place
  - the first line of your own code (“3 levels hidden”)
- Buttons:
  - Break (F8/Esc)
  - Continue (F9)
  - Ignore class
  - Ignore only here (class + unit + line per project, continued silently next time)
  - Message … (rule by message text, see below)
  - Copy message
- In Delphi 12 and 13 Atlas closes the IDE's dialog for it, otherwise the dialog stays and the bar follows.

Settings: `debug.exceptionBanner` (off until the study for #783 is positive)

### Exceptions by message text

- One class such as `EConfigError` often stands for very different errors; the message tells them apart.
- "Message …" in the exception bar and in the context menu of the exception history opens a small dialog:
  - kind: "Stop only on messages like this" (other messages of this class continue) or "Ignore messages like this"
  - pattern, prefilled from the message; numbers, addresses and quoted texts become `*`: `Key unknown: * in line *`
  - without a regular expression it is enough for the message to contain the pattern; `*` stands for any text; case does not matter
  - optionally a regular expression (an invalid one is reported right away)
  - unit: any, or only the unit of the first line of your own code
- Continued exceptions show greyed out in the history.
- Rules come before the ignore list, so they can also stop on an ignored class.
- Without a message read, no rule with a message decides: Atlas rather stops.
- "Remove rules with a message for X" in the history's context menu takes them away again.
- The rules are stored with the ignore list in `debug-ignore.json` (field `rules`).

Settings: `debug.exceptionMessageRules` (default on)

### Exception rules by class and location

- A rule names the class (optionally with descendants), optionally the location (method or unit as a pattern, e.g. `Report.Print.*` or `TCustomer.*`), optionally a pattern for the message, and the action:
  - Stop
  - Only log (greyed out in the history)
  - Continue (not in the history)
- The location is the first method of your own code on the call stack; `*` stands for any text, case does not matter.
- "Ignore only here" in the exception bar creates such a rule for the first method of your own code (without one, class + unit + line as before).
- Window "Exception rules" (context menu of the exception history or command palette, `Atlas.DebugExceptionRules`):
  - per row: on/off, class, location, message, action, origin and hits in the current debug session
  - New, Edit, On/Off, Delete, Up/Down or drag with the mouse; the first matching rule wins
  - personal rules come before those of the project; both can be changed here, sorting works within their own group
  - in the dialog "Exception rule", "Applies to" chooses between "only me" and "everyone in the project (.atlas)"; "Apply" writes changed project rules to `.atlas` (comments and other entries stay, one rule per line), "Open project file" shows the file
- Personal rules are stored in `debug-ignore.json` (field `rules`), project rules in `.atlas` under `exceptionRules` and are checked in:

```json
"exceptionRules": [{"class": "EConvertError", "location": "Report.Print.*", "action": "continue"}]
```

  Fields: `class`, `location`, `message`, `regex`, `messageMatch` (`matches`/`notMatches`), `action` (`stop`/`log`/`continue`), `enabled`, `descendants`.
- With "including descendants" the rule also matches derived classes (`EDatabaseError` catches `EFDDBEngineException`). Atlas asks the server's type hierarchy for the ancestors once per class and session when the debugger stops; if the class is unknown there, only the exact name counts.

Settings: `debug.exceptionRules` (default on); rules with a message also need `debug.exceptionMessageRules`

### Known errors from the issue tracker (#2460)

- When the debugger stops at an exception, the issue tracker module looks for matching issues in the background: class and topmost own method, class and words of the message, method only (numbers, addresses, paths and quoted text do not count).
- The exception bar shows up to four hits with state and assignee, resolved ones as “occurred again?”, plus “Open issue”, “Add as comment” (exception, own call stack, location, branch) or “Reopen …” and “New issue …” (prefilled bug issue with the whole stack, `issues.create.fromCrash`).
- The result is kept per signature for the session; the debugger never waits for the tracker. Without the issue tracker module the bar stays as before.

Setting: `issues.debugKnownErrors` (default on)

### Access violation explained

- When the debugger stops on an access violation in your own code, Atlas splits the statements of the line into access chains (`Order.Customer.Address.City`, `List[I].Name`, `Self.FData^`) and evaluates them from the left.
- The exception bar:
  - says "`Order.Customer` is nil" with the field at the read address ("access to field `FAddress` (offset $1C)", confirmed by the debugger or estimated)
  - lists the checked links with ✓/✗
  - offers "Where is `Customer` assigned?", "Evaluate expression" and "Copy explanation"
- It also recognises:
  - freed objects (memory manager fill patterns such as `$80808080` and `$FEEEFEEE`)
  - an index outside a dynamic array
- Without a clear cause it says "Cause not clear".
- The culprit is underlined in the editor until you continue.
- Getters and function calls are not evaluated unless `debug.explainAccessViolation.allowCalls` is on.
- After it the bar names the module of the fault address: "your program", "vcl290.bpl (RTL/VCL)", "ntdll.dll (Windows)" or "Foreign.dll (no debug information)". If the debugger did not stop in your own code, Atlas names only the module and the last place in your code from the call stack (`debug.moduleOfAddress`).
- Without the exception bar the result goes to the messages.

Settings: `debug.explainAccessViolation`, `debug.moduleOfAddress`

## Debug: threads

### What is waiting for what?

- When a program hangs, pause it (Run > Program Pause) and choose Atlas > "What is waiting for what?".
- Atlas reads the call stacks of all threads and lists per thread its id, name (`TThread.NameThreadForDebugging`), wait point and first line of your own code in the results window, for example "Thread 7 "Worker": waiting in TThread.Synchronize, at TWorker.Execute (Unit2.pas:30)".
- The wait point is the wait routine above the first line of your own code: `TThread.WaitFor`, `TThread.Synchronize`, `TMonitor.Enter`/`Wait`, critical section, event (`TEvent.WaitFor`), `Sleep` or a handle (`WaitForSingleObject`, `WaitForMultipleObjects`); the message loop counts as "waiting for messages".
- Above them are the detected patterns:
  - The main thread waits in `TThread.WaitFor` (for example in the destructor of a thread) while a thread waits in `Synchronize` for it: a deadlock, see rule `synchronize-in-destructor`.
  - A thread waits in `Synchronize` while the main thread hangs on a lock.
  - Several threads wait for a lock at the same place.
  - All threads are waiting and none is running.
- A double click switches to the thread and jumps to its first line of your own code.
- The debugger does not tell who holds a lock (`TMonitor`, critical section); Atlas names only the waiting threads.

Settings: `debug.deadlocks`

<a id="window-atlasdebugcallstack"></a>
### Atlas call stack

- Atlas > "Atlas call stack" opens a dockable window that shows the call stack of the current thread at every stop: for each frame the routine with its parameters and `Unit.pas:line`.
- Consecutive frames from the RTL, VCL and libraries are collapsed as "▸ 7 calls in VCL", with the first and last routine as a hint; a click, Enter or double click expands them.
- Parameters carry the names from the declaration (the server reads the routine at the frame's line). Atlas evaluates them and shows visualizer texts, strings in quotes and objects with class and `Name` field, for example `ACustomer = TCustomer 'Miller'`.
- The search (Ctrl+F) finds routine, unit or value, also inside collapsed groups ("▸ 7 calls in VCL · 1 matches"); matches are bold.
- A click or Enter on a frame jumps to the line.
- "Copy" (Ctrl+C) puts the stack on the clipboard as text or as a Markdown list (`` `Unit.pas:line` ``), optionally only your own code.
- "Compare with last stop" shows the stack of the last stop at the same place next to it and marks changed frames and values with "≠". Atlas remembers at most 20 places per debug session while the window is open.
- Limits: values of deeper frames are evaluated by address (objects and pointers); simple values are already in the IDE's frame text. Frames of anonymous methods and routines without a parameter list in the implementation section get no names.

Settings: `debug.callStackWindow` (off: the IDE call stack stays as it is), `debug.callStackWindow.evaluateParams`

<a id="window-atlasdebugparallelstacks"></a>
### Parallel stacks

- Atlas > "Parallel stacks" opens a dockable window that shows the call stacks of all threads as a tree at every stop, from the thread start (root) to the top frame.
- Equal frames (same routine at the same place) appear once with the number of threads, for example "TWorker.Execute (Unit2.pas:30) · 10 threads"; the tree branches where the stacks part.
- Nodes of the current thread are bold. If all threads of a node stand in a wait routine (`TMonitor.Enter`, `WaitForSingleObject`, `Sleep` …), the node says "waiting" in the warning colour; the list of routines is configurable (`debug.parallelStacks.waitRoutines`).
- The filter "Just my code" hides frames from the RTL, VCL and libraries, "Waiting" shows only waiting threads.
- Below the tree are the threads of the selected node. Enter or a double click switches to the thread (from a list if there are several) and jumps to the line.
- From `debug.parallelStacks.maxThreads` threads (default 64) Atlas reads the stacks in portions and shows the tree in between so the IDE stays responsive.

Settings: `debug.parallelStacks`, `debug.parallelStacks.waitRoutines`, `debug.parallelStacks.maxThreads`

### Parallel watch (#866)

- Atlas > "Parallel watch" opens a dockable window that evaluates one or more expressions in all threads: one row per thread (ID, name, location of the top own frame), one column per expression. With eight workers you see at a glance which one is working on which order (`FOrder.No`).
- Add expressions with the field and "Add" (or Enter); the context menu of a column changes or removes the expression. They are stored per project.
- Atlas evaluates at every stop while the window is visible, in the thread itself with the top own frame as location; the current thread stays the same. If an expression does not apply in a thread (unknown identifier), the cell shows "–". From 32 threads Atlas evaluates only on "Evaluate".
- Threads without an own frame (idle pool, system threads) are hidden; "Show threads without own code" shows them.
- Clicking a column header sorts (numbers by value), a second click descending. "Only rows with …" in the context menu of a column filters, for example the column `Cancel` for `True`. Flagged threads (⚑, "Threads in source") come first.
- Enter or a double click switches to the thread and jumps to the line of its frame.
- Limit of the ToolsAPI: Atlas cannot choose a frame other than the one the debugger uses for the thread; it passes file and line of the own frame as the location.

Setting: `debug.parallelWatch`

<a id="window-atlasdebugleaks"></a>
### Atlas leaks

- When a program started in the debugger ends with memory leaks, Atlas reads the report: the message box of `ReportMemoryLeaksOnShutdown` (window text, no click) or the FastMM4/FastMM5 log file next to the EXE if it was written after the start. A log file with call stacks (FullDebugMode) wins.
- The dockable window "Atlas Leaks" (Atlas > "Atlas Leaks") shows the number of leaks per class. Classes that are new or grew since the last run of the same configuration are bold ("new", "+2 since the last run"); the state lives in `.atlas-local` next to the .dproj.
- Without call stacks, each class lists the places in the project that create it (`TClass.Create…`) with a rating: never freed, returned to the caller, passed as argument, field freed in the destructor, owner, freed locally, not in the program (test units). The most urgent come first.
- With call stacks, the creation sites from the report appear there, equal stacks grouped.
- String and unknown leaks usually follow from leaked objects with such fields; the window says so.
- "Mark as known" remembers a class, "Hide known" hides it. Enter or a double click jumps to the place.

Settings: `debug.leakReport`, `debug.leakReport.compare`, `debug.leakReport.window`

### Who frees this?

- Every line with `T.Create(…)` ends with a mark that answers it: green "freed in Destroy, line 48", "freed in finally, line 30", "owner Self", "owned by FList" (list with OwnsObjects) or "reference counted"; yellow "freed in Clear, line 70" (another method), "returned to the caller", "passed to Registry.Add" or "unclear"; red "never freed".
- Red appears only where one of the leak rules (`field-not-freed`, `create-without-assignment`, `local-object-not-freed`, `created-result-not-freed`) reports with the settings of the file, so mark and problem never disagree. With the rule off, the same place reads "unclear".
- When the object goes to a routine in another unit, Atlas reads from the symbol index what that routine does with it, also across several calls: "freed in Weg" (frees it, through a detour "freed in Weiter › Weg"), "taken over by THolder.Create" (keeps it in a field) or "only lent to StrBreakApart" (only fills or reads it; the caller still has to free it). Virtual methods, method pointers and routines without source stay "passed".
- Lists also carry "owns its elements" (`TObjectList` with OwnsObjects) or "elements owned by FList" when a second list of the same class owns the elements.
- A click on the mark jumps to the releasing line; the tooltip explains how Atlas reached the rating, for red with the message of the rule.
- The marks come from the server (`atlas.server.ownership`) and are fetched again together with the normal check of the file; only visible lines are drawn. Hide per line or per file with a right-click on the mark.

Settings: `editor.ownershipHints` (off by default, module Rule checks), `editor.ownershipHints.onlyProblems` (yellow and red marks only)

### Threads in source

- At a stop the gutter shows a mark with the count at every line where another thread stands with its topmost own frame; with eight waiting workers at the same line that is “8”. The IDE shows the current thread as before.
- The tooltip lists id, name and wait point per thread (“⚑ 4120 “Worker” · waiting in TEvent.WaitFor”); the links below switch to the thread and jump to its line.
- Right-click the gutter, then Atlas > Debugging > “Flag thread”: flagged threads carry ⚑ and come first in tooltips, pick lists and the parallel stacks (context menu “Flag thread”). The flag lasts for the session and follows the thread id. With several threads at the line you pick from a list; with none the current thread counts.
- Experimental (`debug.threadFreeze`, default off): “Freeze thread”, “Thaw thread” and “Thaw all threads”. A frozen thread does not run when you continue; its mark is gray and the Atlas status bar shows “2 threads frozen” (click thaws all). Atlas holds the thread with `SuspendThread`, which only works for programs on this computer. At the end of the session and when switched off Atlas thaws all threads.

Settings: `debug.threadsInSource`, `debug.threadFreeze`

### Origin of queued methods *(experimental)*

- When the program stops in an anonymous method started with `TThread.Queue`, `TThread.Synchronize`, `TThread.ForceQueue`, `TTask.Run`, `TTask.Create` or `TParallel.For`, the IDE call stack only shows `CheckSynchronize` or the thread pool. Atlas then shows “Queued with TThread.Queue from thread 4120” in the [Atlas call stack](#atlas-call-stack) window right below the frame of the anonymous method, followed by the call stack of the place that queued it in italics, with search, copy and double click to jump to the line; library frames are grouped as there. Frames below the last own frame (message loop, thread start) are left out, parameters of the origin are not evaluated, and the comparison with the last stop ignores the origin. If the window is not open, Atlas shows the origin in the results window (library frames collapsed to “5 library frames”).
- Atlas records it with a breakpoint that continues at once, not with a [logpoint](#debug-logpoints): logpoints only write text to the event log and give no call stack.
- For this Atlas sets a breakpoint of group Atlas.Herkunft on every call site in the project when the session starts. When the program stops there, Atlas records thread and stack and continues at once. A breakpoint of your own on the same line stays and stops as usual.
- Matching follows the order: a stop in the method of a call site gets the oldest open call of that site. Atlas keeps the last `debug.asyncOrigin.maxPerSite` per call site (default 20).
- Only calls with the class name (`TThread.Queue(…)`) count, a plain `Synchronize(…)` inside a thread method does not.
- Stopping at every call site slows the program down; the Atlas status bar shows “Origin: 12 call sites” in yellow while the breakpoints are set.

Settings: `debug.asyncOrigin`, `debug.asyncOrigin.maxPerSite`

## Report long builds (#535)

If a build of the user takes longer than `build.notifyAfterSeconds` seconds (default 20, 0 switches off) and the IDE is not in the foreground at the end, its taskbar button flashes until you return and Windows shows a notification with the result, duration and the number of errors, warnings and hints. A click brings the IDE to the front and jumps to the first error message. Atlas background checks never report. The “Build finished” entry in the notification center (`notifications.enabled`) stays as it is; the notification outside the IDE needs the center.

Switch: `build.notifyAfterSeconds`.

## Check compile order of the project group (#557)

Before every group build (Make and Build) and on command (command "Atlas: Check project group …"), Atlas checks that each package a project of the group needs is built before it or listed as a dependency in the `.groupproj`. The server (`atlas.server.groupOrder`) finds the problem (wrong order, cycle with its path) in the saved group; it appears as a line in the Atlas group of the Messages view. The command offers, for each wrong order, to enter the dependency in the `.groupproj`; the file is written only after "Yes". Without a finding the check before the build stays silent.

Switch: `build.checkGroupOrder`.

## Check output folders of the project group (#562)

If two projects of the group write their `.dcu` to the same folder but with different conditional symbols, a different platform or different code-affecting switches (`DCC_Optimize`, `DCC_RangeChecking`, `DCC_IntegerOverflowCheck`, `DCC_GenerateStackFrames`, `DCC_AssertionsAtRuntime`, `DCC_DebugInformation`), they overwrite each other's units and errors appear at random. The compile order check (before every group build and with the command “Atlas: Check project group …”) compares all projects, configurations and platforms of the group: `DCC_DcuOutput` after `$(Platform)` and `$(Config)` are resolved, and the output files (`DCC_ExeOutput`, `DCC_BplOutput`, `DCC_DcpOutput`). The line in the Atlas group of the Messages view names both projects with configuration and platform, the shared folder and the difference, e.g. “Tests additionally defines TESTING”, and suggests separate folders with `$(MSBuildProjectName)` in the path. There is one line per project pair and folder. The server finds the problems (`atlas.server.groupOrder` with `"outputDirs": true`); unreadable projects are skipped.

Switch: `build.checkOutputDirs`.

## Rebuild cleanly when the IDE's Make is not enough (#569)

The IDE's Make only recompiles units whose source is newer than the `.dcu`. In several situations that is not enough: after a branch switch, merge, pull, `svn update`/`svn switch`, stash, reset or a copy from a backup (many files at once, also with an older timestamp than the `.dcu`), after changed conditional symbols or switches in the project options, changed include files, search paths or output folders, and after a Delphi update (another compiler version). The build then reports misleading errors (F2051, F2063, internal errors) or produces a program with old code.

With every successful build Atlas stores a fingerprint per project, configuration and platform in the cache (`%LOCALAPPDATA%\Atlas\Fingerprint`): the content (SHA-256) of all units and include files the project reaches, the conditional symbols, the code-affecting switches (`DCC_Optimize`, `DCC_RangeChecking`, `DCC_IntegerOverflowCheck`, `DCC_GenerateStackFrames`, `DCC_AssertionsAtRuntime`, `DCC_DebugInformation`, `DCC_Alignment`, `DCC_MinimumEnumSize`, `DCC_WriteableConstants`, `DCC_ImportedDataReferences`), the namespaces, the search paths, the DCU output folder and the compiler version. The comparison is based on content, not timestamps; it works with Git, SVN and without version control. The server (`atlas.server.buildFingerprint`) keeps the hashes per timestamp and size, so a comparison only reads the files that changed, and it never waits for the uses graph to be built.

What to recompile follows from that: if a symbol, a switch, a search path, the output folder or the compiler changed, the whole project (the `.dcu` files in the output folders of the project that have source code: the server names all units with source on the search paths in the field `sourceUnits`; `.dcu` without source, such as components shipped only as DCU, stay. If an older server does not send the list, Atlas deletes nothing and says so); otherwise the changed units, the units that include a changed include file, and all units that depend on them (uses graph). Atlas only deletes `.dcu` files; the IDE's Make does the rebuild.

Setting `build.autoRebuild`: `ask` (default) cancels the build, names the reason in the Messages view and asks once (“A lot has changed since the last successful build: … Rebuild the whole project now? Atlas will delete N .dcu in <folder>.”); after “Yes” Atlas deletes the `.dcu` files and starts a build, after “No” the next build runs as usual and Atlas does not ask again for the same finding. `always` deletes without asking before the compile and says so in the Messages view. `never` does not step in. Only builds of the user count, not the background check and not orders of others (MCP).

The finding is created in the background: Atlas asks the server every 5 s for the active project and before every build; if it is not there yet at build time (the first build within a few seconds after an external change), Atlas steps in with the next build. Without a stored fingerprint (first build after the introduction, another machine) Atlas never steps in; the first successful build creates it. Library units outside the project (search paths) do not count; only a changed compiler version catches their change.

Switch: `build.autoRebuild`.

## Build only the affected projects of the group (#565)

"Update all" runs through every project of the group, even when only one unit of one project changed. The command "Atlas: Build affected projects of the group …" (Atlas menu) builds only what has to be built: projects with a unit or include file changed since their last successful build (fingerprint from #569), with changed options or without a stored state ("never built"), and every project that uses an affected package (`requires`, `DCCReference` to the `.dcp`, runtime package in `DCC_UsePackage` or a dependency in the `.groupproj`), over several levels.

The server (`atlas.server.groupAffected`) reads the `.groupproj` and its packages, asks the fingerprint of every project (configuration and platform as the IDE has set them) and returns the affected projects in build order: a package comes before the projects that use it, otherwise the order of the group applies. Atlas shows the list with the reason per project ("`Core.Utils` changed", "depends on `Core`"); single projects can be unchecked. Then Atlas builds the chosen ones in that order (Make) through the compile services of the IDE; the result appears as in any group build. If nothing is affected, "Nothing to do" appears in the Messages view and no build starts.

Limits: The fingerprint is only created while `build.autoRebuild` is not `never` (the part that stores it after every successful build does not run then); without a state a project counts as "never built". If the index of a project is not ready yet, it is not judged and named in the Messages view; the command never waits. Library units outside the projects are not covered. There is no switch of its own; the command is an on-demand command.
## What broke the build? (#555)

After a failed build it is often unclear which change is to blame. After every successful build that you started yourself (Make or Build, no background check and no build requested by an assistant) Atlas remembers the state of the project's sources: only the units that belong to the project, and only contents that changed (a content is stored once in the cache, under `Snapshots` in the Atlas cache, one folder per project, configuration and platform). The last `build.snapshots` states are kept (default 5, 0 = off); the states survive closing the project.

When a build fails, the Atlas group of the Messages view gets a line "Changed since the last successful build (n): …"; files with errors come first and carry the note "error". The command "Atlas: What broke the build? …" (Atlas menu) shows the same files as a list (changed, new, removed; those with errors on top). Double-click or "Compare" opens the difference between the file and its state at the last successful build; the file is compared as the editor buffer, not as the disk file.

The server (`atlas.server.buildSnapshots`, modes `store`, `changes`, `file`) uses the fingerprint of #569 (same set of files, same checksums) and never waits for the index: if it is not ready yet nothing is stored and nothing is reported; the command says so.

Limits: The contents are stored uncompressed in the cache. The comparison uses Atlas' own diff view, not the one of the IDE. Hints about changes that are already committed from the version control (#571) do not exist yet.

Switch: `build.snapshots` (number, 0 to 50).

## Keep an eye on the build duration (#570)

If a build takes noticeably long, Atlas says so: every build records its duration in the build history (#518, the last 20 per project, in memory only). If a successful build takes more than `build.slowBuildPercent` percent (default 200, i.e. twice) of the median of the last 20 comparable builds, the Atlas group of the Messages view gets a line: "The build of … took …, the median of the last n comparable builds is … (250 %). Since the last build: 12 unit(s) changed (…)". Comparable builds are successful builds of the same project, the same configuration and platform and the same kind (Make against Make, Build against Build): a full build after several Make runs therefore raises no hint. With fewer than five comparison values there is no verdict.

The cause comes from the comparison with the last stored state (#555): changed, new and removed units, a rebuild by Atlas (#569) or "no source change; check options, packages, search paths or the environment". Atlas does not detect changes of options and packages by itself.

The "Compiler messages" window shows a bar chart of the durations to the right of the history (oldest build on the left, a line at the median; the tooltip names the value).

Switch: `build.slowBuildPercent` (percent, 0 = off, up to 1000).

## Find outdated and foreign DCUs (#552)

F2051 ("unit was compiled with a different version") and puzzling F2063 often come from old or duplicate `.dcu` files in the search path. After a failed compile with F2051, F2063 or F2084 and on command ("Atlas: Check DCUs …"), the server (`atlas.server.dcuCheck`) looks at the output folder of the project, its search path and the library paths of the IDE:

- **Duplicate:** the same unit as `.dcu` in several folders. The copy in the output folder stays, otherwise the one under the RAD Studio folder, otherwise the newest; the others are offered.
- **Outdated:** a `.dcu` outside the output folder is older than the `.pas` of the same unit (a two-second tolerance covers FAT).
- **Foreign version:** the first four bytes of the `.dcu` differ from those of the `.dcu` files under the RAD Studio folder, i.e. from the installed Delphi version. The check only runs if at least three `.dcu` files there agree on this header; otherwise the Messages view says that the origin was not checked.

Each finding is a line in the Atlas group of the Messages view with the files and their dates. After a compile error that is all Atlas does. The command asks whether to move the offered `.dcu` to the recycle bin and rebuilds the project (Make). Files under the RAD Studio installation folder are never offered; the recycle step also refuses everything that is not a `.dcu`.

Switch: `build.checkDcus` (the command works either way).
