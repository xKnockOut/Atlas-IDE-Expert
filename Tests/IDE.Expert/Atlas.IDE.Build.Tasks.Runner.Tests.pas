unit Atlas.IDE.Build.Tasks.Runner.Tests;

// Tests für den Läufer der Projektaufgaben (#900) ohne IDE: Palette mit den Aufgaben des aktiven Projekts, Start
// über die Wahl, Gründe für „nicht gestartet“ und Einträge des Menüs. Ausgabe, Starter und Meldungen sind
// Fälschungen im Host-Record.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Runner,
  Atlas.IDE.Build.Tasks.SaveTrigger,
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
    /// <summary>Host.Blocked und Host.Clock für die Aufgaben nach dem Speichern (#2299).</summary>
    FBlocked: Boolean;
    FClockMs: UInt64;
    function NewRunner: TAtlasTaskRunner;
    function Host: TAtlasTaskRunnerHost;
    /// <summary>Das Projekt liegt in FFolder\Sub, die Gruppe in FFolder: Die atlas.json in FFolder gehört der
    /// Gruppe.</summary>
    procedure UseGroup;
    /// <summary>atlas.json mit der Aufgabe runOn "save" und den Masken AFiles (JSON-Teil, '' = Vorgabe).</summary>
    procedure UseSaveTask(const AFiles: string = '');
    /// <summary>Datei AName im Projektordner gespeichert melden und den Takt der Zeit ANowMs laufen lassen.</summary>
    procedure SaveAt(ARunner: TAtlasTaskRunner; const AName: string; ANowMs: UInt64);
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
    /// <summary>Speichern einer passenden Datei startet die Aufgabe erst nach dem Entprellen (#2299).</summary>
    [Test]
    procedure SaveStartsTaskAfterDebounce;
    /// <summary>Eine Aufgabe ohne runOn "save" startet nach dem Speichern nie (#2299).</summary>
    [Test]
    procedure ManualTaskDoesNotStartOnSave;
    /// <summary>Eine nicht passende Datei (Projektdatei, andere Masken) startet nichts (#2299).</summary>
    [Test]
    procedure NonMatchingFileDoesNotStart;
    /// <summary>Während eines Builds oder Debuggers bleibt es vorgemerkt und läuft danach einmal (#2299).</summary>
    [Test]
    procedure BlockedKeepsPendingAndRunsOnce;
    /// <summary>Läuft die Aufgabe schon, bricht das nächste Speichern sie ab und startet sie neu (#2299).</summary>
    [Test]
    procedure SaveWhileRunningCancelsAndRestarts;
    /// <summary>„Alle Aufgaben abbrechen“ verwirft auch das nach dem Speichern Vorgemerkte (#2299).</summary>
    [Test]
    procedure CancelAllDiscardsPendingSaves;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Texts,
  Atlas.Plugin.Problems.Store;

const
  cTask = 'AtlasRunnerLint';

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
  FBlocked := False;
  FClockMs := 1000;
end;

procedure TAtlasTaskRunnerTests.UseGroup;
begin
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Sub'));
  FProject := TPath.Combine(TPath.Combine(FFolder, 'Sub'), 'App.dproj');
  FGroupFile := TPath.Combine(FFolder, 'Gruppe.groupproj');
  TFile.WriteAllText(FGroupFile, '<Project/>', TEncoding.UTF8);
end;

procedure TAtlasTaskRunnerTests.UseSaveTask(const AFiles: string);
var
  mFiles: string;
begin
  mFiles := '';
  if AFiles <> '' then
  begin
    mFiles := ',"files":' + AFiles;
  end;
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"tasks":[{"name":"' + cTask +
    '","command":"lint.exe","group":"check","runOn":"save"' + mFiles + '}]}', TEncoding.UTF8);
end;

procedure TAtlasTaskRunnerTests.SaveAt(ARunner: TAtlasTaskRunner; const AName: string; ANowMs: UInt64);
begin
  FClockMs := ANowMs;
  ARunner.FileSaved(TPath.Combine(FFolder, AName));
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
  Result.Blocked :=
    function: Boolean
    begin
      Result := FBlocked;
    end;
  Result.Clock :=
    function: UInt64
    begin
      Result := FClockMs;
    end;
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

procedure TAtlasTaskRunnerTests.SaveStartsTaskAfterDebounce;
var
  mRunner: TAtlasTaskRunner;
begin
  UseSaveTask;
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText, 'noch entprellt');
    FClockMs := 1000 + TAtlasTaskSaveTrigger.cDebounceMs;
    mRunner.PollSaves;
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
    Assert.IsTrue(FFake.CallText.Contains(cTask), FFake.CallText);
    Assert.IsTrue(mRunner.Busy);
    FFake.Calls.Clear;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText, 'nur einmal');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.ManualTaskDoesNotStartOnSave;
var
  mRunner: TAtlasTaskRunner;
begin
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    FClockMs := 60000;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.NonMatchingFileDoesNotStart;
var
  mRunner: TAtlasTaskRunner;
begin
  UseSaveTask('["Docs/**"]');
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    SaveAt(mRunner, 'App.dproj', 1100);
    FClockMs := 60000;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText);
    SaveAt(mRunner, 'Docs\Readme.md', 61000);
    FClockMs := 70000;
    mRunner.PollSaves;
    Assert.IsTrue(FFake.CallText.Contains('launch:'), FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.BlockedKeepsPendingAndRunsOnce;
var
  mRunner: TAtlasTaskRunner;
begin
  UseSaveTask;
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    FBlocked := True;
    FClockMs := 60000;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText, 'während Build oder Debugger nichts');
    FBlocked := False;
    mRunner.PollSaves;
    Assert.IsTrue(FFake.CallText.Contains('launch:'), 'danach läuft das Vorgemerkte');
    FFake.Calls.Clear;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText, 'und nur einmal');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.SaveWhileRunningCancelsAndRestarts;
var
  mRunner: TAtlasTaskRunner;
begin
  UseSaveTask;
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    FClockMs := 4000;
    mRunner.PollSaves;
    Assert.AreEqual(1, FFake.LastId, 'erster Lauf');
    FFake.Calls.Clear;
    SaveAt(mRunner, 'Main.pas', 5000);
    FClockMs := 8000;
    mRunner.PollSaves;
    Assert.IsTrue(FFake.CallText.Contains('cancel:1'), 'laufender Lauf abgebrochen: ' + FFake.CallText);
    Assert.IsFalse(FFake.CallText.Contains('launch:'), 'nicht gestapelt: ' + FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasTaskRunnerTests.CancelAllDiscardsPendingSaves;
var
  mRunner: TAtlasTaskRunner;
begin
  UseSaveTask;
  mRunner := NewRunner;
  try
    SaveAt(mRunner, 'Main.pas', 1000);
    mRunner.CancelAll;
    FClockMs := 60000;
    mRunner.PollSaves;
    Assert.AreEqual('', FFake.CallText);
  finally
    mRunner.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskRunnerTests);

end.
