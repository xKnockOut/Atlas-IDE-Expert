unit Atlas.IDE.Build.Tasks.Runner.Tests;

// Tests für den Läufer der Projektaufgaben (#900) ohne IDE: Palette mit den Aufgaben des aktiven Projekts, Start
// über die Wahl, Gründe für „nicht gestartet“ und Einträge des Menüs. Ausgabe, Starter und Meldungen sind
// Fälschungen im Host-Record.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Runner,
  Atlas.IDE.Build.Tasks.Trust,
  Atlas.Tests.TaskLauncherFake;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskRunnerTests = class
  private
    FFolder: string;
    FProject: string;
    /// <summary>.groupproj, die GroupFileOf meldet; '' = keine Gruppe geöffnet.</summary>
    FGroupFile: string;
    FFake: TAtlasTaskLauncherFake;
    FLauncher: IAtlasTaskLauncher;
    FSaid: TArray<string>;
    FCommands: TArray<TAtlasCommand>;
    FPick: TProc<string>;
    /// <summary>Zustimmungen (F-13) und die Antwort der gefälschten Frage; FAsks zählt die Fragen.</summary>
    FTrustStore: IAtlasTaskTrustStore;
    FTrust: TAtlasTaskTrust;
    FTrustAnswer: TAtlasTaskTrustAnswer;
    FAsks: Integer;
    function NewRunner: TAtlasTaskRunner;
    /// <summary>Zustimmungen über FTrustStore; die Frage zählt FAsks und antwortet FTrustAnswer.</summary>
    function NewTrust: TAtlasTaskTrust;
    /// <summary>atlas.json des Projekts mit einer Aufgabe cTask in der Gruppe AGroup und beforeBuild ABefore.</summary>
    procedure WriteTask(const AGroup, ABefore: string);
    function CompileOf(AKind: TAtlasCompileKind): TAtlasCompileProject;
    function Host: TAtlasTaskRunnerHost;
    /// <summary>Das Projekt liegt in FFolder\Sub, die Gruppe in FFolder: Die atlas.json in FFolder gehört der
    /// Gruppe.</summary>
    procedure UseGroup;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Palette nennt die Aufgaben des Projekts; die Wahl startet den Lauf.</summary>
    [Test]
    procedure ChooseShowsTasksAndPickRuns;
    /// <summary>Unbekannte oder abgelehnte Aufgaben laufen nicht, der Grund kommt zurück.</summary>
    [Test]
    procedure RunByNameGivesReasons;
    /// <summary>Ohne Projekt und ohne Aufgaben keine Palette, sondern eine Meldung.</summary>
    [Test]
    procedure ChooseWithoutTasksSays;
    /// <summary>Menü: ein Eintrag je Aufgabe mit Namen.</summary>
    [Test]
    procedure MenuItemsNameTasks;
    /// <summary>Aufgaben der Gruppe stehen in der Palette mit ihrer Herkunft und laufen (#2297).</summary>
    [Test]
    procedure ChooseShowsGroupTasksWithOrigin;
    /// <summary>Eine neue oder geänderte Gruppendatei lädt die Aufgaben ohne Neustart der IDE neu (#2297).</summary>
    [Test]
    procedure GroupFileChangeReloadsTasks;
    /// <summary>Ohne geöffnete Gruppe zählt eine atlas.json im Ordner darüber nicht (#2297).</summary>
    [Test]
    procedure WithoutGroupTheFolderAboveDoesNotCount;
    /// <summary>Mit Auslöser (#2299) startet die Aufgabe; ein zweiter Auslöser bricht den laufenden Lauf ab und
    /// stapelt nichts.</summary>
    [Test]
    procedure TriggeredRunRestartsInsteadOfStacking;
    /// <summary>„Alle Prüfungen“ startet die Aufgaben der Gruppe check; ohne sie kommt eine Meldung.</summary>
    [Test]
    procedure RunChecksStartsCheckGroup;
    [Test]
    procedure RunChecksWithoutChecksSays;
    /// <summary>Ausgeschaltete Aufgaben (tasks.enabled): nichts läuft, der Grund kommt zurück.</summary>
    [Test]
    procedure DisabledTasksDoNotRun;
    /// <summary>Letzte Aufgabe wiederholen: ohne Lauf eine Meldung, bei laufender Aufgabe „läuft schon“.</summary>
    [Test]
    procedure RepeatLastSaysWithoutRunAndWhileRunning;
    [Test]
    procedure CancelAllReportsCount;
    [Test]
    procedure ToggleOutputSaysBothModes;
    [Test]
    procedure ChooseFindingsListsTasks;
    [Test]
    procedure ChooseFindingsWithoutTasksSays;
    [Test]
    procedure ApplySettingsReloadsTasks;
    [Test]
    procedure TaskNamesOfListsProjectTasks;
    /// <summary>Vor dem Build (#527): block bricht ab und startet, ein zweiter Build meldet „beschäftigt“.</summary>
    [Test]
    procedure BeforeCompileWithBlockCancelsAndStarts;
    [Test]
    procedure BeforeCompileWithWarnLetsBuildRun;
    [Test]
    procedure BeforeCompileIgnoresBackgroundBuilds;
    /// <summary>F-13: Ohne Zustimmung startet eine selbst startende Aufgabe nicht; gefragt wird genau einmal je
    /// Stand.</summary>
    [Test]
    procedure AutomaticRunWithoutConsentStartsNothingAndAsksOnce;
    /// <summary>F-13: Nach „Erlauben“ startet die Aufgabe ohne weitere Frage.</summary>
    [Test]
    procedure AutomaticRunAfterAllowStartsWithoutAsking;
    /// <summary>F-13: Von Hand gestartete Aufgaben fragen nie.</summary>
    [Test]
    procedure ManualRunNeverAsks;
    /// <summary>F-13/F-16/F-24: Ohne Zustimmung startet nichts; die Frage kommt nach dem Compile-Ereignis, und nach
    /// „Nicht jetzt“ bzw. „Nie“ baut Atlas einmal neu, ohne die Aufgabe und ohne weitere Frage.</summary>
    [Test]
    [TestCase('Nicht jetzt', 'False')]
    [TestCase('Nie', 'True')]
    procedure BeforeCompileWithoutConsentStartsNothing(ANever: Boolean);
    /// <summary>F-16: Keine Frage im Compile-Ereignis; nach „Erlauben“ baut Atlas neu.</summary>
    [Test]
    procedure BeforeCompileAsksAfterTheEventAndRebuilds;
    /// <summary>F-16: Scheitert der Neubau nach der Antwort, meldet Atlas den Grund.</summary>
    [Test]
    procedure FailedRebuildAfterTheAnswerSaysWhy;
    [Test]
    procedure ParticipantWithoutRunnerDoesNothing;
    [Test]
    procedure ParticipantAsksRunner;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Texts,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values;

const
  cTask = 'AtlasRunnerLint';

/// <summary>Arbeitet eingereihte Aufrufe ab, bis ACondition gilt, höchstens drei Sekunden (auch unter FPC).</summary>
function Synchronized(const ACondition: TFunc<Boolean>): Boolean;
var
  mStep: Integer;
begin
  Result := ACondition();
  mStep := 0;
  while not Result and (mStep < 300) do
  begin
    CheckSynchronize(10);
    Inc(mStep);
    Result := ACondition();
  end;
end;

type
  /// <summary>Ausgabe, die nichts zeigt.</summary>
  TOutputFake = class(TInterfacedObject, IAtlasTaskOutput)
  private
    FOnlyFindings: Boolean;
  public
    procedure Started(AId: Integer; const AName, ACommandLine: string; ATimeoutSec: Integer; AShow: Boolean);
    procedure Lines(AId: Integer; const ALines: TArray<string>; const AFindings: TAtlasTaskFindings);
    procedure Finished(AId: Integer; const ARun: TAtlasTaskRun);
    procedure Clear;
    function GetOnlyFindings: Boolean;
    procedure SetOnlyFindings(AValue: Boolean);
  end;

{ TOutputFake }

procedure TOutputFake.Started(AId: Integer; const AName, ACommandLine: string; ATimeoutSec: Integer;
  AShow: Boolean);
begin
end;

procedure TOutputFake.Lines(AId: Integer; const ALines: TArray<string>; const AFindings: TAtlasTaskFindings);
begin
end;

procedure TOutputFake.Finished(AId: Integer; const ARun: TAtlasTaskRun);
begin
end;

procedure TOutputFake.Clear;
begin
end;

function TOutputFake.GetOnlyFindings: Boolean;
begin
  Result := FOnlyFindings;
end;

procedure TOutputFake.SetOnlyFindings(AValue: Boolean);
begin
  FOnlyFindings := AValue;
end;

{ TAtlasTaskRunnerTests }

procedure TAtlasTaskRunnerTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTaskRunner' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"tasks":[{"name":"' + cTask +
    '","command":"lint.exe","group":"check"}]}', TEncoding.UTF8);
  FFake := TAtlasTaskLauncherFake.Create;
  FLauncher := FFake;
  FSaid := nil;
  FCommands := nil;
  FPick := nil;
  FGroupFile := '';
  FTrustStore := TAtlasTaskTrustMemoryStore.Create;
  FTrustAnswer := TAtlasTaskTrustAnswer.Allow;
  FAsks := 0;
  FTrust := NewTrust;
end;

procedure TAtlasTaskRunnerTests.UseGroup;
begin
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Sub'));
  FProject := TPath.Combine(TPath.Combine(FFolder, 'Sub'), 'App.dproj');
  FGroupFile := TPath.Combine(FFolder, 'Gruppe.groupproj');
  TFile.WriteAllText(FGroupFile, '<Project/>', TEncoding.UTF8);
end;

procedure TAtlasTaskRunnerTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
  FGroupFile := '';
  FLauncher := nil;
  FFake := nil;
  FSaid := nil;
  FCommands := nil;
  FPick := nil;
  FreeAndNil(FTrust);
  FTrustStore := nil;
end;

function TAtlasTaskRunnerTests.Host: TAtlasTaskRunnerHost;
var
  mOutput: IAtlasTaskOutput;
begin
  Result := Default(TAtlasTaskRunnerHost);
  mOutput := TOutputFake.Create;
  Result.Output := mOutput;
  Result.NewLauncher :=
    function(const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded;
      const AAlive: TFunc<Boolean>): IAtlasTaskLauncher
    begin
      Result := FLauncher;
    end;
  Result.Say :=
    procedure(const AText: string; AShow: Boolean)
    begin
      FSaid := FSaid + [AText];
    end;
  Result.ShowPalette :=
    procedure(const ACommands: TArray<TAtlasCommand>; const APrompt: string; const APick: TProc<string>)
    begin
      FCommands := ACommands;
      FPick := APick;
    end;
  Result.SaveModified :=
    procedure
    begin
    end;
  Result.ProblemStore :=
    function: TAtlasProblemStore
    begin
      Result := nil;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.GroupFileOf :=
    function(const AProject: string): string
    begin
      Result := FGroupFile;
    end;
  Result.ReadLines :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      ALines := nil;
      Result := False;
    end;
  Result.Trust := FTrust;
end;

function TAtlasTaskRunnerTests.NewTrust: TAtlasTaskTrust;
begin
  Result := TAtlasTaskTrust.Create(FTrustStore,
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    begin
      Inc(FAsks);
      Result := FTrustAnswer;
    end);
end;

function TAtlasTaskRunnerTests.NewRunner: TAtlasTaskRunner;
begin
  Result := TAtlasTaskRunner.Create(Host);
end;

procedure TAtlasTaskRunnerTests.ChooseShowsTasksAndPickRuns;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    mRunner.Choose;
    Assert.IsTrue(Length(FCommands) >= 1, 'Palette gezeigt');
    Assert.AreEqual(cTask, FCommands[0].Id);
    Assert.AreNotEqual('', FCommands[0].Path, 'Gruppe als Pfad');
    FPick(cTask);
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
    Assert.IsTrue(mRunner.Busy, 'Lauf gilt als laufend, bis sein Ende kommt');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.RunByNameGivesReasons;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  mRunner := NewRunner;
  try
    Assert.IsFalse(mRunner.RunByName('AtlasRunnerUnbekannt', mReason));
    Assert.AreNotEqual('', mReason, 'unbekannt');
    FFake.Refused.Add(cTask);
    Assert.IsFalse(mRunner.RunByName(cTask, mReason));
    Assert.AreEqual(cTask + ' fehlt', mReason);
    Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ChooseWithoutTasksSays;
var
  mRunner: TAtlasTaskRunner;
begin
  TDirectory.Delete(FFolder, True);
  mRunner := NewRunner;
  try
    mRunner.Choose;
    // Die globale Datei des Rechners kann Aufgaben haben: dann zeigt die Palette diese ohne Meldung.
    if Length(FCommands) = 0 then
    begin
      Assert.AreEqual(1, Integer(Length(FSaid)), 'Meldung statt Palette');
    end
    else
    begin
      Assert.AreEqual(0, Integer(Length(FSaid)), 'Palette ohne Meldung');
    end;
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.MenuItemsNameTasks;
var
  mRunner: TAtlasTaskRunner;
  mItems: TArray<TAtlasTaskMenuItem>;
begin
  mRunner := NewRunner;
  try
    mItems := mRunner.MenuItems;
    Assert.IsTrue(Length(mItems) >= 1);
    Assert.AreEqual(cTask, mItems[0].Name);
    Assert.IsTrue(mItems[0].Caption.Contains(cTask), mItems[0].Caption);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ChooseShowsGroupTasksWithOrigin;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  UseGroup;
  mRunner := NewRunner;
  try
    mRunner.Choose;
    Assert.IsTrue(Length(FCommands) >= 1, 'Palette gezeigt');
    Assert.AreEqual(cTask, FCommands[0].Id);
    Assert.IsTrue(FCommands[0].Description.Contains(TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Group)),
      'Herkunft in der Beschreibung: ' + FCommands[0].Description);
    Assert.IsTrue(mRunner.RunByName(cTask, mReason), mReason);
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.GroupFileChangeReloadsTasks;
var
  mRunner: TAtlasTaskRunner;
begin
  UseGroup;
  TFile.Delete(TPath.Combine(FFolder, 'atlas.json'));
  mRunner := NewRunner;
  try
    Assert.AreEqual(-1, TAtlasTasks.IndexOf(mRunner.Definitions, cTask), 'ohne Gruppendatei nicht da');
    TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"tasks":[{"name":"' + cTask +
      '","command":"lint.exe","group":"check"}]}', TEncoding.UTF8);
    Assert.IsTrue(TAtlasTasks.IndexOf(mRunner.Definitions, cTask) >= 0, 'neue Gruppendatei geladen');
    Assert.IsTrue(TAtlasTasks.IndexOf(mRunner.Definitions, cTask) >= 0);
    Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Group,
      mRunner.Definitions[TAtlasTasks.IndexOf(mRunner.Definitions, cTask)].Origin);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.WithoutGroupTheFolderAboveDoesNotCount;
var
  mRunner: TAtlasTaskRunner;
begin
  UseGroup;
  FGroupFile := '';
  mRunner := NewRunner;
  try
    Assert.AreEqual(-1, TAtlasTasks.IndexOf(mRunner.Definitions, cTask), 'nur Projekt und global');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.TriggeredRunRestartsInsteadOfStacking;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  mRunner := NewRunner;
  try
    Assert.IsTrue(mRunner.RunInProject(FProject, cTask, 'nach Speichern von A.pas', mReason, TAtlasTaskTrustKind.Manual), mReason);
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
    Assert.AreEqual(1, FFake.LastId, 'erster Lauf');
    FFake.Calls.Clear;
    Assert.IsTrue(mRunner.RunInProject(FProject, cTask, 'nach Speichern von B.pas', mReason, TAtlasTaskTrustKind.Manual), mReason);
    Assert.IsTrue(FFake.CallText.Contains('cancel:1'), 'laufender Lauf abgebrochen: ' + FFake.CallText);
    Assert.IsFalse(FFake.CallText.Contains('launch:'), 'nicht gestapelt: ' + FFake.CallText);
    FFake.Calls.Clear;
    Assert.IsFalse(mRunner.RunInProject(FProject, cTask, '', mReason, TAtlasTaskTrustKind.Manual), 'von Hand: läuft schon');
    Assert.AreNotEqual('', mReason);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.WriteTask(const AGroup, ABefore: string);
var
  mText: string;
begin
  mText := '{"tasks":[{"name":"' + cTask + '","command":"lint.exe","group":"' + AGroup + '"';
  if ABefore <> '' then
  begin
    mText := mText + ',"beforeBuild":"' + ABefore + '"';
  end;
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), mText + '}]}', TEncoding.UTF8);
end;

function TAtlasTaskRunnerTests.CompileOf(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := FProject;
  Result.Kind := AKind;
end;

procedure TAtlasTaskRunnerTests.RunChecksStartsCheckGroup;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    mRunner.RunChecks;
    Assert.IsTrue(FFake.CallText.Contains(':' + cTask + ':'), FFake.CallText);
    Assert.IsTrue(mRunner.Busy, 'die Reihe läuft');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.RunChecksWithoutChecksSays;
var
  mRunner: TAtlasTaskRunner;
begin
  WriteTask('build', '');
  mRunner := NewRunner;
  try
    mRunner.RunChecks;
    // Die globale Datei des Rechners kann Prüfungen haben: dann laufen diese ohne Meldung.
    if FFake.CallText = '' then
    begin
      Assert.AreEqual(1, Integer(Length(FSaid)), 'Meldung statt Lauf');
      Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.NoChecks), FSaid[0]);
    end
    else
    begin
      Assert.AreEqual(0, Integer(Length(FSaid)), 'Lauf ohne Meldung');
    end;
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.DisabledTasksDoNotRun;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mSource: TAtlasSettingsSource;
  mPrevious: TAtlasSettingsSource;
  mStep: TAtlasBuildStep;
begin
  mPrevious := TAtlasSettings.Source;
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasPluginSettings.Defaults;
      Result.TasksEnabled := False;
    end;
  TAtlasSettings.Use(mSource);
  try
    mRunner := NewRunner;
    try
      Assert.IsFalse(mRunner.RunByName(cTask, mReason));
      Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.WelcomeQuickReasonOff), mReason);
      mRunner.RunChecks;
      Assert.IsFalse(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep));
      Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
    finally
      mRunner.Free;
    end;
  finally
    TAtlasSettings.Use(mPrevious);
  end;
end;

procedure TAtlasTaskRunnerTests.RepeatLastSaysWithoutRunAndWhileRunning;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  mRunner := NewRunner;
  try
    mRunner.RepeatLast;
    Assert.AreEqual(1, Integer(Length(FSaid)));
    Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.NoLast), FSaid[0], 'noch nichts gelaufen');
    Assert.IsTrue(mRunner.RunByName(cTask, mReason), mReason);
    mRunner.RepeatLast;
    Assert.AreEqual(2, Integer(Length(FSaid)));
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.AlreadyRunning, [cTask]), FSaid[1], 'läuft schon');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.CancelAllReportsCount;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  mRunner := NewRunner;
  try
    mRunner.CancelAll;
    Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.NothingRunning), FSaid[0], 'nichts läuft');
    Assert.IsTrue(mRunner.RunByName(cTask, mReason), mReason);
    FFake.Calls.Clear;
    mRunner.CancelAll;
    Assert.IsTrue(FFake.CallText.Contains('cancel:'), 'abgebrochen: ' + FFake.CallText);
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.CancelledAll, [1]), FSaid[1]);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ToggleOutputSaysBothModes;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    mRunner.ToggleOutput;
    mRunner.ToggleOutput;
    Assert.AreEqual(2, Integer(Length(FSaid)));
    Assert.AreNotEqual(FSaid[0], FSaid[1], 'zwei Umschaltungen, zwei Zustände');
    Assert.IsTrue((FSaid[0] = TAtlasTasksTexts.Text(TAtlasTasksTextId.OutputOnlyFindings)) or
      (FSaid[0] = TAtlasTasksTexts.Text(TAtlasTasksTextId.OutputAll)), 'bekannter Text');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ChooseFindingsListsTasks;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    mRunner.ChooseFindings;
    Assert.IsTrue(Length(FCommands) >= 1, 'Palette gezeigt');
    Assert.AreEqual(cTask, FCommands[0].Id);
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.FindingsShown, [cTask]), FCommands[0].Caption,
      'Befunde sichtbar');
    Assert.AreNotEqual('', FCommands[0].Path, 'Gruppe als Pfad');
    Assert.IsTrue(Assigned(FPick), 'Wahl gesetzt');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ChooseFindingsWithoutTasksSays;
var
  mRunner: TAtlasTaskRunner;
begin
  TDirectory.Delete(FFolder, True);
  mRunner := NewRunner;
  try
    mRunner.ChooseFindings;
    // Die globale Datei des Rechners kann Aufgaben haben: dann zeigt die Palette diese ohne Meldung.
    if Length(FCommands) = 0 then
    begin
      Assert.AreEqual(1, Integer(Length(FSaid)), 'Meldung statt Palette');
      Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.None), FSaid[0]);
    end
    else
    begin
      Assert.AreEqual(0, Integer(Length(FSaid)), 'Palette ohne Meldung');
    end;
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ApplySettingsReloadsTasks;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    Assert.IsTrue(TAtlasTasks.IndexOf(mRunner.Definitions, cTask) >= 0, 'Aufgabe da');
    TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"tasks":[]}', TEncoding.UTF8);
    mRunner.ApplySettings;
    Assert.AreEqual(-1, TAtlasTasks.IndexOf(mRunner.Definitions, cTask), 'nach dem Neuladen weg');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.TaskNamesOfListsProjectTasks;
var
  mRunner: TAtlasTaskRunner;
  mNames: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mRunner := NewRunner;
  try
    mNames := mRunner.TaskNamesOf(FProject);
    mFound := False;
    for mName in mNames do
    begin
      mFound := mFound or (mName = cTask);
    end;
    Assert.IsTrue(mFound, 'Name der Aufgabe in der Liste des Projekts');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BeforeCompileWithBlockCancelsAndStarts;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  WriteTask('check', 'block');
  // Zustimmung vorab: Hier geht es um das Gate, nicht um die Frage (F-16).
  FTrust.Unattended := True;
  mRunner := NewRunner;
  try
    Assert.IsTrue(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep),
      'der Build wird abgebrochen');
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRunning, [cTask]), mReason);
    Assert.IsTrue(FFake.CallText.Contains(':' + cTask + ':'), 'Prüfung läuft im Hintergrund: ' + FFake.CallText);
    Assert.AreNotEqual('', mStep.Id, 'Schritt für die Übersicht');
    Assert.IsTrue(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep),
      'zweiter Build bricht ebenfalls ab');
    Assert.AreEqual(TAtlasTasksTexts.Text(TAtlasTasksTextId.GateBusy), mReason, 'beschäftigt');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BeforeCompileWithWarnLetsBuildRun;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  WriteTask('check', 'warn');
  // Zustimmung vorab: Hier geht es um das Gate, nicht um die Frage (F-16).
  FTrust.Unattended := True;
  mRunner := NewRunner;
  try
    Assert.IsFalse(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Build), True, mReason, mStep),
      'warn bricht nicht ab');
    Assert.AreEqual('', mReason);
    Assert.IsTrue(FFake.CallText.Contains(':' + cTask + ':'), 'Prüfung läuft trotzdem: ' + FFake.CallText);
    // Ohne Entscheidung (ADecide = False) nur der Schritt, nichts wird gestartet.
    FFake.Calls.Clear;
    mRunner.CancelAll;
    FFake.Calls.Clear;
    Assert.IsFalse(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), False, mReason, mStep));
    Assert.AreNotEqual('', mStep.Id, 'Schritt „nicht gelaufen“');
    Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BeforeCompileIgnoresBackgroundBuilds;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
  mProject: TAtlasCompileProject;
begin
  WriteTask('check', 'block');
  mRunner := NewRunner;
  try
    mProject := CompileOf(TAtlasCompileKind.Make);
    mProject.Background := True;
    Assert.IsFalse(mRunner.BeforeCompile(mProject, True, mReason, mStep), 'Hintergrundprüfung von Atlas');
    mProject := CompileOf(TAtlasCompileKind.Make);
    mProject.FileName := '';
    Assert.IsFalse(mRunner.BeforeCompile(mProject, True, mReason, mStep), 'ohne Projekt');
    Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ParticipantWithoutRunnerDoesNothing;
var
  mParticipant: TAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  mParticipant := TAtlasTaskRunner.CreateParticipant(
    function: TAtlasTaskRunner
    begin
      Result := nil;
    end);
  try
    Assert.IsFalse(mParticipant.CancelCompile(CompileOf(TAtlasCompileKind.Make), mReason));
    Assert.IsFalse(mParticipant.StepReport(CompileOf(TAtlasCompileKind.Make), False, mStep));
  finally
    mParticipant.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ParticipantAsksRunner;
var
  mRunner: TAtlasTaskRunner;
  mParticipant: TAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  WriteTask('check', 'block');
  // Zustimmung vorab: Hier geht es um das Gate, nicht um die Frage (F-16).
  FTrust.Unattended := True;
  mRunner := NewRunner;
  try
    mParticipant := TAtlasTaskRunner.CreateParticipant(
      function: TAtlasTaskRunner
      begin
        Result := mRunner;
      end);
    try
      Assert.IsTrue(mParticipant.CancelCompile(CompileOf(TAtlasCompileKind.Make), mReason), 'bricht ab');
      Assert.AreNotEqual('', mReason);
      Assert.IsTrue(mParticipant.StepReport(CompileOf(TAtlasCompileKind.Make), True, mStep), 'Schritt gemeldet');
      Assert.AreNotEqual('', mStep.Id);
    finally
      mParticipant.Free;
    end;
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.AutomaticRunWithoutConsentStartsNothingAndAsksOnce;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  FTrustAnswer := TAtlasTaskTrustAnswer.NotNow;
  mRunner := NewRunner;
  try
    Assert.IsFalse(mRunner.RunInProject(FProject, cTask, 'nach Speichern von A.pas', mReason,
      TAtlasTaskTrustKind.Save), 'ohne Zustimmung');
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustRefused, [cTask]), mReason);
    Assert.IsFalse(FFake.CallText.Contains('launch:'), 'nichts gestartet: ' + FFake.CallText);
    Assert.AreEqual(1, FAsks, 'einmal gefragt');
    Assert.IsFalse(mRunner.RunInProject(FProject, cTask, 'nach Speichern von B.pas', mReason,
      TAtlasTaskTrustKind.Save), 'weiter ohne Zustimmung');
    Assert.AreEqual(1, FAsks, 'derselbe Stand fragt nicht noch einmal');
    Assert.IsFalse(FFake.CallText.Contains('launch:'), 'nichts gestartet: ' + FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.AutomaticRunAfterAllowStartsWithoutAsking;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  mRunner := NewRunner;
  try
    Assert.IsTrue(mRunner.RunInProject(FProject, cTask, 'nach Speichern von A.pas', mReason,
      TAtlasTaskTrustKind.Save), mReason);
    Assert.AreEqual(1, FAsks, 'beim ersten Mal gefragt');
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
  finally
    mRunner.Free;
  end;
  // Neuer Läufer (neue Sitzung), dieselbe Ablage: keine Frage mehr.
  FFake.Calls.Clear;
  FTrustAnswer := TAtlasTaskTrustAnswer.NotNow;
  FreeAndNil(FTrust);
  FTrust := NewTrust;
  mRunner := NewRunner;
  try
    Assert.IsTrue(mRunner.RunInProject(FProject, cTask, 'nach Speichern von A.pas', mReason,
      TAtlasTaskTrustKind.Save), mReason);
    Assert.AreEqual(1, FAsks, 'nach Erlauben keine Frage');
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ManualRunNeverAsks;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
begin
  FTrustAnswer := TAtlasTaskTrustAnswer.Never;
  mRunner := NewRunner;
  try
    Assert.IsTrue(mRunner.RunByName(cTask, mReason), mReason);
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
    Assert.AreEqual(0, FAsks, 'von Hand: keine Frage');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BeforeCompileWithoutConsentStartsNothing(ANever: Boolean);
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
  mRebuilds: Integer;
begin
  WriteTask('check', 'block');
  FTrustAnswer := TAtlasTaskTrustAnswer.NotNow;
  if ANever then
  begin
    FTrustAnswer := TAtlasTaskTrustAnswer.Never;
  end;
  mRebuilds := 0;
  mRunner := NewRunner;
  try
    mRunner.OnRebuild :=
      function(const AProject: TAtlasCompileProject; const ADone: TProc; out AReason: string): Boolean
      begin
        AReason := '';
        Inc(mRebuilds);
        Result := True;
      end;
    Assert.IsTrue(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep),
      'Frage steht aus: Build abgebrochen');
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustPending, [cTask]), mReason);
    Assert.AreEqual(0, FAsks, 'keine Frage im Compile-Ereignis');
    Assert.IsTrue(Synchronized(
      function: Boolean
      begin
        Result := mRebuilds = 1;
      end), 'nach der Antwort neu gebaut');
    Assert.AreEqual(1, FAsks, 'gefragt nach dem Ereignis');
    Assert.IsFalse(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep),
      'der Neubau läuft ohne die Aufgabe');
    Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
    Assert.AreEqual(1, FAsks, 'einmal gefragt');
    Assert.AreEqual(1, mRebuilds, 'einmal neu gebaut');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BeforeCompileAsksAfterTheEventAndRebuilds;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
  mRebuilds: Integer;
begin
  WriteTask('check', 'warn');
  FTrustAnswer := TAtlasTaskTrustAnswer.Allow;
  mRebuilds := 0;
  mRunner := NewRunner;
  try
    mRunner.OnRebuild :=
      function(const AProject: TAtlasCompileProject; const ADone: TProc; out AReason: string): Boolean
      begin
        AReason := '';
        Inc(mRebuilds);
        Result := True;
      end;
    Assert.IsTrue(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep));
    Assert.AreEqual(0, FAsks, 'keine Frage im Compile-Ereignis');
    Assert.AreEqual('', FFake.CallText, 'im Ereignis nichts gestartet');
    Assert.IsTrue(Synchronized(
      function: Boolean
      begin
        Result := mRebuilds = 1;
      end), 'nach „Erlauben“ neu gebaut');
    Assert.AreEqual(1, FAsks);
    Assert.IsFalse(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep), 'warn');
    Assert.IsTrue(FFake.CallText.Contains(':' + cTask + ':'), 'mit Zustimmung gestartet: ' + FFake.CallText);
    Assert.AreEqual(1, FAsks, 'nicht noch einmal gefragt');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.FailedRebuildAfterTheAnswerSaysWhy;
var
  mRunner: TAtlasTaskRunner;
  mReason: string;
  mStep: TAtlasBuildStep;
  mRebuilds: Integer;
begin
  WriteTask('check', 'warn');
  FTrustAnswer := TAtlasTaskTrustAnswer.Allow;
  mRebuilds := 0;
  mRunner := NewRunner;
  try
    mRunner.OnRebuild :=
      function(const AProject: TAtlasCompileProject; const ADone: TProc; out AReason: string): Boolean
      begin
        AReason := 'busy';
        Inc(mRebuilds);
        Result := False;
      end;
    Assert.IsTrue(mRunner.BeforeCompile(CompileOf(TAtlasCompileKind.Make), True, mReason, mStep));
    Assert.IsTrue(Synchronized(
      function: Boolean
      begin
        Result := mRebuilds = 1;
      end), 'nach der Antwort Neubau versucht');
    Assert.AreEqual(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRebuild, ['busy']), FSaid[High(FSaid)]);
    Assert.AreEqual('', FFake.CallText, 'nichts gestartet');
  finally
    mRunner.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskRunnerTests);

end.
