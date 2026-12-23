unit Atlas.IDE.VersionControl.LocalHistory.Adapters.Events.Tests;

// Ereignisse der IDE für den lokalen Verlauf (#4005): was aus Speichern, Tests, Umbauten und Builds im Verlauf ankommt,
// über den echten Aufzeichner und eine Ablage, die nur mitschreibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Undo.Contract,
  Atlas.Tests.LocalHistoryDouble,
  Atlas.IDE.VersionControl.LocalHistory.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Adapters.Events;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryEventsTests = class
  private
    FCalls: TLocalHistoryCalls;
    FRecorder: IAtlasLocalHistoryRecorder;
    FEvents: TAtlasLocalHistoryEvents;
    FEventsRef: IInterface;
    /// <summary>Datei AName, deren Text AOld zu ANew wird; Zeilen mit „|“ getrennt.</summary>
    function Edit(const AName, AOld, ANew: string): TAtlasFileChange;
    /// <summary>Beendetes Projekt des Benutzers in der Konfiguration AConfiguration für Win64.</summary>
    function Project(const AConfiguration: string; AGroupMs: Int64 = 0): TAtlasCompileProject;
    /// <summary>Hält den Aufzeichner an und liefert, was bis dahin ankam.</summary>
    function Recorded: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gespeicherte Dateien werden ein Stand.</summary>
    [Test]
    procedure SavedFilesAreRecorded;
    /// <summary>Ein Testlauf setzt eine Marke, ein leerer nicht.</summary>
    [Test]
    procedure TestRunIsMarked;
    /// <summary>Ein Umbau setzt eine Marke mit den Texten davor, eine Einfügehilfe nicht.</summary>
    [Test]
    procedure RebuildIsMarked;
    /// <summary>Umbenennen erkennt der Adapter am Namen der Aktion.</summary>
    [Test]
    procedure RenameIsMarked;
    /// <summary>Die Rücknahme aus dem Verlauf setzt keine Marke „vor Atlas-Umbau“.</summary>
    [Test]
    procedure RestoreSetsNoEditMark;
    /// <summary>Nennt die IDE das Ende der Gruppe, steht die Marke sofort da.</summary>
    [Test]
    procedure FinishedGroupIsMarkedAtOnce;
    /// <summary>Sonst setzt sie der Takt, sobald der Compiler ruht.</summary>
    [Test]
    procedure TickMarksWhenTheCompilerRests;
    /// <summary>Eine Hintergrundprüfung zählt nicht.</summary>
    [Test]
    procedure BackgroundCheckIsNotMarked;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Tests.LocalHistory;

{ TAtlasLocalHistoryEventsTests }

procedure TAtlasLocalHistoryEventsTests.Setup;
var
  mServices: TAtlasLocalHistoryServices;
  mPlace: TAtlasLocalHistoryPlace;
begin
  FCalls := TLocalHistoryCalls.Create;
  mServices := TAtlasLocalHistoryServices.Standard;
  mServices.Open :=
    function(ARoot: string): IAtlasLocalHistory
    begin
      Result := TLocalHistoryDouble.Create(ARoot, FCalls);
    end;
  FRecorder := TAtlasLocalHistoryRecorder.Create(mServices);
  mPlace := Default(TAtlasLocalHistoryPlace);
  mPlace.Enabled := True;
  mPlace.Root := 'C:\Projekt';
  mPlace.Rules.Days := 7;
  FRecorder.Use(mPlace);
  FEvents := TAtlasLocalHistoryEvents.Create(FRecorder, 'Umbenennen: ',
    function: TDateTime
    begin
      Result := TLocalHistorySample.At(4);
    end);
  FEventsRef := FEvents;
end;

procedure TAtlasLocalHistoryEventsTests.TearDown;
begin
  FRecorder.Stop;
  // Was noch im Hauptthread wartet, liefe sonst in einem späteren Test.
  CheckSynchronize;
  FEventsRef := nil;
  FEvents := nil;
  FRecorder := nil;
  FreeAndNil(FCalls);
  TAtlasGuard.Fuse.ResetAll;
end;

function TAtlasLocalHistoryEventsTests.Edit(const AName, AOld, ANew: string): TAtlasFileChange;
var
  mOld, mNew: TAtlasTextFileContent;
begin
  mOld := Default(TAtlasTextFileContent);
  mOld.Text := AOld.Replace('|', sLineBreak);
  mNew := Default(TAtlasTextFileContent);
  mNew.Text := ANew.Replace('|', sLineBreak);
  Result := TAtlasFileChange.Modified('C:\Projekt\' + AName, mOld, mNew);
end;

function TAtlasLocalHistoryEventsTests.Project(const AConfiguration: string; AGroupMs: Int64): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.Kind := TAtlasCompileKind.Build;
  Result.Platform := 'Win64';
  Result.Configuration := AConfiguration;
  Result.GroupDurationMs := AGroupMs;
end;

function TAtlasLocalHistoryEventsTests.Recorded: string;
begin
  FRecorder.Stop;
  Result := FCalls.Text;
end;

procedure TAtlasLocalHistoryEventsTests.SavedFilesAreRecorded;
begin
  FEvents.FileSaved('C:\Projekt\A.pas');
  FEvents.FileSaved('C:\Projekt\B.pas');
  Assert.AreEqual('Regeln 7; gespeichert A.pas+B.pas', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.TestRunIsMarked;
begin
  FEvents.TestsFinished('C:\Projekt\Tests.dproj', 0, 0);
  FEvents.TestsFinished('C:\Projekt\Tests.dproj', 10, 2);
  Assert.AreEqual('Regeln 7; TestsRed 2 von 12', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.RebuildIsMarked;
begin
  FEvents.BeforeCodeEdits('Einfügen', TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a|b', 'a|x|b')));
  FEvents.BeforeCodeEdits('Verschieben', TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a', 'b'),
    Edit('B.pas', 'c', 'd')));
  FEvents.BeforeCodeEdits('Nichts', nil);
  Assert.AreEqual('Regeln 7; BeforeEdit Verschieben A.pas=a B.pas=c', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.RenameIsMarked;
begin
  FEvents.BeforeCodeEdits('Umbenennen: b → c', TArray<TAtlasFileChange>.Create(Edit('A.pas', 'b', 'c')));
  Assert.AreEqual('Regeln 7; BeforeEdit Umbenennen: b → c A.pas=b', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.RestoreSetsNoEditMark;
begin
  FRecorder.WithoutEditMark(
    procedure
    begin
      FEvents.BeforeCodeEdits('Zurücknehmen', TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a', 'b'),
        Edit('B.pas', 'c', 'd')));
    end);
  Assert.AreEqual('Regeln 7', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.FinishedGroupIsMarkedAtOnce;
begin
  FEvents.ProjectFinished(Project('Debug'), True);
  FEvents.ProjectFinished(Project('Debug', 900), True);
  FEvents.Tick(False);
  Assert.AreEqual('Regeln 7; BuildOk Win64 Debug', Recorded);
end;

procedure TAtlasLocalHistoryEventsTests.TickMarksWhenTheCompilerRests;
begin
  FEvents.ProjectFinished(Project('Debug'), True);
  FEvents.Tick(True);
  FEvents.ProjectFinished(Project('Release'), False);
  FEvents.Tick(False);
  FEvents.Tick(False);
  Assert.AreEqual('Regeln 7; BuildFailed Win64 Debug, Win64 Release', Recorded);
  Assert.AreEqual<TDateTime>(TLocalHistorySample.At(4), FCalls.Times[0]);
end;

procedure TAtlasLocalHistoryEventsTests.BackgroundCheckIsNotMarked;
var
  mProject: TAtlasCompileProject;
begin
  mProject := Project('Debug', 900);
  mProject.Background := True;
  FEvents.ProjectFinished(mProject, True);
  FEvents.Tick(False);
  Assert.AreEqual('Regeln 7', Recorded);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryEventsTests);

end.
