unit Atlas.IDE.Assistants.Access.Internals.EditPlan.Tests;

// Tests für die Entscheidung des Eingangs schreibender MCP-Werkzeuge (#397, #1967): Pufferzustand und Auftrag
// ergeben Anwenden, Ablehnen mit oder ohne Schreiben durch den MCP-Server und Speichern danach. Run läuft gegen
// eine Fälschung der offenen Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasEditInboxPlanTests = class
  public
    [Test]
    procedure ClosedFileLetsTheServerWrite;
    [Test]
    procedure ModifiedDifferentBufferRejectsWithoutServerWrite;
    [Test]
    procedure SavedDifferentBufferLetsTheServerWrite;
    [Test]
    procedure MatchingSavedBufferAppliesAndSaves;
    [Test]
    procedure MatchingModifiedBufferAppliesWithoutSaving;
    [Test]
    procedure EditOfChangesOnlyTheChangedRange;
    [Test]
    procedure EditOfEqualTextsIsEmptyAtTheEnd;
    [Test]
    procedure RunAppliesAndSavesSavedBuffer;
    [Test]
    procedure RunKeepsUnsavedChangesUnsaved;
    [Test]
    procedure RunLeavesClosedFileToTheServer;
    [Test]
    procedure RunReportsApplyErrorWithoutSaving;
    /// <summary>#2605: Mit Zurückhalten wartet eine Änderung an einem ungespeichert geänderten Puffer.</summary>
    [Test]
    procedure ModifiedDifferentBufferHoldsWhenAsked;
    [Test]
    procedure HoldDoesNotTouchSavedOrMatchingBuffers;
    [Test]
    procedure RunHoldsWithoutApplying;
  end;

implementation

uses
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Assistants.Access.Internals.EditPlan,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Tests.EditorFilesFake;

{ TAtlasEditInboxPlanTests }

procedure TAtlasEditInboxPlanTests.ClosedFileLetsTheServerWrite;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Closed, 'a', False);
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.NotOpen, mDecision.Step, 'nicht offen');
  Assert.IsFalse(mDecision.Applies, 'nicht anwenden');
  Assert.IsTrue(mDecision.ServerWrites, 'der MCP-Server schreibt selbst');
  Assert.AreEqual(TAtlasEditInboxPlan.cReasonNotOpen, mDecision.Reason);
  Assert.IsFalse(mDecision.SaveAfter, 'nichts zu speichern');
end;

procedure TAtlasEditInboxPlanTests.ModifiedDifferentBufferRejectsWithoutServerWrite;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('a getippt', True), 'a', False);
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.ModifiedInEditor, mDecision.Step, 'ungespeichert geändert');
  Assert.IsFalse(mDecision.Applies, 'nicht anwenden');
  Assert.IsFalse(mDecision.ServerWrites, 'die Änderung des Benutzers geht vor');
  Assert.AreEqual(TAtlasEditInboxPlan.cReasonModified, mDecision.Reason);
end;

procedure TAtlasEditInboxPlanTests.SavedDifferentBufferLetsTheServerWrite;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('a'#13#10, False), 'a'#10, False);
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.DiffersFromDisk, mDecision.Step, 'andere Zeilenenden');
  Assert.IsFalse(mDecision.Applies, 'nicht anwenden');
  Assert.IsTrue(mDecision.ServerWrites, 'der MCP-Server schreibt, die IDE lädt neu');
  Assert.AreEqual(TAtlasEditInboxPlan.cReasonDiffers, mDecision.Reason);
end;

procedure TAtlasEditInboxPlanTests.MatchingSavedBufferAppliesAndSaves;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('a', False), 'a', False);
  Assert.IsTrue(mDecision.Applies, 'anwenden');
  Assert.IsFalse(mDecision.ServerWrites, 'der MCP-Server schreibt nicht');
  Assert.AreEqual('', mDecision.Reason);
  Assert.IsTrue(mDecision.SaveAfter, 'gespeichert bleibt gespeichert');
end;

procedure TAtlasEditInboxPlanTests.MatchingModifiedBufferAppliesWithoutSaving;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('a', True), 'a', False);
  Assert.IsTrue(mDecision.Applies, 'anwenden');
  Assert.IsFalse(mDecision.SaveAfter, 'ungespeicherte Änderungen des Benutzers nicht mitspeichern');
end;

procedure TAtlasEditInboxPlanTests.EditOfChangesOnlyTheChangedRange;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := TAtlasEditInboxPlan.EditOf('C:\p\U.pas', 'eins'#13#10'zwei'#13#10'drei', 'eins'#13#10'ZWEI'#13#10'drei');
  Assert.AreEqual(1, Integer(Length(mEdit.Files)), 'eine Datei');
  Assert.AreEqual('C:\p\U.pas', mEdit.Files[0].FileName);
  Assert.AreEqual(1, Integer(Length(mEdit.Files[0].Edits)), 'eine Änderung');
  Assert.AreEqual(1, mEdit.Files[0].Edits[0].StartPos.Line, 'Startzeile');
  Assert.AreEqual(0, mEdit.Files[0].Edits[0].StartPos.Character, 'Startspalte');
  Assert.AreEqual(1, mEdit.Files[0].Edits[0].EndPos.Line, 'Endzeile');
  Assert.AreEqual(4, mEdit.Files[0].Edits[0].EndPos.Character, 'Endspalte');
  Assert.AreEqual('ZWEI', mEdit.Files[0].Edits[0].NewText);
end;

procedure TAtlasEditInboxPlanTests.EditOfEqualTextsIsEmptyAtTheEnd;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := TAtlasEditInboxPlan.EditOf('U.pas', 'ab', 'ab');
  Assert.AreEqual('', mEdit.Files[0].Edits[0].NewText, 'kein neuer Text');
  Assert.AreEqual(0, mEdit.Files[0].Edits[0].StartPos.Line);
  Assert.AreEqual(2, mEdit.Files[0].Edits[0].StartPos.Character, 'leerer Bereich am Ende');
  Assert.AreEqual(2, mEdit.Files[0].Edits[0].EndPos.Character);
end;

procedure TAtlasEditInboxPlanTests.RunAppliesAndSavesSavedBuffer;
var
  mFiles: TAtlasEditorFilesFake;
  mKeep: IAtlasEditorFiles;
  mApplied: TArray<TLspWorkspaceEdit>;
  mOutcome: TAtlasEditInboxOutcome;
begin
  mFiles := TAtlasEditorFilesFake.Create;
  mKeep := mFiles;
  mFiles.Put('U.pas', 'alt', False);
  mOutcome := TAtlasEditInboxPlan.Run(mKeep, 'U.pas', 'alt', 'neu', False,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      mApplied := mApplied + [AEdit];
      Result := '';
    end);
  Assert.IsTrue(mOutcome.Applied, 'angewendet');
  Assert.AreEqual('', mOutcome.Reason, 'kein Grund');
  Assert.AreEqual(1, Integer(Length(mApplied)), 'einmal angewendet');
  Assert.AreEqual('neu', mApplied[0].Files[0].Edits[0].NewText);
  Assert.AreEqual(1, Integer(Length(mFiles.Saved)), 'danach gespeichert');
  Assert.IsTrue(mOutcome.Saved, 'gespeichert gemeldet (Randmarken übergehen das eigene Speichern)');
  Assert.AreEqual('U.pas', mFiles.Saved[0]);
end;

procedure TAtlasEditInboxPlanTests.RunKeepsUnsavedChangesUnsaved;
var
  mFiles: TAtlasEditorFilesFake;
  mKeep: IAtlasEditorFiles;
  mOutcome: TAtlasEditInboxOutcome;
begin
  mFiles := TAtlasEditorFilesFake.Create;
  mKeep := mFiles;
  mFiles.Put('U.pas', 'alt', True);
  mOutcome := TAtlasEditInboxPlan.Run(mKeep, 'U.pas', 'alt', 'neu', False,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      Result := '';
    end);
  Assert.IsTrue(mOutcome.Applied, 'angewendet');
  Assert.AreEqual(0, Integer(Length(mFiles.Saved)), 'ungespeicherte Änderungen des Benutzers nicht mitspeichern');
  Assert.IsFalse(mOutcome.Saved);
end;

procedure TAtlasEditInboxPlanTests.RunLeavesClosedFileToTheServer;
var
  mFiles: TAtlasEditorFilesFake;
  mKeep: IAtlasEditorFiles;
  mCalls: Integer;
  mOutcome: TAtlasEditInboxOutcome;
begin
  mFiles := TAtlasEditorFilesFake.Create;
  mKeep := mFiles;
  mCalls := 0;
  mOutcome := TAtlasEditInboxPlan.Run(mKeep, 'Zu.pas', 'alt', 'neu', False,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      Inc(mCalls);
      Result := '';
    end);
  Assert.IsFalse(mOutcome.Applied, 'nicht angewendet');
  Assert.IsTrue(mOutcome.ServerWrites, 'der MCP-Server schreibt selbst');
  Assert.AreEqual(TAtlasEditInboxPlan.cReasonNotOpen, mOutcome.Reason);
  Assert.AreEqual(0, mCalls, 'nichts angewendet');
  Assert.AreEqual(0, Integer(Length(mFiles.Saved)), 'nichts gespeichert');
end;

procedure TAtlasEditInboxPlanTests.RunReportsApplyErrorWithoutSaving;
var
  mFiles: TAtlasEditorFilesFake;
  mKeep: IAtlasEditorFiles;
  mOutcome: TAtlasEditInboxOutcome;
begin
  mFiles := TAtlasEditorFilesFake.Create;
  mKeep := mFiles;
  mFiles.Put('U.pas', 'alt', False);
  mOutcome := TAtlasEditInboxPlan.Run(mKeep, 'U.pas', 'alt', 'neu', False,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      Result := 'schreibgeschützt';
    end);
  Assert.IsFalse(mOutcome.Applied, 'nicht angewendet');
  Assert.IsFalse(mOutcome.ServerWrites, 'der MCP-Server schreibt nicht über den Fehler hinweg');
  Assert.AreEqual('schreibgeschützt', mOutcome.Reason);
  Assert.AreEqual(0, Integer(Length(mFiles.Saved)), 'nicht gespeichert');
end;

procedure TAtlasEditInboxPlanTests.ModifiedDifferentBufferHoldsWhenAsked;
var
  mDecision: TAtlasEditInboxDecision;
begin
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('getippt', True), 'alt', True);
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.Hold, mDecision.Step, 'zurückhalten');
  Assert.IsFalse(mDecision.Applies, 'nicht anwenden');
  Assert.IsFalse(mDecision.ServerWrites, 'der MCP-Server schreibt nicht');
  Assert.AreEqual(TAtlasEditInboxPlan.cReasonHeld, mDecision.Reason);
  // Ohne Bitte bleibt es bei der Ablehnung wie bisher.
  mDecision := TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('getippt', True), 'alt', False);
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.ModifiedInEditor, mDecision.Step);
end;

procedure TAtlasEditInboxPlanTests.HoldDoesNotTouchSavedOrMatchingBuffers;
begin
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.DiffersFromDisk,
    TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('anders', False), 'alt', True).Step, 'gespeichert');
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.Apply,
    TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Opened('alt', True), 'alt', True).Step, 'Puffer wie erwartet');
  Assert.AreEqual<TAtlasEditInboxStep>(TAtlasEditInboxStep.NotOpen,
    TAtlasEditInboxPlan.Decide(TAtlasEditorFile.Closed, 'alt', True).Step, 'nicht offen');
end;

procedure TAtlasEditInboxPlanTests.RunHoldsWithoutApplying;
var
  mFiles: TAtlasEditorFilesFake;
  mKeep: IAtlasEditorFiles;
  mCalls: Integer;
  mOutcome: TAtlasEditInboxOutcome;
begin
  mFiles := TAtlasEditorFilesFake.Create;
  mKeep := mFiles;
  mFiles.Put('U.pas', 'getippt', True);
  mCalls := 0;
  mOutcome := TAtlasEditInboxPlan.Run(mKeep, 'U.pas', 'alt', 'neu', True,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      Inc(mCalls);
      Result := '';
    end);
  Assert.IsTrue(mOutcome.Held, 'zurückgehalten');
  Assert.IsFalse(mOutcome.Applied);
  Assert.IsFalse(mOutcome.ServerWrites);
  Assert.AreEqual(0, mCalls, 'nichts angewendet');
  Assert.AreEqual(0, Integer(Length(mFiles.Saved)), 'nichts gespeichert');
end;

end.
