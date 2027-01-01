unit Atlas.IDE.Editor.Adapters.CodeEdits.Tests;

// Tests der Verbindung des Editors zu den Codeänderungen von Base (Atlas.IDE.Editor.Adapters.CodeEdits, #2929):
// ohne Quelle meldet Apply „nicht verfügbar“ und alles andere tut nichts; mit Quelle gehen Aufrufe und Antworten
// unverändert durch, nach dem Trennen (Detach) nicht mehr.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Adapters.CodeEdits;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorCodeEditsTests = class
  private
    FSource: IAtlasCodeEdits;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle: Fehler „nicht verfügbar“, kein Text, keine Bestätigung.</summary>
    [Test]
    procedure WithoutSourceNothingHappens;
    /// <summary>Apply gibt Richtlinie und Aktionsnamen weiter und liefert die Antwort der Quelle.</summary>
    [Test]
    procedure ApplyForwardsPolicyAndAction;
    /// <summary>Text, Abgleich und Bestätigung kommen von der Quelle.</summary>
    [Test]
    procedure TextSyncAndConfirmGoToTheSource;
    /// <summary>Nach Detach gilt dasselbe wie ohne Quelle.</summary>
    [Test]
    procedure DetachedLinkReachesNothing;
  end;

implementation

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Editor.Adapters.Link;

type
  /// <summary>Quelle, die ihre Aufrufe mitschreibt und feste Antworten gibt.</summary>
  TCodeEditsFake = class(TInterfacedObject, IAtlasCodeEdits)
  private
    FApplied: string;
    FSyncs: Integer;
    FConfirmedTitle: string;
    FPolicy: TAtlasUnopenedPolicy;
    FError: string;
  public
    constructor Create(const AError: string);
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers;
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
    property Applied: string read FApplied;
    property Syncs: Integer read FSyncs;
    property ConfirmedTitle: string read FConfirmedTitle;
    property Policy: TAtlasUnopenedPolicy read FPolicy;
  end;

constructor TCodeEditsFake.Create(const AError: string);
begin
  inherited Create;
  FError := AError;
end;

function TCodeEditsFake.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  FApplied := AAction;
  FPolicy := APolicy;
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Files := 2;
  Result.Error := FError;
end;

function TCodeEditsFake.CurrentText(const AFileName: string): string;
begin
  Result := 'Text von ' + AFileName;
end;

procedure TCodeEditsFake.SyncOpenBuffers;
begin
  Inc(FSyncs);
end;

function TCodeEditsFake.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  FConfirmedTitle := ATitle;
  Result := True;
end;

procedure TAtlasEditorCodeEditsTests.TearDown;
begin
  FSource := nil;
end;

procedure TAtlasEditorCodeEditsTests.WithoutSourceNothingHappens;
var
  mCodeEditsLink: IAtlasCodeEdits;
  mEdit: TLspWorkspaceEdit;
begin
  mCodeEditsLink := TAtlasCodeEditsLink.Create(nil);
  mEdit := Default(TLspWorkspaceEdit);
  Assert.AreEqual(TAtlasCodeEditsLink.cNotAvailable,
    mCodeEditsLink.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, 'x').Error);
  Assert.AreEqual('', mCodeEditsLink.CurrentText('A.pas'));
  Assert.IsFalse(mCodeEditsLink.Confirm('t', 'h', 'a', mEdit));
  mCodeEditsLink.SyncOpenBuffers;
end;

procedure TAtlasEditorCodeEditsTests.ApplyForwardsPolicyAndAction;
var
  mCodeEditsLink: IAtlasCodeEdits;
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
  mResult: TAtlasWorkspaceEditResult;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  mCodeEditsLink := TAtlasCodeEditsLink.Create(FSource);
  mResult := mCodeEditsLink.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, 'Umbenennen');
  Assert.AreEqual('Umbenennen', mFake.Applied);
  Assert.AreEqual(Ord(TAtlasUnopenedPolicy.OpenInEditor), Ord(mFake.Policy));
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual('', mResult.Error);
end;

procedure TAtlasEditorCodeEditsTests.TextSyncAndConfirmGoToTheSource;
var
  mCodeEditsLink: IAtlasCodeEdits;
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  mCodeEditsLink := TAtlasCodeEditsLink.Create(FSource);
  Assert.AreEqual('Text von A.pas', mCodeEditsLink.CurrentText('A.pas'));
  mCodeEditsLink.SyncOpenBuffers;
  mCodeEditsLink.SyncOpenBuffers;
  Assert.AreEqual(2, mFake.Syncs);
  Assert.IsTrue(mCodeEditsLink.Confirm('Vorschau', 'h', 'Übernehmen', mEdit));
  Assert.AreEqual('Vorschau', mFake.ConfirmedTitle);
end;

procedure TAtlasEditorCodeEditsTests.DetachedLinkReachesNothing;
var
  mFake: TCodeEditsFake;
  mLink: IAtlasCodeEdits;
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  mLink := TAtlasCodeEditsLink.Create(FSource);
  (mLink as TAtlasWorkbenchLink).Detach;
  Assert.AreEqual(TAtlasCodeEditsLink.cNotAvailable,
    mLink.Apply(mEdit, TAtlasUnopenedPolicy.WriteToDisk, 'x').Error);
  Assert.AreEqual('', mFake.Applied);
  Assert.AreEqual('', mLink.CurrentText('B.pas'));
  Assert.IsFalse(mLink.Confirm('t', 'h', 'a', mEdit));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorCodeEditsTests);

end.
