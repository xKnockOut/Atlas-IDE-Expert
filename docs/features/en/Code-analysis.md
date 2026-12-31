# Code analysis

Back to the [README](../../../README.md)

The server checks every unit while you type. Findings appear:

- as squiggles,
- in the tooltip,
- shortened at the end of the line,
- project-wide in the dockable window **"Atlas Findings"** (Ctrl+Alt+P).

Marks move along while typing.

## Findings window, hover and options page

<a id="window-atlasproblems"></a>
### Window "Atlas Findings"

- Live findings of the file, the current project or the project group
- With a group open, the scope list shows every project of the group below a separator, so the window can show a project without activating it (can be switched off: `problems.window.scopeProjects`)
- Filters per kind, category and text
- Grouping by file, rule or category; sortable columns
- Keys:

  | Key | Action |
  |---|---|
  | Enter | jumps |
  | Alt+Enter | fixes |
  | Space, →, ← | opens or closes the further places of a finding |

- Context menu:
  - suppress, configure, disable and explain the rule
  - "Fix all safe findings of …": bulk fix with a preview per file, deselectable, one undo step per file (`fix.bulk`)
  - "Copy as task for an AI assistant": one or more selected findings as a Markdown task in the clipboard (see below)
  - "Report false alarm …": builds the minimal case for the finding and shows it as an issue text (see below)
- "Open first":
  - the unit in the editor is pinned on top
  - the other open units follow
  - units that are not open come last, dimmed (or shown normally or hidden)
  - optionally the active unit also shows without findings ("No findings")

#### New code only (#2374)

- The switch "◉ New only" next to the scope shows only findings in changed lines, in every scope (file, project, group, single project). A multi-line finding is new if any of its lines changed; all findings of brand-new files are new.
- "▾" next to it chooses the base (`problems.newCode.base`):
  - "Uncommitted changes" (`uncommitted`)
  - "Branch point from the main branch" (`branch`, default): everything since `git merge-base` with the main branch, uncommitted changes included; disabled under SVN, which has no branch point. The main branch is the one from `vcs.projects` (`mainBranch`) or from the team file `.atlas`, otherwise `main` or `master`; the state of `origin` takes precedence over the local one. The status line names it
  - "Last N days" (`days`, N from `problems.newCode.days`)
- Unsaved changes count as new: the server compares open units, also those behind other tabs, by their text in the editor. While you type, the changed lines move along with the findings.
- The status line shows "12 new · 1846 total · Base: branch point from main"; the counters per kind count only the shown findings. The Atlas status bar follows the switch: with "◉" in front of the counters it counts only new findings of the unit, and a click jumps only to those. As long as the changed lines are not determined (server stopped, Git error), it counts all findings without "◉", and its tooltip says why.
- The server determines the changed lines (`atlas/changedLines`, Git or SVN) for the working copy of the file in the top editor (also a submodule or a repository of its own below the project folder), in the background. If the editor shows a library source without version control, or none is open, the last working copy of the project stays, otherwise that of the active project applies. Atlas asks again after saving, after a commit or branch switch, when the base changes and at least once a minute; after a pause in typing only for the changed text, without starting Git or SVN again. If the request fails, the status line says why.
- Without any version control the switch is disabled; its hint says why.
- A finding in an unchanged line caused by a change elsewhere (such as `unused-uses`) counts as old, as with "Focus on New Code" of SonarQube for IDE.

Settings: `problems.newCode`, `problems.newCode.base`, `problems.newCode.days`

#### Further places of a finding (#2569)

- Some rules report further places that explain a finding:
  - `use-after-free`: every free on the way to the access (at most five), `FreeAndNil` included
  - `deref-before-nil-check`: the later nil check
  - `duplicate-declaration`: the first declaration
  - `hides-virtual`: the hidden ancestor method, also in another unit
  - `declared-not-implemented`: the place where the body would go
- Such findings carry an arrow in the window (▸ closed, ▾ open). A click on the arrow, the space bar or → shows one indented sub-row per place below the finding, with a label ("freed in Run") and the place (`Unit.pas:12:5`); ← closes it.
- A click on a sub-row or Enter jumps to the place, also into another unit.
- Sub-rows are not findings: filters, sorting, grouping, counters and "next finding" only know findings; when copying, for multi-select, issue and AI task a sub-row stands for its finding.
- The open state stays while the finding stays, even when its line moves. The baseline key of a finding does not change.
- A finding with exactly one further place in the same file shows "→ line n" after the shortened text at the end of the line.
- The output of `--check` carries the places as well: JSON in the field `related` (`path`, `message`, `range`), SARIF as `relatedLocations`. The LSP server delivers them as `relatedInformation`.

#### Path of a finding (#2574)

- `use-after-free`, `possibly-uninitialized`, `deref-before-nil-check` and `out-param-read` show on which way the problem arises as numbered steps:
  - a condition whose branch is taken ("Condition true", "Condition false", "case branch taken", "no case branch matches")
  - a loop ("loop runs 0 times", "loop is entered", "next iteration", "loop is left")
  - the free (use-after-free) or the place where a value is missing (possibly-uninitialized; for an out parameter the parameter the call leaves unset), and the access
  - for `deref-before-nil-check` the assignment through which X can be nil, the access without a check and the later nil check (#3670)
  - The way is the shortest one; a way with fewer than two steps is not shown.
- In the editor it appears as soon as the caret stands on the finding, or with "Show path" in the hover of the finding:
  - Below the range of each step a line in the colour of its kind (free red, access yellow, others in the accent colour); after the end of the line the number ①②③ with the label.
  - At the top of the editor window the bar "◀ Step n of m ▶ ✕": ◀ and ▶ jump to the line of the previous or next step, ✕ and Esc hide the path. On the same finding it only appears again after the caret has left it.
  - It stays while the caret is on the finding or on a step line; "Show path" keeps it until closed.
- In the "Atlas Findings" window the open finding shows the steps instead of the further places as sub-rows.
- `--check` carries the way: JSON in the field `path` (kind, label, range), SARIF as `codeFlows`; the LSP server as `data.atlasPath`. Baseline keys and suppressions do not change.

Settings: `problems.findingPath`

#### Finding counts per unit (#2571)

- At the top of the editor window a slim bar shows the numbers of the unit: "2 errors · 7 warnings · 12 hints – 9 fixable automatically · 31 in the baseline", and on the right "Fix all fixable" and ✕. Kinds without findings are left out; "fixable automatically" and "in the baseline" only appear once the server has delivered them and they are not zero.
- It appears only after the first complete check of the unit (a partial result of the server does not count), only if there is something to say (at least `problems.unitSummaryMin` findings, hints counted) and not after you closed it for this unit. It sits above the bars that only appear briefly (path of a finding, tour): those stand directly at the editor, the counts do not jump.
- The numbers of errors, warnings and hints come from the same check as the status bar. The server adds how many findings the code action `source.fixAll` fixes safely and how many hits the baseline of the file's project removes (`atlas.server.unitSummary`).
- A click on "errors", "warnings" or "hints" jumps to the first finding of that kind in the editor and opens the "Atlas Findings" window with the scope "Current file" and only that kind. If the window is switched off (`problems.window`), the click only jumps, and a line in the message view says so.
- "Fix all fixable" runs the bulk fix for this unit, with a preview and as one undo step (like `fix.bulk`); hits of the baseline stay. The button is missing while the server reports nothing fixable or the bulk fix is switched off.
- ✕ hides the bar for this unit until the end of the session.
- With `problems.update` = `save` or `manual` it shows, like the status bar, the state of the last check.

Settings: `problems.unitSummary`, `problems.unitSummaryMin`

### Report a false alarm with a minimal case (#2604)

- "Report false alarm …" is in the context menu of the "Atlas Findings" window and on the finding in the hover (rule findings only, not syntax errors).
- The server shrinks the unit to the finding itself: it removes types of other units (replaced by stubs), statements, declarations and methods for as long as the rule still reports. The dialog tells the lines before and after and how many check runs it took.
- "Replace names" (on): comments, strings and names of the project are replaced by neutral ones (types become `TA`, `TB`, fields `FA` …), and the rule still reports afterwards. This includes directives: your own conditional symbols become `SYMBOL1` …, files in `{$I}`, `{$R}` and `{$L}` `File1.inc` …; symbols of the compiler and the RTL (`MSWINDOWS`, `DEBUG`, `VER360`) and switches stay. Without the check mark the case stays verbatim; asking again replaces the text in the dialog, and if that fails the previous case stays.
- The case can be edited in the dialog. "Why is this a false alarm?" becomes a section of its own in the text.
- "Copy issue text" puts the Markdown text (rule, message, line, Atlas version, case, reason) into the clipboard, "Save file …" writes it to `false-alarm-<rule>.md`, "Open in browser" copies it and opens the issue page (`welcomePage.help.reportUrl`) with title and text; if the text is too long for an address, the address carries the short version.
- Atlas sends nothing by itself: something leaves the machine only when you click "Open in browser".
- If the rule no longer reports in the reduced case (its finding depends on further units), the dialog says so and gives the text without a case.
- Server: `atlas.server.minimalCase` (file, rule, position, `neutralize`); it writes nothing.

Setting: `problems.reportFalseAlarm` (default on; off = no entry)

### Findings as a task for an AI assistant (#2570)

- "Copy as task for an AI assistant" in the context menu of the "Atlas Findings" window and the light bulb "Copy finding … as task for an AI assistant" in the editor produce the same text as the MCP tool `explain_finding`.
- Per finding: rule with name, file, line, message, severity and confidence, further locations (e.g. the edges of a unit cycle), a code excerpt of ±8 lines from the editor buffer with the line marked, the rule explanation with before/after.
- The task ends with how the assistant checks its result: `check_code` with the file, for rules with a safe fix also `fix_findings`.
- Several findings: "Fix n findings in m files", grouped per file, overlapping excerpts only once, each rule explained once; at most 20 findings, for the rest a hint to use `check_code`.
- Compiler messages get code, message, excerpt and the hint to `check_code`.

### When the check runs

- `problems.update` (*Tools › Options › Atlas › Rules › Check window*):
  - live while typing, with its own delay `problems.liveDelayMs` in milliseconds (100 to 10000, default 400)
  - on save
  - only on request via "Check file now" (command palette, editor context menu, own shortcut Ctrl+Shift+Alt+P `keys.checkFile`, click on the check field in the Atlas status bar, e.g. "on save · project 91 %")
- The former setting "Check while typing" is carried over

#### Project check after a restart (#3957)

- The project check in the background stores the findings of every file at the end of a run beside the index cache (`project-findings-<format>.atlasidx`) and takes them over at the next start of the IDE or server as long as server version, settings, project files and the unit with its visible uses are unchanged. Only what has changed is checked, plus the project-wide rules as far as they can see the change. In a project with 800 forms the result is there about 14 s after a restart instead of 86 s.
- Atlas always checks open files itself, never from the cache.
- The project check starts only when the index including search paths and library has been read; rules that need types from other units therefore report everything in the first run already.
- After a change to `atlas.json` or the server settings Atlas checks the project again.
- Below the last check run the "Atlas server" window shows how many files were taken over, checked with project-wide rules only or checked completely, and why.
- Only the process that owns the index cache may write. A second IDE on the same project reads the cache and keeps its findings in memory until it ends.
- `check.cache` = `false` turns the cache off for project check, command line and MCP server; "Delete index" or `--clear-cache` empties it as well.

#### Hold back new findings while typing (#2573)

- While you type a new routine, rules report half-finished code (unused local variable, `Result` not set, missing `begin`/`end`). With the live check Atlas holds back **new** hints and warnings in the routine you are typing in until you pause: the underline, the hint at the end of the line, the overview bar, the "Atlas Findings" window and the status bar show them together only then.
- They appear once `problems.typingHoldMs` milliseconds have passed since the last change (default 2000), the caret leaves the routine, you save or you bring another file to the front. If a finding changes while you type and so counts as new, it waits again, but at most twice the quiet time.
- Only what the display does not show yet is held back (the same rule and message count as known), only in the routine you type in (header, local declarations and statement part), and only hints or hints and warnings, as you choose. Errors always appear at once, as do findings in other routines and the rest of the file. The check itself runs as before.
- `0` switches the hold off; with `problems.update` = `save` or `manual` it has no effect (the check does not run while typing then anyway).

Settings: `problems.typingHoldMs`, `problems.typingHoldSeverity` (*Tools › Options › Atlas › Rules*)

### Finding hover

- Shows severity and rule
- Action line "Alt+Enter: fix", "Suppress for this line", "Configure rule…"

### Page "Check rules" in the options

- Per rule group a master switch
- A table with severity, exclusions and options of every rule
- Search and catalog text with examples

### "Check consequences …" in the rule editor (#2602)

- Next to the severity of the selected rule is **"Check consequences …"**. The server checks the project with the rule as currently set (even one that is still off or has another threshold) and shows what would change, without writing anything.
- The dialog shows:
  - findings and files before and after, so lowering a threshold shows the additional findings
  - how many findings have a safe fix, how many lie in test units and how many are already in the baseline
  - up to three findings as samples; a double-click jumps to the place
- The check runs in the background in slices, shows its progress and can be cancelled. The numbers match `AtlasServer --check`: findings minus "in the baseline" are what the check reports.
- Buttons: **"Enable"** applies the setting, **"Enable and create baseline"** also records all current findings of exactly this rule in `atlas-baseline.json` (other rules stay untouched), **"Cancel"** changes nothing. Without a project or a running server a hint replaces the numbers.
- Setting `rules.preview` (*Tools › Options › Atlas › Check rules*, default on); when off, the button is gone.
- Server commands for it: [Command line](Command-line.md#rule-preview-2602).

### "Rule from code …" in the editor (#2609)

From marked code to a ready entry: put the cursor on a call, a type, a constant or into the `uses` clause, then choose **"Rule from code …"** in the editor context menu or the command palette.

- Atlas resolves the symbol under the cursor through the index and proposes:
  - **Symbol:** an entry for `forbidden-symbol` with the qualified name (as the rule compares it), the kind (`routine`, `type`, `constant`, `field`, `property`, `enumValue`) and, if the first argument of the call is a literal or `nil`, `firstArgument`
  - **Unit of the `uses` clause:** a layer for `forbidden-uses` (`layers`: `from` is the namespace of the unit in the editor, `deny` the marked unit)
- The dialog "Rule from example" shows the draft for editing: symbol, kind, "Only with first argument", units (patterns separated by `;`, `!` excludes, e.g. `Demo.UI.*; !Demo.Core.MainThread`), message, replacement and severity.
- While you change pattern, units or exceptions, Atlas counts the draft's findings in the project after a short pause (a probe of only this rule, the same as for "Check consequences …") and shows the first places; a double-click jumps there. The number belongs to the draft alone: after writing, `AtlasServer --check` reports it together with the rule's existing entries, minus the baseline.
- If the marked name has several overloads the dialog says so: `forbidden-symbol` hits all overloads of a name, not only the marked one.
- **"Add to atlas.json"** appends the entry to `rules` of the project file: comments, other keys and existing entries stay, a disabled rule is enabled. With no project open the entry goes into the global `settings.json` with a hint and applies to all projects. On request the rule editor opens at the rule afterwards.
- Setting `rules.fromExample` (*Tools › Options › Atlas › Check rules*, default on); when off, menu entry and command are gone.
- Server command for it: [Command line](Command-line.md#rule-from-example-2609).

### Contradictions and cycling fixes (#2612)

Two things can contradict each other without anyone noticing: a rule option and a plugin setting, and two rules whose fixes undo each other. Atlas names both instead of cycling silently.

- **Rule option against setting** (rule editor): If a feature of Atlas shapes code after a setting and the rule reports exactly the opposite, a note under the rule description shows the value of the rule, the setting and the consequence. The first known case: `method-order` with the option `placement` and *Tools › Options › Atlas › Editor › Order method bodies* (`editor.methodPlacement`). Class completion creates new bodies by the setting, the rule reports them, "Order method bodies" rearranges them by the rule, and the next completion puts them back.
  - **"Set placement = alphabetical"** (the caption names the option and the value of the setting) aligns the option; if the value equals the default of the rule, the option is removed from the file.
  - **"Ignore"** hides the note and remembers it per settings file, locally in `%LOCALAPPDATA%\Atlas\ruleconflicts` and not in the repository.
  - No note if the rule is off or the option or the setting is `off`.
  - Further known pairs are added as an entry of the table `Atlas.IDE.Rules.RuleEditor.Internals.Conflicts`.
- **Cycling fixes** (bulk fix: "Fix all safe findings of …", `AtlasServer --check --fix`, MCP `fix_findings`): The passes run until nothing safe is left (at most three), so findings that only a fix creates get a pass too. If the text after a pass equals an earlier one, two fixes undo each other: the file stays unchanged and the summary names the cycle (`Cycle in 1 file: A ↔ B (file), not fixed`), the preview window shows it at the file.
- A guard test (`Rules.BulkFixGuard.Tests`) fixes the catalog example "With finding" of every rule with `safeFix` using all safe fixes and fails if they cycle: a new pair shows up when a rule is added, not for the user.
- Server command: `atlas.server.fixFindings` (answer per file with `cycle`), see [Command line](Command-line.md).

## Check rules

**423 check rules** in four categories: 277 bugs, 134 code smells, 7 vulnerabilities, 5 security hotspots. Among them:

### Correctness

- `Result` not set
- Possibly uninitialized variables
- Unreachable code
- Unused variables, parameters and assignments
- Declared but not implemented methods
  - also with special forms such as `class constructor`, a short-form implementation `function Foo;`, `Execute()` with empty parentheses, constraints only in the declaration, `asm` or `external` bodies and interface method resolutions
  - these are neither reported as missing overloads nor as unknown directives
- Missing `override`, hidden virtual methods
- Overflows, float comparison
- `raise` in `finally`
- Overlooked precedence of `not` (`not X in Set`)
- Empty statement after `then`/`do`/`else`
- Loops one step too far (`0 to List.Count`)
- Lists changed inside their own loop (`Delete` in a forward loop)
- Objects used after `Free` (with a jump to the release)
- Access before the nil check (`X.Name` before `if Assigned(X)`)
- Fields:
  - freed outside the destructor without `nil`
  - created in the constructor that the destructor never frees
- Destructors that use a field which is still nil after an exception in the constructor
  - e.g. `FLines.Clear` when `TFileStream.Create` raised before
  - quick fix `if Assigned`
- Windows handles from `CreateFile`, `FindFirstFile`, `RegOpenKeyEx`, `LoadLibrary`, `GetDC` or GDI objects that are not closed on every path (quick fix `try … finally CloseHandle`)
- Objects created in `initialization` or a `class constructor` that `finalization` or the `class destructor` never frees
- Constructors and destructors without `inherited`
- `Destroy` instead of `Free`
- `FillChar`/`Move`/`GetMem` on records with strings or interfaces
- `PChar` of temporary strings
- `out` parameters read before they are set
- `Find` on unsorted `TStringList`s
- `DelimitedText` without `StrictDelimiter`
- Changes to the global `FormatSettings` that affect the whole application and all threads (quick fix: a local `TFormatSettings`)
- `Writeln` in programs without a console
- `raise` in destructors
- Duplicate conditions and identical branches
- `case` over enumerations with missing values
- `DisableControls`/`BeginUpdate`/`Screen.Cursor` without `try`/`finally`
- `StrToInt` on `Edit.Text` without a check
- Numbers from the database, registry or text cast to an enumeration without a range check (quick fix with `InRange`)
- `CreateProcess` with a read-only command line such as `PChar('notepad.exe')` (quick fix with a copy and `UniqueString`)
- Access in `OnCreate` to a form that the `.dpr` creates only later
- `on E: Exception` before a more specific handler that is never reached (quick fix moves it up)
- `raise E;` in a handler, which loses the original fault address (quick fix `raise;`)
- `Dict[Key]` without `ContainsKey` or `TryGetValue`
- `Copy(S, 0, N)` and `Pos(…) > -1` (strings count from 1)
- Events like `FOnChange(Self)` called without `Assigned` (quick fix adds the check)
- Items of an owning `TObjectList` freed by hand (double free)
- `TStringList.Create;` without assignment (quick fix with variable and `try`/`finally`)
- `Self` passed as an interface while reference counting can already free the object
  - own reference counting in the constructor, `TInterfacedObject` after `inherited AfterConstruction`
  - quick fix moves the call before `inherited`
- Forms and other components stored as an interface (`Bus.Subscribe(FView as IObserver)`) and then freed without unregistering (quick fix inserts the unregistration before `Free`)
- Comparisons with `Null` whose result depends on `NullEqualityRule` (quick fix `Field.IsNull` or `VarIsNull`)
- Memory from `GetMem` or `New` that is never released (quick fix with `try … finally FreeMem`)
- Objects added with `AddObject` to a `TStringList` that does not own them (quick fix `TStringList.Create(True)`)
- The same field or property assigned twice in a row (`Panel.Left` twice instead of `Left`/`Top`)
- Conditions that are always true or false
  - `if (Count > 0) or True`, `if DEBUG_MODE then` with a constant
  - quick fix removes the dead branch
- Loops without an exit (`while True do` without `Break`, `Exit` or `raise`)
- Loop conditions that never change in the body (`while I < List.Count` without `Inc(I)`)
- Recursion without a stop (a routine that calls itself on every path)
- Swapped arguments of Pos, StartsText or ContainsText
- Integer division assigned to a floating-point number
- Strings, dynamic arrays, interfaces and type parameters in the variant part of a record or after `file of` (quick fix moves the field before `case`)
- Interface GUIDs not in the form `{8-4-4-4-12}` (quick fix generates a new one)
- Interfaces and strings assigned through `Pointer(FIntf) := …`, which bypasses reference counting (quick fix `[weak]` or `[unsafe]`)
- Static arrays and records of 2 GB or more, computed from the declarations
- `noreturn` routines (Delphi 13) that can still return normally at the end of the body or through `Exit`
- Hard casts between classes that are neither ancestor nor descendant of each other (`TButton(mEdit)`)
  - silent for the accessor class trick
  - option `allowTypes`
  - quick fix `(mEdit as TButton)`
- `@S[1]` or `PChar(@S[1])` as the address of the characters (range error for an empty string; quick fix `PChar(S)`)
- Loops that run at most once because every path through the body ends with Exit, Break or raise (option `allowFirstElement` for fetching the first element)
- Format strings that do not match their arguments (`Format('%d', [Name])`, too few arguments, `%q`)
- Several local objects sharing one `try … finally` where an earlier one leaks when a later `Create` fails (`multiple-create-in-try`, #2630; safe fix: set the variables to `nil` before the `try` and move the `Create` calls into it)
- Constructors that call a virtual method whose override in a descendant reads a field that is only set after `inherited` (`virtual-call-in-constructor`, #2623; descendants also from other units through the index, the message names descendant and field)

### Threads

- VCL access from threads
- Locks without `finally`
- `FreeOnTerminate` traps
- `Synchronize` in the destructor
- `threadvar` with strings
- `Application.ProcessMessages` in loops and event handlers
- `TThread.Queue(nil, …)` in packages (quick fix to your own wrapper)
- `Sleep`/`WaitFor` in forms and event handlers that freeze the user interface
- Loops in `Execute` that never check `Terminated` (quick fix adds it)
- `CreateAnonymousThread` without `Start` (quick fix appends it)
- `TTask.Run` without `try … except` whose exceptions get lost (quick fix wraps the body)
- Variables and collections from outside written in `TParallel.For` or in tasks started in a loop without a lock (quick fix uses `TInterlocked` or a `TMonitor` lock)
- Counters increased with `Inc` in `Execute`, `TTask.Run` or anonymous threads without a lock (quick fix `TInterlocked.Increment`)
- Fields that a class writes at least twice under the same lock but elsewhere without one (`field-lock-inconsistent`, experimental; for reference types such as strings, lists and interfaces also unguarded reads; private and protected methods called only under the lock, also through further methods, count as guarded, those called only by constructor and destructor do not count; nested locks and `if TryEnter then` are recognised; further lock classes and helper routines through the `lockPairs` option; `// lock-free: <reason>` at the declaration exempts a field)
- `TThread.Execute` whose body is not fully inside `try … except`: an exception otherwise ends the thread silently (`thread-execute-without-except`, #2632; silent when the class evaluates `FatalException`; quick fix reports through an `ILogger` field)
- Waiting loops that poll a field, property or global variable with `Sleep` instead of waiting for an event (`sleep-polling-loop`, #2626; the message names `TEvent.WaitFor`, `TThread.WaitFor` or `ITask.Wait`)

### Database

- `while not Q.Eof` loops without `Q.Next` on every path (quick fix inserts it)
- `Edit`/`Append` without `Post` or `Cancel` (quick fix with `try … except Cancel`)
- Transactions without `Rollback` on exceptions
  - FireDAC, IBX, dbExpress, ADO
  - quick fix with `try … except Rollback`
- `UPDATE`/`DELETE` without `WHERE` in code, constants and the form file (option `allowTables` for tables emptied on purpose)
- `SELECT *` (off by default; quick fix inserts the persistent fields of the dataset)

### Compiler ahead

Compiler errors while typing, without a build.

#### Display of compiler findings

- When the next build reports the same error on the same line, Atlas shows a single entry marked “Atlas + dcc” and “confirmed by the compiler (E2035)”
  - setting “Confirmed compiler messages”: merge or show both
- The “Compiler” column of the “Atlas Findings” window names the code.
- Under Rules › Compiler ahead:
  - the master switch turns off every rule of the group
  - “Check level T rules” turns off only those that need expression types
- The compiler code in message, column and hover can be hidden.

#### Merge conflicts (#1892)

- When Git or SVN leaves a conflict block in the file (two-way or three-way), Atlas reports one error per block over the whole block (`merge-conflict-marker`) that names both versions, instead of syntax and follow-up errors.
- Quick fixes: “Take my version”, “Take the other version”, “Take both versions” (own version first, without the base), each one undo step. None of them runs on save or as a bulk fix.
- Atlas reads the rest of the unit with your own version: outline, hover, completion and the other rules keep working. Formatting, "Clean up uses" and the slash commands `/fmt`, `/sortuses` and `/cleanuses` change nothing until the conflict is resolved; formatting and the slash commands give the reason.
- Refactorings do not delete the other version: the light bulb menu leaves out actions that touch a conflict block (“Invert condition”, “Complete case” …), and “Remove unit” and “Move to the implementation uses” in the whole file, because only the other version may need the unit. Slash commands there stay in place. Refactorings with a dialog or across files (rename, including units, extract method, change signature, safe delete, order methods …) refuse if an affected file contains conflict markers and name the files; so do the writing MCP tools. The quick fixes above stay available.
- `--check` and the MCP tool `get_diagnostics` also report markers in forms (`.dfm`, `.fmx`), includes and project files (`.dproj`, `.groupproj`).

#### Method headers, interfaces, units

- Method headers in the implementation that differ from the declaration
  - parameters, `const`/`var`, result type, calling convention
  - like E2037, the quick fix aligns either side
- Interface methods missing in a class
  - like E2291, also with a different header or a resolution clause for an interface not listed
  - quick fix declares and implements them
- Units in `uses` the compiler cannot find in the project, search and library paths
  - also as `.dcu`
  - like F2613, with similar names
  - quick fixes for the namespace prefix or a missing search path in the `.dproj`
- Missing files from `in '…'` (also without a project), packages from `requires` and units that use themselves
- Attributes such as `[TestFixture]` that Delphi silently ignores because their unit is missing
  - like W1074, after `{$WARN UNKNOWN_CUSTOM_ATTRIBUTE ERROR}` like E1074
  - quick fix adds the unit
- Unit routines whose body differs from the interface header (like E2037)

#### Statements and labels

- Comparisons such as `Result = 0;` standing as a statement (like E2014; quick fix replaces `=` with `:=`)
- Duplicate `case` labels
  - also through ranges and constants with the same value, and in variant records
  - like E2030, E2027
  - quick fix removes the later value
- `Break` and `Continue` outside a loop, and `Break`, `Continue` and `Exit` that leave a `finally` block (like E2097, E2126; quick fix replaces `Break` with `Exit`)
- `raise;` without an argument outside an `except` block, for example in a local procedure called from the handler (like E2145)
- Misused labels: set twice, never set, not declared, or a `goto` into or out of a `try` block (like E2073, E2074, E2093, E2127)
- Conditions that are not Boolean in if, while and until (like E2012; quick fix adds <> 0, > 0, <> nil or Assigned)
- for-in over types without enumerator (like E2430, E2431)

#### Loop variables

- Loop variables that are assigned in the body, changed with `Inc`/`Dec`, passed as a `var` parameter or are not a simple local variable
  - like E2081, W1015, E1019
  - quick fixes convert to `while` or use `for var`
- Loop variables read after the loop ended normally (like W1037, quick fix converts to `while`)
- `to` loops that never run (`High … to Low`, constant bounds such as `10 to 1`; like H2135, quick fix `downto`)

#### Declarations and class structure

- Fields after methods or properties in the same section, which FPC accepts but Delphi does not
  - like E2169
  - quick fixes move the field up or put `var` in front
- Overloads without `overload` or with identical parameters
  - like E2254, E2267, E2252, E2301
  - quick fix appends `overload;` everywhere
- Identifiers declared twice in the same scope and units listed twice in `uses`
  - like E2004
  - overloaded array properties are allowed, #1383
  - quick fix removes the second one
- `override` without a matching virtual method in the ancestor, on a static or `final` method and classes derived from a `sealed` one
  - like E2137, E2170, E2352, E2353
  - quick fix takes over the ancestor's signature in declaration and implementation, also for typos such as `Destory`
- `Create` on a class with abstract methods that are not overridden
  - like W1020
  - a class declared `abstract` without abstract methods stays silent as with dcc, #1383
  - the message names the open methods, quick fix overrides them in a class of the file
- `inherited Name(…)` on a method that is abstract in the ancestor
  - a warning: the call raises EAbstractError at runtime, Delphi 13 compiles it without E2373, #1383
  - quick fix removes the call
- `Create` through a class reference (`class of TBase`) whose constructor is not virtual, so the base constructor always runs (like E2391; quick fix adds `virtual` and `override` in descendants)
- Declarations dcc rejects for their form alone (rule `declaration-invalid`: E2006, E2024, E2062, E2128, W1029, #1380):
  - `packed` before a simple type
  - result type `file`
  - virtual constructor in an `object` type
  - property without `read`/`write` in an interface or `automated` section
  - equal constructor parameters with C++ output
- Incomplete types as ancestor, in the interface list or as the record's own field (like E2086)
- `sealed` classes with abstract or unimplemented inherited abstract methods (like E2383, E2539, E2540)
- Two default properties with different names (like E2131)
- Field selectors behind class properties (like E2459)
- Assign without a var parameter of the own type (like E2617)
- Varargs without external on Win32 (like E2277)
- Integer and HRESULT interchanged between an interface method and its implementation (like W1008; quick fix aligns the result type)
- Local (nested) routines assigned or passed to a procedural type (like E2094, E2278; quick fix moves the routine to unit level)

#### Properties

- Getters, setters and fields after `read`/`write` that are missing, overloaded, have the wrong signature or a `var` parameter, mix class and instance members or use invalid field selectors
  - like E2168, E2234, E2282, E2271, E2355, E2356, E2174, E2459, E2461, E2562
  - quick fix creates a missing `FName`, `GetName` or `SetName`
- Assignments to a field of a record that a property, default property or function only returns as a copy, and to constants
  - like E2064
  - quick fix assigns through a local variable and writes it back
- Assignments to properties without `write` and reads of properties without `read`
  - like E2129, E2130
  - quick fixes call `Clear` instead of `Count := 0`, assign the field behind `read` or create the setter

#### Calls and arguments

- Calls with too many or too few arguments for a routine without overloads (like E2034, E2035; quick fix opens the parameter hint inside the parentheses)
- Calls of overloaded routines and methods that match no overload, such as a float where only `Integer` and `string` are offered (like E2250)
- Calls that are ambiguous because the overloads only differ in parameters with default values (like E2251)
  - checked only when all overloads are known
- Invalid arguments for var and out parameters: constants, properties, function results and expressions
  - like E2197, E2192, E2036
  - `Slice` on var and out open arrays and string elements such as `S[1]` stay silent as with dcc, #1383
  - quick fix passes a local variable
- `@` before an expression (like E2036)
- Invalid default values of parameters
  - several names with one default, a parameter without default after one with default, `var`/`out` and records
  - like E2237, E2238, E2239, E2268
  - quick fixes split the names or move the parameters with defaults to the end

#### Generics

- Type arguments that violate the constraint of their type parameter (`class`, `record`, `constructor`, interface or base class)
- `T.Create` without a `constructor` constraint and method calls on values of an unconstrained `T`
  - like E2511–E2515, E2568, E2571
  - quick fix adds the constraint
- Generic declarations Delphi rejects (like E2528, E2552, E2553, E2570, E2574; quick fix removes `type`):
  - now also type parameters on constructors
  - a class next to `class`/`record` or two classes as constraints with classes from other units such as `TStream` (symbol index)
  - local routines in generic methods and methods of generic types
  - `type TList<Integer>`
- Calls of generic methods without type arguments whose type parameter cannot be inferred, because it occurs in no parameter or the arguments are a number and a string (like E2531, E2532; level T)

#### Types

- Unknown type names in declarations, casts and pointer targets, and names that are not a type (like E2003, E2005, E2564; quick fix adds the declaring unit to uses)
- `New`, `Dispose` and `SetLength` without a length on dynamic arrays (like E2255, E2256, E2246, E2307, E2308; quick fixes `A := nil` and `SetLength(A, 1)`)
- Operations that need a kind of type the operand surely lacks (`type-kind-required`, #1370):
  - an index, `^`, a dot or `with` on a number, Boolean, character or enumeration (like E2016, E2017, E2018)
  - `^` on classes, records and interfaces (the quick fix removes it before a dot)
  - wrong ancestors of object types, classes and class helpers and record helpers for classes (like E2019, E2021, E2022, E2474)
  - `New`/`Dispose` with constructor or destructor and `TypeOf` on simple types (like E2467, E2019)
  - an instance method called through the class type outside the class and its descendants (like E2076)
  - `Slice` outside an open array argument (like E2193)
  - records in `array of const` (like E2150)
  - classes, records or interfaces in `Write`/`Read` (like E2054, E2055; quick fix `ToString`)
- Dispinterface declarations with an ancestor, without a GUID, with method directives such as `stdcall` or with `read`/`write` on properties (like E2228–E2231; quick fixes remove the ancestor or the directive and insert a GUID)
- Incompatible types in assignment, call, default value and operator (`type-mismatch`, #1369, like E2008, E2009, E2010, E2015, E2033, E2089):
  - `S := 1` with `S: string`, `'a' + 1`, `div` on `Double`, `not` on a string, a record without `class operator` with `= nil`, `<> nil` or `:= nil`, an `AnsiString` passed to `var S: string`, `Integer(1.5)` or an event with a different parameter list
  - only what is certain is reported (no aliases with `{$IFDEF}`, no overloads, no operator overloading)
  - Delphi 13 reports property accessors and `Dispose`/`New` with a length as E2008, so `property-accessor-invalid` and `dynamic-array-misuse` now report that code as well
- These rules compare types like the compiler (#1324):
  - aliases across units (`TIdPort = Word`, `LongInt = Integer`, `IUnknown = IInterface`)
  - unit qualifiers, comments and directives in the header do not count
  - `type A = type B` stays a distinct type
  - constants apply typecasts such as `Cardinal(-1)`

#### Constants and numbers

- Errors in constant expressions (like E2098, E2099, E2011, E1012, W1012, E2102, E2028, E2572):
  - division by zero
  - overflow (already beyond Int64 when all operands are signed, such as `High(Int64) + 1`)
  - ranges like `array[5..1]`
  - values outside the type (an error like E1012, a warning like W1012 only when the value fits the same width with the other sign)
  - constant indexes outside a static array and case labels outside the type of the case expression
  - too large hex literals
  - sets with more than 256 elements and numbers in `{$RTTI}` visibility sets
- Signed and unsigned operands mixed in comparisons or arithmetic
  - Integer with Cardinal, anything with UInt64
  - like W1023, W1024, W1073
  - quick fix converts the unsigned operand to Int64
- Assignments with possible data loss, off by default
  - Int64 or NativeInt to Integer, configurable pairs such as Double>Single
  - like W1072, W1066, integers without a code because Delphi 13 does not report W1071, #1383
  - quick fixes convert explicitly or widen the target's type
- Typed constants that are modified by assignment or as var argument, and 0 instead of nil for pointer constants
  - like W1016, W1017; with {$J-} like E2064, E2197; silent with {$J+} before the declaration, as with dcc, #1328
  - 0 instead of nil: like W1013
  - quick fixes turn the constant into an initialised variable or write nil

#### Strings

- String limits exceeded (quick fixes declare the target as string or split the literal):
  - literals truncated to `string[N]`/ShortString (like W1014)
  - literals over 255 characters before Delphi 12 (like E2056)
  - resourcestrings over 4096 characters (like E2381)
- Conversions between Unicode and ANSI strings (like W1057, W1058, W1059, W1060, W1062, W1050, W1068; silent like dcc after `{$WARN … OFF}`; quick fixes convert explicitly or use `CharInSet`, #1377):
  - implicit to `string` or `AnsiString` in assignments, inline variables and arguments
  - explicit casts after `{$WARN EXPLICIT_STRING_CAST ON}`
  - string constants with characters the ANSI code page lacks
  - `C in ['0'..'9']` with a `Char`
  - `S[1] := 'x'` after `{$WARN IMMUTABLE_STRINGS ON}`

#### Compiler directives

- Conditional directives left open or without counterpart, missing symbols, unknown directives and `{$WARN}` identifiers, unbalanced `{$PUSHOPT}`/`{$POPOPT}` and invalid `{$ALIGN}` values
  - like E2095, E2280, E2279, E2173, W1030, W1078, W1079, E2573
  - quick fixes add `{$ENDIF}`, remove a surplus directive or correct the typo
- Compiler directives that dcc rejects or reports itself (like W1054, H1054, E2222, E2224, E2560, E1030, F1026, E1026, E2245; #1379):
  - `{$MESSAGE WARN|HINT}` with its text
  - `{$WEAKPACKAGEUNIT ON}` with `{$DENYPACKAGEUNIT ON}`
  - `{$DESIGNONLY}`/`{$RUNONLY}` in a unit
  - `{$OBJTYPENAME}` on an alias
  - `{$CODEPAGE}` above 65535
  - missing files from `{$I}` and `{$R}` (searched like dcc: next to the unit, search paths, `DCC_IncludePath`, `DCC_ResourcePath`, library)
  - include files that include themselves

#### Language versions, deprecated symbols, unsafe code

- Character constants above 127 with two hex digits or in decimal (`#$E4`, `#228`) whose character depends on the code page of the compiling machine (like W1063, duplicate case labels E2030; `codepage-char-constant`, #4192, quick fix to `#$00E4`, safe for a string or Char target); silent with `{$HIGHCHARUNICODE ON}`, at range bounds, in `Ord(…)` and where an AnsiChar is meant
- Conditional expressions `X := if C then A else B` in projects that must still compile with Delphi 12 or older (like E2029; quick fix, also for the whole unit, converts to an `if` statement)
- Language features the oldest supported Delphi version of the project does not know yet (if expression, `is not`, `not in`, inline variable, multiline string …; `language-feature`)
  - the yardstick is `minDelphiVersion` in atlas.json, e.g. `"12"` for code that Delphi 12 and 13 must compile
  - code actions and slash commands then do not generate such features
- Symbols and units marked `deprecated`, `experimental`, `platform` or `library` (like W1000–W1007)
  - all four kinds by default as in dcc
  - silent where the `.dproj` (`DCC_SYMBOL_PLATFORM = false` …) or `{$WARN …}` switches the warning off
  - plus the .NET directive `{$UNSAFECODE}` as platform specific (like W1002)
- Unsafe code only where the warning is switched on as in dcc (`{$WARN UNSAFE_CODE ON}`, `DCC_UNSAFE_CAST = true` …; rule `unsafe-code`, #1378):
  - `@` on variables, fields and parameters (like W1047)
  - casts of a `Pointer` to a class (like W1048)

#### Pitfalls that Free Pascal compiles but Delphi does not (#2095, #1345, #1899)

- A function reference in `Exit(ARef)` or in an array literal next to `+` (`FHandlers + [AHandler]`): Delphi calls it instead of taking it as a value (`method-reference-called`, like E2035 or E2010; safe fix `Result := ARef; Exit;`)
- A constant of another class or an ancestor in the class declaration without the class name (`class-constant-unqualified`, like E2003; safe fix)
- An enumeration value `Continue`, `Break`, `Exit` or `Halt` without `{$SCOPEDENUMS ON}` (`enum-hides-keyword`, like E2014)
- `reference to` directly as the type of a field or variable (`inline-reference-type`, like E2003)
- An inherited member such as `Scaled` or `Padding` that hides a routine, constant or variable of the unit inside methods (`member-hides-unit-symbol`)
- `#13` and `#10` replaced separately, which turns `#13#10` into two characters (`line-break-split-replace`)

#### OLE Automation (#1373)

- In the deprecated `automated` section (like E2175–E2182, E2096, E2185):
  - fields, constructors, dynamic and message methods
  - calling conventions other than register
  - duplicate dispids
  - property redeclarations and the clauses index, stored, default and nodefault
  - read or write on a field there
  - records, pointers and sets as types there
- Calls through Variant or OleVariant (like E2160, E2281, E2166):
  - records or pointers as arguments
  - unnamed after named arguments

#### Assembler

- Invalid statements in `asm` blocks (`asm-invalid`):
  - a missing operand
  - registers of different size such as `mov al, ebx`
  - `lea` with a number
  - `db` with a local variable
  - `OFFSET a + OFFSET b`
  - numbers beyond 64 bits
  - a string constant too long for the register
  - division by zero

#### Compiler codes and hints

- The messages name the code Delphi 13 reports (#1382, e.g. E2058/E2059, E2123, W1008, W1019, E1030; with `delphiVersion` below 13 the older W1030)
- `TextFile`, `Text` and the old `object` syntax (`New(P, Init)`, `Dispose(P, Done)`, `Fail`) are known to name resolution, so they no longer give a false E2003
- Compiler hints without a rule of their own (`compiler-hints`, #1381):
  - published in a class compiled without RTTI (like W1055; silent with `{$M+}` or an ancestor with RTTI such as `TPersistent`)
  - `Initialize`/`Finalize` on an `Integer`, `Double` or similar type (like H2243) or on a `PString` instead of `P^` (like H2244)
- `inline-not-expanded`:
  - now also reports H2445 for inline functions whose body uses nothing from other units
  - no longer reports `TList<T>.Add` and similar for System.TypInfo (aliases of System declarations) or cycles for bodies with only built-in types and intrinsics

### Exceptions

- Empty `except` blocks
- Catch-all without re-raise
- Exceptions created but not raised
- Empty `finally` blocks
- Constructors that enter `try` before `inherited Create` (quick fix moves the call before `try`)

### Components and forms

- Missing `inherited`, `Notification`
- Wrong `default` values
- Fields without a form object and vice versa
- Data bindings and data sources in DFM files
- Message handlers (`message WM_SIZE`) without `inherited`
- IDE notifiers without `RemoveNotifier` (quick fix keeps the index and removes it on unload)
- DUnitX tests without any assert
- `[TestCase]` values that do not fit the parameters of the method; test classes never registered, test units in no test project; `Assert.IsTrue(A = B)` instead of `AreEqual` (no values on failure) and swapped expected and actual values, each with a quick fix; fields created in `[Setup]` and not freed in `[TearDown]`, with a fix that frees them (and creates TearDown if needed); `[Ignore]` without a reason, `[Category]` without a name, `[TestFixture]` classes without a single test and duplicate attributes on one element (the fix removes the second)
- `inherited` in the wrong place
  - before freeing own fields in the destructor, after using inherited properties in the constructor
  - quick fix moves it
- `inherited Laden` in the overridden `Speichern` (quick fix uses the own name, option `allowed`)
- Getters that change the state of their object (`Inc(FAbrufe)` in `GetWert`, lazy initialization allowed)
- `Equals` overridden without `GetHashCode` (quick fix with `THashBobJenkins`)
- Records with `class operator Equal` as dictionary keys without a comparer
- Form units without `{$R *.dfm}` (quick fix inserts it) and `{$R}` on a missing form file
- Forms created by `Application.CreateForm` and again by hand (quick fix removes the line from the `.dpr`)
- Handlers in inherited forms that no longer call the ancestor's handler (quick fix inserts `inherited;`)
- Forms that free themselves in their own event handler (quick fix uses `Release` or `Action := caFree`)
- References in the form file to components of another form or data module whose unit is not in the uses clause (`Connection = Form1.Connection`; quick fix adds the unit)

### Runtime environment

- Dialogs (`ShowMessage`, `MessageDlg`, `InputBox`) in console programs, Windows services and DLLs without forms
- `LoadFromFile`/`SaveToFile` and `TFile.ReadAllText` without an encoding (quick fix `TEncoding.UTF8`)
- Writes to `HKEY_LOCAL_MACHINE` (quick fix `HKEY_CURRENT_USER`)
- Elapsed time measured with `Now` (quick fix `TStopwatch`)

### Files and system

- Paths joined without a delimiter (`TPath.GetDocumentsPath + 'export.csv'`, quick fix `TPath.Combine`)
- Hard-coded drive, user and network paths (option `allowUnits`)
- File names compared with `=` instead of `SameFileName` (silent for platform-dependent comparisons with `SameText` and in test units)
- DLL exports without a calling convention or with strings, dynamic arrays, objects or interfaces without GUID (quick fix `stdcall`, option `allowShareMem`)

### IDE packages and experts (#2751, #2752, #2753)

- Package `Register` routines that start work (timers, threads, forms, `Sleep`, also through helpers called only from there) instead of only registering (`register-does-work`)
- Public methods of notifiers, wizards and key bindings through which an exception reaches the IDE without a guard routine or `try … except` (`ota-entry-without-guard`, guard routines configurable, with a fix)
- Hook procedures (`SetWindowsHookEx`) and replaced window procedures (`SetWindowLongPtr` with `GWLP_WNDPROC`, `WindowProc :=` of a foreign control) without an exception boundary, without forwarding (`CallNextHookEx`, old window procedure) or without `UnhookWindowsHookEx` or restoring on teardown (`windows-hook-unsafe`, #4011, options `guards` and `teardown`, with a fix for the boundary)
- Threads that queue with `Queue` on their own thread while nobody removes the entries with `RemoveQueuedEvents` (`queue-without-remove`, with a fix)

### Security

- SQL and command injection
- Path traversal
- Weak cryptography
- Disabled TLS verification
- Insecure HTTP and random
- Trojan Source (bidi control, invisible and confusable characters)
- Control characters and invalid UTF-8 bytes
  - like dcc, Atlas reads a file without a BOM as UTF-8 only if the whole file is valid UTF-8
  - a stray valid UTF-8 pair in an ANSI file does not turn its umlauts into errors
  - `control-char` ignores U+FFFD in comments and reports it in strings only as a hint (#1327)

### Architecture and style

- Forbidden uses, role-based import rules
- Compiler warnings, hints, range or overflow checks switched off up to the end of the unit (option `allow`)
- `with`
- Redundant parentheses and `begin … end`
- Conditions and loops without `begin … end` (quick fix for the statement, the method or the file; silences the redundant `begin … end` rule)
- File header
- Hard-coded strings
- Metric limits (also members per class, lines per unit, units in uses)
- Public fields (optional, quick fix encapsulates them)
- Global variables in the interface (optional)
- Local names that shadow a field or property
  - members inherited from VCL or RTL only where they could be meant, e.g. a `Left` that is only assigned
  - the quick fix uses the project prefixes
- Names without the prefix of the naming convention
  - optional: locals `m`, non-public fields `F`, parameters `A`, constants `c`
  - prefixes from `atlas.json` or `naming` in `.atlas`
  - the quick fix renames declaration and uses, silent for interface implementations
- `if` that only assigns `True` or `False`
- `UpperCase(A) = UpperCase(B)` instead of `SameText`
- Numbers without a name
- Too long lines (optional; over 1023 characters always a warning, over 4095 an error like F2069, #1383)
- Commented-out code (quick fix removes it)
- Money amounts as `Double` instead of `Currency` (optional)
- Long `if` chains over the same string (optional, quick fix `case IndexStr`)
- Public and published methods, constants and properties that no project of the project group uses
  - project-wide via the symbol index
  - silent for packages and libraries, while the index is loading and for RTTI, interfaces and form bindings
- Non-generic `TList`/`TObjectList` read with casts instead of `TList<T>` (optional; the quick fix converts the list to `TList<T>`)
- Likewise `TStack`/`TQueue`/`TObjectStack`/`TObjectQueue` from Contnrs
  - optional
  - the quick fix converts to `TStack<T>` etc., queues with `Enqueue`/`Dequeue`, object stacks with `Create(False)` so ownership stays the same
- Forbidden symbols from `atlas.json` (`forbidden-symbol`, opt-in)
  - routines, types, constants, fields, properties, enum values or identifiers
  - with message, replacement as quick fix, severity and units per entry
  - matched through name resolution (an own method `Writeln` stays silent)
  - edited as a table on the Check rules page
- Redundant type casts such as `TStringList(FLines)` of the same type or `TObject(FStream).Free` (quick fix removes the cast)
- Overriding methods that only call `inherited` (quick fix removes declaration and body)
- A bare `inherited;` in a new method that no ancestor declares (forgotten `override`?, quick fix removes the call)
- A bare `Exit;` at the end of a routine and a bare `Continue;` at the end of a loop body (quick fix removes it; silent in `try` blocks and with conditional directives)
- Long `if … else if` chains comparing the same expression with constants (optional, option `min`; the quick fix converts to `case`)

### Dead code and cycles (#64)

- Circular unit references with the full round trip (`uses-cycle`; pure interface cycles as an error like F2047)
- Routines, constants, variables and types only in the implementation section that are never used (`unused-declaration`)
- Units that only the program names in its uses (`unused-unit`)
- Unused private and public members including public types and global variables
- Keep deliberately unused code with:
  - `deadCode.keepAttributes` (e.g. `[Schnittstelle]`)
  - `deadCode.keepPatterns` (e.g. `Test*`)

### Performance

- `SetLength(A, Length(A) + 1)` in loops (with a known count the quick fix sets the length before the loop)
- String, interface, array and record parameters without `const` that the routine never changes (optional; quick fix adds `const` in declaration and implementation)

## Control and integration

- **Confidence** (high, medium, low) per finding caps the severity
- **Profiles** `standard`, `fast`, `strict`, `security`, `style` or your own in `atlas.json`
- **Inheritance across units (#1326):** the rules
  - see ancestor overloads and properties in other units too
  - tell generic and plain types of the same name apart (`TFoo` and `TFoo<T>`)
  - take type and accessors of a property redeclared without a type from the ancestor
  - read procedure types over several lines (`of object`, `reference to`) completely
  - `Edit` without `Post` is only reported for datasets
- **Suppress** with `// lsp-ignore: rule`, with reports of unused or misspelled suppressions
- **Baseline** for legacy projects: hide known findings, report only new ones
- **Patterns in suppressions and baseline (#2614):** Many identical suppressions usually mean a false alarm of the rule or a missing option.
  - Call: button "Detect patterns …" on the "Check rules" options page (next to "Analyze" at the suppressions) or `AtlasServer --check . --suppression-patterns` (text or JSON, `--min-pattern-size`, exit code 0; see [Command line](Command-line.md)).
  - Grouped per rule over all `lsp-ignore` places (also with a reason after `--`) and all baseline entries.
  - Features come from the syntax tree: what the handler body does (return a value, read a file, write, parse text), the surrounding call with the argument position, a constant value, the kind of statement, folder of the unit and the reason, without numbers and names.
  - Groups with the same features from 10 cases appear in the dialog ("Handler with a fallback value when reading as best as it can" for `catch-all-without-raise`); the lines name rule, cases and features, the right side shows details, example places and the suggestion.
  - Suggestions: numbers into the option `allowed`, a path exception `exclude`, a new option of the rule or "Report the pattern as a false alarm".
  - "Apply" writes the numbers or patterns into `rules` of the project's `atlas.json` (comments and other keys stay), but only where the rule already has the option; otherwise "Copy as issue text" remains (features and suggestion, without paths and names of the project).
  - "Report the pattern as a false alarm …" opens the dialog of [Report a false alarm](../../../README.md#report-a-false-alarm) without a case, with the features as the reason; the button exists only with `problems.reportFalseAlarm`.
  - Nothing is changed or sent before a click. Setting: `ruleChecks.suppressionPatterns` (default on; off = no button).
- **Compiler check after saving** and the messages of the "Build" tab
- **Check search paths and defines** of the active project (card on the Atlas welcome page)
- **Gaps in the index (#2993, `index.coverage`, default on):** If a unit from a `uses` clause is missing in the index (not on the search paths, only as `.dcu`, excluded by `index.exclude`, parse error), some rules stay silent there or check only partly (`unresolved-identifier`, `unresolved-type`, `unresolved-attribute`, `overload-resolution`, `type-kind-required`, `xmldoc-mismatch`). The status field shows "Index: 3 units missing" (a click opens "Atlas setup" with the list and reasons), `get_index_coverage` and `AtlasServer --check . --index-coverage` name reason, users and affected rules, `get_diagnostics` and `check_code` append a hint when something is missing for the checked unit
- **Resolution quality in the status field (#3958, `index.coverage`, default on):** If the index cannot resolve every usage in the project uniquely, the status field shows "Resolution: 96 % of usages unique". A click opens the report per unit in the editor with the most frequent reasons (`with`, Variant, ambiguous overload, generics, inactive branch, missing unit), worst units first. The server counts in the background after building the index and then recounts only changed units, also after a restart; while there is no result yet, the report says so. The line stays away as long as everything is unique
- **Linter without the IDE:**
  - `AtlasServer.exe --check` for pre-commit hooks and CI
  - as text, JSON or SARIF for GitHub code scanning
  - optionally only changed files or lines (see [Linter mode](Command-line.md#linter-mode))
  - `--format-check` and `--format-write` check or apply the formatting rules

Every rule with description and before/after example: [docs/Regeln.md](../../../docs/Regeln.md).

<a id="window-atlasbaseline"></a>
## "Baseline" view with reduction plan and history (#2606)

A window shows how to reduce the baseline.

- Call: "Check rules" options page ("Open baseline view …"), command palette ("Open baseline view"), Atlas menu › Check rules and View › Atlas › "Atlas baseline"; the window docks like the other Atlas windows. With a project group a list chooses the project, otherwise the active one applies.
- The table groups the baseline entries by rule and expands each rule by file and routine; columns: entries, fixable automatically, files and estimated effort. "Fixable automatically" are the hits that `--fix <rule>` would fix without the baseline.
- The effort is an estimate from what the fix would do: safe fix, fix with a choice or no fix; it is not a promise.
- Double-clicking a file or routine jumps to the finding; the details of the row are shown below the table.
- "Fix all automatic ones" (for the selected rules) shows the preview of the bulk fix (`fix.bulk` must be on) and afterwards writes a smaller baseline: the fixed hits disappear, and so do all entries without a hit.
- "Remove entries without a hit" takes out the entries for which the code no longer produces a hit (code changed, rule switched off, file deleted). If the project has no baseline, the view offers "Create baseline".
- The "History" tab shows the size of the baseline per rule over the measuring points of the project history (every build); older points only know the total.
- "Split into tasks" creates a text per rule and package for the clipboard (task list, one entry per rule and package).
- Also without the IDE: `AtlasServer --check . --baseline-report` (see [Command line](Command-line.md)) and `--prune-baseline`.
- Nothing is changed before a click. Setting: `ruleChecks.baselineView` (default on; off = no window, no button, no command).
