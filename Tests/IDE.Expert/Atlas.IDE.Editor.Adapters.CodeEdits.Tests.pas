unit Atlas.IDE.Editor.Adapters.CodeEdits.Tests;

// Tests der Verbindung des Editors zu den Codeänderungen von Base (Atlas.IDE.Editor.Adapters.CodeEdits, #2929):
// ohne Quelle meldet Apply „nicht verfügbar“ und alles andere tut nichts; mit Quelle gehen Aufrufe und Antworten
// unverändert durch, auch über den Stellvertreter, der dem Wechsel der Quelle folgt.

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
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle: Fehler „nicht verfügbar“, kein Text, keine Bestätigung.</summary>
    [Test]
    procedure WithoutSourceNothingHappens;
    /// <summary>Apply gibt Richtlinie und Aktionsnamen weiter und liefert die Antwort der Quelle.</summary>
    [Test]
    procedure ApplyForwardsPolicyAndAction;
    /// <summary>ApplyToDisk schreibt nicht geöffnete Dateien auf die Platte und liefert nur den Fehler.</summary>
    [Test]
    procedure ApplyToDiskWritesToDiskAndReturnsError;
    /// <summary>Text, Abgleich und Bestätigung kommen von der Quelle.</summary>
    [Test]
    procedure TextSyncAndConfirmGoToTheSource;
    /// <summary>Der Stellvertreter folgt der jeweils gesetzten Quelle, auch nach dem Zurücknehmen.</summary>
    [Test]
    procedure ProxyFollowsTheCurrentSource;
  end;

implementation

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan;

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

procedure TAtlasEditorCodeEditsTests.Setup;
begin
  TAtlasCodeEdits.Use(nil);
end;

procedure TAtlasEditorCodeEditsTests.TearDown;
begin
  TAtlasCodeEdits.Use(nil);
  FSource := nil;
end;

procedure TAtlasEditorCodeEditsTests.WithoutSourceNothingHappens;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  Assert.AreEqual(TAtlasCodeEdits.cNotAvailable,
    TAtlasCodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, 'x').Error);
  Assert.AreEqual(TAtlasCodeEdits.cNotAvailable, TAtlasCodeEdits.ApplyToDisk(mEdit, 'x'));
  Assert.AreEqual('', TAtlasCodeEdits.CurrentText('A.pas'));
  Assert.IsFalse(TAtlasCodeEdits.Confirm('t', 'h', 'a', mEdit));
  TAtlasCodeEdits.SyncOpenBuffers;
end;

procedure TAtlasEditorCodeEditsTests.ApplyForwardsPolicyAndAction;
var
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
  mResult: TAtlasWorkspaceEditResult;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  TAtlasCodeEdits.Use(FSource);
  mResult := TAtlasCodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, 'Umbenennen');
  Assert.AreEqual('Umbenennen', mFake.Applied);
  Assert.AreEqual(Ord(TAtlasUnopenedPolicy.OpenInEditor), Ord(mFake.Policy));
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual('', mResult.Error);
end;

procedure TAtlasEditorCodeEditsTests.ApplyToDiskWritesToDiskAndReturnsError;
var
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('Datei gesperrt');
  FSource := mFake;
  TAtlasCodeEdits.Use(FSource);
  Assert.AreEqual('Datei gesperrt', TAtlasCodeEdits.ApplyToDisk(mEdit, 'Erzeugen'));
  Assert.AreEqual('Erzeugen', mFake.Applied);
  Assert.AreEqual(Ord(TAtlasUnopenedPolicy.WriteToDisk), Ord(mFake.Policy));
end;

procedure TAtlasEditorCodeEditsTests.TextSyncAndConfirmGoToTheSource;
var
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  TAtlasCodeEdits.Use(FSource);
  Assert.AreEqual('Text von A.pas', TAtlasCodeEdits.CurrentText('A.pas'));
  TAtlasCodeEdits.SyncOpenBuffers;
  TAtlasCodeEdits.SyncOpenBuffers;
  Assert.AreEqual(2, mFake.Syncs);
  Assert.IsTrue(TAtlasCodeEdits.Confirm('Vorschau', 'h', 'Übernehmen', mEdit));
  Assert.AreEqual('Vorschau', mFake.ConfirmedTitle);
end;

procedure TAtlasEditorCodeEditsTests.ProxyFollowsTheCurrentSource;
var
  mProxy: IAtlasCodeEdits;
  mFake: TCodeEditsFake;
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mProxy := TAtlasCodeEdits.Proxy;
  Assert.AreEqual(TAtlasCodeEdits.cNotAvailable, mProxy.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor, 'x').Error,
    'ohne Quelle');
  mFake := TCodeEditsFake.Create('');
  FSource := mFake;
  TAtlasCodeEdits.Use(FSource);
  Assert.AreEqual(2, mProxy.Apply(mEdit, TAtlasUnopenedPolicy.WriteToDisk, 'Zwei').Files);
  Assert.AreEqual('Zwei', mFake.Applied);
  Assert.AreEqual('Text von B.pas', mProxy.CurrentText('B.pas'));
  mProxy.SyncOpenBuffers;
  Assert.AreEqual(1, mFake.Syncs);
  Assert.IsTrue(mProxy.Confirm('t', 'h', 'a', mEdit));
  TAtlasCodeEdits.Use(nil);
  Assert.AreEqual('', mProxy.CurrentText('B.pas'), 'nach dem Zurücknehmen');
  Assert.IsFalse(mProxy.Confirm('t', 'h', 'a', mEdit));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorCodeEditsTests);

end.
