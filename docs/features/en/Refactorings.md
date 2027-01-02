# Refactorings and code actions

Back to the [README](../../../README.md)

Alt+Enter opens the code actions; everything is also in the *Atlas* menu and the editor context menu.

## Rename and signature

- **Rename** project-wide with preview, including `.dfm`/`.fmx` and automatically named event handlers; the XML documentation follows (`<param>`, `<paramref>`, `<typeparam>`, `<typeparamref>`, `cref`); type parameters (`T` in `TListe<T>` including the method bodies, `U` in `Suche<U>`) can be renamed too
- **Change signature** in a dialog: add, remove, move and rename parameters, with preview; the `<param>` elements of the XML documentation follow the new order, removed ones stay as a comment

## Extract and introduce

- **Extract method**, optionally with equal places of the unit (#2054): the second action "Extract method and replace equal places" finds textually equal statement sequences (comments, whitespace and case do not count) where the same method would result and replaces them with the same call; single places can be deselected beforehand. Switch `refactoring.extractMethodDuplicates`.
- **Introduce variable**
- **Extract condition to function**

## Conditions and statements

- **Resolve `with`**
- **Complete `case`**
- **Convert `if` chain ⇄ `case`**
  - in both directions, sets and ranges included
  - comments stay
- **Rewrite conditions**
  - invert a condition with readable negation
  - introduce an early `Exit`/`Continue`
  - merge nested `if`s
  - remove double negation
- **Convert `if` statement ⇄ conditional expression**
  - Delphi 13 `X := if C then A else B` for assignments, `Exit` and calls
  - `else if` chains as nested expressions
  - parentheses only where precedence needs them
  - replace `IfThen`, which evaluates both branches

## Routines, variables and methods

### Convert local routine ⇄ method

- A nested routine becomes a private method or a unit routine:
  - the outer variables it uses become `var`/`const` parameters
  - the calls get the arguments
- A private method or unit routine with exactly one caller becomes a local routine of that caller
  - optionally without the parameters that only pass the caller's variables through
- Preview with the new signature first
- A hint instead of the action when the meaning of a name would change

### Convert local variable ⇄ field

- A local or inline variable of a method becomes a private field behind the last field:
  - `LLineNo` → `FLineNo` with the name editable
  - an initialisation stays as an assignment
  - the type of an untyped inline variable is inferred
- A private field used by only one method, which writes it first on every path, becomes a local variable
  - not for fields behind a property, published or form fields
- Preview with warnings such as the changed lifetime of an object

### Convert anonymous method ⇄ method

- An anonymous method becomes a private method, or a unit routine in a free routine:
  - named from the context such as `HandleClick` or `CompareByName`
  - captured variables become parameters and a short forwarding anonymous method stays in place
  - or the values go into fields for deferred calls if configured
- A private method passed exactly once to a `reference to` type becomes an anonymous method again
  - never for `of object` targets or form events
- The preview explains the chosen form

### Convert a method without `Self`

- A method that uses neither `Self` nor instance members gets a “Self unused” marker; clicking it (or Ctrl+. on the header) offers to convert it into:
  - a `class … static` method,
  - a class method with its calls rewritten to the class,
  - a free routine,
  - or a record helper for the type of its first parameter
- Across all units with a preview of every changed call
- Optional hint rule `method-without-self`

### Turn an out parameter into the result and back

- Ctrl+. on the header of a procedure with exactly one `out` parameter turns it into the result:
  - `procedure Lies(AId: Integer; out AText: string)` becomes `function Lies(AId: Integer): string`,
  - in the body `AText` becomes `Result`, a bare `inherited;` becomes `Result := inherited Lies(AId)`,
  - every call `Lies(1, S);` becomes `S := Lies(1);`, a variable declared only for it becomes an inline variable if configured.
- On a function it goes back: the result becomes `out AResult: T` at the end of the parameter list.
  - `Result`, assignments to the function name and `Exit(X)` are rewritten,
  - `X := F(A)` becomes `F(A, X)` when `X` is a variable of the same type, otherwise a temporary is placed before it (inline variable or in the `var` section),
  - a call inside an expression gets the same temporary.
- Across all units, ancestors and overrides with a preview of every changed call
- The action is disabled with a reason when the method is bound to an event or used as a method pointer, the `out` parameter has no type or the last parameter has a default value.
- Calls in loop conditions, after `and`/`or` or in a conditional expression are refused with file and line instead of changing the evaluation.
- Setting `refactoring.outToResult` (on by default)

### Extract class

- Ctrl+. on the header or a member of a class: "Extract class from TKunde …" turns chosen fields together with the methods and properties that only work with them into a class of its own that the old class owns as a field (composition instead of inheritance).
- Preselection from the member at the cursor: on `FStrasse` the whole field group `FStrasse, FPlz, FOrt` and everything that only uses it is ticked; a member that also reads something else stays with the note "also uses FName".
- Names of the class and the field are suggested (`TKundeStrasse`, `FStrasse` or `FKundeStrasse`), the target is the same unit or a new one through "Move class to its own unit".
- Forwards instead of rewriting callers:
  - public and protected methods stay in the old class and call `FAdresse.FormatAdresse`,
  - properties stay with their accessors; a property that reads a field gets `GetOrt`/`SetOrt`,
  - the remaining bodies go through `FAdresse.`, `Self.FPlz` becomes `FAdresse.FPlz`.
- Option "Rewrite callers" instead of forwards: the old class gets `property Adresse: TKundenAdresse read FAdresse`, the members move completely (public in the new class), and the reference search rewrites every caller in the project (`Kunde.FormatAdresse` → `Kunde.Adresse.FormatAdresse`). A member with an inferred place or a reference outside Pascal source stays a forward, and a warning names the place.
- The new field is created in every constructor right after `inherited` and freed in the destructor before `inherited` (`refactoring.freeFieldsStyle`); if they are missing, Atlas adds `Create` (or `AfterConstruction` when there is an ancestor) and `Destroy`. Freeing chosen fields moves into a destructor of the new class.
- Not selectable, with a reason: published members, class members, non-private fields, virtual methods and message handlers, methods with `inherited` or `Self` on its own, index and array properties, generic classes.
- Refused with a reason: a chosen member needs one that stays, a field is used outside the class, a constructor uses a chosen member before it is created.
- In the IDE the dialog "Extract members" shows the name of the new class, the target unit, the field of the old class and the check box "Rewrite callers instead of forwarding"; the "Reason" column shows the note ("also uses FName"). Ticking another field there also ticks the methods and properties that only use chosen members.
- Preview of all files and one undo step; setting `refactoring.extractClass` (on by default)

### Split unit

- Ctrl+. on the `unit` line of a unit with more code lines than the limit of `metric-unit-length` (blank lines, comments and XML doc do not count), or "Split unit…" in the context menu of the editor.
- The dialog proposes groups of closely connected declarations (classes stay together with their method bodies); what many groups need goes into `<Unit>.Internals`, groups that need private members of another are merged.
- On the left the tree of groups with their declarations and lines, on the right the uses between the groups and the warnings: cycle in the interface, widely used declarations, private or protected members, declarations that move into the interface.
- Drag declarations into another group, F2 renames a group, "New group" adds an empty one; the server recalculates after every change. One group keeps the name of the original unit.
- "Preview…" shows all files: the new units next to the old one, the reduced original unit, the uses of the units that use it and the entries in .dpr or .dpk and .dproj. One undo step; setting `refactoring.splitUnit` (on by default). Over MCP, `split_unit` returns the same proposal without changing anything.
- Companion files (#3851): other project files (.dpr, .dpk, .dproj, e.g. of test projects and servers) and lists (.txt, .tsv) in the repository that list the original unit line by line get the same line for every new unit; each line appears in the preview. Files that only mention the unit in text (docs) stay unchanged; a note names them. The test unit `<Unit>.Tests` includes the new units in `uses` so that `unit-without-test` holds.
- Qualified references `OriginalUnit.Name` to a moved name get the new unit as qualifier, and the new unit joins the same `uses` list. The new units inherit the `uses` of the original unit; `unused-uses` (`fix_findings`) removes the ones they do not need. Over MCP, `refactor` appends the new and fixed findings of the changed files after writing; build and test with `build` and `get_affected_tests`.
- Over MCP, `split_unit` also proposes a role for every group (Contract for interfaces, records and enums, Providers for classes that implement such an interface, Hosting for form classes, Internals for the shared group, otherwise Root) with a name following artifact.feature.role.subject; a forbidden import between the roles is a warning (`roles: false` leaves it out). `split_units` splits all units over the limit one after the other (largest first, without `apply` only the plan; a unit that fails stays untouched and the others continue). It returns the same proposal without changes; run it with `refactor` (`kind: splitUnit`, `args: {"groups": [{"unit", "members"}]}`, preview with `dryRun`).

### Change type along the data flow

- Ctrl+. on a field, variable, inline variable, parameter, result type or property: "Change type (FUmsatzCent: Integer) …" asks for the new type, for example `Int64`, `TGUID` or `TObjectList<TPosition>`.
- Atlas follows the data flow in both directions (where from and where to) across the project and changes every declaration that holds the same value with the same old type:
  - the property and its setter parameter, parameters the value is passed to, local variables that store it, result types of functions that return it,
  - for parameters and result types every header of the routine: declaration, body, ancestors, overrides and interfaces.
- Preview with check boxes: every declaration with its location and the place the value comes through; an unchecked one stays, and the propagation stops there. In the IDE the list follows the question for the type, the places to check are shown above it and, after applying, in the Messages view as well.
- Check, not changed: targets outside the project (VCL property, RTL routine), declarations with another type, type casts, unsafe edges (pointers, `absolute`, `Move`) and values that leave the project (`IntToStr(X)`) are listed with a reason.
- Checked in advance: the "Compiler ahead" rules run over the changed text (including `narrowing-assignment` from the strict profile); whatever only fires afterwards, such as the assignment to an unchosen `Integer` variable, is listed under "Check" with its rule.
- A name declared together with others (`FAnzahl, FRest: Integer`) gets a declaration of its own; units of the new type are added to `uses`.
- Expressions are not rewritten: `IntToStr(X)` does not become `GUIDToString(X)`.
- Across all units as one undo step; setting `refactoring.changeType` (on by default)

### Create overload

- As a copy right behind the original:
  - both with `overload`
  - then Tab through parameter list and body
- As a forwarding overload without the last parameter:
  - calls the existing one with the default value of its type, e.g. `Write(AText, llInfo)`
- `override` and `virtual` are not copied
- Atlas never writes default parameters

## Types

### Introduce and inline type aliases

- `TList<TKunde>`, arrays, sets and method references get a named alias placed before their first use
- Replacing this spot, every equal expression of the unit or of the project
  - equality by resolved types
- Open generic parameters are refused with the reason
- “Inline alias” replaces `X = Y` by `Y` where Delphi accepts it and removes the alias

### Enumeration name tables

- Create `CStateNames: array[TState] of string` with texts from the value names, optionally as resourcestrings
- When values are added or removed, each table gets “add missing entry”/“remove surplus entry” at the right position
- “Update tables” fixes every table over the type in the project and completes `case` statements without `else`, with a preview

## Safe delete

- Shortcut Alt+Del
- Delete a method, field, property, type, constant, variable, routine or a whole unit only after searching for usages:
  - in the project
  - in forms
  - in uses clauses
- Overrides and members that become unused can go too
- Several members of one class in one pass through the outline’s multiple selection (#2578): uses among them do not count, one preview, one undo step per file

## Experimental

- **Inline variable and method** *(experimental)*
- **Move class to its own unit** *(experimental)*
- **Update uses after renaming a unit** *(experimental)*; if an affected file of the project group still has a merge conflict, the offer covers the project only

## Class actions

- Implement interface
- Override methods
- Generate getter, setter and field
- Property from existing accessors
- Extract interface from a class
- Extract superclass
- Extract class (fields and methods into a class of their own, with forwards)
- Pull members up or push them down
- Replace trivial accessors with their field (one at a time or for a unit or project)
- Raise the visibility of a member to protected or public (the declaration moves with its doc comment, the section is created if needed)
- Create method from a call
- Add forward declaration

## Strings, uses, fixes, undo

- **Strings:** move a string literal to a `resourcestring`
- **uses:** add the missing unit, sort, remove unused ones
- **Quick fixes** for many check rules, also "fix all"
- **Undo Atlas changes** (Ctrl+Alt+Z): changes across several files as one step
