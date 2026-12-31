unit Atlas.IDE.VersionControl.LocalHistory.EndToEnd.Tests;

// Lokaler Verlauf im Ganzen ohne IDE (#4005): Speichern, Build, Umbau, Fenster, alle Dateien zurücknehmen. Ereignisse,
// Aufzeichner mit Warteschlange, Ablage, Leser und Befehle sind echt; nur Editor und Rückfragen beantwortet der Test.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Adapters.Events,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Actions,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Reader,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Recorder,
  Atlas.Tests.LocalHistoryEditor,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryEndToEndTests = class
  private
    FLanguage: TAtlasLanguage;
    FFolder: TLocalHistoryFolder;
    FEditor: TLocalHistoryEditor;
    FRecorder: IAtlasLocalHistoryRecorder;
    FEvents: TAtlasLocalHistoryEvents;
    /// <summary>Hält FEvents am Leben.</summary>
    FEventsRef: IInterface;
    /// <summary>Im Editor offene Dateien.</summary>
    FOpen: TArray<string>;
    FReader: IAtlasLocalHistoryReader;
    FActions: IAtlasLocalHistoryActions;
    /// <summary>Aufzeichner über der Ablage des Ordners.</summary>
    procedure StartRecorder;
    /// <summary>Dienste des Fensters.</summary>
    function WindowServices: TAtlasLocalHistoryWindowServices;
    /// <summary>Dienste für den Ablauf der Rücknahme.</summary>
    function RestoreServices: TAtlasLocalHistoryRestoreServices;
    /// <summary>Wartet, bis der Hintergrund alles bis hier erledigt und das Fenster es übernommen hat.</summary>
    procedure Settle;
    /// <summary>Speichert AName zur Minute AMinute mit dem Text AText, wie es die IDE meldet.</summary>
    procedure Save(const AName, AText: string; AMinute: Integer);
    /// <summary>Ein Takt: nennt dem Aufzeichner die offenen Dateien.</summary>
    procedure LookAtOpen;
    /// <summary>Der Benutzer hat zur Minute AMinute erfolgreich gebaut.</summary>
    procedure Build(AMinute: Integer);
    /// <summary>Atlas baut zur Minute AMinute beide Units um: A.pas zu ANewA, B.pas zu ANewB, und speichert sie.
    /// </summary>
    procedure Rebuild(const ANewA, ANewB: string; AMinute: Integer);
    /// <summary>Kennung des ersten gezeigten Stands, dessen Text APart enthält.</summary>
    function EntryWith(const APart: string): Integer;
    /// <summary>Wie EntryWith; 0, solange das Fenster keinen solchen Stand zeigt.</summary>
    function FindEntry(const APart: string): Integer;
    /// <summary>Gezeigte Stände, der neueste zuerst, mit Zeilenumbruch getrennt.</summary>
    function Timeline: string;
    /// <summary>Zahl der Stände der Art AKind im Verlauf.</summary>
    function CountOf(AKind: TAtlasLocalHistoryKind): Integer;
    /// <summary>Wählt zur Minute AMinute den Stand mit APart und nimmt alle Dateien darauf zurück.</summary>
    procedure RestoreAll(const APart: string; AMinute: Integer);
    /// <summary>Jetzige Texte von A.pas und B.pas, Puffer vor Platte, mit „/“ getrennt.</summary>
    function Texts: string;
    /// <summary>Ein Arbeitstag: beide Units gespeichert, gebaut, A.pas geändert, beide umgebaut.</summary>
    procedure WorkADay;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Zeitleiste zeigt den Tag, und zum Build gehören die Zeilenzahlen gegen jetzt.</summary>
    [Test]
    procedure WindowShowsTheDay;
    /// <summary>Zurück auf den Build: Inhalte stimmen, genau eine Marke „vor Rücknahme“ und keine weitere zum Umbau,
    /// obwohl die Rücknahme mehrere Dateien ändert.</summary>
    [Test]
    procedure RestoreGoesBackToTheBuild;
    /// <summary>Über die Marke „vor Rücknahme“ kommt alles wieder, auch ungespeicherter Text.</summary>
    [Test]
    procedure MarkBringsBackWhatWasThere;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Undo.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Restore,
  Atlas.Tests.LocalHistory,
  Atlas.Tests.Wait;

const
  /// <summary>So lange wartet ein Test höchstens auf den Hintergrund.</summary>
  cPatienceMs = 10000;

{ TAtlasLocalHistoryEndToEndTests }

procedure TAtlasLocalHistoryEndToEndTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TLocalHistoryFolder.Create;
  FEditor := TLocalHistoryEditor.Create(FFolder);
  StartRecorder;
  FEvents := TAtlasLocalHistoryEvents.Create(FRecorder, 'Umbenennen: ',
    function: TDateTime
    begin
      Result := TLocalHistorySample.At(Round(FFolder.Minute));
    end);
  FEventsRef := FEvents;
  FReader := TAtlasLocalHistoryReader.Create(WindowServices, nil);
  FActions := TAtlasLocalHistoryActions.Create(WindowServices, FReader);
end;

procedure TAtlasLocalHistoryEndToEndTests.TearDown;
begin
  FActions.Close;
  FActions := nil;
  FReader.Close;
  FReader := nil;
  FRecorder.Stop;
  // Was noch im Hauptthread wartet, liefe sonst in einem späteren Test.
  CheckSynchronize;
  FEventsRef := nil;
  FOpen := nil;
  FEvents := nil;
  FRecorder := nil;
  FreeAndNil(FEditor);
  FreeAndNil(FFolder);
  TAtlasGuard.Fuse.ResetAll;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLocalHistoryEndToEndTests.StartRecorder;
var
  mServices: TAtlasLocalHistoryServices;
  mPlace: TAtlasLocalHistoryPlace;
begin
  mServices := TAtlasLocalHistoryRecorder.StandardServices;
  mServices.UtcNow :=
    function: TDateTime
    begin
      Result := TLocalHistorySample.At(Round(FFolder.Minute));
    end;
  mServices.Open :=
    function(ARoot: string): IAtlasLocalHistory
    begin
      Result := FFolder.History;
    end;
  mServices.Buffers :=
    function(ARoot: string): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := FEditor.Buffers;
    end;
  FRecorder := TAtlasLocalHistoryRecorder.Create(mServices);
  mPlace := Default(TAtlasLocalHistoryPlace);
  mPlace.Enabled := True;
  mPlace.Root := FFolder.Root;
  mPlace.Rules.Days := 7;
  mPlace.Rules.MaxBytes := MaxInt;
  FRecorder.Use(mPlace);
end;

function TAtlasLocalHistoryEndToEndTests.WindowServices: TAtlasLocalHistoryWindowServices;
begin
  Result := Default(TAtlasLocalHistoryWindowServices);
  Result.Access := FRecorder;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  FEditor.AddTo(Result);
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := TLocalHistorySample.At(Round(FFolder.Minute));
    end;
  Result.Restore := TAtlasLocalHistoryRestoreFlow.Create(RestoreServices);
  Result.Confirm :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      Result := True;
    end;
end;

function TAtlasLocalHistoryEndToEndTests.RestoreServices: TAtlasLocalHistoryRestoreServices;
begin
  Result := Default(TAtlasLocalHistoryRestoreServices);
  Result.Access := FRecorder;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  FEditor.AddTo(Result);
  Result.InDesigner :=
    function(AFileName: string): Boolean
    begin
      Result := False;
    end;
  Result.Unopened :=
    function: TAtlasUnopenedPolicy
    begin
      Result := TAtlasUnopenedPolicy.WriteToDisk;
    end;
  Result.Journal :=
    function: Boolean
    begin
      Result := True;
    end;
  Result.Apply :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      // Wie Base: erst melden, dann ändern.
      FEvents.BeforeCodeEdits(AAction, FEditor.ChangesOf(AEdit));
      Result := FEditor.Apply(AEdit);
    end;
end;

procedure TAtlasLocalHistoryEndToEndTests.Settle;
var
  mDone: Boolean;
  mIsDone: TFunc<Boolean>;
begin
  mDone := False;
  mIsDone :=
    function: Boolean
    begin
      Result := mDone;
    end;
  Assert.IsTrue(FRecorder.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      // Nur die Reihenfolge zählt: Davor Gemeldetes ist danach fertig.
    end,
    procedure
    begin
      mDone := True;
    end), 'Verlauf offen');
  Assert.IsTrue(TTestWait.Synchronized(mIsDone, cPatienceMs), 'Warteschlange fertig');
end;

procedure TAtlasLocalHistoryEndToEndTests.LookAtOpen;
begin
  FRecorder.Opened(FOpen);
  Settle;
end;

procedure TAtlasLocalHistoryEndToEndTests.Save(const AName, AText: string; AMinute: Integer);
begin
  if not MatchText(FFolder.PathOf(AName), FOpen) then
  begin
    FOpen := FOpen + [FFolder.PathOf(AName)];
    LookAtOpen;
  end;
  FFolder.Write(AName, AText, AMinute);
  FFolder.Minute := AMinute;
  // Der zweite Blick sieht, dass die Datei fertig geschrieben ist.
  LookAtOpen;
  LookAtOpen;
end;

procedure TAtlasLocalHistoryEndToEndTests.Build(AMinute: Integer);
var
  mProject: TAtlasCompileProject;
begin
  FFolder.Minute := AMinute;
  mProject := Default(TAtlasCompileProject);
  mProject.Kind := TAtlasCompileKind.Build;
  mProject.Platform := 'Win64';
  mProject.Configuration := 'Debug';
  FEvents.ProjectFinished(mProject, True);
  FEvents.Tick(False);
  Settle;
end;

procedure TAtlasLocalHistoryEndToEndTests.Rebuild(const ANewA, ANewB: string; AMinute: Integer);

  /// <summary>Änderung der Datei AName zu ANew.</summary>
  function ChangeOf(const AName, ANew: string): TAtlasFileChange;
  var
    mBefore, mAfter: TAtlasTextFileContent;
  begin
    mBefore := Default(TAtlasTextFileContent);
    mBefore.Text := FEditor.CurrentText(FFolder.PathOf(AName));
    mAfter := Default(TAtlasTextFileContent);
    mAfter.Text := ANew;
    Result := TAtlasFileChange.Modified(FFolder.PathOf(AName), mBefore, mAfter);
  end;

begin
  FFolder.Minute := AMinute;
  FEvents.BeforeCodeEdits('Methode extrahieren', TArray<TAtlasFileChange>.Create(ChangeOf('A.pas', ANewA),
    ChangeOf('B.pas', ANewB)));
  Settle;
  Save('A.pas', ANewA, AMinute + 1);
  Save('B.pas', ANewB, AMinute + 2);
end;

procedure TAtlasLocalHistoryEndToEndTests.WorkADay;
begin
  Save('A.pas', 'a1', 1);
  Save('B.pas', 'b1', 2);
  Build(5);
  Save('A.pas', 'a1'#13#10'a2', 10);
  Rebuild('a3', 'b2'#13#10'b3', 20);
end;

function TAtlasLocalHistoryEndToEndTests.FindEntry(const APart: string): Integer;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := 0;
  for mEntry in FReader.View.Entries do
  begin
    if (Result = 0) and TAtlasLocalHistoryCells.Caption(mEntry).Contains(APart) then
    begin
      Result := mEntry.Id;
    end;
  end;
end;

function TAtlasLocalHistoryEndToEndTests.EntryWith(const APart: string): Integer;
begin
  Result := FindEntry(APart);
  Assert.AreNotEqual(0, Result, APart);
end;

function TAtlasLocalHistoryEndToEndTests.Timeline: string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in FReader.View.Entries do
  begin
    Result := Result + TAtlasLocalHistoryCells.Caption(mEntry) + #10;
  end;
end;

function TAtlasLocalHistoryEndToEndTests.CountOf(AKind: TAtlasLocalHistoryKind): Integer;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := 0;
  for mEntry in FFolder.History.Index.Entries do
  begin
    if mEntry.Kind = AKind then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasLocalHistoryEndToEndTests.RestoreAll(const APart: string; AMinute: Integer);
var
  mPart: string;
begin
  FFolder.Minute := AMinute;
  mPart := APart;
  FReader.SetVisible(True);
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      // Nach einer Rücknahme zeigt das Fenster kurz noch die alten Stände.
      Result := FindEntry(mPart) <> 0;
    end, cPatienceMs), 'Stand gelesen: ' + APart);
  FReader.Select(EntryWith(APart));
  FActions.Restore('');
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := not FReader.View.Busy;
    end, cPatienceMs), 'zurückgenommen');
  Assert.IsFalse(FReader.View.MessageIsBad, FReader.View.Message);
  Settle;
end;

function TAtlasLocalHistoryEndToEndTests.Texts: string;
begin
  Result := FEditor.CurrentText(FFolder.PathOf('A.pas')) + '/' + FEditor.CurrentText(FFolder.PathOf('B.pas'));
end;

procedure TAtlasLocalHistoryEndToEndTests.WindowShowsTheDay;
begin
  WorkADay;
  FReader.SetVisible(True);
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FReader.View.Entries <> nil;
    end, cPatienceMs), 'Stände gelesen');
  Assert.AreEqual('gespeichert'#10'gespeichert'#10'◆ vor Atlas-Umbau: Methode extrahieren'#10'gespeichert'#10 +
    '◆ Build ok · Win64 Debug'#10'gespeichert'#10'gespeichert'#10, Timeline);
  FReader.Select(EntryWith('Build ok'));
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := (Length(FReader.View.Files) = 2) and
        (FReader.View.Files[1].Measure.Difference <> TAtlasLocalHistoryDifference.Waiting);
    end, cPatienceMs), 'Zeilen gezählt');
  Assert.AreEqual('A.pas', FReader.View.Files[0].Relative);
  Assert.AreEqual('+1 −1', TAtlasLocalHistoryCells.Change(FReader.View.Files[0]));
  Assert.AreEqual('B.pas', FReader.View.Files[1].Relative);
  Assert.AreEqual('+2 −1', TAtlasLocalHistoryCells.Change(FReader.View.Files[1]));
end;

procedure TAtlasLocalHistoryEndToEndTests.RestoreGoesBackToTheBuild;
begin
  WorkADay;
  RestoreAll('Build ok', 60);
  Assert.AreEqual('a1/b1', Texts);
  Assert.AreEqual(1, CountOf(TAtlasLocalHistoryKind.BeforeRestore), 'eine Marke „vor Rücknahme“');
  Assert.AreEqual(1, CountOf(TAtlasLocalHistoryKind.BeforeEdit), 'nur die Marke des Umbaus');
  Assert.IsTrue(FReader.View.Message.StartsWith('2 Dateien sind auf dem Stand '), FReader.View.Message);
end;

procedure TAtlasLocalHistoryEndToEndTests.MarkBringsBackWhatWasThere;
begin
  WorkADay;
  FEditor.TypeText('A.pas', 'a4 getippt');
  RestoreAll('Build ok', 60);
  Assert.AreEqual('a1', FEditor.BufferText('A.pas'));
  Assert.AreEqual('a1/b1', Texts);
  RestoreAll('vor Rücknahme', 70);
  Assert.AreEqual('a4 getippt/b2'#13#10'b3', Texts);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryEndToEndTests);

end.
