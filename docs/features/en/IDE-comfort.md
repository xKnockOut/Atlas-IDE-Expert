# IDE comfort

Back to the [README](../../../README.md)

<a id="window-atlasstart"></a>
## Atlas welcome page

- Shown:
  - on the IDE welcome page (as single sections or as one “Atlas” section on top, switchable with `welcomePage.ideWelcomePage`)
  - and, independently, in the dockable window *Atlas Start* (*View › Atlas Start*, command palette; opens when the last project is closed and, with `welcomePage.openOnStart`, on IDE start)
- Sections:
  - continue working
  - projects with quick actions
  - project history
  - unsaved
  - project setup
  - test results
  - my issues
  - new in Atlas
  - discover Atlas
  - help and feedback
- Search box and free layout

### Own tiles

- Own tiles below the built-in sections, without Delphi code (`welcomePage.widgets.enabled`, at most 12):
  - **Query**: hits of a named query or a saved YouTrack search; a click opens the issue preview
  - **Note**: Markdown with check boxes to tick
  - **Links**: buttons for web addresses (only `http(s)`) and Atlas commands; they never start a program
  - **Numbers**: errors, warnings, passed tests and open TODOs of the active project, without network
- Create them under *Tools › Options › Atlas › Welcome page › Own tiles*: “New ▾”, “Edit …”, “Copy”, “Remove”, “Up”, “Down”, a check mark to show them
- On the page, drag, hide and add them again like the built-in ones; context menu “Edit …”, “Hide”, “Refresh”
- Hits, check boxes and links also with arrow keys, Enter and Space
- Every layout remembers which own tiles it shows
- Queries load only while the tile is visible, one after the other; after the start the last state is there at once, a changed query loads again immediately
- Tiles for everyone in the team are stored in the project file `.atlas` under `welcomeTiles`; everyone can hide or copy them:

```json
"welcomeTiles": [{"id": "shop-links", "title": "Team", "type": "links", "links": [
  {"caption": "Wiki", "url": "https://wiki.example.com"},
  {"caption": "Query code", "command": "Atlas.Query"}]}]
```

Settings: `welcomePage.widgets.enabled`, `welcomePage.widgets.items`, `welcomePage.widgets.hidden`; all fields are described in [RAD-Studio.md](../../en/RAD-Studio.md)

## Issue tracker (GitHub, YouTrack)

### Basics

- "My issues" on the welcome page
- Start an issue with branch and commit prefix

### Settings and connections

- All tracker settings live under `issues.*` on their own page *Tools › Options › Atlas › Issue tracker*
  - earlier `welcomePage.issues.*` values are taken over on first start
- Several tracker connections side by side (`issues.connections`)
  - with token state and "Check"
  - the token only in the Windows credential store
- "Check" detects a German YouTrack interface and the default query follows it.
- Personal assignment of Delphi projects, project groups or folders to a connection and tracker project (`issues.projects`, the `.atlas` wins)
- Working copies per tracker project (`issues.projects[].paths`, column "Working copies"): "Start" creates the branch in the first one and then opens the project; "Check" shows kind and branch per folder
- Version field per YouTrack project (`issues.projects[].versionField`, field "Version field"): empty means the "fix versions" field, otherwise the only version field; "Load values from tracker" suggests the fields of the project. GitHub uses milestones and needs no field
- "Suggest…" finds working copies where Atlas has already been: the row's working copy, svn:externals or submodules, the projects of the group and, for GitHub, recently opened projects whose origin matches, worktrees included (`issues.suggestPaths`)
- Picker "Project: … ▾" in "My issues": "Automatic" (follows the Delphi project) or a fixed tracker project, independent of the open folder (`issues.projectPicker`, remembered in `issues.welcomeProject`)
- "All tracker projects": one group per tracker project with hit count, at most `issues.allProjects.perGroup` rows, one query for all, a note only on the group without access (`issues.allProjects`)
  - with "No tracker for this project – assign …" in "My issues"
- "All together" (`issues.allTogether`): one list across all tracker projects and connections
  - each row carries a mark for its source; "Start", preview and browser act on the row's own project
  - a shared filter (open only, assigned to me, label or tag) and shared sorting (last changed, open first, source); both last until the IDE closes
  - for "assigned to me" Atlas asks each connection once for the login name and keeps it locally
  - a connection that cannot be reached is named below the list, the others stay
- Permissions known in advance (`issues.rights`): controls for which you lack the permission in the tracker are greyed out right away, with a lock and the reason as a tooltip ("No permission 'Update issue' in ATL")
  - locked are "Start" (only if it updates the tracker), comments, "Attach…", subtask and link, checklist, the fields of the field bar, dragging and "Assign to me" on the board, the state in the status panel, "Review…", booking time and "New issue"; "Attach as comment" for known errors in the debugger is not shown without the permission
  - "Finish" always stays available; its dialog only locks the sections the tracker would reject
  - YouTrack reports the permissions through its Hub, GitHub through your role in the repository (everything is locked in archived ones); in both you can usually change issues you reported even without this permission
  - they are read in the background; "Refresh" in "My issues", in the issue window or on the board and a new sign-in read them again
  - cards from GitHub Projects can always be dragged, the project has its own permissions; "Continue" on a remembered branch is never locked
  - if the permissions are unknown (no access to the Hub), everything stays available; workflow rules can still reject a change you are permitted to make

### Queries

- Several named queries (`issues.queries`, per connection and tracker project)
  - with a picker in the "My issues" header (`issues.queryPicker`)
  - the earlier single query becomes "Standard"
- Hit count behind each query (`issues.counts.queries`)
  - counted by the tracker without loading the issues, every ten minutes and with "Query now"
  - off = only the size of the list loaded last
- Searches saved in YouTrack (`issues.savedQueries`) below "From YouTrack", marked "mine" or "shared"
  - Atlas remembers the selected search per project; if it no longer exists, the first matching query applies
  - "Copy to Atlas" copies a search to your own queries, where you can edit it
- "Filter further …" narrows the selected query until the IDE closes: Enter applies, Esc clears
- Change several issues with one command (`issues.bulkCommands`): "Select" above the list shows a check box in each row
  - click or Ctrl+click ticks a row, Shift+click a range; "All results (37)" also fetches issues that the tile does not show (at most 100); Esc ends the selection
  - "Command …" opens the dialog: YouTrack commands in the language of the server with suggestions, with GitHub `label:`, `assignee:` and `milestone:`, with a leading `-` to remove
  - before applying, Atlas checks the command, shows all affected issues and asks; without your confirmation it changes nothing
  - at most 50 issues per run, one after the other, with "5 of 12" and "Stop"
  - each issue shows its result: changed, rejected with the reason, or unclear; what has not been changed stays selected
- Help while typing (`issues.queryAssist`) in the "Edit query" dialog, the "Queries" table of the settings, "Filter further" and the issue search of the command palette
  - suggests fields and values in the language of the YouTrack server; Enter or Tab accepts
  - a wavy line below what the tracker does not understand, with "Did you mean …"
  - with GitHub the known search words without network; no connection means no help and no message
- "Edit query" dialog with templates (YouTrack in German and English) and "Test"
  - "Test" names the cause (no token, rejected, unknown project, query rejected with the tracker's message, unreadable answer) and the query actually sent

<a id="window-atlasissue"></a>
### Issue preview

- In the dockable window *Atlas Issue* (`issues.preview`): click an issue in "My issues" or run *Show issue…*
- Shows:
  - description as Markdown
  - fields, comments, attachments, linked issues
  - back/forward
  - a 7-day offline cache
- Tags (YouTrack) or labels (GitHub) as chips in the tracker's colors below the title (`issues.tags`):
  - "+" opens a filterable list without the ones already set, "×" removes a tag; without access or permission (GitHub: at least Triage) display only
  - if the tracker refuses, the window shows its reason and the tags stay
  - small chips also in the rows of "My issues" and on the cards of the board
  - a click on a chip narrows "My issues" to this tag (`tag: {Name}` or `label:Name`, in addition to the selected query); on the board it fills the search field
- "★ Watch" in the toolbar sets the star in YouTrack, "★ Watching" removes it; "My issues" offers "Watch" and "Stop watching" in its context menu (GitHub has no equivalent)
- Comments with limited visibility carry a lock, the names of the groups or users and a coloured edge (YouTrack)
- A field bar to change the fields (`issues.preview.fields`), to the right of the content, in a narrow window below the header:
  - YouTrack: all custom fields in the order of the project, followed by boards and project; GitHub: assignees, labels and milestone, the fields of a GitHub project are still missing
  - a click on the value (keyboard: Tab, then Enter) opens the choice: a list of values with a search and "Me" on top for people, check marks for several values, otherwise an input that Atlas checks before writing; Esc discards
  - a state with fixed transitions shows only the allowed ones; "With comment…" or Ctrl+click asks for a comment first
  - the change goes to the tracker at once; if it is rejected, the old value stays and the tracker's message appears below the field
  - changing the project asks first, because the key of the issue changes
  - read-only without a token, a connection or the required permission in the tracker (`issues.rights`); the tooltip of the lock gives the reason
  - `issues.preview.hiddenFields` hides fields, e.g. "Estimation, Subsystem"
- Issue ids in the description and comments are links (`issues.preview.issueLinks`):
  - `#42`, `owner/repo#42` and `ATL-12` are recognized as in code, not inside code blocks; project keys only from configured tracker projects
  - a click opens the target in the preview, also from another connection with its token; without access in the browser
  - the state from the cache follows the link, e.g. "#42 (open)"; Atlas loads unknown ones after the issue itself, one after another, 20 at most
- Checklists (`- [ ]`) can be ticked right in the preview, with progress "3/5" in the header and the status field (`issues.preview.checklists`, `issues.checklistStatus`)
- Text fields from YouTrack as sections of their own below the description (`issues.preview.textFields`, hide single ones with `issues.preview.hiddenTextFields`):
  - acceptance criteria (`issues.acceptanceFields`) can be ticked and extended, the header shows "Acceptance 1/3"
  - "End…" names open acceptance criteria at the very top but blocks nothing; "Show" jumps to them in the preview
- Link checklist items to tests (`issues.checklistTests`, with the Tests module):
  - right-click an item: "Link to test…" (window "Choose tests" with a search) or "Link test at cursor"
  - a chip per test behind the item shows its last result (green, red, not run); a click goes to the test, a double-click runs it
  - once all tests of an open item are green: "1 item is now covered by tests · Check it off", on request without asking after a run of these tests (`issues.checklistTests.autoCheck`, off by default)
  - a ticked item with a red test gets a mark and stays ticked
  - "Finish" names items without a test and with a red test but does not hold you up
  - the links are kept on this computer only; if an item is no longer in the description, its link is shown as orphaned and can be removed
- Dependencies and subtasks as a tree (`issues.preview.links`):
  - depends on, blocks, subtasks with progress 2/3
  - create a subtask or add a link right from the preview
  - a warning on "Start" while a blocking issue is still open (`issues.warnBlocked`)
- A *Development* tab (`issues.preview.development`) with:
  - the issue's branches (ahead/behind, switch)
  - commits (diff, jump to the change)
  - pull requests with CI light (GitHub) or with author and state from the VCS integration of YouTrack, there also the linked changes
  - the changed units grouped by project
- A *History* tab (`issues.preview.history`):
  - who changed what and when, newest first, with the old value (struck through) and the new one; the tooltip gives the exact time
  - "Fields only" hides comments, links, mentions, attachments, title and description, "Everything" shows them
  - "Older…" loads the next 50 entries on YouTrack; on GitHub the whole history comes at once, 1000 entries at most (beyond that the newest are missing, which is stated below the list)
- Pictures of people (`issues.avatars`) in comments, history and field bar, on the cards of the board, in "My issues", in the search for people of the comment editor and in notifications:
  - without a picture a circle with initials, always in the same colour per person; off: names only
  - the field bar shows the circle if the field holds exactly one person
  - loaded in the background, only via https from the registered server or from the picture server of GitHub; the pictures stay on disk for 7 days
- Votes and reactions (`issues.reactions`):
  - the number of votes in the header ("▲ 7 votes"), a click votes or takes your own vote back; on GitHub the reaction "+1" on the issue counts as a vote
  - YouTrack does not allow a vote on your own issue, the badge is locked then; the tooltip gives the reason
  - below each comment the reactions with their number and the people in the tooltip, "＋" opens the choice
  - the change is visible at once and goes straight to the tracker; if it is rejected, the old state applies again and the reason appears in the error line
  - reacting needs the same permission in the tracker as commenting (`issues.rights`)
  - "My issues" shows the votes per row; "Sort by votes" in the context menu or the order "Votes" with "All together" puts the most on top

### Issues in the code

- Behind `unit …;` you see how many open issues mention the unit, with the first three keys (`issues.counts.editor`)
  - a click shows them in "My issues", without that area in the results window
  - Atlas asks only for visible units and at most every ten minutes; no hit or no connection means no hint
- Issue keys such as `ATL-123` or `#42` in comments (`issues.codeLinks`):
  - get a dotted underline
  - a short preview on hover
  - Ctrl+click into the preview
  - their own right-click menu
- Line history (`issues.blameLinks`, Git `log -L` and SVN):
  - shows the issue keys of the commit message
  - its hover adds title and state per key
  - Ctrl+click opens the preview
  - *Issues for this method* lists every issue whose commits changed the method (or unit) at the cursor, with commit count and diff
- Pull request of the commit in the line history's hover (`issues.blame.pullRequests`, since 2.6.0, GitHub only):
  - names number, title and state (open, draft, merged, closed); a click opens it in the browser, *Show reasoning …* its text in the issue preview
  - issues the pull request closes ("Closes #412" in the text, or linked under "Development" on GitHub) follow with title and state
  - Atlas asks only on hover, in the background and once per commit; it asks again only while a pull request is open (at most daily) or while there is none yet (daily, weekly or monthly, depending on the age of the commit). Without network, without a token or at the API's rate limit the hover stays as it is without this feature.
  - With YouTrack as the tracker this also needs a connection to GitHub; Atlas reads the repository from `origin`. If `origin` is a fork, pull requests known only to the original repository are missing.
- Behind a merge the hover shows the commit that really changed the line and names the merge ("Merge r48302 skipped", since 2.6.0): with SVN through merge tracking (`svn:mergeinfo`), with Git the merge commit that brought the commit into the branch
- Open issues that mention a unit (`issues.mentions`, off by default; GitHub and YouTrack):
  - title and description, optionally also comments (`issues.mentions.comments`), are searched for the name of the unit, for `TClass` and `TClass.Method`, for `File.pas:120` and for permalinks to lines (with a commit; a link to a branch counts like `File.pas:120`)
  - only units of the project count, and classes the server assigns to exactly one of these units; the Atlas server has to be running for that; a file of the same name outside the project gets neither bar nor marks
  - in a project group the active project decides when names are the same; what only another project of the group contains counts too. With `index.projectGroup` off, the units of a project are added once it is active and one of its files has been opened
  - a bar above the editor names count and keys, “Show” opens the list, “Hide for this unit” survives a restart
  - up to three marks with the key stand behind the heading of a class or method that is mentioned, with preview, Ctrl+click and menu like the keys in comments; `issues.mentions.minimumKind` (`unit`, `symbol`, `line`) sets the precision they need
  - *Open issues for this unit* shows issues and places in the results window and brings a hidden bar back
  - the issues are fetched in the background at most once an hour and with “Query tracker now” in “My issues”; Atlas remembers only key, title and the places mentioned, not the text of the issues
  - a line number without a commit is not assigned to a method because it refers to an old state; a permalink points to the method that was at that line in its commit

### Create, start, finish

- "Create issue …" (`issues.create`, `issues.create.includeCode`, `issues.create.fromCrash`, `issues.create.bugCheck`, `issues.create.duplicates`):
  - from the editor (selection or TODO under the cursor, location, method, branch, code snippet as its own checkbox)
  - and from findings of the Atlas check
  - with a preview before sending
  - afterwards `// TODO ATL-130: …` in the code and the key on the clipboard
  - as a bug issue from a crash or leak report and from the exception bar (#2643):
    - title from exception class, topmost own routine and message, without addresses, numbers and paths
    - own frames as `File.pas:line`, on GitHub as links into the repository once the commit is on the server and the tracker belongs to the repository of the working copy; the full stack folded
    - Atlas and Delphi version, platform, branch and commit; the state of the last local build (`build.sourceInfo`) wins over the working copy and is named as such in the draft, because a pasted report may come from another program version; if it was built with uncommitted changes, the draft says "modified" and has no links into the repository
    - sections for steps, expected and actual; paths, user and computer names are left out
    - bug type or GitHub template preselected; the parts go into the fields of the template (`{finding}`, `{stack}`, `{version}` in `issues.github.templateFields`)
  - shows similar issues before a duplicate is created (#3805): box "Already reported?" below the title that follows your typing with a delay
    - up to five hits with key, title, state and age, open ones first, resolved ones muted
    - searches for the strongest terms of the title, without a usable title for the exception or the first line of the description, never for what a GitHub template brings along; for a bug issue for exception class and routine as long as the suggested title is unchanged
    - "Open" shows the issue in the "Atlas issue" window, with Ctrl in the browser; the dialog stays open
    - "Comment instead" closes the dialog without creating anything and opens the issue with title and text of the draft in the comment field; it is only sent from there (`issues.preview`, `issues.syncState`)
    - "Create" is always possible; the search runs in the background, and if the tracker fails only the box is missing
    - if the dialog with box, template and hints does not fit on the screen, the fields scroll; status and buttons stay visible
  - checks a bug report before it goes out (#2646): "Hints" lines below the description that follow your typing with a short delay
    - only for bugs: type or label "Bug", "Defect" and similar, or a template with such a name, type or label
    - no version given: the button inserts the one of the active project from the project options, the one of Atlas only in the Atlas repository or when the template uses `{version}`
    - steps, expected and actual behavior missing or empty, steps without numbers: insert, fill in, number them
    - subheadings belong to their section, and so does a second heading of the same kind as in GitHub's default template
    - paths, user and computer names: anonymize with the rules of the error reports; library paths of Delphi and links into the tracker's GitHub repository stay
    - GitHub form: empty required fields appear in the hints, their captions in the warning color
    - "Create" is always possible, Ctrl+Z undoes what a button changed
- "End" first checks whether the issue is done (`issues.finishCheck`), in the window "End #1926":
  - **Checklist:** done and total, open items in their own words
  - **Affected tests** of the changed units with their last result (`issues.finishCheck.tests`); "Run now" runs exactly these, with several test projects those of the next one per click
    - results from before the last change do not count as passed, not even if an old test program ran afterwards without a build (`tests.buildFirst` off); tests with `[Ignore]` do not count at all
    - the window names changed units that belong to no open project; no tests are known for them
    - if all tests are needed, Atlas reads their units in the background the first time; until then the section is still being checked
  - **Findings in changed lines** against the branch point, a double click jumps to the place (`issues.finishCheck.findings`)
  - compared with `issues.branchBase`, or with the main branch of the project if it is not set, otherwise with main or master; if new branches start from the state on the server (`vcs.branch.git.base`), that one comes first
  - with SVN and on a branch without commits of its own only uncommitted changes count, which the window says
  - only the first working copy of the project is checked (`issues.projects`, `paths`); the window names the others as not checked and then says "Everything checked is green" instead of "All green"
  - the window names unsaved source files of the working copy; tests and findings then do not count as checked
  - the state at the time of opening is checked; after changing more files, open the window again
  - the check runs in the background and the IDE stays usable; whatever is missing after `issues.finishCheck.timeoutSeconds` (20 s) is shown as "not checked"
  - "End" when everything checked is green, otherwise "End anyway"; "End without check" is offered as long as something is missing or red
  - **AI provider's assessment (a guess)**, off by default (`assistants.finishCheck`): which checklist items the change probably covers, per item with file, line and reason, or "not recognizable"; a double click jumps to the place
    - it ticks nothing, changes neither the verdict nor the buttons, and "End" does not wait for it; "not recognizable" does not mean that the item is missing
    - the provider gets the first 45 checklist items (the window says how many are left), names and methods of the changed units and include files (paths only within the working copy) and their changed lines in shortened form, together 48,000 characters at most, one request per ending; new units that are not versioned yet are included
    - files under `assistants.exclude` stay here; the window says how many there are. This also holds when Git names the working copy differently from the IDE (subst and network drives); when in doubt, a file stays here
    - Atlas only shows places that really belong to the lines sent; invented ones are dropped
    - for it, `issues.finishCheck.timeoutSeconds` counts from its own start; give slow local models more time (up to 60 s, Atlas waits no longer than that for an answer)
- With `issues.syncState`:
  - "Start" sets state, assignee and a comment in the tracker
  - "Finish" opens a dialog with target state, comment ({branch}, {commits}, {pr}) and hand-over
  - the preview gets a comment box (Ctrl+Enter)
- With `issues.timeTracking` Atlas tracks working time per issue:
  - status field "ATL-123 · 1:25"
  - idle time stops the clock
  - pause, correct, *Pending time entries …*
  - offers to book it as a YouTrack work item when finishing (rounded, work type, text from the commits; GitHub as a comment)
  - with YouTrack, *Pending time entries …* shows the time already logged per issue, work type and day in the tab "This week" (`issues.timeWeek`); it is loaded only there and never stored

<a id="window-atlasboard"></a>
### Board and sprint

- A board in the dockable window *Atlas Board* (`issues.board`):
  - the current sprint of the YouTrack agile board or the GitHub project as columns with cards
  - "Only mine", search
  - dragging changes the state in the tracker after a confirmation and follows the YouTrack workflow:
    - under a state machine Atlas fires the matching transition like YouTrack's own board
    - columns the workflow rules out are not highlighted
    - the status line names the allowed transitions
  - click opens the preview, double-click starts the issue
- A *Sprint* section on the start page (`welcomePage.sprint`):
  - current sprint with days left, own numbers, "team left" and a burndown
  - with YouTrack the burndown follows the report of the sprint, so it also drops when issues are removed or estimates are reduced (`issues.sprint.report`); Atlas only reads the report and calculates the line itself without one
  - compared with the previous sprint plus the velocity of the last three sprints
  - clicking the numbers filters "My issues"
- A *Versions* section (GitHub: *Milestones*) on the start page (`welcomePage.versions`) and in the *Atlas Board* window:
  - name, release date, a bar for done, open and blocked, and the numbers for every unreleased version, the earliest first
  - click or Enter shows the open issues of the version in "My issues"; if that section currently shows another project or is switched off, the version opens in the browser. The context menu opens the version in the browser
  - *Mark v2.2.0 as released …* or *Close milestone v2.2.0 …* asks first; if issues are still open, Atlas then offers to move them
  - *Move 3 open issues …* lists the issues to check or uncheck and the target version; nothing is written before you confirm, and other versions of an issue stay
  - the message names rejected issues with the reason, and a running move can be cancelled
  - without the permission the command is disabled and its tooltip names the reason

<a id="window-atlasflowmap"></a>
### Flow map

- Window *Atlas Flow* (View › Atlas › Flow, command *Atlas.FlowMap*, `issues.flowMap`, YouTrack only):
  - used transitions between states with counts, average time per state, open and own issues
  - list "Stuck": issues that stayed in the same state longer than `issues.flowMap.stuckDays` days
  - period `issues.flowMap.days` (7–365 days)
  - *Copy as Markdown* puts states, transitions and "Stuck" on the clipboard as tables with the time of the data, the context menu also as JSON

### Search from the command palette

`issues.paletteSearch`: `#text`, `#42` or `ATL-12`

| Key | Action |
|---|---|
| Enter | preview |
| Ctrl+Enter | start |
| Shift+Enter | browser |
| Ctrl+C | copy key |

- An empty `#` lists recently opened issues.

### Comment editor

A richer comment editor (`issues.commentEditor`) in the preview and the finish dialog:

- `@` suggests tracker users
- `#` and `ATL-` suggest issues
- Ctrl+B/Ctrl+I/Ctrl+Shift+K format
- a preview tab
- text snippets with {branch}, {commit}, {issue} and {version} (`issues.commentSnippets`)
- drafts kept per issue

Visibility of comments (YouTrack): a drop-down with "For everyone" or a group

- at the comment box of the issue window, in "Finish…", "Review…", "With comment…" in the status panel, when moving a card on the board and in "Attach to issue…"
- in "Attach to issue…" the choice applies to the comment; the files are visible to everyone who can see the issue
- default per tracker project (`issues.projects`, field `commentVisibility`); a choice lasts until the window closes
- if the group no longer exists, nothing is sent and the text stays; a limited comment never becomes visible to everyone
- GitHub has no visibility, so the drop-down is missing there

### Notifications

Notifications about my issues (`issues.notify`):

- new comments, assignments and state changes in the notification center
- "Open" jumps to the new comment
- `issues.notify.scope` says what is reported: assigned to me, created by me, watched (YouTrack), mentioned; several are possible
- when someone mentions me with `@` in a comment or description there is a separate notification, also for other people's issues; my own mentions and those in code blocks do not count
- a dot in "My issues" until opened
- history (#3743, `issues.notify.historyDays`, default 30 days, at most 365): each notification stays as an entry of its own, read or unread, also after a restart of the IDE; "Open" only marks it as read; 0 = only for this session

### Attach to issue

*Attach to issue…* (`issues.attach`: Atlas menu, command palette, preview window, status field) sends in one step:

- a screenshot of the running program or of the form in the designer (with rectangle, arrow and blacken)
- a log file (last N lines)
- a debug note
- the exception history

YouTrack gets the files as attachments plus a comment, GitHub gets texts as a comment and images via the clipboard.

## Version control (Git, SVN)

### Options page (#1285)

Own page *Tools › Options › Atlas › Version control* with:

- the kind (`vcs.provider`: automatic, Git, SVN, off)
- a custom path to git.exe or svn.exe (`vcs.git.path`, `vcs.svn.path`)
  - empty = PATH and the usual folders
  - a custom path is used alone, and if the file is missing Atlas says so instead of taking another program
- "Check" with version and location
- a time limit per call (`vcs.timeoutSeconds`)
- the state of the current project (working copy, branch or path, revision, where the setting comes from)

The values also apply to `atlas --changed`.

### Table *Projects* (#1286, `vcs.projects`)

- Sets kind and main branch per `.dproj`, `.groupproj` or folder (e.g. one row per package folder from SVN externals)
- Order (the same order as the tracker assignment):
  1. the `vcs` section of the `.atlas` wins,
  2. then the row for the `.dproj`,
  3. the open project group,
  4. the longest matching folder
- Change markers use the row of the unit's folder.
- "Start" in *My issues* branches from the main branch and incoming commits fall back to it.

### Table *Servers* (#1287)

- Checks on click whether Atlas reaches the server without prompting (`git ls-remote`, `svn info ^/`, 10 s)
  - results: reachable, sign-in needed, not reachable, no server
- *Sign in …* opens a console where Git Credential Manager or SVN ask and store the sign-in; Atlas stores no credentials.
- Fetch, pull and push never prompt (`GIT_TERMINAL_PROMPT=0`, `GCM_INTERACTIVE=never`).
- A missing sign-in shows up in *Continue working* as "Server sign-in needed – check …" instead of an empty list.

### Create branch (#1288)

*Create branch …* (command palette, context menu of *Projects*, and "Start" in *My issues* while `vcs.branch.confirm` is on) shows:

- name
- base:
  - Git: origin/main, local main, current branch
  - SVN: main branch @ HEAD with the revision from the server, or the working copy @ its revision
- the SVN commit message
- under *What happens* the exact git/svn commands Atlas then runs, steps that change the server marked
- svn:externals are pointed out

#### SVN branches (#1290)

- SVN branches go next to the project's trunk (`vcs.branch.svn.location`, default `{projektwurzel}/branches/{name}`, so `^/Kasse/trunk` gets `^/Kasse/branches/<name>`)
- with source (HEAD or the working copy, warning for a mixed revision)
- what happens next: switch, fresh checkout into a folder next to it (which Atlas then offers to open), or nothing
- the commit message (`{kennung} Branch für {titel}`)

#### Externals (#1291)

- The group "Externals (n)" lists every `svn:externals` line with folder and source and lets you:
  - pin it to the revision of its working copy,
  - leave it unchanged,
  - or branch it along (the package is copied next to its own trunk, e.g. `^/Packages/Drucken/branches/<name>`, and the external line in the new branch is rewritten through a slim checkout)
- Externals with a fixed revision stay; externals from other repositories and file externals are never branched along.
- Defaults on the *Externals* node:
  - `vcs.externals.onBranch`: pin, keep, ask
  - `vcs.externals.suggestBranch`: with local changes, never, always
  - `vcs.externals.rules`: one rule per source, the longest match wins
- Pinning uses `svn copy --pin-externals` from svn 1.9 when everything is pinned.
- After switching Atlas rebuilds the index.

#### Git options (#1289)

Git options for creating branches (`vcs.branch.git.*`, group *Git* on the page and in the dialog):

- base:
  - `remote` (default; `git fetch <remote> <main>` first; if that fails Atlas asks after the dialog "Branch from the local state?" with the server state, without the dialog it stops)
  - `local`
  - `current`
- `push`:
  - `later`
  - `now` (`git push --set-upstream`; if only the push fails the local branch stays and the message names the reason)
- uncommitted changes:
  - `carry`
  - `stash` (`git stash push --include-untracked -m "Atlas: vor <name>"`)
  - `ask` (carry over, stash, cancel)
- `worktree` creates the branch in its own folder:
  - `git worktree add`
  - `worktreeFolder` with `{repo}`, `{name}`, `{kennung}`, default `..\{repo}-{kennung}`
  - then offers to open the same `.groupproj`/`.dproj` from there
  - an existing folder is refused
- With `local`, `later`, `carry` and no worktree everything works as before.

### Working copies (#1292)

"Working copies …" (project menu of the welcome page and the Atlas menu):

- shows the root, every svn external and every git submodule with:
  - path in the repository
  - revision ("· fixed" for pinned externals)
  - changes
  - and, on "Check server", the new commits
- double-click opens the folder
- the context menu updates all, only this one or pins the revision (asks first, no commit)
- "Unsaved" names each working copy with its changes
- Pull gets a submenu "with/without externals"

Settings: `vcs.externals.show`, `vcs.externals.update` (with, without, ask)

### Merge risks before merging (#3637)

- **Merge main branch** and **Check merge risks** in the command palette (Git only, Git 2.38 or later)
- checks in the background, like [`AtlasServer --merge-risks`](Command-line.md), what no longer fits only after the merge: changed signatures, removed or renamed names and units, text conflicts
- without a risk "Merge main branch" merges right away
- with a risk a bar appears above the code editor: "After merging <main branch>, n places no longer fit" with
  - *Show*: places and text conflicts in the results window, each place with the commit of the other side
  - *Merge anyway* (not with text conflicts; resolve those after a merge with Git itself)
  - *✕*: close without merging
- After ending an issue Atlas checks by itself (without fetching from the server); if everything fits, there is only a line in the message view.
- Atlas only merges without changed and unsaved files. If Git rejects the merge, Atlas undoes the attempt and says whether the working copy is as before again.

Setting: `vcs.mergeRisks` (on by default). Off: no bar, and "Merge main branch" merges without a check.

### Resolving merge conflicts (#1892)

If a file contains conflict blocks from Git or SVN (two-way or three-way), the editor colors them: your own version green, the other one blue, base and markers gray, matching the light or dark theme.

- After the first marker of each block there are the buttons **Mine**, **Theirs**, **Both** and **Compare**. Each choice is one undo step.
- *Compare* shows both versions side by side, with the base in between for three-way markers; you can take a version there as well.
- The Atlas status bar shows “2 conflicts” for all files of the project group that are in conflict according to `git status` or `svn status`. A click jumps to the next block, in turn through all files, a right-click shows the list of files. Project files (`.dproj`, `.groupproj`) count as well, but the jump skips them: the IDE does not show them as text, the list names the line.
- Command palette: “Next merge conflict” (`Atlas.NextConflict`) and “Merge conflicts …” (`Atlas.MergeConflicts`); both can be assigned to a key.
- After the last block of a file Atlas asks whether to save it and mark it as resolved (`git add` or `svn resolve --accept working`; SVN removes `.mine` and `.rNNN` in doing so). `vcs.conflicts.markResolved`: ask, never, always.
- When the IDE opens a unit whose form (`.dfm`, `.fmx`) still contains markers, Atlas shows the form as text at the first block, with the same colors and buttons. Afterwards the designer loads it again (Alt+F12).
- Compile and build stop as long as units, forms or the project source contain complete blocks; the message window lists each place with a jump (`vcs.conflicts.blockBuild`).

Settings (page *Version control*): `vcs.conflicts.enabled`, `vcs.conflicts.blockBuild`, `vcs.conflicts.markResolved`. Switched off, or without the version control module, the rule `merge-conflict-marker` and its quick fixes stay active.

### Change marks

- **Change marks** in the gutter against Git HEAD or SVN BASE, or against a chosen comparison base

#### Comparison base of the change marks (#898, `editor.gitGutter.base`)

What the change marks compare with, the same for Git and SVN:

| Base | Git | SVN |
|---|---|---|
| Last version of the working copy (default) | `HEAD` | `BASE` |
| Latest version in the repository | `@{upstream}` | `HEAD` |
| Other branch | name of the branch | name of the branch |
| Branch point from the main branch | `merge-base` | copy point of the branch |

- The command *Compare change marks with …* names the current base and asks for another one. It is in the command palette, under *Atlas › Version control* and in the context menu of the editor, there only in files with change marks.
- The choice applies to the open project group and is kept after a restart (`%LOCALAPPDATA%\Atlas\compare-base.json`). `editor.gitGutter.base` (page *Editor*) applies to all others. Atlas reads the main branch from `vcs.projects` or the `.atlas`.
- With another base, the window with the old text names it in its title, for example “Version: Branch point from "main"”; *Revert* takes the text from that base. The marks in the overview bar and the minimap follow.
- With SVN, Atlas looks for the other branch under `branches` next to `trunk`; another place from `vcs.branch.svn.location` does not apply here. If your own branch is in a subfolder (`branches/features/x`), comparing with another branch only works if that branch itself is checked out, not the whole repository.
- If the base does not exist (branch deleted, no upstream) or the server does not answer, Atlas says so once and compares with the working copy. A file that did not exist in the base is completely green.

#### Old text above the code (#898, `editor.gitInlineDiff`)

Shows a changed block in its place in the editor instead of in a window next to it, the same for Git and SVN.

- A click on the change mark expands the block: the old text is right at the block, the new lines have a background, changed words are stronger on both sides (in very large blocks only the lines).
- The header names the block and the comparison base and offers *Revert*, *Stage block*, *Set aside*, *Compare by method*, *Previous ↑*, *Next ↓* and *Close*. A click on the base asks for another one.
- Only one block is open at a time. It follows scrolling and closes with Esc, with a click on the same mark or as soon as the text changes.
- *Expand or collapse block*, *Revert block* and *Stage block* apply to the block at the cursor and are in the command palette; expanding and collapsing also under *Atlas › Version control* and in the context menu of the editor. The window *Atlas – Keyboard shortcuts* assigns your own keys (`keys.commands`).
- Off (`editor.gitInlineDiff`): the click opens the small window with the old text as before.

#### Stage a block (#898, `editor.gitStageHunks`)

Adds a single block to the staging area of Git; source and file stay as they are.

- *Stage block* is at the expanded block, in the small window with the old text, in the command palette and in the context menu of the editor.
- Atlas adds the text in the editor, also when it is not saved yet. A block that is already staged has a dashed mark.
- If the staging area already has something else at the same place, Atlas leaves it as it is and names the reason in the Messages view.
- It only works while the change marks compare with the working copy. SVN has no staging area; the command is missing there.

<a id="window-atlasshelf"></a>
#### Set a block aside (#898, `editor.shelveHunks`)

Takes a changed block out of the source and keeps it, the same for Git and SVN.

- *Set aside* is next to *Revert* at the expanded block. *Set block aside* is also in the command palette, under *Atlas › Version control* and in the context menu of the editor, there only inside a changed block. The block leaves the source as one undo step and only after it has been saved.
- The window *Atlas Set Aside* (*Blocks set aside*) lists the blocks of the open project group with method, place, time and name; below are the comparison base, the revision and the lines.
- *Apply again* inserts the block, also when lines have been added above it. If the surrounding lines have changed, Atlas opens the comparison between the source now and the block and changes nothing.
- *Bring back* (Ctrl+Z) undoes the last *Discard* or *Apply again* in the list, until the IDE restarts.
- The blocks are `.patch` files in `%LOCALAPPDATA%\Atlas\Beiseite`, one folder per project group, and survive a restart. With the function switched off they stay there.

#### Open files per branch (#513, `vcs.sessionPerBranch`)

Atlas remembers per project group and branch which files are open and restores them after a switch of the branch, the same for Git and SVN (`svn switch`).

| Value | After the switch |
|---|---|
| `ask` (default) | A notice offers *Restore*, *Not now* and *Always automatically*; it does not block your work. |
| `auto` | Atlas restores the session without asking. |
| `off` | Atlas remembers nothing; existing sessions stay where they are. |

- A session holds the files in the order of the tabs, the active file, cursor, topmost visible line and folded regions.
- What counts is the state before the switch, also when another program switches the branch. A project group that opens on another branch than last time counts as a switch, too. A short visit in which you open and close nothing does not overwrite a saved session.
- The notice appears as soon as the IDE is in front. While a dialog is open or the IDE compiles, Atlas waits before it restores.
- Restoring closes other unmodified files. Modified files, files never saved and project files stay open. Files that are already open keep the place of their tab. Atlas skips what does not exist in the new branch or cannot be opened, and tells how many files that are. It opens the source of a project only if the project is in the project group.
- *Save branch session* and *Restore branch session* are in the command palette and under *Atlas › Version control*.
- The sessions are in `%LOCALAPPDATA%\Atlas\Sessions`, not in the repository. Without a repository and with a detached HEAD there are none. If the same project group is open in two IDEs, the session saved last counts.

### Local history (#4005, `vcs.localHistory`)

Atlas records the source code on this computer over time, independent of Git and SVN: every saved version, plus marks at the points you may want to return to.

**What is recorded**

- A history belongs to one folder: the root of the working copy of the active project, without version control the folder of the project group or the project. It follows the active project to its folder.
- Every save of a text file in that folder that is open in the editor, for a unit also its form (`.dfm`, `.fmx`). Several files at once ("Save all") give one version. A change to an open file by another program counts as well.
- A *baseline* as soon as you change a file for the first time that the history does not know yet: this way the state before the first change can be brought back too.
- Left out: `.git`, `.svn`, `__history`, `__recovery`, the output and DCU folders of the open projects, your own masks, binary files and files over 8 MB.

**Marks**

| Mark | When |
|---|---|
| Build ok, build with errors | After a build you started; the projects of a project group give one mark with platform and configuration. Background checks do not count. |
| Tests green, tests red | After a test run, with the number of tests. A run without tests does not count. |
| Before an Atlas edit | Before renaming, refactorings and other changes by Atlas to several files or places, with the name of the change. Insertion helpers while typing set none. |
| Before a command | Before `git pull`, `checkout`, `merge`, `stash` and `svn update`, `switch`, `merge` when Atlas runs them. |
| Your own mark | With *Set mark …* in the window (Ctrl+M), in the command palette or under *Atlas › Version control*, with a name. |
| Before restore | Before the window takes files back to a version. |

- A mark also covers unsaved changes in the editor, the project files and files another program changed or deleted.
- Recording runs in the background. Before a command of Git or SVN Atlas waits briefly for the mark; if it fails, the command runs anyway. A full or write-protected drive does not disturb saving, building or refactoring; the error is written to the log.
- Commands you run in a terminal, through the IDE's own version control or in another program set no mark.

**Settings** (page *Version control*, group "Local history")

| Setting | Meaning |
|---|---|
| `vcs.localHistory` | Record (on by default). Turning it off stops everything, the history so far stays. |
| `vcs.localHistory.days` | Days plain versions are kept (default 7). Marks are kept four times as long, the latest content of each file always. The state before a change is kept that many days from the change on, even if it is older itself. |
| `vcs.localHistory.maxMB` | Maximum size per folder in MB (default 500). Above it the oldest plain versions go first, then the oldest marks. |
| `vcs.localHistory.exclude` | Masks to skip, separated by semicolons, e.g. `*.rc;Generated` (empty by default). Whatever a new mask matches also disappears from the history so far at the next cleanup. |

The history is stored under `%LOCALAPPDATA%\Atlas\LocalHistory`, one folder each, and never leaves the computer. Cleanup runs in the background at startup and at most hourly. If a folder no longer exists, for example a deleted worktree, its history goes as well once the retention for marks has passed since the last recording; a disconnected drive does not count as deleted.

All text files of the folder that are open in the editor are recorded, including those ignored by Git. The contents are packed but not encrypted: exclude files with passwords via `vcs.localHistory.exclude`, e.g. `.env;*.pem`.

<a id="window-atlaslocalhistory"></a>
#### Window "Atlas local history"

"Show local history" in the Atlas menu (section *Version control*), in the command palette or *View › Atlas › Local history* opens the dockable window "Atlas local history". It shows the saved versions and the marks of the folder and takes files back to one of them.

- At the top the versions, the latest first, with time, event and number of files; marks begin with ◆. The selection narrows the list to marks, builds, tests, refactorings or your own marks, the search field to files and marks. Below it the window shows the number of versions and marks, the days, the space used and the folder.
- At the bottom the files that changed with the selected version and, dimmed, those that changed only afterwards. "+4 −1" counts the lines added and removed since that version; otherwise it says "unchanged", "deleted" or "new". Unsaved changes in the editor count.
- "Compare" (Enter, double-click) shows the selected file: that version against now.
- "Restore ▾" takes *this file* or *all files* of the history back to the version. Ctrl+Z does the same: in the file list for the selected file, in the list of versions for all. Atlas shows a preview first and sets the mark "before restore"; if a file changed in the meantime, it restores nothing.
- Restoring creates deleted files again but adds them to no project: the project file of that version brings the entry back when you restore all files. It does not delete what did not exist in that version.
- It leaves files alone whose content at that time the history does not know, that your masks skip by now, or that are over 8 MB now. The window names everything it left out.
- Encoding and line endings stay. If a file that is not open now holds only ASCII without a BOM, the encoding of that version comes back together with its umlauts.
- A form that is open in the designer must be closed or viewed as text first. If a form is part of the restore, Atlas writes files that are not open directly instead of opening them in the editor.
- If a file is read-only, Atlas changes nothing and names it. If the restore stops halfway, the window says how many files are already restored and how to undo that.
- A restore is a change like any other by Atlas: "Undo last Atlas change" takes it back, for a single open file Ctrl+Z in the editor.
- "Set mark …" (Ctrl+M) sets a mark of your own. F5 reads again; new versions appear on their own. Esc clears the search.

### Differences by structure (#3954, `vcs.structureView`)

<a id="window-atlasstructureview"></a>The viewer “Atlas (structure)” is offered next to the viewers of the IDE wherever it shows differences (*History* tab, *Diff*). It opens the dockable window “Atlas structure compare” and says what changed in classes and methods instead of line by line:

```text
~  TKasse.Buchen(Currency)     changed (+12 −4)
→  TKasse.ParseBon(string)     moved to Kasse.Bon.pas, body unchanged
✎  FTimeout → FTimeoutMs       renamed only, 7 places
+  TKasse.Storno               added
4 changes · 18 unchanged, hidden
```

- Below the list: the line difference of the selected element only; for an identifier replaced everywhere, its places with line numbers.
- Enter or double-click shows the place in the editor, “Line compare …” (Ctrl+T) both versions of the whole file.
- Declaration and body of a method are one row. Methods show their parameter types, so overloads can be told apart, and with changed parameters both versions are shown: `Buchen(Integer) → Buchen(Integer, string)`.
- “Changed and moved within the file” names both. If only the visibility or the section has changed, the row says `private → public`.
- Units in uses clauses have rows of their own too. What belongs to no element, such as directives, the header comment and the name of the unit, is listed together under “Everything else”.
- “Renamed only” means: in the element only identifiers are replaced by others everywhere, and their declarations have the new names too. If only a different name is used at some place, such as `True` instead of `False`, the element counts as changed.
- Atlas says “moved to …” only when comparing the working copy with HEAD or BASE: only then it is certain which other units belong to the same change (at most 50). For backups and older versions the element is listed as removed.
- Atlas compares projects (`.dpr`) and packages (`.dpk`) like units. If a version cannot be read because of a syntax error, or if the Atlas server is not running, the window names the reason and shows the line compare below.
- The comparison runs in the background on the Atlas server; the IDE does not wait for it. It is the same one as in the window “Atlas compare”.

### Bar above generated files (#3855, `vcs.generatedFiles`)

If the file is listed in `Tools/CI/generated-files.json` of its repository, the editor shows “This file is generated by …” (on by default):

- *Copy command* puts the call of the script on the clipboard.
- *Discard changes* loads the state of the main branch into the editor after a confirmation. Ctrl+Z undoes it; saving is up to you.
- *Open source* shows the script.
- Files in the `mixed` list (e.g. `README.md`) are maintained by hand and get no bar.

<a id="window-atlasbranches"></a>
### Branch overview and cleanup (#2586, `vcs.branches.show`)

"Show branches" in the Atlas menu (section *Version control*), in the command palette or *View › Atlas › Branches* opens the dockable window "Atlas Branches" with the branches of the active project, Git and SVN.

- For each branch the list shows its state, ahead and behind against the *base* (default: main branch), last commit, author and issue. The list appears first, state and distance follow branch by branch in the background. *Show* and the search field narrow it down.
- "Switch" (Enter, double-click) changes to the branch; with local changes Atlas asks first, and also when it cannot determine them. With unsaved files of the working copy in the editor Atlas does not switch and asks you to save them first. For a remote Git branch without a local one, the local branch is created with its upstream.
- "Delete merged …" (Ctrl+G) and "Delete selected …" (Del) first show a dialog with every command. "Remote ones too" and `git branch -D` for equivalent branches are separate check boxes there, off by default; with SVN the dialog has the commit message. "Delete merged …" always leaves `main`, `master`, `develop`, `trunk` and the default branch of the server alone, even if the main branch of the project is a different one; selected individually they can be deleted.
- After the confirmation Atlas reads the state again. Branches that have new commits since they were listed, are no longer merged, have been checked out in the meantime or are gone stay as they are and are named. Remote Git branches have to be contained in the base on one of the servers (remotes), not only in the local one; if no remote has the base, they stay. If the server no longer has a branch (GitHub often deletes it after the pull request), Atlas only removes the local copy (`git branch -d -r`).
- Before deleting, Atlas appends the last tips with the command to restore them to `Atlas\deleted-branches.txt` below `%LOCALAPPDATA%` (context menu "Open restore list"). If the file cannot be written, nothing is deleted. After `git branch -D` the commits often belong to no branch any more; `git gc` removes such commits (by default once they are older than two weeks), so restore soon.
- SVN: the list shows the folder of the branches, trunk is not part of it; switching back to trunk happens outside the window.

Setting: `vcs.branches.show` (on by default) hides command and window.

The rules:

- Git: local and remote branches with tip, current branch and deleted upstream ("gone", a hint only), worktrees from `git worktree list` with their folder.
- State of each branch against the base: ahead/behind (`git rev-list --left-right --count`), "fully contained" (no commit ahead), "equivalent" (squash or rebase merge: `git merge-tree --write-tree` yields the base's tree, with git 2.41 or later and without merge drivers from `.gitattributes`) or "not merged".
- SVN: branches at the location from `vcs.branch.svn.location` without the last `{name}` part (`{projektwurzel}/branches/{name}` with `^/Kasse/trunk` gives `^/Kasse/branches`), ahead/behind via `svn mergeinfo --show-revs eligible` in both directions; no eligible revisions = merged. If the branch has no revision of its own apart from its creation and the base has taken nothing from it, the state is "no commits of its own": it is not part of "Delete merged" but can be deleted individually. Branches merged without merge tracking stay "not merged".
- Cleanup: locked are the current branch, the main branch, the base and branches checked out in a worktree, each together with the local or remote branch of the same name, as well as unmerged and unknown ones; equivalent ones only after an explicit confirmation (`git branch -D`), remote Git branches only with "Remote too" (`git push --force-with-lease=… <remote> --delete …`): if someone has pushed new commits in the meantime, git refuses the deletion. `git branch -d` compares with the tracked branch on the server, or with the current branch if there is none; where it would refuse, `git branch -D` is offered with its own check box. SVN deletes with `svn delete <branch URL> -m "<message>"`, which changes the server.
- All commands are fixed before anything runs; a restore list names branch, last tip and command (`git branch <name> <SHA>`, `git push origin <SHA>:refs/heads/<name>`, `svn copy "^/…/<name>@<revision>" "^/…/<name>@"`). Names with special characters are quoted; for names with `"`, `“`, `”`, `„`, `%`, `$`, `!`, `\` or a backtick the command is missing because a shell evaluates them even inside quotes; name and tip are still listed.

### Suggest a commit message (#2587)

"Suggest commit message" in the Atlas menu (section *Version control*) or in the command palette suggests a commit message for the active project from the uncommitted changes, without AI. The first line names the current issue with prefix (`issues.commitPattern`) and title, below it are the changed symbols.

- If the commit dialog of the IDE is open and its field is empty or holds only the prefix of the issue, Atlas enters the suggestion there, else it goes to the clipboard. Existing text is never replaced. The message view says where the suggestion is.
- "Fill the commit dialog of the IDE with the suggestion" (`vcs.commitMessage.fillDialog`, off by default) fills the field under the same conditions as soon as the dialog opens.
- "Refine commit message with the AI assistant …" shows the text of the commit dialog or the suggestion in a dialog of its own. Only "Refine" sends this text to the configured provider, only "Apply" replaces it. Source code and diff are not sent. If the project or one of the changed files matches `assistants.exclude`, nothing is sent and the dialog names the file. Without a provider the command is missing.
- The Open Tools API does not name the project of a commit dialog. The suggestion is therefore always for the active project and covers all changes of its working copy, including files deselected in the dialog.

The MCP tool `suggest_commit_message` returns the same suggestion (Git: index, working tree and new files against HEAD; SVN: against BASE including unversioned files and folders), with the same structure for Git and SVN:

```text
Till: receipts can be printed again (#412)

- Till.Print: new TReceiptPrinter.Again, changed TReceiptPrinter.Print
- Till.Receipts: changed TReceiptList.Selection
- Settings: new till.print.copies
- Tests: new Till.Tests.Print (4 tests)
- Changelog: 412-receipts.md
```

- First line: in the IDE the current issue, for the tool the title passed in (`title`), else empty to fill in.
- Per unit the new, changed and removed classes, methods and routines; fields, constants, variables and properties only counted ("2 fields/constants"), more than eight names per state as well ("changed 14 symbols"). Members of a new or removed class are not listed one by one.
- "Changed" maps the changed lines to symbols like *Affected tests* (#1353); blank lines, comments and indentation do not count. A change outside every symbol (uses, initialization) gives "Unit: changed", a `.dfm`/`.fmx` the form class ("Till.Main (form): changed TMainForm"), an `.inc` the file. A new file without classes and routines is listed as "new".
- Deleted units appear with their classes and routines as removed.
- Renamed units name the old one ("Till.Receipt: renamed from Till.Print"); units moved to another folder and changed on the way are listed as "moved". Files that were only moved share one line ("Moved: One, Two"), from nine on as a count. This works for `git mv` and `svn move`, also of whole folders.
- Own lines for new settings (new `x-key` in `*.schema.json`), new DUnitX tests per test unit and changelog fragments (`changelog.d/*.md`).
- The words follow the language of Atlas (German or English).

<a id="window-atlasunitcompare"></a>
### Check changes (#2585)

"Check changes" in the Atlas menu (section *Version control*), in the command palette (`Atlas.CheckChanges`) and in the context menu of the project manager checks all uncommitted changes of the working copy before the commit. The check runs in the running Atlas server and includes unsaved text. It reports the same findings as `AtlasServer --check <folder> --diff HEAD --include-uncommitted`.

- Scope: Git against HEAD including the index and new files, SVN against BASE; the whole working copy, not only the projects of the group. For a changed `.dfm`/`.fmx` Atlas also checks the unit, for a changed `.inc` the units that include it.
- The result is shown in the window "Atlas Results": one group per file with "✖" and the number of findings, "✓" without findings or "–" for files that Atlas does not check and deleted ones. Files with findings come first, Enter and double-click jump to the place.
- If a project file (`.dproj`, `.dpr`, `.dpk`) or the `atlas.json` has changed, the command line checks all units, the IDE still only the changed ones. A note in the result names the files.
- The Atlas status bar shows "Checking changes: 12 of 40" (a click cancels), then "✓ Changes clean" (green) or "2 findings in changes" (yellow, red with errors; a click shows the result). The line only applies to the state that was checked: it disappears as soon as a file of the working copy is saved, unsaved text or a checked file on disk changes, after a commit or a switch of the branch, and with a project from another working copy.
- If the server is not running yet or is still loading projects and index, the check waits and then starts by itself; a click on the status line cancels this as well.
- "Check when the commit dialog of the IDE opens" (`vcs.checkChanges.beforeCommit`, off by default) starts the check once per dialog. If there are findings, a notification with "Show" appears. The commit never waits for it and is never prevented. The Open Tools API does not name the project of the dialog; Atlas checks the working copy of the active project.
- "Report only findings in changed lines" (`vcs.checkChanges.changedLinesOnly`, off by default) leaves out findings that were already there in a changed file. New files count as a whole, missing accompanying changes (`coChange`) always.

### Compare by classes and methods (#2055, `vcs.structuredDiff`)

"Compare with HEAD (by method)" in the Atlas menu (section *Version control*), in the command palette or *View › Atlas › Compare by method* opens the dockable window "Atlas compare". It compares two versions of a unit by uses, types, classes with their members, routines, initialization and finalization instead of by lines. Reordering methods shows no change there.

- Version: the last commit (Git HEAD, SVN BASE) against the working copy, or the branch point. For the branch point the tree lists all changed units of the branch; Atlas compares their texts one after another. While the window is hidden or behind another tab, the run waits and continues afterwards. Only the texts of the selected unit stay in memory; Atlas reads another one again when you select it. If it has changed since the comparison, all of it is shown by lines with a hint, and F5 compares again.
- The tree on the left: unit, class, entry with its state (changed, new, removed, moved with direction, renamed?; after a change of section with the old and the new one, for example private → public). "renamed?" means: another name, otherwise equal or almost equal. The heading adds up, for example "1 changed · 3 moved · 1 new · 0 removed".
- "Changes only" hides equal entries, "Hide moved" those that only moved (default from `vcs.structuredDiff.hideMoved`).
- On the right are only the lines of the selected entry, removed and new ones colored, with its position before and after above them. The comparison of the whole unit leaves out long equal stretches. Ctrl+C copies the selected lines, F7 and F8 jump to the previous and next change, F5 reads again. Enter, double-click or "Go to code" opens the entry in the editor.
- If a version cannot be parsed or the Atlas server is not running, Atlas shows the whole unit compared by lines and names the reason.
- Unsaved changes in the editor count.
- *Compare by method* is also offered at the block of the change marks as long as they compare with the last commit, and below the commit of the line history; there it shows the unit before and after that commit.
- Where the IDE shows differences (tabs *History*, *Diff*), "Atlas compare" can be selected as a viewer and compares the two chosen versions.

Settings: `vcs.structuredDiff` (on by default) offers command, window, *Compare by method* and the viewer, `vcs.structuredDiff.hideMoved` (on by default) leaves out what only moved when the window opens.

<a id="window-atlascommitsplit"></a>
### Split changes into commits (#2589, `vcs.commitSplit`) *(experimental)*

"Split changes into commits" in the Atlas menu (section *Version control*), in the command palette or *View › Atlas › Split into commits* opens the dockable window "Atlas Split Commits". It sorts the uncommitted changes of the active project by context into groups that become commits on a click, with SVN changelists.

- At the top are the groups in the order of the commits with their blocks (file, lines, symbol), below them the message of the selected group. What is already in the index (`git add`) forms the first group.
- With many changed files the proposal takes longer. The window then shows the step and how many files are done; "Cancel" stops it. The IDE stays responsive.
- Rearranging: drag blocks to another group or use "Move to" (Ctrl+M), "New group", move groups with Ctrl+↑/↓, Del leaves blocks out. Enter or double click shows the block in the editor.
- F2 jumps to the first line of the message, the title of the group. A message you wrote yourself stays when rearranging, the others are recalculated.
- When the window opens again, Atlas compares the split with the files. If they changed, a new proposal appears. A split edited by hand stays with a warning instead until "Suggest again" replaces it.
- If a group uses identifiers that only a later group introduces or that are left out, ⚠ marks the group and a note above the tree says so: the commit would not build on its own.
- "Create commits" creates exactly the commits shown, with the hooks of the repository. Files in the working directory stay as they are; exactly the blocks left out remain. If the files or the staged part (`git add`) changed since the proposal, or a merge or rebase is in progress, Atlas creates nothing. Files whose encoding changed and files with their own Git filter cannot be split into blocks; they appear as a whole file, and so do files over 5 MB. Changed files inside submodules are left out, and so are files that differ only in line endings when Git normalizes them. If a hook rejects a commit, HEAD and index are back as before. If someone else's commit is added meanwhile or the branch is switched, Atlas stops and undoes nothing.
- "Undo" restores HEAD and index exactly as they were before, also after restarting the IDE. It works as long as there is no further commit, none of them has been pushed and nothing has been staged since. It does not touch files: if a hook or another program changed them after creating the commits, the message names them and the reference that keeps the previous state including new files (`refs/atlas/split-backup/…`). A later split never overwrites a backup that a message has named; it stays until `git update-ref -d <reference>` deletes it, and `git for-each-ref refs/atlas/split-backup` lists all of them. If the IDE ends in the middle of creating the commits, the window says so the next time you open it, and "Undo" cleans up.
- SVN commits whole files only. Every group therefore becomes a changelist "Atlas 1: …", and a file goes with all its blocks into the first group that contains one of them. Unversioned files and files in changelists of your own stay out. Commit each list afterwards, for example with `svn commit --changelist`. Files from new, moved or deleted folders go into no list because SVN commits them only with the folder (`svn commit <folder>`), missing files only after `svn delete`; the message names them.
- Files not saved in the editor are missing in the split; the window points that out.

Setting: `vcs.commitSplit` (off by default) shows the command and the window.

With `split: true`, the MCP tool `suggest_commit_message` returns the same proposal as text. Nothing is committed.

```text
Proposed commits: 2, nothing is committed.

Commit 1 of 2: Rename cTimeout → cTimeoutMs
Reason: the same replacement in 2 blocks
Blocks: Src/Till.Consts.pas:4, Src/Till.Print.pas:4
Message:
Rename cTimeout → cTimeoutMs

- Till.Consts: new 1 field/constant, removed 1 field/constant
- Till.Print: changed Wait

Commit 2 of 2: Change to Till.Print
…
```

- Atlas splits every changed file into blocks (like `find_breaking_change`, #4003; files that are not Pascal source are one block) and orders them like this:
  1. **Rename:** blocks that differ only by the same replacement of a name, one commit per replacement across all files; only from two blocks on, a single replacement is an ordinary change.
  2. **Change:** the remaining blocks, coupled like `find_breaking_change` (declaration and use, new routine and call, uses change with its unit). A test unit (`Till.Receipts.Tests`) joins the tested unit (`Till.Receipts`).
  3. **Docs and changelog** (`*.md`, `*.txt`): into the change if there is exactly one, else an own commit.
  4. **Formatting:** blocks in which only whitespace changes.
- Per commit: title, reason, the blocks as `path:line` in the new state and the message in the structure above, compared with the state after the commits before.

### Atlas windows under *View › Atlas* (`commands.viewMenu.windows`)

- Every dockable Atlas window opens from there, like the IDE windows under *View*. Directly in it: *Findings*, *Results*, *Outline*, *Atlas server* and the windows of the modules (such as start page, architecture, hotspots, unit relations, query, replace, bookmarks, tests, compiler switches, board and flow map); the debugger windows are in the submenu *Debug* (also without an open project, so the layout can be set up), *Atlas Structure* and *Event map* in the submenu *Designer*.
- An entry only shows while its feature is on; the windows of the designer bar also need the designer bar (`editor.designerBar`). For an open window the entry brings it to the front and does not close it.

## Commands, status and notifications

| Feature | Shortcut |
|---|---|
| **Command palette** for all Atlas commands | Ctrl+Shift+P |
| **Atlas status field** with index progress and quick switches | Ctrl+Shift+Alt+A |
| **Notification centre**: collects messages from builds, checks, the server and the issue tracker | Ctrl+Shift+Alt+N |
| **Find selection** | F3 or Shift+F3 |

Notification centre:

- filter by source and by "All", "Unread", "Read"; unread entries have a dot and a bold title
- "Mark as read" on the entry, "Mark all as read" and "Clear list" for the selected source; for "Issues" the header also shows how long the notifications stay
- for "Issues" and "All sources" "Clear list" also deletes the stored history of the issues

<a id="window-atlasserverstatus"></a>
### Atlas server window (#1356, `server.statusWindow`)

- Opened via *Atlas › Help and diagnostics*, command `Atlas.ServerStatus`, click on the *Server* line of the status window, double-click on the status in the Atlas status bar
- Shows:
  - process, version, uptime, state (loading, ready, checking) and restarts of the session
  - memory per area (symbols, usages, library units, syntax trees, open documents, rest) as bars against the budget with the hint “usages are being offloaded”
  - the 10 slowest units and rules of the last check run
  - the slowest requests, queue and cache hits
  - below the last check run what the findings cache contributed (#3957): files taken over, checked with project-wide rules only and checked completely, with the reasons for the complete check in brackets (new, changed, used unit changed, suppression, differing project-wide findings)
- Double-click opens the unit or the rule settings.
- It reads the status the status lines fetch every 5 s anyway and only while visible.
- Buttons:
  - *Refresh* asks at once
  - *Rebuild index*
  - *Create diagnostic package …* writes a ZIP with the bug report (#108), status, the session log and, with `--trace`, the trace of the last minutes, anonymised like the bug report and never with credentials, after a preview

<a id="window-atlasdiagnostics"></a>
### Plugin timings in the diagnostic window (`diagnosticMode.pluginTimings`, `diagnosticMode.slowThresholdMs`)

With the diagnostic mode on, *Atlas diagnostics* shows what in Atlas is slow right now:

| Tab | Content |
|---|---|
| *Main thread* | how busy Atlas kept the IDE over the last 60 s, own time per feature (calls, total, mean, max, calls above the threshold, share) and the last 200 slow calls with the Atlas action that ran; context menu *Show only X*, *Switch off until restart*, *Copy row* |
| *Main thread per module* | per Atlas module (package) the time on the main thread over the last 60 s, the peaks from 50 ms and the most frequent entry; from the eleventh module on one summary row, below it the time of Atlas in total. A click on a header sorts, a double-click shows the entries of the module since start (calls, total, mean, max) |
| *Server* | each request with count, mean, max, how often the main thread waited and for how long on average, timeouts, cancellations and errors |
| *Background* | working time of every completion source in the worker thread and how often it was too slow |
| *Hangs* | the freeze watchdog's reports of the session and whether Atlas was involved |
| *Completion* | the previous window |
| *Stability* | the history from the stability log (#4016, see below): bars per day, table per version, events of the selected day |

- *Pause*, *Reset* and *Copy report* (without source code and file names)
- Switched off, no measuring point runs
- *Main thread per module* (#3925, `diagnostics.mainThreadByModule`, on by default) measures on its own, also without the diagnostic mode, so that a diagnostic package shows the minutes before a hang:
  - an entry is a timer, a notifier, a command, a queued call or a server answer; its name is the method that creates it. When one module calls into another, the time counts only there
  - time in modal dialogs and in calls into the IDE does not count; open context menus are excluded only while the diagnostic mode measures the plugin times, otherwise the line with the total says that they count. When a modal dialog opens a second one, the time of the second counts
  - timers and IDE callbacks that do not run through Atlas's guard are missing; callbacks the core wraps count for `Atlas.IDE.Base`
  - once a module unregisters it disappears from the table
  - *Pause* also freezes this tab (measuring goes on), *Reset* also restarts its measurement

The *Stability* tab shows weeks instead of the current session and does not need `diagnosticMode.pluginTimings`:

- Filters by period (7, 30 or 90 days), version and kind of event; they apply at once
- One stacked bar of the event kinds per day, vertical lines where the version changes; a click selects the day
- *Per version*: days, crashes, hangs over 1 s, trips, server restarts and internal compiler errors for each Atlas and Delphi version; slowdowns do not count as trips
- *Events on …*: Enter copies the details, Ctrl+C the row, a double-click on a hang shows it on the *Hangs* tab as long as it is still there
- *Copy report* copies the evaluation together with the chosen filters, *Clear history …* deletes all events after asking
- In a narrow window the tabs take several rows; the *Per version* table keeps the width of its numbers and scrolls sideways (also with ← and →)

<a id="analyze-diagnostic-package"></a>
### Analyzing the diagnostic package (#3636)

The MCP tool `analyze_report` evaluates the hangs in the diagnostic package of “Report a problem” (ZIP) or in `atlas.log` (example: “Analyze the diagnostic package `atlas-diagnose.zip`”):

- Hangs are grouped by cause, longest total time first: per group the count, total and longest time, the Atlas activity and the Atlas frames or IDE module the hang was in, plus GDI and USER objects and the address space during the longest hang (#4010) if the log names them.
- Each group gets a verdict: *new*, *known (#issue)*, *fixed in version x* (if the package is older: “gone after the update”; if the cause still shows in a package from that version on, the analysis says so) or *not Atlas* (open IDE menu, message loop hook, waits inside IDE parts).
- The section “Not solvable in Atlas” collects the causes in the IDE and the environment; entries without an Atlas caller get a hint on how to narrow them down.
- The verdicts come from `known-hangs.json`, which every release ships next to `AtlasServer` (source `Setup/known-hangs.json`, schema `schemas/known-hangs.schema.json`, checked by `Tools/Check-KnownHangs.ps1`). If the file is broken or missing, the analysis runs without verdicts and names the reason.
- Routines in Atlas frames are recognized only with the symbols of the package's version (map file, arguments `map`, `exe` or `project`); without them the analysis assigns by activity and module and says so.
- If the package contains `main-thread.json` (#3925), the section “Main thread per module” follows with the ten most expensive modules of the last 60 s.
- The output contains nothing the package does not already contain: no window names, paths or user names (#1478).
- A new known cause goes into `Setup/known-hangs.json`: `id`, `origin` (`atlas`, `ide`, `environment`), how to recognize it (`activity`, `routines`, `module`), `issue`, `fixedIn` (only for `atlas`) and title and explanation in German and English; if several entries match, the first one wins.

## Files

- **Silent reload** of files changed outside the IDE

## Robustness

- No error in Atlas reaches the IDE
- Hang watchdog with log
- Stack traces with unit and line for every caught error
- Check rules and editor features handle arbitrarily deeply nested expressions without recursion
  - a unit beyond the 100000-level net gets the hint `unit-too-deep` instead of silently losing its findings
- A feature that keeps failing is switched off on its own (with a notification to switch it back on) while the others keep running
- Hang guard per feature (#4009, `diagnostics.hangGuard`, on by default): if the IDE keeps getting stuck in the same Atlas feature, Atlas first slows it down and then switches it off
  - hangs from `diagnostics.hangGuardThresholdMs` (default 1000 ms) within ten minutes count; the watchdog does not see hangs shorter than `robustness.hangThresholdMs`, so the larger of the two values applies. Only the time the main thread spent in the feature itself counts; a long hang of the IDE with an Atlas feature running briefly at its end does not
  - first and second hang: the feature works at twice, then at four times its interval and shows changes accordingly later. Designer bar, Atlas structure, event map, unit relations and the problem list can do that; for all others Atlas only counts
  - third hang: the feature is switched off until the IDE is restarted, the others keep running
  - every step appears in the notification center with feature, duration and threshold, plus “Copy stack”, “Normal interval” or “Switch back on” (both start counting anew) and “Threshold …”; log and stability log record it (slowdown and switch-off are separate kinds of event)
  - time of the IDE itself, compiling, modal dialogs and hangs without a running Atlas feature do not count
  - hangs in a command the user started are only logged: they neither slow the feature down nor switch it off
- Memory of the IDE (#4010): row “Memory” in the Atlas status field (ID `atlas.memory`, can be hidden with `statusField.hidden`), measured every 5 s
  - tooltip: address space (in the 32-bit IDE with the largest free block), GDI and USER objects with limit, share and growth since the start of the session. The limit comes from the Windows registry (`GDIProcessHandleQuota`, `USERProcessHandleQuota`), 10,000 without an entry
  - from `diagnostics.handleWarnPercent` on (default 80 %, 0 = never) Atlas advises once per session to save and restart the IDE: at the limit it paints black areas and can no longer create windows
  - hang report and diagnostic package contain the values
  - in diagnostic mode Atlas logs the difference to the state at opening after an Atlas window was closed and after a module was unloaded; if it grows with every cycle of the same window, the tooltip names it. The values are estimates because the IDE creates handles in passing, too
- Server crashes are logged with their cause (exit code, stderr); a server that crashes the same way twice is not restarted in a loop
- Safe start after a crash
  - a slow IDE start is not a crash: instead of switching features off next time, Atlas names how long it held up the start and which of its parts took longest
  - an IDE started with `ATLAS_NO_SESSION_MARKER=1`, such as a build IDE a script starts, neither counts as a crash itself nor evaluates crashes of other IDEs
- Stability log (#4016): IDE crashes, hangs above the threshold, features switched off by the fuse, features slowed down by the hang guard (#4009), server crashes and internal compiler errors, one line each in `%LOCALAPPDATA%\Atlas\stability.jsonl`, shared by all Delphi versions
  - each entry has the time, the Atlas and Delphi version and the feature; compiler errors keep only their codes and the used address space
  - project, unit and file names never go into it, nothing is sent
  - switch it off with `diagnostics.stabilityLog`; `diagnostics.stabilityDays` sets how long it is kept (default 90 days); the diagnostic package takes the last 30 days along
  - a crash is dated to the last sign of life of its session (accurate to about two minutes), not to the next start
  - crashes of sessions with `ATLAS_NO_SESSION_MARKER=1` are missing
- Its own data files (favorites, histories, bookmarks, notes …) are replaced in one step, and a damaged one is kept next to it as `.defekt` instead of being silently overwritten
- Bug report to attach
- Anonymous diagnostics (#1478): plugin and server logs, bug report, status, diagnostic package and `--timings` name projects, units, paths, users and messages only as `name#N`, `datei#N`, `text#N`; real names only by explicit choice (`diagnostics.log.names`, “Anonymize bug reports” off, `--log-names`), noted in the package. Before saving, Atlas shows every file of the package.
- Key conflicts with other extensions (GExperts, CnPack, MMX) are detected
- Every crash of a request in the server is saved as a reproducible case (`%LOCALAPPDATA%\Atlas\crash`):
  - request, recent messages, snapshot of the file, settings without credentials, call stack
  - `wiederholen.cmd` for `AtlasServer --replay`
  - `Tools/New-CrashTest.ps1` turns it into a DUnitX test
- The notice after the restart names method, file, line and exception with “Open case” and “Create issue”
- As a safety net the server skips a request that crashed twice on the same unchanged file, visible in the status bar and the problems window

Settings: `server.crashCases`, `server.crashSkip`

## Other

- **Update check** only after consent; **update installer** (#1519): “Update now” downloads and verifies the update in the background and a console window applies it when the IDE closes, with module selection, rollback and the result on the next start (`updates.install`, `updates.channel`, `updates.newModules`); Delphi 12 gets it built from source
- **Accessibility:** lists and tooltips readable by UI Automation
