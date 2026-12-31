unit Atlas.IDE.Build.Tasks.Internals.Definitions.Tests;

// Tests für den Abschnitt "tasks" der atlas.json (#900): Felder, Vorgaben,
// verworfene Einträge, Variablen, Projekt vor global, Tasten, beforeBuild.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskDefinitionsTests = class
  public
    /// <summary>Der Optionsdialog (Base) kennt das Modul Build nicht und nimmt TasksBeforeBuildNames (#1455).
    /// </summary>
    [Test]
    procedure BeforeBuildNamesMatchSettings;
    [Test]
    procedure ExampleOfTheIssueIsRead;
    [Test]
    procedure DefaultsAndCustomMatcher;
    [Test]
    procedure InvalidEntriesAreDroppedWithReason;
    [Test]
    procedure ProjectWinsOverGlobalByName;
    /// <summary>Gruppe zwischen Projekt und global (#2297).</summary>
    [Test]
    procedure GroupSitsBetweenProjectAndGlobal;
    [Test]
    procedure MergeWithoutGroupKeepsProjectBeforeGlobal;
    [Test]
    procedure InvalidGroupEntriesDoNotShadowGlobalOnes;
    [Test]
    procedure VariablesAreExpanded;
    [Test]
    procedure KeysAreParsed;
    [Test]
    procedure BeforeBuildFollowsTaskThenGlobalForChecks;
    /// <summary>runOn und files (#2299): Vorgabe von Hand, Masken getrimmt, leere fallen weg.</summary>
    [Test]
    procedure RunOnAndFilesAreRead;
    /// <summary>Unbekanntes runOn und falsche Masken werden gemeldet; die Aufgabe bleibt, von Hand (#2299).</summary>
    [Test]
    procedure InvalidRunOnAndFilesAreReported;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Launcher,
  Atlas.IDE.Build.Tasks.Internals.Definitions;

const
  cOriginNames: array[TAtlasTaskOrigin] of string = ('project', 'group', 'global');
  cExample =
    '{' + sLineBreak +
    '  // Kommentare sind erlaubt' + sLineBreak +
    '  "tasks": [' + sLineBreak +
    '    { "name": "Delphi-12-Prüfung", "command": "pwsh", "args": ["Tools/Check-Delphi12.ps1"],' + sLineBreak +
    '      "cwd": "${projectDir}", "group": "check", "matcher": "pwsh", "key": "Ctrl+Alt+1" },' + sLineBreak +
    '    { "name": "Konfigurationsdoku", "command": "pwsh", "args": ["Tools/Update-ConfigDoc.ps1"], ' +
    '"group": "other" }' + sLineBreak +
    '  ]' + sLineBreak +
    '}';

/// <summary>„Stelle Art Wert“ je verworfenem Eintrag, getrennt durch „|“.</summary>
function IssueList(const AIssues: TAtlasTaskIssues): string;
var
  mIssue: TAtlasTaskIssue;
  mText: string;
begin
  Result := '';
  for mIssue in AIssues do
  begin
    mText := mIssue.Where + ' ' + GetEnumName(TypeInfo(TAtlasTaskIssueKind), Ord(mIssue.Kind));
    if mIssue.Value <> '' then
    begin
      mText := mText + ' ' + mIssue.Value;
    end;
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + mText;
  end;
end;

{ TAtlasTaskDefinitionsTests }

procedure TAtlasTaskDefinitionsTests.BeforeBuildNamesMatchSettings;
var
  mMode: TAtlasTaskBeforeBuild;
begin
  Assert.AreEqual(Integer(Length(cTasksBeforeBuildNames)), Ord(High(TAtlasTaskBeforeBuild)) + 1);
  for mMode := Low(TAtlasTaskBeforeBuild) to High(TAtlasTaskBeforeBuild) do
  begin
    Assert.AreEqual(TAtlasTasks.cBeforeBuildNames[mMode], cTasksBeforeBuildNames[Ord(mMode)]);
  end;
end;

procedure TAtlasTaskDefinitionsTests.ExampleOfTheIssueIsRead;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse(cExample, TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual(2, Integer(Length(mTasks)));
  Assert.AreEqual(0, Integer(Length(mIssues)), IssueList(mIssues));
  Assert.AreEqual('Delphi-12-Prüfung', mTasks[0].Name);
  Assert.AreEqual('pwsh', mTasks[0].Command);
  Assert.AreEqual('Tools/Check-Delphi12.ps1', string.Join('|', mTasks[0].Args));
  Assert.AreEqual('${projectDir}', mTasks[0].Cwd);
  Assert.AreEqual<TAtlasTaskGroup>(TAtlasTaskGroup.Check, mTasks[0].Group);
  Assert.AreEqual<TAtlasTaskMatcherKind>(TAtlasTaskMatcherKind.Pwsh, mTasks[0].Matcher.Kind);
  Assert.AreEqual(Integer($C031), Integer(mTasks[0].Key), 'Strg+Alt+1');
  Assert.AreEqual('pwsh Tools/Check-Delphi12.ps1', mTasks[0].CommandLine);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Project, mTasks[0].Origin);
  Assert.AreEqual<TAtlasTaskGroup>(TAtlasTaskGroup.Other, mTasks[1].Group);
  Assert.AreEqual<TAtlasTaskMatcherKind>(TAtlasTaskMatcherKind.None,
    mTasks[1].Matcher.Kind, 'ohne matcher keine Befunde');
  Assert.AreEqual(0, Integer(mTasks[1].Key));
end;

procedure TAtlasTaskDefinitionsTests.DefaultsAndCustomMatcher;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"name":"Lint","command":"lint.exe","timeoutSec":30,' +
    '"env":{"LINT_MODE":"strict","LEVEL":"${config}"},"beforeBuild":"block",' +
    '"matcher":{"regex":"^(?<file>[^ ]+) L(?<line>\\d+) (?<severity>\\w+): (?<message>.*)$",' +
    '"severityMap":{"BAD":"error","MEH":"warning","FYI":"info"},"severity":"warning"}},' +
    '{"name":"Ohne","command":"x"}]}', TAtlasTaskOrigin.Global, mIssues);
  Assert.AreEqual(2, Integer(Length(mTasks)));
  Assert.AreEqual(0, Integer(Length(mIssues)), IssueList(mIssues));
  Assert.AreEqual(30, mTasks[0].TimeoutSec);
  Assert.AreEqual('LINT_MODE|LEVEL', string.Join('|', mTasks[0].EnvNames));
  Assert.AreEqual('strict|${config}', string.Join('|', mTasks[0].EnvValues));
  Assert.IsTrue(mTasks[0].HasBeforeBuild);
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Block, mTasks[0].BeforeBuild);
  Assert.AreEqual<TAtlasTaskMatcherKind>(TAtlasTaskMatcherKind.Custom, mTasks[0].Matcher.Kind);
  Assert.AreEqual('bad|meh|fyi', string.Join('|', mTasks[0].Matcher.SeverityWords));
  Assert.AreEqual<TAtlasTaskSeverity>(TAtlasTaskSeverity.Warning, mTasks[0].Matcher.SeverityValues[1]);
  Assert.AreEqual<TAtlasTaskSeverity>(TAtlasTaskSeverity.Warning, mTasks[0].Matcher.DefaultSeverity);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Global, mTasks[0].Origin);
  // Vorgaben.
  Assert.AreEqual(TAtlasTasks.cDefaultTimeoutSec, mTasks[1].TimeoutSec);
  Assert.AreEqual<TAtlasTaskGroup>(TAtlasTaskGroup.Other, mTasks[1].Group);
  Assert.IsFalse(mTasks[1].HasBeforeBuild);
  Assert.AreEqual('', mTasks[1].Cwd);
end;

procedure TAtlasTaskDefinitionsTests.InvalidEntriesAreDroppedWithReason;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"command":"a"},{"name":"B"},42,' +
    '{"name":"C","command":"c","group":"lint","matcher":"gcc","key":"Q","timeoutSec":-1,"beforeBuild":"stop"},' +
    '{"name":"c","command":"zweite"},{"name":"D","command":"d","matcher":{"severity":"error"}}]}', TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual(2, Integer(Length(mTasks)), 'C und D bleiben');
  Assert.AreEqual('C', mTasks[0].Name);
  Assert.AreEqual('c', mTasks[0].Command, 'doppelter Name: die erste gilt');
  Assert.AreEqual<TAtlasTaskGroup>(TAtlasTaskGroup.Other, mTasks[0].Group);
  Assert.AreEqual<TAtlasTaskMatcherKind>(TAtlasTaskMatcherKind.None, mTasks[0].Matcher.Kind);
  Assert.AreEqual(0, Integer(mTasks[0].Key), 'Q ohne Strg/Alt stört das Tippen');
  Assert.AreEqual(TAtlasTasks.cDefaultTimeoutSec, mTasks[0].TimeoutSec);
  Assert.IsFalse(mTasks[0].HasBeforeBuild);
  Assert.AreEqual<TAtlasTaskMatcherKind>(TAtlasTaskMatcherKind.None, mTasks[1].Matcher.Kind, 'Objekt ohne regex');
  // ohne name, ohne command, kein Objekt, group, matcher, key, timeoutSec, beforeBuild, doppelt, regex.
  Assert.AreEqual('tasks[0] MissingName|B MissingCommand|tasks[2] TaskType|C UnknownGroup lint|' +
    'C UnknownMatcher gcc|C KeyUnreadable Q|C TimeoutValue|C BeforeBuildValue stop|c DuplicateName|' +
    'D MatcherWithoutRegex', IssueList(mIssues));
  // Kein Array, ungültiger Text.
  mIssues := nil;
  Assert.AreEqual(0, Integer(Length(TAtlasTasks.Parse('{"tasks":{}}', TAtlasTaskOrigin.Project, mIssues))));
  Assert.AreEqual(' TasksType', IssueList(mIssues));
  Assert.AreEqual(0, Integer(Length(TAtlasTasks.Parse('{ kaputt', TAtlasTaskOrigin.Project, mIssues))));
  Assert.AreEqual(0, Integer(Length(TAtlasTasks.Parse('', TAtlasTaskOrigin.Project, mIssues))));
end;

procedure TAtlasTaskDefinitionsTests.ProjectWinsOverGlobalByName;
var
  mProject, mGlobal, mMerged: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mProject := TAtlasTasks.Parse('{"tasks":[{"name":"Prüfen","command":"projekt"}]}', TAtlasTaskOrigin.Project,
    mIssues);
  mGlobal := TAtlasTasks.Parse('{"tasks":[{"name":"prüfen","command":"global"},{"name":"Format",' +
    '"command":"fmt"}]}', TAtlasTaskOrigin.Global, mIssues);
  mMerged := TAtlasTasks.Merge(mProject, nil, mGlobal);
  Assert.AreEqual(2, Integer(Length(mMerged)));
  Assert.AreEqual('projekt', mMerged[0].Command);
  Assert.AreEqual('Format', mMerged[1].Name);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Global, mMerged[1].Origin);
  Assert.AreEqual(1, TAtlasTasks.IndexOf(mMerged, 'FORMAT'));
  Assert.AreEqual(-1, TAtlasTasks.IndexOf(mMerged, 'fehlt'));
end;

/// <summary>Namen und Herkunft der zusammengeführten Aufgaben als „Name:Herkunft“ mit „|“.</summary>
function NamesWithOrigin(const ATasks: TAtlasTaskDefinitions): string;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := '';
  for mTask in ATasks do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + mTask.Name + ':' + cOriginNames[mTask.Origin];
  end;
end;

procedure TAtlasTaskDefinitionsTests.GroupSitsBetweenProjectAndGlobal;
var
  mProject, mGroup, mGlobal, mMerged: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mProject := TAtlasTasks.Parse('{"tasks":[{"name":"Prüfen","command":"projekt"}]}', TAtlasTaskOrigin.Project,
    mIssues);
  mGroup := TAtlasTasks.Parse('{"tasks":[{"name":"prüfen","command":"gruppe"},{"name":"Format","command":"fmt-g"},' +
    '{"name":"Nur-Gruppe","command":"g"}]}', TAtlasTaskOrigin.Group, mIssues);
  mGlobal := TAtlasTasks.Parse('{"tasks":[{"name":"FORMAT","command":"fmt-global"},{"name":"nur-gruppe",' +
    '"command":"x"},{"name":"Global","command":"y"}]}', TAtlasTaskOrigin.Global, mIssues);
  mMerged := TAtlasTasks.Merge(mProject, mGroup, mGlobal);
  Assert.AreEqual('Prüfen:project|Format:group|Nur-Gruppe:group|Global:global', NamesWithOrigin(mMerged),
    'Projekt vor Gruppe vor global, je Name die nähere Quelle; erst die Aufgaben des Projekts, dann der Gruppe');
  Assert.AreEqual('projekt', mMerged[0].Command);
  Assert.AreEqual('fmt-g', mMerged[1].Command);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Group, mMerged[2].Origin);
end;

procedure TAtlasTaskDefinitionsTests.MergeWithoutGroupKeepsProjectBeforeGlobal;
var
  mProject, mGlobal: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mProject := TAtlasTasks.Parse('{"tasks":[{"name":"A","command":"a"}]}', TAtlasTaskOrigin.Project, mIssues);
  mGlobal := TAtlasTasks.Parse('{"tasks":[{"name":"B","command":"b"}]}', TAtlasTaskOrigin.Global, mIssues);
  Assert.AreEqual('A:project|B:global', NamesWithOrigin(TAtlasTasks.Merge(mProject, nil, mGlobal)));
  Assert.AreEqual('B:global', NamesWithOrigin(TAtlasTasks.Merge(nil, nil, mGlobal)), 'ohne Projekt nur global');
  Assert.AreEqual('A:project', NamesWithOrigin(TAtlasTasks.Merge(mProject, nil, nil)));
  Assert.AreEqual('', NamesWithOrigin(TAtlasTasks.Merge(nil, nil, nil)));
end;

procedure TAtlasTaskDefinitionsTests.InvalidGroupEntriesDoNotShadowGlobalOnes;
var
  mGroup, mGlobal, mMerged: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  // Ohne command fällt der Eintrag der Gruppe weg; der gleichnamige globale gilt dann. Doppelt in der Datei der
  // Gruppe: die erste gilt, die zweite meldet DuplicateName.
  mGroup := TAtlasTasks.Parse('{"tasks":[{"name":"Kaputt"},{"name":"Zwei","command":"eins"},' +
    '{"name":"zwei","command":"zwei"},42]}', TAtlasTaskOrigin.Group, mIssues);
  Assert.AreEqual('Kaputt MissingCommand|zwei DuplicateName|tasks[3] TaskType', IssueList(mIssues));
  mGlobal := TAtlasTasks.Parse('{"tasks":[{"name":"kaputt","command":"global"}]}', TAtlasTaskOrigin.Global,
    mIssues);
  mMerged := TAtlasTasks.Merge(nil, mGroup, mGlobal);
  Assert.AreEqual('Zwei:group|kaputt:global', NamesWithOrigin(mMerged));
  Assert.AreEqual('eins', mMerged[0].Command);
end;

procedure TAtlasTaskDefinitionsTests.VariablesAreExpanded;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
  mVariables: TAtlasTaskVariables;
  mTask: TAtlasTaskDefinition;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"name":"A","command":"${BDS}\\bin\\dcc32.exe",' +
    '"args":["${file}","-E${fileDir}","${config}/${platform}","${groupDir}","${unbekannt}"],' +
    '"env":{"OUT":"${projectDir}\\out"}},{"name":"B","command":"b","cwd":"Tools"},' +
    '{"name":"C","command":"c"}]}', TAtlasTaskOrigin.Project, mIssues);
  mVariables := Default(TAtlasTaskVariables);
  mVariables.ProjectDir := 'C:\Projekt';
  mVariables.GroupDir := 'C:\Gruppe';
  mVariables.FileName := 'C:\Projekt\Source\Kunde.pas';
  mVariables.Config := 'Debug';
  mVariables.Platform := 'Win64';
  mVariables.Bds := 'C:\RAD\23.0';
  mTask := TAtlasTasks.Expand(mTasks[0], mVariables);
  Assert.AreEqual(string.Join('|', mTasks[0].Args), string.Join('|', mTask.WrittenArgs), 'wie geschrieben (#4364)');
  Assert.AreEqual('C:\RAD\23.0\bin\dcc32.exe', mTask.Command);
  Assert.AreEqual('C:\Projekt\Source\Kunde.pas|-EC:\Projekt\Source|Debug/Win64|C:\Gruppe|${unbekannt}',
    string.Join('|', mTask.Args));
  Assert.AreEqual('C:\Projekt\out', mTask.EnvValues[0]);
  Assert.AreEqual('C:\Projekt', mTask.Cwd, 'ohne cwd: Projektordner');
  Assert.AreEqual('${file}', mTasks[0].Args[0], 'die Definition bleibt unverändert');
  Assert.AreEqual('C:\Projekt\Tools', TAtlasTasks.Expand(mTasks[1], mVariables).Cwd, 'relativ zum Projekt');
  mVariables.ProjectDir := '';
  Assert.AreEqual('', TAtlasTasks.Expand(mTasks[2], mVariables).Cwd);
end;

procedure TAtlasTaskDefinitionsTests.KeysAreParsed;
begin
  Assert.AreEqual(Integer($C031), Integer(TAtlasTasks.ParseKey('Ctrl+Alt+1')));
  Assert.AreEqual(Integer($C031), Integer(TAtlasTasks.ParseKey('Strg + Alt + 1')));
  Assert.AreEqual(Integer($6041), Integer(TAtlasTasks.ParseKey('Strg+Umschalt+a')));
  Assert.AreEqual(Integer($0074), Integer(TAtlasTasks.ParseKey('F5')), 'Funktionstaste allein');
  Assert.AreEqual(Integer($2087), Integer(TAtlasTasks.ParseKey('Shift+F24')));
  Assert.AreEqual(0, Integer(TAtlasTasks.ParseKey('Ctrl+Space')));
  Assert.AreEqual(0, Integer(TAtlasTasks.ParseKey('Hyper+1')));
  Assert.AreEqual(0, Integer(TAtlasTasks.ParseKey('Shift+A')));
  Assert.AreEqual(0, Integer(TAtlasTasks.ParseKey('')));
  Assert.AreEqual(0, Integer(TAtlasTasks.ParseKey('F25')));
end;

procedure TAtlasTaskDefinitionsTests.RunOnAndFilesAreRead;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"name":"Prüfung","command":"a","runOn":"SAVE",' +
    '"files":["Packages/**/*.pas"," !**/Tests/** ","",""]},{"name":"Hand","command":"b"},' +
    '{"name":"Ausdrücklich","command":"c","runOn":"manual"}]}', TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual('', IssueList(mIssues));
  Assert.AreEqual(3, Integer(Length(mTasks)));
  Assert.AreEqual<TAtlasTaskRunOn>(TAtlasTaskRunOn.Save, mTasks[0].RunOn, 'Groß-/Kleinschreibung egal');
  Assert.AreEqual(2, Integer(Length(mTasks[0].Files)));
  Assert.AreEqual('Packages/**/*.pas', mTasks[0].Files[0]);
  Assert.AreEqual('!**/Tests/**', mTasks[0].Files[1], 'getrimmt, leere fallen weg');
  Assert.AreEqual<TAtlasTaskRunOn>(TAtlasTaskRunOn.Manual, mTasks[1].RunOn, 'Vorgabe');
  Assert.AreEqual(0, Integer(Length(mTasks[1].Files)), 'Vorgabe der Masken kommt von TAtlasTaskMasks');
  Assert.AreEqual<TAtlasTaskRunOn>(TAtlasTaskRunOn.Manual, mTasks[2].RunOn);
end;

procedure TAtlasTaskDefinitionsTests.InvalidRunOnAndFilesAreReported;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"name":"A","command":"a","runOn":"watch"},' +
    '{"name":"B","command":"b","runOn":"save","files":"**/*.pas"},' +
    '{"name":"C","command":"c","runOn":"save","files":["**/*.pas",3,true]}]}', TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual('A RunOnValue watch|B FilesType|C FilesValue|C FilesValue', IssueList(mIssues));
  Assert.AreEqual(3, Integer(Length(mTasks)), 'die Aufgaben bleiben');
  Assert.AreEqual<TAtlasTaskRunOn>(TAtlasTaskRunOn.Manual, mTasks[0].RunOn, 'unbekannt: von Hand');
  Assert.AreEqual<TAtlasTaskRunOn>(TAtlasTaskRunOn.Save, mTasks[2].RunOn);
  Assert.AreEqual(1, Integer(Length(mTasks[2].Files)), 'nur die Textmaske');
end;

procedure TAtlasTaskDefinitionsTests.BeforeBuildFollowsTaskThenGlobalForChecks;
var
  mTasks, mBefore: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
begin
  mIssues := nil;
  mTasks := TAtlasTasks.Parse('{"tasks":[{"name":"Prüfung","command":"a","group":"check"},' +
    '{"name":"Aus","command":"b","group":"check","beforeBuild":"off"},' +
    '{"name":"Test","command":"c","group":"test","beforeBuild":"warn"},' +
    '{"name":"Doku","command":"d"}]}', TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Block,
    mTasks[0].BeforeBuildFor(TAtlasTaskBeforeBuild.Block));
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Off,
    mTasks[0].BeforeBuildFor(TAtlasTaskBeforeBuild.Off));
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Off,
    mTasks[1].BeforeBuildFor(TAtlasTaskBeforeBuild.Block), 'eigener Wert');
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Warn,
    mTasks[2].BeforeBuildFor(TAtlasTaskBeforeBuild.Off),
    'eigener Wert auch außerhalb von check');
  Assert.AreEqual<TAtlasTaskBeforeBuild>(TAtlasTaskBeforeBuild.Off,
    mTasks[3].BeforeBuildFor(TAtlasTaskBeforeBuild.Block));
  mBefore := TAtlasTasks.BeforeBuild(mTasks, TAtlasTaskBeforeBuild.Warn);
  Assert.AreEqual(2, Integer(Length(mBefore)));
  Assert.AreEqual('Prüfung', mBefore[0].Name);
  Assert.AreEqual('Test', mBefore[1].Name);
  Assert.AreEqual(2, Integer(Length(TAtlasTasks.OfGroup(mTasks, TAtlasTaskGroup.Check))));
  Assert.AreEqual('block', TAtlasTasks.NormalizedBeforeBuild(' BLOCK '));
  Assert.AreEqual('off', TAtlasTasks.NormalizedBeforeBuild('streng'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskDefinitionsTests);

end.
