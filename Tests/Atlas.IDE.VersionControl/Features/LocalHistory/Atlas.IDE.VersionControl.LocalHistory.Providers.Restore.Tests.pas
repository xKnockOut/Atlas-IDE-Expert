/// <summary>Tests für den Ablauf einer Rücknahme (#4005): wie sie endet, wie sie zurückgeht und wann sie still
/// aufhört.</summary>
unit Atlas.IDE.VersionControl.LocalHistory.Providers.Restore.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.Tests.LocalHistoryAccess,
  Atlas.Tests.LocalHistoryEditor,
  Atlas.Tests.LocalHistoryFolder;

type
  /// <summary>Fenster, das antwortet, was der Test vorgibt, und das Ergebnis merkt.</summary>
  TLocalHistoryRestoreDisplayDouble = class(TInterfacedObject, IAtlasLocalHistoryRestoreDisplay)
  private
    FLog: string;
    FClosed: Boolean;
    FClosesOnConfirm: Boolean;
    FRefuses: Boolean;
    FOutcome: TAtlasLocalHistoryRestoreOutcome;
  public
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    function Confirm(const ARestore: TAtlasLocalHistoryRestore; const AStand: string): Boolean;
    /// <inheritdoc/>
    function GoOnWithoutMark(const AError: string): Boolean;
    /// <inheritdoc/>
    function MarkText(const ATimeUtc: TDateTime): string;
    /// <inheritdoc/>
    function ActionText(const AStand: string): string;
    /// <inheritdoc/>
    procedure Ended(const AOutcome: TAtlasLocalHistoryRestoreOutcome);
  end;

  /// <summary>TAtlasLocalHistoryRestoreFlow mit echter Ablage und Rechnung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryRestoreFlowTests = class
  private
    FFolder: TLocalHistoryFolder;
    FEditor: TLocalHistoryEditor;
    FDouble: TLocalHistoryAccessDouble;
    /// <summary>Hält FDouble am Leben.</summary>
    FAccess: IAtlasLocalHistoryAccess;
    FDisplay: TLocalHistoryRestoreDisplayDouble;
    /// <summary>Hält FDisplay am Leben.</summary>
    FDisplayRef: IAtlasLocalHistoryRestoreDisplay;
    FFlow: IAtlasLocalHistoryRestoreFlow;
    FJournal: Boolean;
    FInDesigner: Boolean;
    /// <summary>Stand, auf den zurückgenommen wird.</summary>
    FEntry: Integer;
    /// <summary>Dienste mit den Antworten des Tests.</summary>
    function Services: TAtlasLocalHistoryRestoreServices;
    /// <summary>Nimmt alle Dateien auf FEntry zurück und wartet auf das Ende.</summary>
    procedure Run;
  public
    /// <summary>A.pas und B.pas stehen zum Stand FEntry auf „eins“, jetzt auf „zwei“.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gelungen: beide Dateien, Name des Stands und Weg über das Änderungsprotokoll.</summary>
    [Test]
    procedure RestoredNamesFilesAndJournal;
    /// <summary>Ohne Protokoll und ohne offene Puffer bleibt die Marke.</summary>
    [Test]
    procedure WithoutJournalGoesBackByTheMark;
    /// <summary>Stehen alle Dateien im Editor, reicht dessen Rückgängig.</summary>
    [Test]
    procedure OpenBuffersGoBackInTheEditor;
    /// <summary>Ein offenes Formular beendet den Lauf vor der Vorschau.</summary>
    [Test]
    procedure FormsEndBeforeThePreview;
    /// <summary>Ein unbekannter Stand endet mit EntryGone.</summary>
    [Test]
    procedure UnknownEntryIsGone;
    /// <summary>Abgelehnt: keine Marke, nichts geändert.</summary>
    [Test]
    procedure RefusedPreviewIsCancelled;
    /// <summary>Schließt das Fenster während der Vorschau, kommt kein Ergebnis mehr.</summary>
    [Test]
    procedure ClosedDisplayHearsNothing;
    /// <summary>Kann die Marke eine der Dateien nicht festhalten, bleibt alles, wie es ist (#4346).</summary>
    [Test]
    procedure FileMissingInTheMarkStopsIt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Restore;

{ TLocalHistoryRestoreDisplayDouble }

function TLocalHistoryRestoreDisplayDouble.IsOpen: Boolean;
begin
  Result := not FClosed;
end;

function TLocalHistoryRestoreDisplayDouble.Confirm(const ARestore: TAtlasLocalHistoryRestore;
  const AStand: string): Boolean;
begin
  FLog := FLog + 'Vorschau ' + AStand + ';';
  FClosed := FClosesOnConfirm;
  Result := not FRefuses;
end;

function TLocalHistoryRestoreDisplayDouble.GoOnWithoutMark(const AError: string): Boolean;
begin
  FLog := FLog + 'ohne Marke;';
  Result := False;
end;

function TLocalHistoryRestoreDisplayDouble.MarkText(const ATimeUtc: TDateTime): string;
begin
  FLog := FLog + 'Marke;';
  Result := 'Marke';
end;

function TLocalHistoryRestoreDisplayDouble.ActionText(const AStand: string): string;
begin
  Result := 'zurück auf ' + AStand;
end;

procedure TLocalHistoryRestoreDisplayDouble.Ended(const AOutcome: TAtlasLocalHistoryRestoreOutcome);
begin
  FLog := FLog + 'Ende;';
  FOutcome := AOutcome;
end;

{ TAtlasLocalHistoryRestoreFlowTests }

procedure TAtlasLocalHistoryRestoreFlowTests.SetUp;
begin
  FFolder := TLocalHistoryFolder.Create;
  FEditor := TLocalHistoryEditor.Create(FFolder);
  FDouble := TLocalHistoryAccessDouble.Create(FFolder.History);
  FAccess := FDouble;
  FDisplay := TLocalHistoryRestoreDisplayDouble.Create;
  FDisplayRef := FDisplay;
  FJournal := True;
  FInDesigner := False;
  FFlow := TAtlasLocalHistoryRestoreFlow.Create(Services);
  FFolder.Write('A.pas', 'eins', 1);
  FFolder.Write('B.pas', 'eins', 1);
  FFolder.Minute := 1;
  FFolder.Saved('A.pas');
  FEntry := FFolder.Saved('B.pas').EntryId;
  FFolder.Write('A.pas', 'zwei', 2);
  FFolder.Write('B.pas', 'zwei', 2);
  FFolder.Minute := 2;
  FFolder.Saved('A.pas');
  FFolder.Saved('B.pas');
end;

procedure TAtlasLocalHistoryRestoreFlowTests.TearDown;
begin
  FFlow := nil;
  FDisplay := nil;
  FDisplayRef := nil;
  FAccess := nil;
  FDouble := nil;
  FreeAndNil(FEditor);
  FreeAndNil(FFolder);
end;

function TAtlasLocalHistoryRestoreFlowTests.Services: TAtlasLocalHistoryRestoreServices;
begin
  Result := Default(TAtlasLocalHistoryRestoreServices);
  Result.Access := FAccess;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  FEditor.AddTo(Result);
  Result.InDesigner :=
    function(AFileName: string): Boolean
    begin
      Result := FInDesigner;
    end;
  Result.Unopened :=
    function: TAtlasUnopenedPolicy
    begin
      Result := TAtlasUnopenedPolicy.WriteToDisk;
    end;
  Result.Journal :=
    function: Boolean
    begin
      Result := FJournal;
    end;
  Result.Apply :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      FDisplay.FLog := FDisplay.FLog + AAction + ';';
      Result := FEditor.Apply(AEdit);
    end;
end;

procedure TAtlasLocalHistoryRestoreFlowTests.Run;
var
  mRequest: TAtlasLocalHistoryRestoreRequest;
begin
  mRequest := Default(TAtlasLocalHistoryRestoreRequest);
  mRequest.EntryId := FEntry;
  mRequest.Buffers := FEditor.Buffers;
  FFolder.Minute := 60;
  FFlow.Start(mRequest, FAccess.Root, 'S1', FDisplayRef);
  FDouble.Drain;
end;

procedure TAtlasLocalHistoryRestoreFlowTests.RestoredNamesFilesAndJournal;
begin
  Run;
  Assert.AreEqual('Vorschau S1;Marke;zurück auf S1;Ende;', FDisplay.FLog);
  Assert.IsTrue(FDisplay.FOutcome.Ending = TAtlasLocalHistoryRestoreEnd.Restored);
  Assert.AreEqual('S1', FDisplay.FOutcome.Stand);
  Assert.AreEqual('B.pas|A.pas', string.Join('|', FDisplay.FOutcome.Files));
  Assert.IsTrue(FDisplay.FOutcome.Undo = TAtlasLocalHistoryUndoWay.Journal);
  Assert.AreEqual('eins', TFile.ReadAllText(FFolder.PathOf('A.pas'), TEncoding.UTF8));
end;

procedure TAtlasLocalHistoryRestoreFlowTests.WithoutJournalGoesBackByTheMark;
begin
  FJournal := False;
  Run;
  Assert.IsTrue(FDisplay.FOutcome.Undo = TAtlasLocalHistoryUndoWay.History);
end;

procedure TAtlasLocalHistoryRestoreFlowTests.OpenBuffersGoBackInTheEditor;
begin
  FJournal := False;
  FEditor.TypeText('A.pas', 'drei');
  FEditor.TypeText('B.pas', 'drei');
  Run;
  Assert.IsTrue(FDisplay.FOutcome.Undo = TAtlasLocalHistoryUndoWay.Editor);
  Assert.AreEqual('eins', FEditor.BufferText('A.pas'));
end;

procedure TAtlasLocalHistoryRestoreFlowTests.FormsEndBeforeThePreview;
begin
  FInDesigner := True;
  Run;
  Assert.AreEqual('Ende;', FDisplay.FLog);
  Assert.IsTrue(FDisplay.FOutcome.Ending = TAtlasLocalHistoryRestoreEnd.FormsOpen);
  Assert.AreEqual('B.pas|A.pas', string.Join('|', FDisplay.FOutcome.Files));
end;

procedure TAtlasLocalHistoryRestoreFlowTests.UnknownEntryIsGone;
begin
  FEntry := 4711;
  Run;
  Assert.AreEqual('Ende;', FDisplay.FLog);
  Assert.IsTrue(FDisplay.FOutcome.Ending = TAtlasLocalHistoryRestoreEnd.EntryGone);
end;

procedure TAtlasLocalHistoryRestoreFlowTests.RefusedPreviewIsCancelled;
begin
  FDisplay.FRefuses := True;
  Run;
  Assert.AreEqual('Vorschau S1;Ende;', FDisplay.FLog);
  Assert.IsTrue(FDisplay.FOutcome.Ending = TAtlasLocalHistoryRestoreEnd.Cancelled);
  Assert.AreEqual('zwei', TFile.ReadAllText(FFolder.PathOf('A.pas'), TEncoding.UTF8));
end;

procedure TAtlasLocalHistoryRestoreFlowTests.ClosedDisplayHearsNothing;
begin
  FDisplay.FClosesOnConfirm := True;
  Run;
  Assert.AreEqual('Vorschau S1;', FDisplay.FLog);
  Assert.AreEqual('zwei', TFile.ReadAllText(FFolder.PathOf('A.pas'), TEncoding.UTF8));
end;

procedure TAtlasLocalHistoryRestoreFlowTests.FileMissingInTheMarkStopsIt;
begin
  FFolder.Write('B.pas', 'zwei'#0, 3);
  Run;
  Assert.AreEqual('Vorschau S1;Marke;Ende;', FDisplay.FLog);
  Assert.IsTrue(FDisplay.FOutcome.Ending = TAtlasLocalHistoryRestoreEnd.NotKept);
  Assert.AreEqual('B.pas', string.Join('|', FDisplay.FOutcome.Files));
  Assert.AreEqual('zwei', TFile.ReadAllText(FFolder.PathOf('A.pas'), TEncoding.UTF8));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryRestoreFlowTests);

end.
