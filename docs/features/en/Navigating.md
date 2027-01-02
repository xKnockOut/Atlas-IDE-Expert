# Navigating

Back to the [README](../../../README.md)

## Jumping

- **Go to** definition (Ctrl+click), implementation and type definition
- Switch between declaration and implementation (Ctrl+Shift+↑/↓)
- **Jump to the counterpart** (begin ⇄ end, try → finally → end, `{$IFDEF}` → `{$ENDIF}`)
- **Peek definition** (Alt+F12) below the line without switching files
- **Counterpart beside the editor** (#2564): a bar to the right of the editor (or below it, `editor.counterpartView.position`, width or height in percent with `editor.counterpartView.width`) shows the counterpart of the method at the cursor: the body when the cursor is in the declaration, the declaration with its XMLDoc and attributes when it is in the body. When the cursor moves to another method, the bar follows after a short pause; typing does not close it. Overloads are matched correctly, methods without a body (abstract, interface, external) and routines that exist only in the implementation section show a hint, and outside a method the last content stays greyed out. It looks like Peek definition (line numbers, syntax colours, editor font and zoom), the mouse wheel scrolls and a double-click jumps there. Switch it on and off per editor window from the command palette, View › Atlas or a key of your own (`keys.counterpartView`); the pairing comes from the outline, so moving the cursor never asks the server. Read only.
- **Navigation history** across files; the mouse back and forward buttons step through it like Alt+←/Alt+→ in the code editor and the form designer, and over the issue preview through its own history (`navigation.mouseButtons`)

## Bars above and below the editor

### Breadcrumb bar

- Above the editor with jump menus for unit, class, method and their children
- Inside the declaration of a class, record or helper, the visibility section at the cursor (`strict private`, `private`, `protected`, `public`, `published`) as a part of its own; its menu jumps to the other sections, and before the first keyword the implicit visibility appears in italics (`editor.breadcrumbsVisibility`)
- In the menu of the visibility part, each section shows its mark and member count (“− private · 7 members · line 27”, `editor.breadcrumbsSectionCounts`), “New line at the end of private” (an empty, indented line after the last member with the cursor in it; comments at the end of the section stay below, Ctrl+Z takes it back; `editor.breadcrumbsSectionAppend`) and, for missing sections, “Create section: protected” at its place in the usual order (`editor.breadcrumbsSectionCreate`); “New line at the end of the section” is also in the command palette and on a freely assignable key (`keys.sectionAppend`, section at the cursor)
- Right-click, the menu key or Shift+F10 on a part opens a context menu: “Copy name” (`TKunde.Laden`), “Copy with unit” (`uKunden.TKunde.Laden`), for routines “Copy with signature” (header with parameters), “Copy bar path”, “Find references” (results window), “Rename …” (like “Rename symbol”) and, for component fields and event handlers, “Show component in designer”; on the unit part “Copy unit name” and “Copy file path”. Can be switched off with `editor.breadcrumbsContextMenu`.
- If a routine has overloads in the same type or unit, its part shows a counter in source order, such as “Load (2/3)”. Clicking the counter (or Shift+↓ with focus) opens “Overloads of Load” with all overloads, their parameters and line; Enter jumps to the implementation, Shift+Enter to the declaration. The sibling menu also shows overloads with parameters, long lists shortened with “…”; the hint over the row shows the full list. Can be switched off with `editor.breadcrumbsOverloads`.
- If a method implements interface methods, its part shows the mark `[ICustomer]` on the far right, `[ICustomer +1]` for several. The hint names unit and line for each interface method (“Implements ICustomer.Save (CustomerApi.pas, line 31)”); clicking the mark (or Alt+↓ with focus) opens “Implements”, and Enter jumps to the declaration in the interface, also in other units. Method resolution clauses (`procedure ICustomer.Save = Store;`) and inherited interfaces count; interfaces of an ancestor class only with `override`. The data comes with the outline after a typing pause, never on caret movement. Can be switched off with `editor.breadcrumbsInterfaces`.
- Resting the mouse on a method or type part for the tooltip delay shows a card with the header and metrics: lines, cyclomatic complexity, nesting depth and parameters for methods, lines, members and inheritance depth for types. Values above the limit from `atlas.json` are yellow with the limit (“86 (limit 60)”); Ctrl+I with focus shows the same card. Without metrics yet, only the header and “Metrics not available yet” appear (`editor.breadcrumbsMetrics`).
- Behind it, the block at the cursor (`const`, `type`, `class var`); its menu jumps to the blocks of the section, and an explicit `var` ends the block (`editor.breadcrumbsMemberBlocks`)
- Inside a method body, the visibility mark of its declaration in front of the method part (`−` private, `#` protected, `+` public, `◆` published); the hint names the exact visibility and the line of the declaration, such as “strict private · declared in line 42” (`editor.breadcrumbsVisibilityMark`)
- At unit level, the section and the declaration block at the cursor (`type`, `const`, `var`, `resourcestring`, `threadvar`, `label`, `exports`), such as `uKunden › interface › resourcestring › sKundeFehlt`; the block menu lists all blocks of the unit with section and line, and local blocks inside routines do not count (`editor.breadcrumbsDeclarationBlocks`)
- At the end, the conditional branch around the cursor (`{$IFDEF MSWINDOWS}`, in the other branch `{$ELSE MSWINDOWS}`, `{$ELSEIF …}`), one part per level for nested blocks, outermost first; the menu jumps to IF, ELSE and ENDIF of the block. The bar does not decide whether the branch is active (`editor.breadcrumbsConditionals`)
- Behind the unit or section, the innermost `{$REGION}` around the cursor, such as `uKunden › Database access › TKunde › Save`; its menu lists all regions of the unit with their line, nested ones indented, and a region without a name is called “Region (l. n)” (`editor.breadcrumbsRegions`)
- Optionally, inside a method body, `try`, `except`, `finally` and the case branch (`case Kind of › akCompany`), at most the innermost three; the menu jumps to the parts of the try block or to all branches of the case (`editor.breadcrumbsStatements`, off by default)
- When the bar gets too narrow, these frames go first, then the other additional parts, and only then parts at the front

### Editor toolbar

- Icons:
  - jump to the interface or implementation section (and back with "↩ 214")
  - “Go to uses clause” switches from one uses clause to the other (interface ↔ implementation); without the other clause it jumps to the `implementation` or `interface` keyword, and the next click returns. The tooltip names the target, and the return jump goes to the line before the first click
  - find method, also local procedures and functions inside methods (listed as “TFoo.Bar › Local” right after their method)
  - navigation history
  - any palette command
- Overflow menu, customizable
- Can also sit inside the breadcrumb row

### Designer bar

Above the form designer instead of breadcrumbs and editor toolbar:

- a “Find components” window (Alt+^, large with filters and preview or small like Ctrl+P)
- show and hide non-visual components via the IDE's Ctrl+H
- select parent
- tab order as badges on the controls
- select similar: same class (also with descendants), same parent, children, same property value or handler, invert selection; with hit counts, Shift adds to the selection
- experimental: renumber the tab order by clicking and align controls

### Atlas status bar

At the bottom of each editor window (state colours tuned separately for light and dark themes):

- server status
- findings of this unit per kind
  - click jumps to the next one
  - double-click opens "Atlas Findings" for the unit
- live check ("live · checked 2 s ago", during the project check "· project 45 %", then briefly "project done")
- the method at the cursor with lines and CC (warning colour above the metric limit)
- each element can be switched off
- the Atlas field leaves the IDE status line while the bar shows the status

<a id="window-atlassearchreplace"></a>
## Finding

- <a id="window-atlasoutline"></a>**Outline** as a dockable window with filter; local procedures and functions appear below their method
  - Methods without a body appear in italics with “not implemented”. Context menu “Create body”, or on the type “Create all missing bodies (n)”; below the list the button “Create all missing (n)” for the type at the cursor (#2577). Class completion creates the bodies (ordered by `editor.methodPlacement`, one undo step), then the cursor sits in the first new body. Abstract methods and interfaces get no mark.
  - Button “Order”: source order, alphabetical, or “Calls” (#2580, `outline.sort`). “Calls” shows the entry points of each class at the top (public and published methods, `override`, and methods nobody in the class calls), with the methods of the same class they call indented below in order of first call. A method called more than once stands under its first caller; elsewhere only “↗ Name (above)” appears, and clicking it selects the entry. Recursion ends the same way. Fields, properties and constants are listed at the bottom under “Data”. Calls via `inherited`, other objects, `with`, method pointers and anonymous methods do not count; targets are only methods with a body in the unit.
  - “Show inherited” in the “Kind” menu (#2581, `outline.inherited`, off by default): below each class and interface, after its own members, come the groups “inherited from TBase” up to `TObject` with the methods, properties and fields visible from here (never strict private, private only from the same unit). Abstract methods that nothing overrides up to here stand in red at the top of the block (“abstract, not overridden”); the context menu “Override” puts the declaration with `override` before the type’s `end` and creates the body. Overridden ones are struck through (same name and parameter types). Ancestors from the RTL, VCL and other libraries start collapsed. Clicking opens the declaration in the ancestor, even in a unit that is not open. If the server cannot find an ancestor (no index or library path), “Ancestor TFoo not found” appears there. The server is asked only with the switch on and when the file or its types change.
  - Multiple selection (#2578): Ctrl+click, Shift+click and Shift+↑/↓ select several fields, methods and properties of the same class without jumping; a click in another class starts a new selection. The context menu then shows “n members selected” and the refactorings the server offers for the members: “Move to ancestor …”, “Move to descendants …”, “Extract interface …”, “Extract superclass …” and “Safe delete …”. The dialogs open with exactly the selected members checked; “Safe delete” checks all of them in one pass. Disabled refactorings (`refactoring.moveMember` and so on) are missing. Filtering, collapsing or a new outline state start over with a single selection.
  - Reordering (#2373, `outline.dragMembers`): a field, method or property of a class can be dragged in the list; a line shows the insertion point (upper half of a row: before, lower half: after) and a hint says what happens (“Move Load after Save · body follows”). Ctrl+Alt+↑/↓ moves the selected entry before or after its neighbour the same way, Esc cancels a drag. The declaration moves with the comments directly above it, the body follows according to `editor.methodPlacement` like ordering the class, but only for this member; bodies in regions or `{$IF…}` branches stay. Ctrl on release moves the declaration only. If the target is in another visibility section, that visibility applies, after a preview like renaming. Dropping on a member of an ancestor or descendant in the same unit opens “Move member” with the member checked; Atlas rejects other targets with a reason. One undo step per action. With search text or any order other than source order, dragging is locked.
  - Changed members (#2576, `outline.changeMarks`): every entry that is new or changed compared with the base of the change marks gets a dot in the colour of the mark in the gutter, and members also say “new” or “modified”. Declaration and body count together: a member is “new” only if all of its lines are new. A type carries the dot if the type itself, one of its members or one of their bodies has changed. Where lines are missing in a type, even right next to a changed one, “⋯ Lines deleted (n)” stands after its members; deleted bodies in the implementation section get no hint. The basis is the line comparison: a new member right next to a changed one may therefore also say “modified”, and a declaration joined into a single line counts as deleted lines. Comments and attributes above a member count for the type. “Only changed” in the “Kind” menu hides everything else, also together with search text, visibility and kind; the choice survives switching files and is not saved. Without a repository or with change marks switched off (`editor.gitGutter`), dots and filter are missing and the list shows everything. The IDE’s Structure view shows no dots.
  - IDE Structure view (#2655, `outline.structureView`, default “When empty”): the outline also appears in the IDE’s “Structure” window, with the units of the uses clauses, types with their members, routines and `{$REGION}` blocks (collapsed; a region takes the entries that start inside it). Behind each routine is the number of its findings in declaration and body (`▲2`, hint “Atlas findings: 2”; `outline.structureView.findings`, only with the checks module). A click jumps to the place, the selection follows the caret. “When empty” takes over only when the IDE’s structure for a Pascal unit stays empty for two seconds (DelphiLSP off or failing) and hands it back as soon as the IDE delivers after all; “Replace” always shows the Atlas outline for Pascal units; “Off” leaves the Structure view alone. Forms in the designer keep the IDE’s component structure. When Atlas is unloaded, the IDE’s content comes back. Filter, order and editing stay in the Outline window.
- **Quick open** of files and symbols (Ctrl+P) across project, project group and search path
- Project-wide **symbol search**, also for local procedures and functions of the project units
- **Search by signature** (#2610): `fn(string, string): TArray<string>` finds routines and methods by parameter and result types instead of names; `*` stands for any type, `...` for any number of further parameters, without `: type` procedures count too. Types match exactly, via alias (`TFileName` = `string`), type parameter, `array of T` = `TArray<T>` or ancestor (`TFileStream` fits a `TStream` parameter); untyped parameters only match `*`. Exact hits first, then the same parameter count before default values, project before library. Via MCP `find_symbol` (`signature`, `order: "any"`), in code queries (`routines where signature matches 'fn(TStream, ...): Boolean'`) and with `fn(` in the symbol search `workspace/symbol` and in quick open (Ctrl+P, can be turned off with `quickOpen.signatureSearch`)
- **Search by value** (#2607): find a number or color in every notation, e.g. `$00F0F0F0` also as `$F0F0F0`, `15790320`, `RGB(240, 240, 240)` and via a constant `cPanel = $00F0F0F0`. The input may be decimal, `$hex`, `0x…`, `%binary`, `&octal`, with separators (`1_000_000`), a char (`#13`), `RGB(r, g, b)`, a named color (`clRed`), a project constant or a constant expression (`10 * 60 * 1000`). It finds numbers and chars with the same value, constant expressions that give the value as a whole (`10 * cMinute` with `cMinute` from another unit), constants with this value, `RGB(…)` and named colors; system colors (`clBtnFace`) only on request because their value depends on the machine. Comments and strings do not count, `X - 5` is no `-5`, numbers equal as 32-bit values count as equal (`$FFFFFFFB` = `-5`). A constant with different values in several units does not count. Via MCP `find_value` (`value`, `systemColors`, `unit`)
- **Output to source** (#2613): trace a line as a program wrote it back to the source patterns that can have produced it. Patterns are string literals and concatenations (`'Run ' + mName + ' finished'`, the variable part becomes a gap), format patterns of `Format`, `CreateFmt` and the like with `%d` (integer), `%n`/`%f`/`%.2f` (number with separators of both languages), `%x`, `%s` and index (`%1:s`), resourcestrings and text tables (`(De: …; En: …)`, then with the text of the other language). Patterns with fewer than 6 fixed characters are left out. Matches are ordered by covered length of the line, then fixed characters; leading parts such as file:line or a rule ID do not get in the way. Per match the inserted values (`%d = 600`). The patterns of the project units are kept and only re-read for changed units. Via MCP `find_output_source` (`text`, `unit`, `limit`, `outputRoutines`); with `outputRoutines` (#4002) only output sites, i.e. patterns passed to `OutputDebugString` or an own output routine such as `TLogger.Warn`, with call and routine, equal text first (basis for the jump from the event log); on a sample of 142 real Atlas messages the right pattern came first for about 93 %
- **Unit search** (Ctrl+F12) in its own window with preview, groups, filters and "add to uses"; with an empty search field the group "Recent" on top lists recently used units (same history as Quick Open, Del removes an entry, `unitSearch.recent`, #2288), and while typing they win ties
- **TODO overview** of the project from `// TODO`, `// FIXME` and the IDE's to-do format

### Search bar

Below the editor (Ctrl+F):

- **replace** (Ctrl+H, "Replace all" as one undo step)
- **regular expressions** with a "before → after" preview
  - snippets for Delphi in the menu at ".*" (arrow, right-click or Alt+↓): string literal, identifier, type cast, conditional directive, method header, comments and more, `$1`/`$0` for the replace field, your own in `search.regexSnippets` (#2293)
- **preserve case** when replacing (switch "AB", `search.preserveCase`, #2285): `PAINTER` becomes `RENDERER`, `Painter` becomes `Renderer`, per part with `-` or `_`
- **select all matches** (button "Select all", Alt+Enter in the search bar, `keys.searchSelectAll`, palette "Atlas Search: select all matches", `search.selectAll`, #2284): every match in the scope Unit, Method or Selection becomes a multi-caret with its selection, the bar closes and typing changes all places in one undo step; Esc ends. At most 500 matches; across files use "Replace all". Needs multiple carets (`editor.multiCursor`, experimental). In the editor Alt+Enter stays with code actions.
- **search for values** (switch "Value", `search.value`, #2607): the input is a value instead of text, such as `$F0F0F0`, `15790320`, `RGB(240, 240, 240)`, `clRed`, a constant or `10 * 60 * 1000`. Matches are all notations of this value, including constants with this value from other units; the result list names the value in its title and the notation per line ("hex", "rgb", "constant cPanel"). The server recognizes and compares (`atlas.server.findValue`), comments and strings do not count. System colors such as `clBtnFace` only with `search.valueSystemColors`. Without a value the bar shows the reason; match case, whole word, identifier and regex are off meanwhile.
- **search the version control history** (scopes "History: unit" and "History: project", `search.history.vcs`, #2289): Enter lists in the tab "Atlas Search" the commits that added or removed the search text, newest first, with date, author and `+n / −m`; "project" means the whole repository and names the files of each commit. A double click opens the difference at the place, the button "Last removed" that of the newest commit that took the text out. The list grows while the server searches; after a minute or 200 commits the search pauses, Enter continues it. The button "In Messages" starts a finished search again, for example after a commit of your own. If another search or scope ends the run, the list says "Paused"; when you switch to another file, "History: project" keeps running. "Unit" follows the file across renames. Match case, whole word, identifier and regex apply as usual; regex searches line by line and rejects what git does not know (lookaround, named groups, `\p`, `\x`, switches such as `(?i)`). Umlauts in the search text are found in both UTF-8 and ANSI units; git runs twice per section for this, so the search takes about twice as long. The same applies to regular expressions that can match umlauts without naming one (`Gr.ße`, `[^;]`, `\w`). If there are no matches or ANSI units could not be searched, a hint suggests a part of the text without umlauts. `?` after the counts (`+1? / −0?`): the server could not count all occurrences (very large commit, binary file). Needs Git and `search.resultsInMessages`.
- search and replace **history** (arrow up/down, kept across restarts)
- scopes: method, unit, selection, **open files, project and project group**
  - searched in the background, unsaved buffers first
  - replacing checked matches across files
  - matches in form files (#2291, `search.formHitsInDesigner`): the line names component and property (`Kunden.dfm(17): grdDaten · Columns[1].FieldName = 'Kunde'`), also in frames, nested panels, collections and multi-line values. A double click opens the form in the designer and selects the component, the property is named in the message line; Shift+double-click opens the text. Without the Designer module it stays text.

### Search by meaning

In the command palette with a leading **"?"** (`search.meaning`, #2294): the input is a question or a few keywords, such as "?where is the discount calculated". Enter shows the best matching routines and types (up to 20) in the results window, grouped by file, with the reason ("name: discount ≈ rebate", "doc: price reduction"); a double click or Enter jumps to the declaration. The Atlas server searches without AI over names (split at CamelCase), XML doc, comments and strings, with German and English word stems and a synonym list; your own synonyms go in `navigation.meaningSynonyms`. The first question reads all project units, later ones only changed units. The MCP tool `search_meaning` offers the same search.

### Find source of output

Command **"Atlas Search: find source of output …"** in the command palette (`search.output`, #2613): paste output as a program wrote it into the dialog, such as a log line, an error message or several lines from a report; Ctrl+Enter searches. For each line the Atlas server looks for the patterns that can have produced it: format patterns with `%d`, `%s`, `%n`, `%.2f`, `%x` and index (`%1:s`), string literals and concatenations, resourcestrings and text tables (`De`/`En`). The results window shows the matching patterns per line (up to 5, best first) with place, inserted values ("%d = 600") and the text in the other language; a double click or Enter jumps to the pattern. An English report thus leads to the same entry as a German one. The first search reads all project units, later ones only changed units. The MCP tool `find_output_source` offers the same search.

## Results, impact and data flow

<a id="window-atlasresults"></a>
### Results window "Atlas Results"

- For references (including forms), implementations, callers, calls and inheritance
- Usages split into "Sure" and "Inferred · check before renaming" with a reason (interface, override, ambiguous overload, inactive branch)
- Usages with the **access kind** (#2994) after the line number: read, write (also `Inc`, loop variable), call, address (`@X`, passing to `var`/`out`), type; the switches "Read", "Write" and "Calls" with counts hide kinds, addresses count as writes, type references and unclear places always stay visible (`references.access`)
- A "Sure only" filter

### Show impact

Editor context menu, *Atlas › Search*, command palette. What is affected if the symbol at the cursor changes?

- Direct and indirect callers and references
- Overrides, the overridden base method
- Interface method and implementations
- Event handlers and components in forms
- As a tree by cause with a depth of 1 to 5
- Plus the affected DUnitX tests and "Run affected tests"
- Runs in the background, reports reached limits (depth, count, time)

Settings: `navigation.impact`, `navigation.impactDepth`

### Data flow

"Where does the value come from?" and "Where does the value go?" show a tree in the results window:

- assignments
- var/out arguments
- callers' arguments for a parameter
- `Result` and `Exit(…)` of a function
- property setters and getters
- each with file, line and source line

Details:

- Equal places are grouped ("3 assignments")
- Deeper levels load when expanded up to `navigation.dataFlow.maxDepth`
- Cycles, constants and code outside the project end the path
- Unsafe edges (pointers, `absolute`, `Move`, `FillChar`, `@`) are marked
- Enter or double-click jumps
- Filters "Project code only" and "Hide tests"

Settings: `navigation.dataFlow`

## Project tasks

From `atlas.json` (`tasks`):

- run scripts such as `pwsh Tools/Check-Delphi12.ps1` from the command palette, the Atlas menu, a key per task, the status field or a welcome page quick action
- output in the "Atlas tasks" tab with a green or red header
- matches (dcc, pwsh, msbuild, generic or your own regex) as findings in the problem list and the editor
- optionally before every build (`warn` or `block`)
- **Three sources** (#2297): the `atlas.json` beside the `.dproj`, the `atlas.json` beside the `.groupproj` of the open project group and the global `settings.json`. A task in the group's file is available to every project of the group (palette, menu, keys, "Run all checks", `tasks.beforeBuild`), for example a check in the root of a repository whose projects live in their own folders. For the same name (case-insensitive) the nearer source wins: project before group before global. The "Run task …" palette shows each task's origin (Project, Group, Global); discarded entries of the group file are reported once in the message view with the name of the group. A changed group file applies without restarting the IDE; without an open group, or when the `.groupproj` sits in the project's folder, nothing changes.
- **Setting tasks up** (#2298): *Atlas › Build › Set up project tasks …* (also in the command palette) proposes tasks from what already sits in the project or group folder. It searches `Tools/`, `Scripts/`, `Build/` and the root for `*.ps1` (command `pwsh`), `*.py` (`python3`), `*.cmd` and `*.bat` (the batch file itself as command), and the `run` steps of `.github/workflows/*.yml` and `.gitlab-ci.yml` (single-line, `|` and `>` blocks, line continuations; steps with `secrets.`, `sudo` or `apt` are dropped). When a CI step calls a script that was found, the proposal takes its arguments; CI variables (`${{ … }}`, `$VAR`) are left out and the dialog says so, as it does for scripts with mandatory parameters. Each proposal gets a name (file name without extension, or the CI step name), a group (`Check-*`, `Test-*` and `Build-*` give check, test and build, otherwise other) and a pattern (`pwsh` for PowerShell, `dcc` or `msbuild` when the command calls a compiler, otherwise `generic`); group and pattern can be changed in the dialog. Checks, tests and builds without mandatory parameters are ticked in advance. The target is the `atlas.json` beside the `.groupproj` (when a group applies) or beside the `.dproj`; "before the build: warn" writes `beforeBuild` for the tasks of the check group; "Preview JSON" shows what will be written. Only entries whose name does not exist yet (in any source) are written; the rest of the file stays byte for byte as it was (comments, indentation, line endings, encoding), a missing file is created as UTF-8 without BOM, an unreadable or invalid file is left alone and the message view names the reason. On the welcome page "Tasks ▾" offers the setup while a project has candidates but no tasks; `taskRunner.suggestSetup` turns that off.
- **Start after saving** (#2299): a task with `"runOn": "save"` (default `"manual"`) starts after a matching file is saved in the IDE, for example `Tools/Check-PackageDependencies.ps1` after a change to `uses` clauses. `files` lists the masks, relative to the folder of the task's `atlas.json` (for a group task the folder of the `.groupproj`, for a global task the project's): `**` for any number of folders, `*` and `?` within a name, `/` and `\` are the same, case is ignored, a leading `!` excludes (`["Packages/**/*.pas", "!**/Tests/**"]`); without `files` the defaults are `**/*.pas`, `**/*.dpr`, `**/*.dpk` and `**/*.inc`. The start is debounced by 2 s (every further save pushes it back), "Save all" starts each task once. If the same task is already running Atlas cancels it and starts it again, never queued; a run that belongs to "Run all checks" or the check before a build is left alone. Nothing starts during a build, a debug session or a compiler check; what was queued runs once afterwards. Output and findings as usual in the "Atlas Tasks" register and the problems, the header names the trigger ("… after saving Main.pas (+2 more)"); a run started this way does not replace "Repeat last task", and `taskRunner.saveBeforeRun` does not apply. Saving outside the IDE (Git, another editor) triggers nothing. Master switch `taskRunner.runOnSave` (Options › Atlas › Build, default off; needs `taskRunner.enabled`), the task itself can still be started by hand.
- **Consent for tasks that start on their own** (F-13): tasks that start on their own (after saving, before the build with `beforeBuild`, before the program starts or after it ends in a start profile) run commands from the repository's `atlas.json`. Atlas only starts them after consent and asks once with name, command, arguments and working folder: "Allow" remembers the task, "Not now" does not ask again in this session, "Never for this project" blocks all tasks of the project that start on their own. Consent applies to a fingerprint (SHA-256) over name, command, arguments, `cwd`, `env` and trigger; if any of them changes, Atlas asks again. It is stored per user in `%APPDATA%\Atlas\task-trust.json`, never in the project folder; "Never for this project" can be removed there. Tasks started by hand never ask. Unattended runs (self-test) set the environment variable `ATLAS_TASK_TRUST=allow` or create the consent beforehand. The server reports unknown values for `runOn` and masks that are not text.
- **Tasks before the start and after the end** (#2300): a start profile (`.atlas` or personal) can name a project task each in `before` and `after`. `before` runs when someone triggers *Run* or *Run Without Debugging* (menu, key or toolbar of the IDE), in the “Atlas tasks” tab with the trigger “before profile X”; the program starts only when the task ends with exit code 0 (the IDE's compile follows afterwards, as usual). A non-zero exit code, time limit, cancellation (*Cancel tasks*) or a task that does not exist or cannot be started prevent the start; the messages view (group Atlas) names the reason so that a missing preparation does not go unnoticed. `after` runs exactly once when the program ends, with or without the debugger (“after end of Main.exe”); Atlas remembers the program's processes (the profile's host application, otherwise the project's target) and checks them every 0.5 s while the program is expected. The result is reported only if it was not clean; if the task is missing, a hint appears at the start and the program starts anyway. No effect: while a debug session is running (*Run* only resumes it), for “Debug test” (temporary start parameters) and when the project has no active start profile with such fields. Pressing *Run* while `before` is still running gives a message instead of a second run. Profiles with tasks are JSON in `startProfiles` of the `.atlas` or in the personal profile file (*Edit personal launch profiles*); there is no dialog for them. Switch `taskRunner.startProfiles` (Options › Atlas › Compiler, default on; requires `taskRunner.enabled`).

<a id="window-atlasbookmarks"></a>
## Bookmarks and notes

- **Named bookmarks** (Ctrl+Alt+K) and personal **notes** on code lines that never go into the source
- **Quick bookmarks** in a column left of the line numbers:

  | Action | Key |
  |---|---|
  | set and remove | click |
  | number them | Ctrl+Shift+1…9 |
  | jump project-wide | Ctrl+1…9 |
  | unnumbered | Ctrl+Shift+K |

  - the IDE's folding chords keep working
  - they follow code changes and take over the IDE bookmarks as soon as the column is drawn

### Code preview on hover

If several bookmarks sit in the same method, you see which one you are after before jumping (`bookmarks.hoverPreview`, on by default):

- Rest the mouse on an entry in the "Bookmarks" window and a preview opens below it with ±4 lines around the place, the line itself highlighted, the name and the surrounding method on top.
- The same when hovering a bookmark or note in the gutter and a marker in the quick bookmarks column; for notes the note text is shown above the code, several bookmarks on one line share one preview.
- The code comes from the open editor (unsaved changes included), otherwise from the file without opening it. Bookmarks that are not found show their last known lines with the hint "Not found" instead of the code that is there now.
- Syntax colors, editor font and theme as in the editor; the preview goes away when the mouse leaves, on Esc and on a click.

### Note reminders

A note can carry a reminder (`notes.reminders`, on by default). In the note dialog under "Remind me":

- **On a day** (YYYY-MM-DD): due from that day.
- **When an issue is closed** (key like "#1234" or "ATL-12"): due as soon as the issue tracker knows the issue as done (from its cache).
- **When a branch is merged**: Git reports once the branch has no commits ahead of the main branch; SVN once all own revisions of the branch are merged or the branch has been removed from `^/branches` after reintegration.

Reminders are checked when a file of the project is first opened, then at most hourly, when the list opens and after saving. A due note shows up once in the notification center (source "Notes") with "Go to note", "Remind tomorrow", "Remind in a week" and "Remove reminder"; the note list shows it first under "Due", and the gutter tooltip names the reminder. If the issue tracker or version control module is not running, the condition stays open and the dialog says why. Like the note, the reminder is only stored under `%LOCALAPPDATA%\Atlas\Notes`.

### Handing notes over

When a note turns out to be work for the team, one command passes it on: in the context menu of the note list, and for the note on the cursor line in the command palette, the Atlas menu and the editor's context menu (after a right-click on the note icon in the gutter, for that line).

- **"Insert as TODO"** puts the text as a comment above the line, indented like the line and in the form the file already uses (`// TODO: …`, `// TODO …` or `{ TODO : … }`); a note with several lines becomes several comment lines. One undo step (Ctrl+Z) removes the TODO again.
- **"Create issue …"** opens the issue tracker's dialog: title from the first line, text from the whole note with file, line, method, branch and commit. A TODO on the note's line then gets the issue key.
- **"Add as comment to issue …"** opens the active issue with a draft in the comment box and the code location below it; without an active issue you pick one you have seen recently or enter a key. Nothing is sent until you press the button in the issue window.

Atlas then deletes the note; with `notes.keepAfterHandoff` it stays on its line. Cancelling changes neither code nor note; if you change the note after handing it over, it stays with the new text. After “Create issue …”, the key only goes into a TODO on the line if the file is in front in the editor. The two issue commands only appear while the issue tracker module is running and a tracker is set up (for comments with the issue window and write access).

### Finding notes again after refactoring

Like a bookmark, a note remembers its method and follows it even when the code around it is reworked:

- If the line itself can no longer be found, the note stays at the same place in the method. The note list and the gutter tooltip say "line changed". **"Confirm line"** (context menu of the note list, for the cursor line also command palette and Atlas menu) takes the current line as the new anchor; editing and saving the note does the same.
- If the method is gone as well, the note is listed under "Orphaned". **"Pin to cursor line"** puts it on the line the cursor is on, also in another file of the same project.
- If the method has moved to another unit, the context menu offers **"Move to …"** with the file found, one entry per place. The running Atlas server does the search as soon as the note list is opened.
- "Pin orphaned note to cursor line…" and "Move orphaned note…" are also in the command palette and the Atlas menu; with several orphaned notes a selection appears. If you keep typing during the search, a message with the button "Choose …" appears instead of the selection.

Bookmarks and notes in files outside the project store their path with the matching IDE variable: `$(BDS)`, `$(BDSCOMMONDIR)`, `$(BDSUSERDIR)` or an environment variable that a folder in the library path starts with (for instance `$(DEVLIBS)/Source/Grid.pas`). If the file is in the same repository (Git or Subversion) as the bookmarks file, a bookmark stores a relative path (`../../Source/Customer.pas`) instead of such an environment variable, so it applies in every clone. If a machine does not know the variable, the bookmark stays as "not found" and names it in the tooltip. Long paths are shortened in the middle in lists, tooltips and the status line of the Bookmarks window; files with the same name show the folder that tells them apart.

### Place stack

For diving in and returning on purpose (to the declaration, to a caller, to its caller, then back to the start):

- **Ctrl+Alt+Ins** ("Place stack: save place", `keys.placeStack.push`) puts the place at the cursor, with its method, on top of the stack.
- **Ctrl+Alt+Home** ("Place stack: back to saved place", `keys.placeStack.pop`) takes the top place and jumps there, also into closed files. The line follows edits; if the file is gone, the place is dropped with a notice.
- The Atlas status field shows "⤒ 2 saved" while places are saved. A click shows the list (top first); an entry jumps there and removes everything above it. The same list is in the command palette ("Place stack: saved places …").
- Difference to Alt+←: the navigation history walks through every stop in between, the place stack jumps straight to the place you saved on purpose.
- Up to 20 places, for the current session only. Switch off with `navHistory.placeStack` (Options › Editor); both keys are then free.

### Search matches as a bookmark group

For clean-ups across many places ("check every `FreeAndNil`"):

- After a search across files (scope "Open files", "Project" or "Project group"), **"Atlas Search: matches as bookmark group"** in the command palette sets one bookmark per matching line. Atlas asks for the group name (suggested: the search text), and asks first above 500 places.
- The "Bookmarks" window shows the group with the header "Name · 3 of 12 done". Clicking the box in the "No." column or pressing Space ticks a place off; done rows are grey.
- **Ctrl+Shift+Alt+B** ("Bookmarks: next open in group", `keys.bookmarks.nextOpen`) jumps to the next open place of the group used last; the group's context menu does the same, removes done places or deletes the group.
- With `bookmarks.groups.autoDone`, Atlas ticks a place off by itself once the search text is no longer on its line (not for regular expressions).
- Groups live in the same file as the bookmarks and need named bookmarks (`bookmarks.named`). Without the Bookmarks module the command is missing.

### Code tours

A tour is an ordered series of places with an explanation each, for onboarding ("how a booking flows through") or a review (`bookmarks.tours`, on by default):

- **"Record tour…"** (Atlas menu › Notes and bookmarks, command palette) asks for the name; if the tour exists, recording continues there.
- **"Add place to tour…"** (also in the editor context menu) appends the caret line with an explanation and saves right away; without a recording, Atlas asks for the name first.
- **"Play tour…"** picks a tour of the project and jumps to the first step, closed files included. A bar at the top of the editor shows "Tour “Name” · step 3 of 7" and the explanation, with **◀ Back**, **Next ▶**, **Earlier** (move the step one place forward), **Text…** (change the explanation), **Remove** and **✕**; Esc ends the tour as well.
- Each step moves with the code like a bookmark (method, offset, line text). If Atlas cannot find the place any more, it jumps to the last known line and puts "not found" before the text.
- **"Delete tour…"** removes a tour after asking.
- Storage: one file per tour, `atlas-tours/<Name>.json` next to the project file, to check in; paths relative with "/", unknown fields are kept.

## Regions

- **Regions when a file opens** (Options › Editor): "leave unchanged" (default), "collapse all" or "expand all" `{$REGION}` blocks the first time a file is shown; the region holding the caret stays open
- **Collapse all regions** / **Expand all regions** in the Atlas menu (Navigation), the editor context menu and the command palette
- "off (no commands either)" hides the commands as well

## Scroll bar and overview

- **Overview ruler** at the scroll bar with errors, matches and changes
- **Minimap** *(experimental)*
- **Sticky scroll** of the enclosing class, routine and large blocks, each kind switchable *(experimental)*
