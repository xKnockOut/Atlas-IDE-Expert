# Atlas IDE Expert

[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?logo=paypal)](https://www.paypal.com/paypalme/xKnockOut288)

*Deutsche Fassung: [README_DE.md](README_DE.md). The user documentation is available in English ([Documentation](#documentation)); developer documents such as the architecture and the handover notes are German.*

Atlas is an expert for RAD Studio (Delphi/Object Pascal). It replaces the built-in Code Insight with its own windows and adds code analysis with 398 check rules, refactorings, navigation, form support, testing and debugging aids and its own welcome page to the IDE. The data comes from the **Atlas server**, a language server (LSP) of its own that indexes the project and also runs without the IDE as a linter or as an MCP server for Claude Code. From 2.0 the plugin consists of the core package `Atlas.IDE.Base` and 15 module packages that you install as needed ([Structure](#structure)).

Features and roadmap are tracked in the [issues](https://github.com/xKnockOut/Atlas-IDE-Expert/issues).

![Atlas in RAD Studio: breadcrumb bar, inlay hints, outline, Atlas Findings and bookmarks](docs/images/hero.png)

## Quick start

You need RAD Studio or Delphi 12 or later. Ready-made downloads are on the [releases](https://github.com/xKnockOut/Atlas-IDE-Expert/releases) page; releases 1.0.0 to 1.2.0 contain the plugin for Delphi 13 only. What is new in each version is listed in the [changelog](CHANGELOG.md) (German); short bilingual summaries are in [docs/Release-Notizen](docs/Release-Notizen/), the latest for [2.4.0](docs/Release-Notizen/2.4.0.md).

**Option A – add the release package by hand:**

1. Download `atlas-ide-expert-<version>.zip` from the release and unpack it into a permanent folder, e.g. `%LOCALAPPDATA%\Programs\Atlas`. Close Delphi first.
2. Start Delphi, *Component › Install Packages › Add* and select `Win32\Atlas.IDE.Base370.bpl` from that folder (64-bit IDE: `Win64\…`). The plugin finds the server `AtlasServer.exe` one level above the BPL.
3. From 2.0: add the module packages from the same folder as well (`Atlas.IDE.Debugger370.bpl`, `Atlas.IDE.Tests370.bpl` …, see [Structure](#structure)); always the core package `Atlas.IDE.Base` first. Leave out the modules you do not need.
4. Restart Delphi once.

From 2.0, `AtlasUpdate.exe install` from the package does these steps in a console dialog: choose IDE and profile, target folder and modules (#1519). Up to 1.1.0 the package contained the installer `AtlasSetup.exe`; it was removed in 1.2.0. Details: [docs/en/Installation.md](docs/en/Installation.md). `AtlasUpdate.exe` downloads updates only from GitHub; if it is signed, it recognises the publisher by the fingerprint of the signing key, not by the name. It builds from source only after confirmation, because the built packages are not bound to the publisher. The BPLs and EXEs carry file version, product version and publisher in their file properties.

**Option B – build it yourself and install the package in the IDE:**

1. Install Delphi 12 or later and clone this repository.
2. Open `Atlas.groupproj` in Delphi and build all projects for **Win64** (*Build All*). For the classic 32-bit IDE, also build `Atlas.IDE.Base` for **Win32**.
3. In Delphi, *Component › Install Packages › Add* and select the BPL: `Output\Win32\Debug\Bpl\Atlas.IDE.Base370.bpl` for the classic IDE (Delphi 12: `…290.bpl`), `Output\Win64\Debug\Bpl\…` for the 64-bit IDE. The plugin finds the server `Output\Win64\Debug\Bin\AtlasServer.exe` there on its own. Then add the module packages from the same folder (`Atlas.IDE.Debugger370.bpl` …); always the core package `Atlas.IDE.Base` first.
4. Restart Delphi once.

More: [Installation](#installation).

## Packages of the IDE plugin

The plugin consists of the core `Atlas.IDE.Base` and 15 modules. Install Base plus only the modules you need; each module can also be switched off in the options. The number of units gives the rough size (as of 2.4).

| Package | Scope | Units | Switch |
|---|---|--:|---|
| `Atlas.IDE.Base` | Core, always needed: server session and Code Insight manager, breadcrumb bar, status field, finding marks and error text at line end, navigation and result window, findings and the “Atlas Findings” window, compiler messages explained, options with search, command palette, diagnostic mode; registry and all contracts between the modules | 878 | – |
| `Atlas.IDE.Editor` | Editor (#2929): completion, hover with parameters and unit contents, parameter hint, learned suggestions as ghost text, sticky header, minimap, inlay hints, editor bar, outline, folds, refactorings and light bulb, multiple carets, templates, formatting | 369 | – |
| `Atlas.IDE.Designer` | Designer bar: “Arrange” (width to text, button bar, form grid, duplicate in a row, insert space, fit to content, layers, wrap in container, fonts and colors, suggest anchors, format painter, groups), measure spacing and set it by handle, shared size handles, quick bar, magnifier, tab order, try sizes and scaling, meaningful names, “Atlas Structure” and “Event map” windows, data binding, extract to frame, usages in code, find components and properties, undo (experimental) | 218 | `designer.enabled` |
| `Atlas.IDE.Tracker` | Issue tracker (YouTrack, GitHub and others): “My issues” with project choice, start, finish and review along the workflow transitions, time tracking, state in the status bar, board with swimlanes, sprint tile, flow map, “Attach to issue”, issue ids in code | 267 | `issues.enabled` |
| `Atlas.IDE.Welcome` | Welcome page with projects, “Continue” with the work state per issue, “What's new in Atlas”, “Discover Atlas” and “Atlas setup” with index progress per project; “Atlas Start” | 98 | `welcomePage.enabled` |
| `Atlas.IDE.Debugger` | Debugging: values in hover and editor, evaluate window, exceptions, step filters, step into a chosen call, custom value display per type, explain access violations including the module of the fault address, what threads wait for, check breakpoints before starting, breakpoints on methods by pattern, parallel stacks, breakpoint sets, threads in source, run to here by clicking the margin, “Why am I here?”, predict upcoming conditions, event log, origin of queued methods, logpoints, “no source” window, restart, reattach to process, launch groups, leak report at program end (“Atlas leaks” window), breakpoints window with search, tags and hit counts, pinned values, change values while debugging, expandable debug hover with changed values, breakpoints only for one object, breakpoints move with the code, breakpoint rules, break when a field changes | 454 | `debug.enabled` |
| `Atlas.IDE.Search` | Atlas search with replace, regex and project scope, unit search, code queries | 80 | `search.enabled` |
| `Atlas.IDE.Analysis` | Architecture, hotspots, unit relations, path between symbols, code lens with code metrics, “Unit relations” and “Dependent units” also from the project manager | 68 | `analysis.enabled` |
| `Atlas.IDE.VersionControl` | Version control: Git and SVN, change marks with inline diff, line history, branch when starting an issue, working copies, project state | 36 | `vcs.enabled` |
| `Atlas.IDE.Bookmarks` | Notes, named and quick bookmarks, TODO list | 54 | `bookmarks.enabled` |
| `Atlas.IDE.Build` | Build tools: build on open, project tasks, start profiles, compiler switches | 47 | `buildTools.enabled` |
| `Atlas.IDE.Rules` | Rule checks: rule editor, baseline and suppressions, compiler messages into the baseline, form property rules, bulk fix, IDE errors (Error Insight) next to the findings; suppress, configure and disable a rule from a finding, report a false alarm with a minimal case (without the module only the findings and “Explain rule” remain) | 40 | `ruleChecks.enabled` |
| `Atlas.IDE.Tests` | DUnitX runner, test at cursor, code lens, “tested by” marks, untested methods, affected tests, wizard “DUnitX test unit for unit …”, leak check setup | 118 | `tests.enabled` |
| `Atlas.IDE.BuildPipeline` | Builds on request (also for MCP), check before compiling, release guard, verdict and build summary | 17 | `buildPipeline.enabled` |
| `Atlas.IDE.Assistants` | AI assistants: builds through `build_project` and changes to open files by MCP clients, own options page | 86 | `assistants.enabled` |
| `Atlas.IDE.Help` | F1 help: rule, setting and window pages of the documentation | 21 | `help.enabled` |

## Features

Short overview; each heading links to the full description. Features marked *(experimental)* are off by default and can be switched on under *Tools › Options › Third Party › Atlas* once the master switch "Experimental" is on. What changed per version: [CHANGELOG](CHANGELOG.md) (German).

### [Writing](docs/features/en/Writing.md)

![Atlas code completion: fuzzy matches for TStringList with “+ System.Classes” to add the missing uses entry, detail panel on the right](docs/images/completion.png)

![Learned suggestion as grey ghost text after TStringList.Create: try … finally mLines.Free; end;](docs/images/ghost-text.png)
- **Code completion** in its own popup with detail panel, fuzzy matching, favourites and `+ Unit` for missing uses; after `X.` the members your project uses most come first (“in project 214×”)
- **Completion by expected type:** in `mList := |` with `mList: TStrings` the descendants of the expected class (concrete before abstract, abstract ones without `.Create`, also from units not yet in uses; in a VCL project no FireMonkey units and no units of other platforms, and vice versa) and classes implementing an expected interface fit and are taken over as `TStringList.Create` (only the name for an expected metaclass or in type positions); objects with a public member of that type are offered as `Memo1.Lines`; the assignment target itself (also `Result` with an expected `TObject`) and the methods of `TObject` itself do not fit, and if it was already assigned, types with `.Create` come after the fitting values. The list is grouped into “Matches T”, “Contains T” and “Other”, and types that do not fit are dimmed (can be turned off: `completion.expectedTypeGroups`)
- **Completion follows the routine:** values the routine released before the cursor (`Free`, `FreeAndNil`, `:= nil`) move behind the other fitting values and are marked as released; in `Result := |` the local variable created with `.Create` comes first; recently assigned or used values come before the others; a field created in the constructor counts as assigned in other methods (not in the destructor or after `FreeAndNil`), while `if X = nil then X := |` keeps `.Create` in front; `TButton.Create(|` offers `Self` first and `nil` as an entry, and `.Create` gets parentheses only if the constructor has parameters; typing `try` on the line after `X := TK.Create;` offers `try … finally X.Free; end`, after `Result := TK.Create;` it offers `try … except Result.Free; raise; end`; pressing Enter after such a line shows the same block as ghost text (Tab accepts, `suggestions.guard`)
- **Context-aware suggestions:** `True` and `False` first where a `Boolean` is expected (also after `if`, `while`, `until` and before typing), the statement keywords on an empty line with Ctrl+Space, enum values, `case` values, exception classes after `raise`, anonymous method skeletons, after `if X is T then` the members of `T` with the cast, and in the footer the matches that are only missing because they are private or protected; Enter on one offers to raise its visibility or create a property
- **Parameter hint** with overload choice, `Format` placeholder checks and the allowed values of enumeration, set and Boolean parameters (click inserts one); after `%` in a format string the completion suggests placeholders matching the argument type, with sample output
- **Templates:** code, postfix and class-aware templates, your own snippets, slash commands like `/uses` and `/extract`
- **IDE code templates with Atlas placeholders:** the `atlas` script engine fills in issue, class under test, names after the naming rule, unit, method, date and user; bundled `atodo`, `atest`, `afield`
- **“Atlas” tab below the editor:** profile of the unit with findings, longest and most complex methods, tests, dependencies and docs; double-click jumps to the code
- **Generate menu** (Alt+Ins) and editing helpers: surround, move lines, toggle comments, tidy `var` blocks
- **Formatter** (Ctrl+Shift+Alt+L), also without the IDE
- **Multiple cursors** *(experimental)*: Alt+click, Ctrl+D and Alt+drag across lines place cursors; a box over similar lines selects the same piece in every line; Ctrl+Alt+N numbers them
- **Mouse wheel and undo:** Shift+mouse wheel scrolls horizontally, the wheel extends a selection while you drag it, and on request Ctrl+Z undoes only text changes instead of first jumping back to old caret positions (`editor.shiftWheelHScroll`, `editor.selectWhileWheel`, `editor.undoSingleStep`)
- **Class completion:** `{ TCustomer }` above the bodies (or a separator line, doc sentence, region), constructors and destructor first, then get/set pairs; new bodies prefilled with `inherited` and `Result := FName`; exactly one blank line between created or ordered bodies (`classCompletion.blankLines`)
- **Indentation while typing:** after Enter the caret lands where the block structure puts it, `end`, `until`, `finally` and `else` move to their counterpart, and a string is split with `' +` when you break the line; the first Ctrl+Z afterwards undoes just the indentation
- **Paste as Delphi types:** JSON from the clipboard becomes records or classes with matching field types, a table from Excel, CSV or Markdown a record and an array constant (Ctrl+Shift+Alt+V)
- **Learned suggestions:** after `X := TFoo.Create;` or `L.BeginUpdate;` and Enter Atlas suggests as grey ghost text what usually follows in your own project (`try … finally X.Free; end;`), without AI and without network; Tab accepts, Esc discards, team house rules in `atlas.json`
- **AI ghost text (opt-in):** when no learned suggestion fits, Atlas can ask an AI provider after Enter (first provider: Anthropic API; model, context lines, excluded files and a daily limit are settings, off by default). Suggestions are only shown after the server has checked them against the index (no new syntax errors, only known identifiers); the key stays in the Windows credential store
- **Local and company AI models:** the AI assistants also talk to any OpenAI-compatible server (LM Studio, llama.cpp server, Ollama, company gateways); address, model and timeout are settings, the model list comes from the server, “Test connection” shows the response time against the typing pause; a key is only sent over https or to your own machine
- **Summarize issues with AI:** “Summarize” in the “Atlas issue” window asks the configured AI provider for the state, open questions (and who should answer) and the next step, with the affected units as links into the editor; only on request, with a notice before the first send per tracker connection, cached per issue and marked as out of date when the issue changes; “Use as comment” only fills the comment field
- **Share AI providers with Smart CodeInsight (Delphi 12.2 or later):** simple AI tasks (one question, one answer, e.g. summarizing an issue) can use an AI provider already set up in the IDE (Tools › Options › Smart CodeInsight) instead of a second key, and Atlas can register its own provider there as “Atlas (…)” for the IDE's chat and instructions, with the same daily limit; both off by default, never in a loop

### [Understanding](docs/features/en/Understanding.md)

![Atlas hover over a method: declaration, XML documentation, parameters and return value, with links to go to the declaration and usages](docs/images/hover.png)
- **Hover** with declaration, XMLDoc, inheritance, constant values and debugger values; for members of generic types with the type arguments filled in and clickable (`Add(const Value: TFinding)`, `hints.genericBindings`); over event properties the wired handlers from form and code, a click jumps to the handler (`hints.eventBindings`); over records, classes and interfaces the members visible from that spot as a clickable table, inherited ones with their declaring type (`hints.typeMembers`); over routines the exceptions they can raise, also through called routines up to depth 3, with the shortest path and clickable place (`hints.raises`); the expanded published members of large components scroll with the mouse wheel (`hover.membersMaxLines`, default 15 rows); parameters and return value of a routine are always listed one per line below the declaration like Help Insight, also without XMLDoc (`hover.signatureParams`); over a uses entry it lists the unit's types grouped by kind and clickable, the ones used in the file first (`hints.unitContents`); below a finding, “Show example” expands the description and the wrong/right example from the rule catalog (`hover.ruleExamples`)
- **Expression type** (Ctrl+Shift+T): type of the selection with conversions and the chosen overload; the value of constant expressions in decimal, hexadecimal and binary (`69 · $45 · %0100_0101`, negative values as two's complement of the type), also for floating point, text and sets; a click copies a notation, “Insert value” replaces the expression, “Append as comment” adds `{ = 69 }` behind it (`hints.expressionType.radix`)
- **Type hints, code metrics and recursion marks** in the editor; inactive `{$IFDEF}` branches and unused uses entries dimmed, interface uses entries only needed in the implementation shown in a hint colour (`editor.highlightMovableUses`)
- **Pair colours and block lines** by depth; local routines stand out (one level deeper or their own colour, optionally shaded)
- **Architecture overview:** subsystems, central units, cycles, comparison with a saved state
- **Code queries** such as `classes where inherits TForm and methods > 40`
- **Hotspots, call diagram, unit relations** and the path between two symbols
- **Window “Atlas Docs”** (`help.docBrowser`): the project's XMLDoc as a tree unit › type › member with coverage, search over names and doc text, links, back/forward, “Go to source”, “Create docs” for undocumented members, “Open in browser” and “Link with editor” (`help.docBrowser.linkWithEditor`, `help.docBrowser.visibility`)

### [Navigating](docs/features/en/Navigating.md)
- **Go to** definition, implementation and counterpart; navigation history (also with the mouse back/forward buttons)
- **Counterpart beside the editor:** a bar to the right of (or below) the editor keeps showing the counterpart of the method at the cursor, the body when you are in the declaration and the declaration with its XMLDoc when you are in the body, and follows the cursor; double-click jumps there (command palette, View › Atlas, `keys.counterpartView`)
- **Breadcrumb bar, editor toolbar and Atlas status bar** above and below the editor; the breadcrumbs also show the visibility section (`private`, `public` …) and the block (`const`, `type`, `class var`) inside a class, with member counts, “New line at the end of …” and “Create section” in the section menu, a context menu on every part (copy name, with unit or signature, find references, rename, show the component in the designer), a counter for overloads (`Load (2/3)`) with a menu of all overloads and their parameters, the interface mark (`Save [ICustomer]`) on methods that implement an interface method, with a jump to its declaration, a metrics card when hovering methods and types (lines, complexity, nesting, parameters; yellow above the limit, Ctrl+I), the visibility mark (`−`, `#`, `+`, `◆`) of the method in its body, the declaration block of the unit (`type`, `const`, `var`, `resourcestring` …) the conditional branch (`{$IFDEF …}`) the region (`{$REGION}`) and, optionally, `try`/`except`/`finally` and the `case` branch in the body; the editor toolbar's “Go to uses clause” switches between the interface and implementation uses
- **Activity bars** (optional, `ui.activityBar.enabled`): slim icon bars on the left and right of the IDE main window show or hide Object Inspector, Structure, Projects, Tool Palette and Atlas Findings with one click, mark open windows with an accent line, and carry Atlas Server with its status dot and a gear for Atlas and IDE options; Search, Run and Debug, Tests, Bookmarks, Outline, Issues and the AI log join from their modules; drag entries within or between the bars, move or hide them by right-click, windows dock on the side of their bar, “switch” mode (Click Behavior) keeps one shared area per side, and “More …” collects what does not fit
- **Quick open** (Ctrl+P), unit search (Ctrl+F12, recently used units on top as in Quick Open) and a compact search bar that wraps in a narrow editor (options as toggles Aa, ab, Id, .*, Value; ↑, ↓ and “3 of 17” right at the search field) with replace across files (limited by file masks such as `*.pas, !Tests\*`, preserving case with “AB”, Delphi regex snippets at “.*”, all matches as multi-carets with Alt+Enter, values in every notation with “Value”: `$F0F0F0` also finds `RGB(240, 240, 240)` and constants); a question with “?” in the command palette (“?where is the discount calculated”) lists matching routines with the reason in the results window (`search.meaning`); “Atlas Search: find source of output …” traces pasted log lines or messages back to the format patterns that produced them (`search.output`); matches in Messages are grouped by routine (`search.resultsByRoutine`) and can be kept as a tab of their own, searched again later (`search.keptResults`); matches in form files name component and property, a double click shows them in the designer (`search.formHitsInDesigner`)
- **Results window** for references, callers and implementations, plus impact and data flow
- **Bookmarks, notes, minimap and sticky scroll**; matches of a search across files as a **bookmark group** you tick off ("3 of 12 done"), Ctrl+Alt+N jumps to the next open place (`bookmarks.groups.autoDone`); **place stack**: save a place (Ctrl+Alt+Ins) and return to it on purpose after diving in (Ctrl+Alt+Home), with a list in the status field (`navHistory.placeStack`); **note reminders** on a day, after an issue is closed or a branch is merged, in the notification center (`notes.reminders`); **code preview** of ±4 lines when hovering a bookmark or note in the window, gutter or column (`bookmarks.hoverPreview`); **code tours**: record places with explanations as `atlas-tours/<Name>.json` next to the project and play them step by step with a bar in the editor (`bookmarks.tours`)
- **Outline** window with filter: create missing method bodies right from the outline, one or all of a type; the “Calls” order shows each class’s entry points with the methods they call below; optionally the inherited members per ancestor, with abstract ones nobody overrides yet in red and “Override”; select several members of a class to move them, extract an interface or superclass, or safely delete them together; drag a member (or press Ctrl+Alt+↑/↓) to reorder it, its body follows (`outline.dragMembers`); the same outline with finding counts per routine can also fill the IDE’s Structure view, when it stays empty or always (`outline.structureView`)
- **Regions:** collapse or expand all `{$REGION}` blocks when a file opens, or on demand
- **Fold large blocks:** collapse `if`/`else` branches, loops, `try`, `repeat` and `case` blocks from 15 lines (`editor.blockFolds.minLines`) through temporary region markers on the same lines, removed again before saving

### [Code analysis](docs/features/en/Code-analysis.md)

![Atlas Findings window grouped by rule: empty except block, CurrToStr without TFormatSettings, local object not freed, missing begin … end](docs/images/findings.png)
- **398 check rules** while you type: 262 bugs, 125 code smells, 11 security rules; findings follow their line immediately while you edit, before the server answers (`editor.trackLines`)
- **"Compiler ahead":** dcc errors and warnings before you build, with quick fixes; Atlas finds units like dcc, including namespaces and unit aliases (`WinTypes`, `WinProcs`)
- **Window "Atlas Findings"** for file, project or group, with bulk fixes; with a group open, the scope list also offers each project of the group; optionally the IDE errors (Error Insight) appear next to them, with a "Source" column and filter (`problems.ideErrors`); right-click "Customize bar" hides single buttons, lists, filters and the status line (`problems.window.hiddenControls`)
- **Customize bars** in the Atlas dock windows: right-click a bar (or use the list's context menu) "Customize bar" to hide single buttons, lists, filters, the search field and the status or key line; hidden filters do not filter (`ui.windowBars.hiddenControls`)
- **Findings as a task for an AI assistant:** "Copy as task for an AI assistant" in the "Atlas Findings" window (also several findings, grouped per file) and in the editor puts rule, message, code excerpt, explanation and the MCP tool to verify the fix into the clipboard
- **Further places of a finding:** `use-after-free` shows every free on the way, `deref-before-nil-check` the later nil check, `duplicate-declaration` the first declaration, `hides-virtual` the hidden ancestor method (also in another unit) and `declared-not-implemented` the place of the missing body: in the "Atlas Findings" window as collapsible sub-rows that jump on click (arrow, space bar, → and ←), after the line as "→ line n" when it is exactly one place in the same file, in `--check` as `related` (JSON) and `relatedLocations` (SARIF)
- **Path of a finding:** `use-after-free` and `possibly-uninitialized` show the way to the problem as numbered steps ①②③ (conditions taken, loops run zero times or once more, the free, the access): in the editor as marks on the lines of the steps with a bar "◀ Step n of m ▶ ✕" that jumps through them (Esc hides it), when the caret stands on the finding or via "Show path" in the hover; in the "Atlas Findings" window as sub-rows; in `--check` as `path` (JSON) and `codeFlows` (SARIF); switch `problems.findingPath`
- **Finding counts per unit:** a slim bar at the top of the editor shows "2 errors · 7 warnings · 12 hints – 9 fixable automatically · 31 in the baseline" with "Fix all fixable" (preview, one undo step) and ✕ (hides it for the unit until the end of the session); a click on a number opens the "Atlas Findings" window for the current file with only that kind; it appears after the first complete check and only if there is something to say (`problems.unitSummary`, `problems.unitSummaryMin`)
- **Hold back new findings while typing:** with the live check, new hints and warnings in the routine you are typing in appear only after a short pause (underline, line end, overview bar, window and status bar together), when the caret leaves the routine, on save or when you switch files; errors and findings in other routines appear at once (`problems.typingHoldMs`, default 2000 ms, 0 = off; `problems.typingHoldSeverity`: hints only or hints and warnings)
- **Report a false alarm:** "Report false alarm …" in the "Atlas Findings" window and on the finding in the hover shrinks the code of the finding automatically to a minimal case (types of other units become stubs, names, strings and comments can be replaced), shows it in a dialog with the field "Why is this a false alarm?" and gives you the issue text to copy, save or open in the browser; nothing is sent by itself (`problems.reportFalseAlarm`)
- **Compiler messages explained:** the hover shows the typical cause of a dcc or IDE message such as E2003 or W1035 below the message, with the links "Explain" (dialog with a wrong and a right example) and "DocWiki"; about 40 messages in English and German, also without dcc (`hover.explainMessages`)
- **Threads, leaks and constructors:** rules find blocking calls (`Sleep`, `WaitFor`, synchronous HTTP, file access in loops) that freeze the main thread, also in helper routines and other units called from handlers, forms, timers, paint and notifiers, with the whole call chain in the hover (`blocking-call-in-main-thread`, `maxDepth`, `ioCalls`, `entryPoints`), and exceptions that end a thread silently because `TThread.Execute` does not catch them (`thread-execute-without-except`), and objects that leak when the second of several `Create` calls before a shared `try … finally` fails (`multiple-create-in-try`, with a safe fix), and waiting loops that poll a field with `Sleep` instead of waiting for an event (`sleep-polling-loop`), and constructors that call a virtual method whose override in a descendant reads a field that is only set after `inherited` (`virtual-call-in-constructor`, descendants also from other units through the index)
- **IDE packages:** rules find package `Register` routines that start work (timers, threads, forms, `Sleep`, also through helpers called only from there) instead of only registering (`register-does-work`), public methods of notifiers, wizards and key bindings through which an exception reaches the IDE without a guard routine or `try … except` (`ota-entry-without-guard`, guard routines configurable, with a fix), and threads that queue with `Queue` on their own thread while nobody removes the entries with `RemoveQueuedEvents` (`queue-without-remove`, with a fix)
- **Profiles, confidence, baseline and suppressions** for legacy projects
- **Experimental style rules with few false alarms:** `hardcoded-string` skips log, check and comparison calls, date masks and markup; `magic-number` skips the DPI base 96, full bit masks, time units and point lists; `naming-prefix` keeps the parameter names of event handlers assigned in code; `public-field` skips helper classes under `private type`
- **Types from installed packages:** the IDE tells Atlas the types of its packages (even without .pas). "Type is not declared" stays silent for them, the quick fix suggests their unit, completion offers them with a `uses` entry
- **Members of types from installed packages:** for units without source, Atlas asks the IDE for the members it knows via RTTI (properties, methods with parameter types, fields, interfaces, enum values). Hover, member completion after `.`, parameter hints and enum values for parameters then work for these types too, without "go to declaration".
- **Gaps in the index made visible (`index.coverage`):** If a unit from a `uses` clause is missing in the index (not on the search paths, only as `.dcu`, excluded, parse error), the status field says "Index: 3 units missing" with the reason and the rules that stay silent or check only partly there; `get_index_coverage` and `--index-coverage` give the same list to AI assistants and CI
- **Linter for CI** with text, JSON or SARIF output. All rules: [docs/Regeln.md](docs/Regeln.md)

### [Refactorings and code actions](docs/features/en/Refactorings.md)

![Alt+Enter on the unknown identifier VipDiscount: create a local variable or a constant with the fitting type, suppress the finding, hand it to an AI assistant, or create a test case](docs/images/code-actions.png)

![Rename “Revenue” to “TotalRevenue”: preview of all 5 places in 4 files including the test unit, before and after](docs/images/refactoring.png)
- **Rename** project-wide including forms, **change signature**, **change type** along the data flow, **safe delete**
- **Extract method, introduce variable, convert `if` ⇄ `case`** and many more conversions; *Extract method* also replaces equal places in the unit on request, each one deselectable in the preview; **out parameter ⇄ result** including all callers
- **Class actions:** implement interface, extract interface, superclass or class, generate properties, raise the visibility of a member
- **Split unit:** break a unit that is too large into several units by cohesion; the dialog proposes groups, warns about cycles, lets you move declarations and registers the new units including the uses of their clients
- **uses:** add missing units, sort (with `/sortuses` grouped by origin: System, Delphi components, VCL/FMX, library, packages of the project group, project; optionally also when formatting the whole file, `format.sortUses`), remove unused ones; a unit counts as used only when a name really resolves to it, as dcc decides (members of its classes and names shadowed later do not count; enum values, helpers, attributes and inline bodies do)
- **Quick fixes** for many rules (Alt+Enter) and **undo Atlas changes** across files

### [Forms](docs/features/en/Forms.md)

![Form designer with Atlas: tab order shown as numbers per container with the tab order menu, the Atlas Structure window and the Event map with the handlers per component](docs/images/designer.png)
- **Designer views** with their own buttons in the designer bar: measure distances while dragging and with Alt, try form sizes, check scaling and long texts, suggest meaningful names, Atlas Structure window with links between components, data binding of the selection as a breadcrumb bar below the designer, extract the selection to a frame, event map, undo with Ctrl+Z and a step list (experimental); own desktop layout when switching to the designer; toggle buttons keep their state across IDE restarts
- **Unsaved designer state** is seen by references, renames and checks
- **Tab order** in the designer bar: badges with jumps, gaps and duplicates, nested containers in colours, click-to-renumber, sort by reading order
- **Checks between form and code** and property rules for form files
- **Convert binary forms** to text forms
- **Show in designer** (Shift+F12): from a field or handler in the code to the component in the designer
- **Search components** in the designer fuzzily (`bspei` finds `btnSpeichern`), frames included; Enter reveals hidden tab pages, Ctrl+Enter adds to the selection
- **Usages in code** from the designer (Shift+Alt+F7): real accesses to the selected component per unit and method, classified as reads, writes, passes or event, plus a counter in the status field
- **Search properties** in the form, project or project group (`Font.Name = 'Tahoma'`, `Visible = False`, `Class = TDBGrid`), inherited values marked
- **Designer tools** in the designer bar: select similar components (class, parent, property value, handler), named selection sets per form with Ctrl+Shift+1…9, Alt+Arrow to the neighbouring control, Arrange menu (width from text, button bar, duplicate in row, insert and remove space, fit to content, near-aligned edges, default sizes per class, layers step by step, format painter, suggest anchors, all form texts as a table, label and field as a pair, arrange as a form grid, wrap in a container and dissolve it, move to an existing container (also by dragging in “Atlas Structure”), unify fonts and colors, groups without a container), edit captions in place with F2 or a slow double click, gap handles for a row or column, shared resize handles, quick bar for a multiple selection, magnifier

### [Build, test, debug](docs/features/en/Build-test-debug.md)

![Atlas Tests window: DUnitX tests as a tree with passed and failed tests, test cases per parameter set and the failure message of the selected test](docs/images/tests.png)

![Debugging with Atlas: values next to the code at a breakpoint, debug hover with the record fields, Atlas Call Stack, Variables, Evaluate and Exceptions windows](docs/images/debugger.png)
- **Build gate** for hints and warnings, quick fixes for compiler messages, release build guard
- **Build steps at a glance:** under the build summary one line per step (running program, project tasks, check before compiling, release guard, compile) with result and time; folded to one line on success, open on a finding or cancellation, with the steps after a cancellation as “not run”; `get_last_build` carries them as `steps`
- **Check strictness per branch:** `main` and release branches cancel the compile on errors, feature branches only report or skip the check; the same for the whole team in the `atlas.json` of the project (`build.gateByBranch`)
- **Stop the running program before the build** instead of F2039 at the end of the build
- **Compare project options:** *Atlas › Build › Compare project options …* puts the options of all configurations and platforms side by side (one row per option, one column per configuration and platform, the effective value in the cell, its origin on hover), marks what differs, offers “only differences” and a search, and compares two projects of the project group in the same table; read only, changing stays in the IDE project options
- **Show project changes:** *Atlas › Build › Show project changes …* lists in plain words what changed in the project file since the last commit (Git or SVN; without version control since the project was opened): “Conditional symbol `TRACE` removed (Release, all platforms)”, “Unit `Orders.pas` added to the project”, “Version info build: `41` → `42` (all configurations and platforms)”; repeated settings stand in one row with their scope, and what only changes order or whitespace is left out and counted; “Undo” takes a change back in the IDE project options (not saved until you save the project)
- **Without a command-line compiler** (Starter, Community): Atlas detects it at startup, says so once, and project tasks using dcc or MSBuild give the reason instead of failing (`diagnostics.editionCheck`)
- **Project tasks for the whole project group:** tasks (`tasks`) from the `atlas.json` beside the `.groupproj` are available to every project of the group, next to those of the project and of the global file (for the same name project before group before global); the “Run task …” palette shows each task's origin
- **Set up project tasks from existing scripts and CI steps:** *Atlas › Build › Set up project tasks …* searches the project or group folder for scripts (`Tools/`, `Scripts/`, `Build/`, root: `*.ps1`, `*.cmd`, `*.bat`, `*.py`) and for `run` steps of `.github/workflows/*.yml` and `.gitlab-ci.yml`, proposes a name, command, group (`Check-*`/`Test-*` → check/test, `Build-*` → build) and pattern for each, and writes the ticked ones into the `atlas.json` of the group or project without touching anything else in the file (existing names stay; preview of the JSON); on the welcome page "Tasks ▾" offers it for a project that has candidates but no tasks (`taskRunner.suggestSetup`)
- **Project tasks after saving:** a task with `"runOn": "save"` starts 2 s after a file matching its masks (`files`, relative to the folder of the `atlas.json`; `**`, `*`, `?`, a leading `!` excludes; default `**/*.pas`, `**/*.dpr`, `**/*.dpk`, `**/*.inc`) is saved, e.g. `Tools/Check-PackageDependencies.ps1` after a change to `uses` clauses; "Save all" starts each task once, if it is already running it is cancelled and restarted (never queued), the header names the trigger ("after saving Main.pas"); not during a build, the debugger or a compiler check, what was queued runs once afterwards; master switch `taskRunner.runOnSave`
- **Report long builds:** If a build takes longer than `build.notifyAfterSeconds` (default 20 s, 0 = off) and the IDE is not in the foreground at the end, its taskbar button flashes and Windows shows a notification with the result, duration and the number of errors, warnings and hints; a click brings the IDE to the front and jumps to the first error message. Atlas background checks never report.
- **DUnitX tests** from the editor, including **only the tests affected** by a change; changed tests show their old result as **outdated**, methods show **which tests cover them** (“3 tests · passed”), failures sit at the **failing assert** with “expected 4, got 3” and can be **compared side by side** (JSON/XML indented; the status bar shows the **test status** (“Tests 41/42” with a traffic light, click runs the failed tests again); **approval files** with the helper unit `Atlas.Testing.Approval`, accepted with one click and cleaned up by command, “Compare” right in the hover, on the test mark and on the welcome page); the helper unit `Atlas.Testing.Wait` (`TWait.ForCondition`) waits for a condition instead of a fixed `Sleep` (rule `dunitx-fixed-sleep`); check rules find `[TestCase]` values that do not fit the method, test classes that are never registered or whose unit is in no test project, asserts that hide the values or swap expected and actual, fields created in Setup but not freed in TearDown, test programs without a **leak monitor**, and misused attributes (`[Ignore]` without a reason, empty `[Category]`, fixtures without tests, duplicates); every test mark shows its **duration**, **slow tests** turn yellow, and so do tests with a **memory leak** (leaks at program end are listed after the run); the **Atlas Tests** window lists all tests of the test project with state, filters and multiple selection to run or debug, **opens by itself when tests fail**, and shows the **log of each test** (DUnitX log and console output of exactly that test, file references clickable; helper unit `Atlas.Testing.Log`), plus **test lists** as tabs (fixed or with rules such as “category is not Benchmark”, in the project for the team or only for me, run from the palette or with a key); **flaky tests** (green, red, green again with an unchanged body) get a yellow mark “flaky (3 of 10 red)” and their own filter with the history of the last runs; **edit `[TestCase]` cases as a table** (add, delete and move rows, checked while typing, last run per case, run or debug a single case); optionally the affected tests **run in the background on every save**; **test coverage** from DelphiCodeCoverage as bars in the gutter; an experimental **mutation run** changes a method or unit in small places and shows in the gutter whether the tests notice every change
- **Run tests repeatedly or in random order:** run the test at the cursor N times (“run 20× · 18 passed, 2 failed” on the mark) or the tests of a class one by one in a random order with a seed you can repeat, to find flaky tests and hidden dependencies between tests; also from the **Atlas Tests** window, cancellable
- **Benchmarks with repetitions, median and spread:** *Measure benchmark* runs a test (or all benchmarks of a fixture; marked by the category `Benchmark`, `tests.benchmark.category`) once as a warm-up and then 7 times (`tests.benchmark.runs`) through the same series path as above, drops outliers, and shows the median and spread (“median 2.12 s ±0.05”) on the mark and in a table with the change against the last measurement of another commit — “reliable” only if the ranges do not overlap or a rank test confirms it. Results are kept per test and commit on your machine only (the last 20 per test)
- **Traces outside the test folder:** *Run tests and look for traces* (palette, context menu of a test unit, *Atlas Tests* window) runs each fixture on its own through the series path and compares before and after every run the files below `%APPDATA%`, `%LOCALAPPDATA%`, the user profile and the project folder, and the registry below `HKCU\Software` (`tests.traces.folders`, `tests.traces.registry`). The window “Traces of the tests” lists per fixture what was created, changed or deleted (a double click jumps to the fixture); *Remove traces …* deletes only what the tests newly created, after asking with the list. Temp, Atlas, Embarcadero, output folders and `tests.approvalFolder` are always allowed (`tests.traces.allow` adds more); the search only reads and stops after 200,000 entries or 30 seconds
- **"Atlas Tests" window** (*View › Atlas*): all tests of the test project as a tree with state, duration, filters and multiple selection, your own **test lists** as tabs and the **log per test** (`Log`, `Status`, `WriteLn`); it opens by itself when a run fails
- **Leaks per test:** with the DUnitX leak monitor, a test that does not free its memory is shown yellow at its mark and with the byte count in *Atlas problems*; **untested methods:** “7 of 12 methods tested” on the unit line, a click lists the rest
- **Test coverage** from a DelphiCodeCoverage report as bars in the gutter (green run, red not run), plus **branch coverage** (which side of an `if`, `case` or `while` never ran, derived from the line report); *(experimental)* **mutation run** that checks whether the tests notice small changes to the code
- **Slash commands for tests:** `/mock`, `/testcase`, `/dump` and `/assert` create mock classes, test cases, variable dumps and asserts that fit the type
- **Create a test case from the unit:** a code action on a method adds a draft with the call and placeholder checks to the test unit and creates the unit if needed
- **Test units mirror the main project:** `testUnits.folder` = `Tests/{path}` creates the test unit of `Source/Core/Foo.pas` as `Tests/Core/Foo.Tests.pas` (`testUnits.sourceRoot`, also `{namespace}`)
- **Set up leak check …** in the project context menu: shows what leak hunting still needs (FastMM4/FastMM5 found, first unit in uses, report on shutdown, defines and DLL of the Debug configuration) and sets up the chosen variant with a preview, for the Debug build only (`tests.leakSetup`)
- **Test from a debug stop:** "Create test …" in the exception bar turns the values of the stop into a DUnitX test that works or expects the exception
- **Debugging:** values in the hover and inline, visualizers, evaluate window, variables window (autos, locals, watch also per class or unit, search also in children), smart step into, call stack window with named parameter values, search and comparison with the last stop; run time since the last stop at the end of the line; **mark objects** with a label that shows up wherever the same object appears again; return values after F8 and Shift+F8 *(experimental)*; **parallel watch** evaluates expressions in all threads at once
- **Findings step aside while debugging:** as long as a program runs in the debugger, Atlas hides the wavy lines, the error text at the line end and the findings in the hover, so debug values and IDE tooltips stay visible; the findings window and counters stay (`problems.hideWhileDebugging`, on by default)
- **Breakpoints:** own "Breakpoints" window with search, tags and hit counts; breakpoints on methods by pattern, only for one object, **break when a field changes**, rules (dependent, hit condition, thread, **only when called from a given method**), named sets, check before starting; they move with the code, “run to here” by clicking the gutter; drag the execution point to set the next statement *(experimental)*
- **Break on data access:** stops when the program runs SQL or sends an HTTP request, optionally only when a pattern matches (`*FROM Customers*`, `POST */api/order*`); FireDAC, dbExpress, ADO, Zeos, `THTTPClient`, `TNetHTTPClient`, `TRESTRequest`, `TIdHTTP` and own classes; the bar shows the SQL with parameters or method and URL, “Only log” writes to the messages instead (`debug.dataBreaks`)
- **“Why am I here?” and predicting conditions:** at a stop, the surrounding `if`, `while` and `case` show the values of their conditions, the upcoming ones the predicted results; skipped branches are dimmed
- **Values in the debug hover:** expand them (changed values highlighted, old value behind), **change** them directly (F2) and **pin** them
- **Docked console output** (experimental, `debug.captureConsole`): stdout and stderr in the window “Atlas: Console output” with an input field and clickable locations, also with the debugger and breakpoints from the first line
- **Restart** with Ctrl+Shift+F2 (stop, build if changed, start, back to the same place), **reattach to a process** (Shift+Alt+P) and **debug several programs together** (launch groups `launchGroups` in `.atlas`)
- **Exceptions:** history window, exception bar, stop or continue by message text, rules by class and location (also for the team in `.atlas`), just my code, access violations explained, module of the fault address (program, RTL/VCL, Windows, third-party DLL), known errors from the issue tracker with open, comment and new issue
- **Threads:** what is waiting for what (wait point of every thread, deadlock patterns such as `WaitFor` against `Synchronize`), parallel stacks of all threads as a tree, other threads in the gutter (flag, experimental: freeze), experimental: where a method queued with `TThread.Queue`, `Synchronize` or `TTask.Run` came from
- **Event log while debugging:** debug output, modules and threads with filter (also regex), colors by pattern and jump to `File.pas(123)`
- **Profiler** (experimental): “Run with profile”, or “Start/stop profile” while debugging, samples the call stacks of all threads at a fixed interval without stopping the program; the window “Atlas: Profile” shows the most expensive methods with self and total share and hottest line, optionally own code only and the comparison with the previous run
- **Logpoints:** breakpoints that do not stop but write text with placeholders such as `x={x}, total {Total:0.00}` to the event log (Shift+F5, diamond in the gutter)
- **Leak and crash reports:** paste a FastMM log or a madExcept, EurekaLog or JclDebug report; the stack appears clickable in the message view, the creation or crash site as a diagnostic in the editor, and the map file resolves addresses without debug information
- **Analyzing the diagnostic package:** the AI assistant evaluates the package of “Report a problem” (or `atlas.log`) with `analyze_report`: hangs grouped by cause, each group *new*, *known (#issue)*, *fixed in version x* or *not Atlas*, plus “Not solvable in Atlas”; every release ships the known causes as `known-hangs.json`
- **Who frees this?** On request every `T.Create(…)` shows who frees the object: green “freed in Destroy, line 48”, “freed in finally”, “owner Self”, “owned by FList” or “reference counted”, yellow “passed to Registry.Add”, “returned to the caller”, “freed in Weg”, “taken over by THolder.Create” or “only lent to StrBreakApart” (Atlas reads what a routine in another unit does with the object from the symbol index), red “never freed” where a leak rule reports; a click jumps to the release, the tooltip explains how Atlas got there (`editor.ownershipHints`, off by default)
- **“No source” window:** when the debugger stops in code without source, a small window names routine, module, reason (debug DCUs off, `{$D-}`, DCU only, not in search path, system code) and ways out
- **“Atlas leaks” window:** when the program reports leaks at the end (message box of `ReportMemoryLeaksOnShutdown` or FastMM log), Atlas lists them per name compared with the last run (new, grown, known) and the places below: with call stacks the creation site, otherwise the server's rated candidates; Enter jumps there (`debug.leakReport`)
- **Debug note:** “Capture debug state” records the paused state as Markdown (location, call stack, locals, watches, exception, last events, secrets masked), on the clipboard and optionally as a file next to the project (`debug.note`, `debug.note.saveFile`)
- **Close files opened by the debugger:** units the debugger opened while stepping (`System.pas` …) are closed after the session on request or automatically, with “Reopen”; modified files and files with breakpoints or bookmarks stay open; optionally they share one preview tab (`debug.closeOpenedFiles`, `debug.previewTab`)
- **Logpoint history:** logpoints with “Record number” draw their values as a line over time in the window “Atlas: Logpoint history”, per thread, text values as gaps, with min/max/last, click to jump into the event log and “Copy CSV” (`debug.logpoints.recordValues`, `debug.logpoints.recordLimit`)
- **Memory timeline while debugging:** the window “Atlas: Memory” shows private bytes, working set, handles, GDI and USER objects of the program over the session with a mark at every stop; a dragged range shows the growth, “Copy CSV” the timeline (`debug.memoryTimeline`). Experimental: “Count objects” counts live objects per class in the paused program and compares with the previous count, growth on top (`debug.memoryTimeline.objectCount`)

### [IDE comfort](docs/features/en/IDE-comfort.md)

![Atlas welcome page: continue working where you left off, projects with build state, last test results with the failing tests, server status and project history](docs/images/welcome.png)
- **Atlas welcome page** with projects, history, issues and news; "Continue" remembers the work state per issue ("Issues" tab) and resumes it with "Resume" on the branch of the issue
- **Issue tracker** (GitHub, YouTrack) and **version control** (Git, SVN) inside the IDE; "My issues" can show a fixed tracker project or all of them, with working copies per tracker project; "Start" and "Finish" follow the YouTrack state machine and offer only the transitions allowed from the current state; reopened issues get a mark with the reason and "Continue on <branch>"; "Finish" books the tracked time, sets required fields (`issues.endFields`) and writes in the order of the workflow rules (time, fields, comment, transition), with step display and resume after a rejection; the status panel shows the state of the current issue ("ATL-2052 · In Progress · 1:25") with the allowed transitions, "With comment …" and "Finish …" on click, and the command palette offers the same transitions (`issues.statusState`); if the issue is in no running sprint of the board, "Start" asks whether to add it (`issues.sprintOnStart`: ask, always, never); "Review…" checks out the branch of an issue under review, builds, runs the affected tests and verifies or hands it back, then returns to your own branch; with GitHub, "Finish" asks how to close the issue (completed, not planned, duplicate of #n or keep open) and closes it with that reason; for "not planned" and "duplicate" Atlas offers no time booking and forgets the saved work state of the issue; if a GitHub issue is in a project, "Start" and "Finish" set its "Status" field there instead of a label (`issues.github.stateTarget`), optionally after adding it to the configured project (`issues.github.project`, `issues.github.addToProject`), and report "#2122: status in project "Atlas 2.1" Todo → In Progress"; with `issues.github.linkBranch` "Start" creates the branch on GitHub, links it to the issue ("Development" section) and checks it out with upstream, and the "Development" tab marks linked branches even when their name differs; with GitHub "Finish" can also push the branch and open a pull request ("Closes #n", target `issues.github.prBase` or the default branch, text from `issues.github.prBody`, labels and milestone of the issue, one reviewer, draft), or names the pull request that is already open; with uncommitted changes or an `origin` that points to a fork nothing is pushed (`issues.github.createPr`)
- **"Create issue …"** with GitHub issue forms: the issue templates from `.github/ISSUE_TEMPLATE` (from the working copy, otherwise from the repository) appear as a "Template" drop-down list with their fields (text, multi-line, drop-down, checkboxes, hints), required fields are checked before sending, and the description looks like the one from GitHub's own form; title prefix, labels, assignees, issue type and projects of the template are taken over, version, IDE, code and finding are filled in (`issues.github.templateFields`, `tracker.templateFields` in the `.atlas`); milestone, issue type and issue fields appear only if the repository has them; "Continue in browser" opens GitHub's form with the values (`issues.create.templates`)
- **Command palette** (Ctrl+Shift+P), notification centre, server window
- **Your own key for any Atlas command** in the *Atlas – Keyboard shortcuts* window: “Also commands without a key” lists every palette command, “Assign …” (or a double-click) records the next key and names any other binding; “Find method …” comes with Ctrl+D (`keys.commands`)
- **All Atlas windows under *View › Atlas***, the debugger and designer windows (*Atlas Structure*, *Event map*) in their own submenus (`commands.viewMenu.windows`)
- **Editor context menu *Atlas*** with submenus (Navigation, Edit, Search and analyze, Findings with count, modules) and right-aligned shortcuts; shows only what fits (Debugging while debugging, Tests in test units, designer with a form), submenus can be turned off one by one (`commands.editorContextMenu.*`)
- **Atlas wizards in *File › New › Other***: *DUnitX test unit for unit…*, *Unit by architecture role…* and *Custom rule…* in the gallery category *Atlas* (`generate.galleryWizards`)
- **Project Manager submenu *Atlas***: *Check with Atlas* for units, folders and projects (multi-selection too, without opening the units), *Unit relations*, *Dependent units (n)* and *Run tests for this unit* (`commands.projectContextMenu`)
- **Robustness:** errors never reach the IDE, safe start, crash cases you can replay

### [Settings](docs/features/en/Settings.md)

![Atlas options in the IDE: one page per module, a tree of all settings of the page with its own search, features of the area with switches and links to the details](docs/images/settings.png)
- **Options page as a tree**, every feature with its own switch
- **Search settings** above the tree (Ctrl+F) and with `@` in the command palette, also by key, synonym or with a typo; Alt+Enter flips quick toggles directly
- **Module switches** for whole areas such as debugging, tests or the issue tracker; each module brings its own settings, which are absent while the module is not installed
- **F1 help** for Atlas: F1 on a finding (editor or "Atlas Findings"), on a setting or in an Atlas window opens the matching documentation page, online or from the local docs (`help.enabled`, `help.source`)
- **Export, import, profiles and reset**
- **Team-wide values** in `.atlas` and `atlas.json`
- **Language follows the IDE** (German or English), including issue tracker, welcome page and debugger; unchanged default texts such as comment snippets follow it too; messages, status lines, completion tags, code templates, server crash notes and the call diagram as well; also the notes on invalid project tasks, the answers of IDE builds for Claude Code and the questions of the pre-commit hook for affected tests; the messages and quick fixes of all rules too; and the server answers: messages, code actions, hovers, MCP answers, reports, the architecture map, the messages of `--check` and the MCP tool descriptions; without `language` in settings.json the server follows the language the IDE actually shows (its loaded resource files, then `Locales` in the registry, then Windows), and `atlas.log` names the detected language and its source

### [Claude Code and MCP](docs/features/en/Claude-Code.md)
- **62 MCP tools** to read, check, build, test, rename and fix Delphi code
- **Refactorings over MCP:** `refactor` lists the refactorings of the context menu at a position with their arguments and runs them with arguments instead of questions (change signature, change type, extract interface, superclass or class, safe delete, move member, type alias …), with a preview of all files and as one undo step in the IDE
- **Boundary cases as test cases:** `suggest_test_cases` reads them from the conditions of a routine (`>= 100` gives 99, 100, 101; case labels, text comparisons, lengths) as `[TestCase]` values; in the IDE “Suggest boundary cases …” shows them as a list and writes the picked ones into the test unit, with your expected values or “Take today’s result” from a run
- **The started issue for AI assistants:** after "Start" the plugin stores the issue with checklist, code references, description and latest comments next to the commit prefix in the Git directory; `get_current_issue` reads it without tracker access and without a token. When someone ticks an item in the tracker, it shows there after the next refresh (`issues.shareWithAssistants`, on by default)
- **Explain compiler messages:** `explain_compiler_message` gives the cause of messages like E2010 at their place, the known Delphi pitfall behind it (e.g. two identical method reference types under Delphi 12, `TMonitor` from `Vcl.Forms`, `Exit([...])`), the Atlas rule that catches it while typing and a safe fix as a diff; `build_project` and `get_last_build` point to it
- **Last test run without a new run:** `get_last_tests` returns what the IDE saw in the last test run: red tests with file:line, expected and actual, log excerpt and the marks newly red, green again, flaky, leak and stale (`tests.lastRun`)
- **Find implementations:** `find_implementations` lists all bodies of an interface or virtual method with their kind (implemented, overridden, abstract, method resolution, delegation via `implements`), optionally with the body; "Go to implementation" in the editor now also finds method resolutions and delegation
- **Does this already exist?** `find_symbol` with `signature` instead of `name` searches routines and methods by parameter and result types: `fn(string, string): TArray<string>`, `*` for any type, `...` for further parameters, `order: "any"` for any order. Types also match via alias, type parameter and ancestor (`TFileStream` for `TStream`); exact hits first. The same as `signature matches 'fn(…)'` in `query_code` and with `fn(` in the server's symbol search and in quick open (Ctrl+P, `quickOpen.signatureSearch`)
- **Where else is this value?** `find_value` finds a number or color in every notation: `$00F0F0F0`, `$F0F0F0`, `15790320`, `RGB(240, 240, 240)`, a constant with this value (also from another unit) and constant expressions like `10 * 60 * 1000` for `600000`; also `%1010`, `1_000`, `#13` and named colors (`clRed`), system colors (`clBtnFace`) on request. Comments and strings do not count, `$FFFFFFFB` and `-5` count as equal
- **Where does this message come from?** `find_output_source` traces pasted output (log line, error message, text from a report) back to the places that can have produced it: "Time limit of 600 s reached." finds `Format('Time limit of %d s reached.', …)` with `%d = 600`. Format patterns with `%d`, `%s`, `%n`, `%.2f` and index (`%1:s`), concatenations, resourcestrings and text tables; an English text leads to the same entry as the German one. Several lines are searched one by one
- **Who sets this field?** `find_references` groups the uses of a symbol by access: writes (assignment, loop variable, `Inc`/`Dec`, `write` of a property), address or passing to `var`/`out`, calls, reads and type references; `access: "write"` shows only the writes and counts the rest, `unit` narrows the units, `format: "json"` gives the access per hit. The LSP answer `textDocument/references` carries it as `atlasAccess`; in the IDE the usages list shows it after the line number (`12 [write]: …`) with the switches “Read”, “Write” and “Calls” (`references.access`)
- **Instructions for AI assistants:** `AtlasServer --write-instructions` writes rule profile, thresholds, naming, forbidden symbols, error rules, protected files and required checks from `atlas.json` as a marked section into `AGENTS.md` (or the files in `assistants.instructions.file`); `--check-instructions` reports a stale section in CI, and in the IDE “Update instructions for AI assistants” updates it and shows the change
- **AI assistants debug in the running IDE:** `debug_start`, `debug_step`, `debug_state`, `debug_evaluate` and more start a project or a single DUnitX test in the debugger, set breakpoints (group `Atlas-KI`, yours stay untouched), step and read stack, locals and values; off by default (`debug.mcp`), calls and assignments need their own permission, a bar in the editor shows who is debugging and offers “Pause for AI” and “Take over”. The assistant picks the project itself: it becomes the active project of the group, a project that is not open is opened after asking (`mcp.openProjects`), and a test without `project` starts its own test project; breakpoints that will not hit come back in the answer instead of a dialog that waits for you
- **Where you are in the IDE:** `get_ide_context` tells AI assistants the open file with cursor and method, the selection, the active project with configuration and platform, the last build and the tabs, so "this method" needs no copying (`assistants.context`)
- **RAD Studio as a connected IDE:** command line assistants connect to the running IDE like to an editor with its own extension (WebSocket on 127.0.0.1 only, one token per session): they see the selection live, open files, read findings and show proposals as a comparison to accept or reject; status field “Assistant connected” with disconnect, “Selection to the assistant” in the context menu (`assistants.link`, off by default)
- **Several queries at once:** `batch` runs up to 10 read-only MCP tools in one call, on one shared index state with a single file comparison; an error affects only its section
- **Search the Atlas docs:** `search_atlas_docs` answers questions like “How do I turn off the breadcrumbs?” or “What does `method-order` do?” from the embedded rule catalog, settings, windows and shortcuts, with the effective severity of a rule and the current value of a setting in the project, also without the repository
- **History of a symbol:** `get_symbol_history` lists the commits that changed a routine or type, with issues, and with Git follows renames and moves into other units by the similarity of the bodies
- **5 prompts** as slash commands, e.g. unit review or commit preparation
- **Hook:** every Pascal file Claude changes is checked right away
- **Call statistics:** `delphi://stats` and `get_server_status` show which Atlas tools the AI assistant calls, how often they fail and how slow and large their answers are; a 30-day history names tools that never come up; the tab “AI assistants” in AtlasMonitor and in the IDE window “Atlas server” shows the same numbers for all running AI assistants and marks conspicuous error rates (`mcp.statistics`, stays local)
- **AI assistant active:** the Atlas status field shows what an AI assistant is building or changing through the IDE; a click pauses AI assistants (“pause for AI”, `assistants.banner`), a right-click opens the Atlas AI log
- **AI changes to unsaved files wait:** instead of refusing, the IDE holds the change until you choose “Save and apply”, “Open as comparison” or “Discard”; if it overlaps your changes, the comparison opens (`assistants.editHoldModified`)
- **AI assistants ask in the IDE:** `ask_user` shows a question as a window with answers to choose from or an own answer; “Later” puts it into the status field (`assistants.questionsInIde`); `rename_symbol` and `fix_findings` ask before risky writes, through the AI client (MCP elicitation) or the IDE (`mcp.confirm`)
- **Atlas AI log:** a dockable window lists what AI assistants changed, built and asked in this session and what the IDE refused; difference per change or for the whole session, revert a change as one undo step (`assistants.log`)
- **Several AI assistants:** every job names its assistant with name and session, also two processes of the same client; the AI log shows it in the color of its session and filters per assistant, and changed lines carry a gutter mark in that color until the file is saved (`assistants.editMarks`)
- **Findings after the change:** the writing MCP tools append the new and fixed findings of the changed files to their answer (`delphi://edits/last` for the last change)
- **Protected files:** `assistants.protected` in `atlas.json` names files AI assistants must not change (generated units, `CHANGELOG.md`), with reason and the right way; the writing MCP tools refuse such changes without writing anything, the hook refuses or reports them

### Planned

Tracked as issues, order in [docs/Roadmap-Entwurf.md](docs/Roadmap-Entwurf.md) (German):

- 2.5: tests and build
- 2.6: team: issue tracker, version control, CI
- 2.7: form designer, architecture, settings and help
- 2.8: AI
- 3.0: platform, including AtlasServer on Linux

## Installation

### IDE plugin for RAD Studio 13 and 12

1. Clone the repository and open `Atlas.groupproj` in RAD Studio.
2. Build `Atlas.Text`, `Atlas.Common`, `Atlas.Windows`, `AtlasServer` and `AtlasUpdate` for **Win64** (all for the same platform). Result: `Output\Win64\Debug\Bin\AtlasServer.exe` and `AtlasUpdate.exe`. Alternatively take `AtlasServer.exe` from a [release](https://github.com/xKnockOut/Atlas-IDE-Expert/releases); the server does not depend on the Delphi version.
3. Build the core package `Atlas.IDE.Base` and then the module packages `Atlas.IDE.<Module>` ([Structure](#structure)) with the Delphi version the plugin is meant to run in: **Win32** for the classic IDE, **Win64** for the 64-bit IDE. Result: `Output\Win32\Debug\Bpl\Atlas.IDE.Base370.bpl`, `Atlas.IDE.Debugger370.bpl` … (Delphi 13; Delphi 12: `…290.bpl`, 64-bit IDE: `Output\Win64\…`).
4. *Component › Install Packages › Add*: first `Atlas.IDE.Base`, then each module you want. A module needs the core package and nothing else; one that is missing or switched off (`debug.enabled` …) simply takes its features with it. If modules later disappear from the IDE’s “Known Packages”, Atlas reports it at startup with “Register again” and logs every change of the list ([details](docs/en/RAD-Studio.md)).
5. If the server is neither in `Output\…\Bin` nor next to the BPL: *Tools › Options › Third Party › Atlas*, field "Atlas server". The page shows whether the server is found.
6. Restart Delphi once: Atlas switches off the IDE's Help Insight, structural highlighting and tooltip expression evaluation (ToolTip Watches) so nothing appears twice; the IDE reads these switches only at startup. Atlas also hides the IDE's navigation toolbar while the breadcrumbs are on, and takes over a file's IDE bookmarks 1–9 when it is first opened (`bookmarks.quick.importIde`; they are removed in the IDE). If the packages are removed while the IDE keeps running, Atlas gives the three switches and the navigation toolbar back ([details](docs/en/RAD-Studio.md)). If CnPack, MMX, Castalia or Code Insight Plus is loaded, the setup checklist names which of their features show the same as Atlas; Atlas switches nothing off there.

Details and troubleshooting: [docs/en/RAD-Studio.md](docs/en/RAD-Studio.md).

### Supported versions

- RAD Studio or Delphi **13 Florence** and **12 Athens** (12.0 or later). The plugin is built with exactly the version it runs in; the BPL carries the package version in its name (`370` for Delphi 13, `290` for Delphi 12) so both can sit side by side.
- Classic 32-bit IDE (Win32 BPL) and the 64-bit IDE from Delphi 12.3 (Win64 BPL).
- Windows 10 and 11.

So far it is built and checked only with RAD Studio 13 in the 32-bit IDE. What remains unchecked without a Delphi 12 installation and the 64-bit IDE is listed in [docs/en/RAD-Studio.md](docs/en/RAD-Studio.md#unverified).

### Claude Code and without an editor

- **Claude Code:** MCP tools and LSP as a plugin, see [Editors/ClaudeCode](Editors/ClaudeCode/README.en.md)
- **CI and command line:** `AtlasServer.exe --check`, see [Linter mode](docs/features/en/Command-line.md#linter-mode)
- **Identical bodies across units:** `AtlasServer --check . --check-duplicates` finds routines whose body (without comments, whitespace and case) is identical to one in another unit and compares them with the baseline `atlas-duplicates.json`; new copies and removed copies still in the baseline fail the build. In the editor the same comparison is the rule `duplicate-routine-body` (profile strict, can be switched off)
- **AtlasMonitor (Windows):** standalone window with an icon in the notification area for all running Atlas servers (IDE, MCP, command line): state dot (idle, working, not responding), details, stop a server (with a warning while the profiler is sampling a program), open its log, clear the index cache, start with Windows (#1901). Every server writes `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` every 5 s (`server.statusFile`). Settings in `%APPDATA%\Atlas\monitor.json`. Tab **Check** (#1900): every CLI command without the IDE (check with all options, metrics, todos, format check/write, fix with dry run, affected tests, architecture save/compare, hotspots, query, replay) on a target list (folders, .dproj, .groupproj, files; on/off, save/load). Each target runs as a hidden child process with progress, cancel and a job that ends all runs when the monitor closes; findings with filter, double click opens the editor, export as HTML or SARIF, "Copy command". Architecture and hotspot pages show in the **Report** tab (WebView2, otherwise the default browser).
- **Claude Code in the cloud (Linux):** the environment's setup script and the SessionStart hook install the server as `AtlasServer` (and `AtlasServer.exe`) in `/usr/local/bin`, prebuilt from the `cloud-linux` pre-release or built with Free Pascal; setup in [Editors/ClaudeCode](Editors/ClaudeCode/README.md#in-cloud-sitzungen-linux) ([Building on Linux](#building-on-linux))

More: [docs/en/Installation.md](docs/en/Installation.md).

## Documentation

- [Features](#features) in detail: one page per area under [docs/features/en](docs/features/en/)
- [Installation](docs/en/Installation.md) for RAD Studio, Claude Code and the command line
- [IDE plugin](docs/en/RAD-Studio.md): every feature in detail
- [Settings](docs/en/Settings.md) of the plugin
- [Configuration](docs/en/Configuration.md) of `atlas.json` (generated from the schema's `x-description-en` with `pwsh Tools/Update-ConfigDoc.ps1`)
- [Rules](docs/en/Rules.md) (generated from the rule catalog with `pwsh Tools/Update-RuleCatalog.ps1`)
- [MCP tools](docs/en/MCP.md) and the [Claude Code plugin](Editors/ClaudeCode/README.en.md)
- [Keywords](docs/en/Keywords.md): short help in the hover for keywords and directives
- [Benchmark](docs/en/Benchmark.md) of the performance targets and of the time until a project group is ready (`Tools/Benchmark/ready.mjs`, several runs per version, median and range)
- In German only (developer documents): [architecture](docs/Architektur.md), [changelog](CHANGELOG.md)

Every English page links its German original and vice versa.

## Structure

| Project | Content |
|---|---|
| `Packages/Atlas.Text` | Package, RTL only (free of Windows and VCL); the IDE plugin includes it as source |
| `Packages/Atlas.Common` | Package, free of Windows and VCL: parser, index, check rules, LSP and MCP logic |
| `Packages/Atlas.Windows` | Package for Windows-specific functions, free of VCL |
| `Packages/Atlas.Linux` | Linux counterparts of the server's Windows adapters, source only, for the Free Pascal build |
| `Application/AtlasServer` | The server (console program, speaks LSP over stdin/stdout, MCP with `--mcp`, linter with `--check`) |
| `Application/AtlasUpdate` | Installer and updater (#1519): `install`, `prepare`, `apply` |
| `Application/AtlasMonitor` | Window and notification area icon for all running Atlas servers (#1901), checks without the IDE (#1900), VCL |
| `Packages/Atlas.IDE.*` | The IDE plugin: a core package and module packages (below) |
| `Tests/Atlas.Tests` | DUnitX tests |
| `Tests/Atlas.Plugin.Tests` | DUnitX tests for plugin units that use the Open Tools API (runtime packages `rtl;vcl;designide`) |

### Packages of the IDE plugin in the structure

All are design-time packages, built for Win32 (classic IDE) and Win64 (64-bit IDE from Delphi 12.3), with layers `Atlas.Core.*`, `Atlas.UI.*`, `Atlas.IDE.*`. Every module requires only `Atlas.IDE.Base`, never another module; Base knows no module. Each module brings its settings in the options dialog as its own section, module switch included: with only `Atlas.IDE.Base` installed, *Tools › Options › Atlas* shows only the settings of Base.

The list of packages with scope and switch is above under [Packages of the IDE plugin](#packages-of-the-ide-plugin).

`TAtlasMainThread` tracks queued main thread entries per module: when a module unregisters or its package is unloaded, its waiting entries are dropped instead of running later in unloaded code.

The main thread does not wait for the server while you type or click: slash commands, `///` scaffolds and "Switch to test unit" (also from the code lens) ask in the background. The diagnostics window does not count open modal dialogs as main thread load, and for a slow call it names the server request the main thread waited for. In the server, reading commands (switch to test unit, interface cost, metrics, TODOs, unit relations, editor marks, unit search and others) run concurrently, so hover, completion and diagnostics no longer queue behind a long command.

How a module registers, which contracts it uses and the rules for loading and unloading: [docs/Architektur.md](docs/Architektur.md) (German, section "Module und Verträge des Plugins"); each unit is named after its package (`<Package>.*`). Roles, naming and import rules: [docs/Architektur.md](docs/Architektur.md); the implemented features per area are in [docs/architektur](docs/architektur).

## Requirements

- Delphi 12 Athens or newer; currently built with RAD Studio 13 (Win32 and Win64). The IDE plugin must be built with the Delphi version it runs in; the server is independent of it.
- The test project is set up for Win64 only, because DUnitX is available only as a Win64 library in the Starter edition
- DUnitX (included in RAD Studio, IDE environment variable `$(DUnitX)`)
- PowerShell for the check scripts

## Building

Open `Atlas.groupproj` in the IDE and **Build All**. The order Text → Common → Windows → server → AtlasUpdate → AtlasMonitor → `Atlas.IDE.Base` → module packages → tests is set in the project group. Text, Common, Windows and the server must be built for the same platform, otherwise the server does not find the package units. The plugin packages are set up for Win32 (classic IDE) and Win64 (64-bit IDE from Delphi 12.3); which BPL is loaded depends on the IDE.

On the command line (RAD Studio command prompt or after `rsvars.bat`):

```bat
msbuild Atlas.groupproj /t:Build /p:Config=Debug /p:Platform=Win32
```

Output goes to `Output\<platform>\<config>\` (`Bin`, `Bpl`, `Dcp`, `Dcu`).

### Building on Linux

Only the server, only for Claude Code sessions in the cloud and other Linux machines without Delphi:

```bash
Tools/Linux/Build-AtlasServer.sh --install /usr/local/bin
```

The script first takes the prebuilt program from the `cloud-linux` pre-release (workflow `linux-server.yml`, state of main) if it matches the source. Otherwise it fetches Free Pascal trunk at a pinned commit from the same release or builds it once (about 10 minutes, under `~/.cache/atlas-fpc`), prepares the source with `Tools/Linux/Convert-ForFpc.py` and compiles to `Output/Linux64/Bin/AtlasServer`. If the source has not changed, it does not rebuild. Platform adapters live in `Packages/Atlas.Linux`; `Platform.Server` picks them. The Linux build does not replace the Delphi build before a merge.

A fresh checkout also starts without a symbol index; building it takes about 90 seconds per plugin package. `Tools/Linux/Fetch-IndexCache.sh` (call it after `Build-AtlasServer.sh`, e.g. in the setup script of the cloud environment) loads the index of `main` from the same release (`AtlasIndex-f<format>-x86_64-linux.tar.xz`) into `~/.cache/Atlas`; afterwards the server reads only the units again whose content differs from `main`, and `AtlasServer --check` reports "Symbol index: 6547 units in 6.4 s (6547 from the cache)" on stderr. The index names files with absolute paths, so it applies only under the folder it was built in (`/home/user/<repository>`, where cloud environments check out); a checkout elsewhere, another cache format, no network or a damaged file leaves everything as before, without an error. In CI the three parts of the plugin package check restore and save the same folder with `actions/cache` (`Tools/Linux/Check-PluginPackages.sh --index-cache <folder>`). `Tools/Linux/Fetch-IndexCache.sh --help` lists the options (#2995).

Without any Delphi installation, `AtlasServer --check X.dproj` and the editor take the Delphi version the project expects: `delphiVersion`, otherwise the one matching `<ProjectVersion>` of the .dproj, otherwise the newest known one. It sets only `CompilerVersion`, `RTLVersion` and `VERxxx` (no library paths), so `{$IF CompilerVersion >= 36}…{$ELSE}…{$ENDIF}` keeps only one branch, as in the IDE (#1321).

## Testing

The DUnitX tests run without an open IDE, after building `Atlas.Tests` and `Atlas.Plugin.Tests` (Win64; the second one holds the plugin units that use the Open Tools API and starts with the BPLs of the IDE, so run it from a RAD Studio command prompt where `BDS` is set):

```bat
Tests\Tests.bat              :: functional tests without benchmarks
Tests\Tests.bat benchmark    :: benchmarks only (category Benchmark)
Tests\Tests.bat alle         :: both
```

Without Delphi, the platform-independent tests (Atlas.Text, Atlas.Common, the plugin core) run on Linux with Free Pascal; every pull request does this as well (`linux-server.yml`):

```bash
Tools/Linux/Test-Fpc.sh      # test units from Tools/Linux/FpcTests.txt
```

The list only contains test units that pass completely under FPC. A new test unit without Windows or VCL dependencies belongs in it. Without a Delphi runner, `server.yml` reports the Delphi run as neutral; pull requests into `main` or `release/*` then fail.

Check scripts (also run as GitHub Actions):

```powershell
pwsh Tools/Check-PackageDependencies.ps1   # packages keep their dependencies and module boundaries
pwsh Tools/Test-PackageDependencies.ps1    # self-test of the module boundaries with deliberate violations
pwsh Tools/Check-ConsoleOutput.ps1         # no Write/Writeln to stdout
pwsh Tools/Check-TestCoverage.ps1          # every unit with logic has tests, every test unit runs
pwsh Tools/Check-WindowHosts.ps1           # dock windows and editor bars use their shared hosts
pwsh Tools/Check-ProjectFiles.ps1          # project files readable by MSBuild (source build for Delphi 12)
pwsh Tools/Check-RuntimeChecks.ps1         # every project has range and overflow checking in its Debug build
```

Check MCP tools without Claude ([docs/en/MCP.md](docs/en/MCP.md#developing-and-testing-tools)): `pwsh Tools/Test-McpTools.ps1` calls every tool with its example from `Tools/Mcp/Werkzeug-Beispiele.json` against the reference project and writes the raw JSON-RPC recording; `pwsh Tools/Start-McpInspector.ps1` opens the MCP Inspector (browser, `-Tui`, or `-Method` for a single call).

Self-test in the running IDE (#3638, [docs/Selbsttest.md](docs/Selbsttest.md), German): scenario files in `Tests/Ide/Scenarios/*.json` (schema `schemas/selftest-scenario.schema.json`) open a file of a demo project, press keys or run Atlas commands and compare what Atlas shows with expectations; the other modules offer read-only probes (`Atlas.IDE.Base.Foundation.SelfTest`). The module `Atlas.IDE.SelfTest` is installed in the test profile only and is not part of the release package.

`Tests/DccFaelle` holds minimal cases for the compiler rules: each one states whether dcc reports it or compiles it. `pwsh Tools/Build-DccFaelle.ps1` builds them through `Tools/Build-Ide.ps1` (Win32 and Win64) and writes the dcc messages per case to `Output/DccFaelle-Ergebnis.txt`; the rules must not be stricter than that result (#1328).

`Tests/Compilermeldungen` has one case for every dcc warning, hint and error that Delphi 13 can be made to report (471 cases; codes without a case are listed in `ohne-fall.txt`). `pwsh Tools/Build-Compilermeldungen.ps1 -IdeProfile <profile> -AtlasServer <exe>` builds each case on its own through `Tools/Build-Ide.ps1` (Win32 and Win64) and runs `AtlasServer --check` over them; `python3 Tools/Compare-Compilermeldungen.py` writes `vergleich.md` with what Atlas finds, misses or reports with another code. The results of the first Delphi 13 run are checked in under `Tests/Compilermeldungen/Ergebnisse` (Atlas finds 211 of 332 codes; the missing rules are #1369–#1383). Without an IDE, `-Dcc` builds the cases with `dcc32`/`dcc64` of the Delphi version chosen with `-BdsVersion` (`23.0` = Delphi 12), `-ResultFile` keeps that run apart (#1383). Style rules name a compiler code in their message only where dcc reports it: `unused-assignment` names H2077 only for unmanaged types, `uses-cycle` F2047 only for pure interface cycles (F2092 for a unit naming itself), `xmldoc-mismatch` W1205 to W1208 only in the interface section and only for the forms dcc rejects; the comparison counts these rules only by the code in the message. A second Delphi 13 run with variant cases (#1383) showed that dcc does not report W1009 for fields and static methods, H2367 (even with `-JPHNE`), H2440, H2444, W1071, E2373, E2121 and E2287 for the same entry twice, and accepts lines of up to 1222 characters in the IDE; the rules no longer name these codes there, `exports-invalid` leaves variables alone and names E2276 for constants and types, `inline-not-expanded` no longer reports strict private members. With the Community Edition `-Dcc` stops with exit code 3, because `dcc32` there only prints that it does not compile on the command line.

`pwsh Tools/Probe-CompilerXml.ps1` (#2996) is the feasibility probe for `--index-verify`: it builds a small project with a sample unit (constant, enumeration, variant record, visibilities, overloads, `deprecated`/`platform`/`experimental` on class and method, generics, helper, inactive `{$IFDEF}` branch) once per candidate option (`--symbol-report`, `--doc`, `--xml`; through the build IDE or, with `-Dcc`, `dcc32`/`dcc64`; `-WithRtlSource` adds the RTL sources) and writes `Output/CompilerXml/bericht.md`: which XML files dcc writes, which elements and attributes they carry, and which feature of the sample unit they name. `-AnalyzeOnly <folder>` evaluates collected XML files without a compiler.

## Branches

- `main`: next version. All new work lands here.
- `release/X.Y`: bug fixes for the released version, started from its tag. Each fix is merged forward into `main`.

## CI

- `server.yml`: build of the project group through the build script in the runner's environment variable `ATLAS_DELPHI_BUILD` (same parameters and JSON as `Tools/Build-Ide.ps1`; the group contains the Atlas plugin itself, so it cannot be built through `Tools/Build-Ide.ps1`) for Win64 and Win32, including the plugin BPLs `Atlas.IDE.*370.bpl` (core and modules) for the classic and the 64-bit IDE (Win32 and Win64, kept as artifacts), and DUnitX tests (Win64 only). Results as the check "DUnitX-Ergebnisse" in pull requests.
  - The job needs a self-hosted Windows runner (labels `self-hosted`, `windows`, `delphi`) on the developer's workstation. It runs in the signed-in user context, not as a service, in case the build script starts an IDE, and only while that machine is switched on. Without `ATLAS_DELPHI_BUILD` the job fails with a clear message.
  - It runs only with the repository variable `DELPHI_RUNNER=true`; otherwise the job "uebersprungen" says so in the run summary.
  - A new push to the same branch cancels the running build (`concurrency`).
- Building without a command line compiler (Community and Starter Edition): `pwsh Tools/Build-Ide.ps1 -Project <dproj|groupproj> -Platform Win32|Win64 -Mode build|make|check -Json` builds in its own RAD Studio instance with the registry profile `AtlasBuild` and a fixed copy of the Atlas plugin (set up once with `-Setup <Bpl folder>`); your own IDE is never touched. In a running RAD Studio with Atlas, MCP clients build through the tool `build_project`.
- `release.yml`: release for the tag `v<version>`. Without the Delphi runner the release package is missing; `pwsh Tools/Publish-ReleasePackage.ps1 -Version <version>` then attaches a locally built one and enters it in the update installer's version files (#1849, [docs/Release.md](docs/Release.md), German). Both ways sign the version file with the own update key (secret `ATLAS_UPDATE_SIGNING_KEY`); AtlasUpdate checks the signature before every download.
- `package-dependencies.yml`: package dependencies, the stdout rule, Delphi 12 compatibility, rule catalog, configuration docs, no Embarcadero sources in `Tests/`, and Atlas windows and editor bars only through their shared hosts.

## Command line

The server also runs without an editor: linter for pre-commit hooks and CI (`--check`, text, JSON or SARIF), formatter (`--format-check`, `--format-write`), checks on several threads (`--threads`, setting `checkThreads`, #2952), architecture report, code queries, hotspots and affected tests. All parameters: [docs/features/en/Command-line.md](docs/features/en/Command-line.md).

## Important: stdout belongs to the protocol

The server speaks LSP over stdin/stdout. Any additional output to stdout (`Writeln`, unhandled exceptions) breaks the communication with the editor. All diagnostic messages go through `ILogger` (`Atlas.Common.Logging`) to `OutputDebugString`, the log file, `window/logMessage` and, for errors, stderr. After starting, the server redirects the stdout handle and `Output` to stderr, so libraries cannot disturb the protocol either.

## Licences

Atlas is licensed under the MIT licence (`LICENSE`); the end user licence agreement is `EULA.txt` (included in the release package); third-party components with their licence texts are listed in `THIRD-PARTY-NOTICES.md` (generated by `Tools/Update-ThirdPartyNotices.ps1`).

Cache and benchmark corpus stay local, VCL sources are never checked in. The index cache lives under `%LOCALAPPDATA%\Atlas`; the server reads RTL and VCL sources only from the local Delphi installation. `Tools/Check-NoEmbarcaderoSources.ps1` checks in CI that `Tests/` contains no file with an Embarcadero copyright header.
