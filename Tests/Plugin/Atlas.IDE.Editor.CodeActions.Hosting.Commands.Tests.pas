/// <summary>Ablauf einer Code-Aktion (#399, #663) ohne Server.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.CodeActions.Hosting.Commands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Hosting.Commands;

type
  /// <summary>Code-Aktionen ohne Sitzung; Änderungen und Dienste schreiben nur mit.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeCodeActionsTests = class
  private
    FLog: TArray<string>;
    /// <summary>Protokoll der Aufrufe und Meldungen, mit | getrennt.</summary>
    function Log: string;
    /// <summary>Führt AAction mit Änderungen aus, deren Vorschau mit AConfirm und deren Übernahme mit AError
    /// antwortet.</summary>
    procedure Run(const AAction: TLspCodeAction; AConfirm: Boolean; const AError: string);
    /// <summary>Code-Aktionen ohne Sitzung, die nur mitschreiben.</summary>
    function NewActions(AConfirm: Boolean; const AError: string): TAtlasIdeCodeActions;
  public
    /// <summary>Gibt das Protokoll frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagt der Befehl, dass er fehlt.</summary>
    [Test]
    procedure ShowWithoutServerSaysSo;
    /// <summary>Ohne Aktionen kommt eine Meldung statt eines leeren Fensters.</summary>
    [Test]
    procedure OfferWithoutActionsSaysSo;
    /// <summary>Eine gesperrte Aktion ändert nichts und nennt den Grund.</summary>
    [Test]
    procedure DisabledActionNamesReason;
    /// <summary>Erst die Änderung, dann der Befehl; ohne Vorschautext keine Rückfrage.</summary>
    [Test]
    procedure EditComesBeforeCommand;
    /// <summary>Abgelehnte Vorschau: weder Änderung noch Befehl.</summary>
    [Test]
    procedure RejectedPreviewStopsAction;
    /// <summary>Scheitert die Änderung, läuft der Befehl nicht.</summary>
    [Test]
    procedure FailedEditStopsCommand;
    /// <summary>Ein Umbaubefehl geht an den Dienst, ein fremder an den Server.</summary>
    [Test]
    procedure RefactoringTakesItsCommand;
    /// <summary>Abwählbare Teile ohne Dialog: nichts geschieht.</summary>
    [Test]
    procedure PartsWithoutDialogStopAction;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Hosting.Texts,
  Atlas.IDE.Editor.CodeActions.Providers.Rules;

type
  /// <summary>Übernimmt Änderungen nur im Protokoll ALog und antwortet mit einem festen Ergebnis.</summary>
  TFakeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  private
    FConfirm: Boolean;
    FError: string;
    FLog: TProc<string>;
  public
    constructor Create(AConfirm: Boolean; const AError: string; const ALog: TProc<string>);
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers;
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

{ TFakeEdits }

constructor TFakeEdits.Create(AConfirm: Boolean; const AError: string; const ALog: TProc<string>);
begin
  inherited Create;
  FConfirm := AConfirm;
  FError := AError;
  FLog := ALog;
end;

function TFakeEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  FLog('apply ' + AAction);
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Error := FError;
end;

function TFakeEdits.CurrentText(const AFileName: string): string;
begin
  Result := '';
end;

procedure TFakeEdits.SyncOpenBuffers;
begin
  // Der Test hat keine offenen Puffer.
end;

function TFakeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  FLog('confirm ' + AHint);
  Result := FConfirm;
end;

/// <summary>Aktion ATitle mit dem Befehl ACommand; AEdit: mit einer Änderung.</summary>
function Action(const ATitle, ACommand: string; AEdit: Boolean): TLspCodeAction;
begin
  Result := Default(TLspCodeAction);
  Result.Title := ATitle;
  Result.Command := ACommand;
  Result.ArgumentsJson := '[]';
  if AEdit then
  begin
    SetLength(Result.Edit.Files, 1);
    SetLength(Result.Edit.Files[0].Edits, 1);
  end;
end;

{ TAtlasIdeCodeActionsTests }

procedure TAtlasIdeCodeActionsTests.TearDown;
begin
  FLog := nil;
end;

function TAtlasIdeCodeActionsTests.Log: string;
begin
  Result := string.Join('|', FLog);
end;

function TAtlasIdeCodeActionsTests.NewActions(AConfirm: Boolean; const AError: string): TAtlasIdeCodeActions;
var
  mLog: TProc<string>;
  mServices: TAtlasCodeActionServices;
begin
  mLog :=
    procedure(AText: string)
    begin
      FLog := FLog + TArray<string>.Create(AText);
    end;
  mServices := Default(TAtlasCodeActionServices);
  mServices.UnitRelations :=
    procedure
    begin
      FLog := FLog + TArray<string>.Create('relations');
    end;
  mServices.Refactoring :=
    function(const ACommand, AArgumentsJson: string): Boolean
    begin
      Result := ACommand = 'atlas.moveClass';
      if Result then
      begin
        FLog := FLog + TArray<string>.Create('refactoring');
      end;
    end;
  Result := TAtlasIdeCodeActions.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end, mLog), TFakeEdits.Create(AConfirm, AError, mLog) as IAtlasCodeEdits, nil, TAtlasCodeActionRules.New,
    mServices);
end;

procedure TAtlasIdeCodeActionsTests.Run(const AAction: TLspCodeAction; AConfirm: Boolean; const AError: string);
var
  mActions: TAtlasIdeCodeActions;
begin
  mActions := NewActions(AConfirm, AError);
  try
    mActions.Apply(AAction);
  finally
    mActions.Free;
  end;
end;

procedure TAtlasIdeCodeActionsTests.ShowWithoutServerSaysSo;
var
  mActions: TAtlasIdeCodeActions;
begin
  mActions := NewActions(True, '');
  try
    mActions.Show;
  finally
    mActions.Free;
  end;
  Assert.Contains(Log, TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasIdeCodeActionsTests.OfferWithoutActionsSaysSo;
var
  mActions: TAtlasIdeCodeActions;
begin
  mActions := NewActions(True, '');
  try
    mActions.Offer(nil);
  finally
    mActions.Free;
  end;
  Assert.AreEqual(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.NoActions), Log);
end;

procedure TAtlasIdeCodeActionsTests.DisabledActionNamesReason;
var
  mAction: TLspCodeAction;
begin
  mAction := Action('Umbau', 'atlas.moveClass', True);
  mAction.Disabled := 'weil';
  Run(mAction, True, '');
  Assert.AreEqual(TAtlasCodeActionTexts.Fmt(TAtlasCodeActionTextId.ActionDisabled, ['Umbau', 'weil']), Log);
end;

procedure TAtlasIdeCodeActionsTests.EditComesBeforeCommand;
begin
  Run(Action('Umbau', 'atlas.showUnitRelations', True), True, '');
  Assert.AreEqual('apply Umbau|relations', Log);
end;

procedure TAtlasIdeCodeActionsTests.RejectedPreviewStopsAction;
var
  mAction: TLspCodeAction;
begin
  mAction := Action('Umbau', 'atlas.showUnitRelations', True);
  mAction.Preview := 'Hinweis';
  Run(mAction, False, '');
  Assert.AreEqual('confirm Hinweis', Log);
end;

procedure TAtlasIdeCodeActionsTests.FailedEditStopsCommand;
begin
  Run(Action('Umbau', 'atlas.showUnitRelations', True), True, 'gesperrt');
  Assert.AreEqual('apply Umbau|' + TAtlasStrings.Fmt(TAtlasTextId.EditFailed, ['gesperrt']), Log);
end;

procedure TAtlasIdeCodeActionsTests.RefactoringTakesItsCommand;
begin
  Run(Action('Umbau', 'atlas.moveClass', False), True, '');
  Assert.AreEqual('refactoring', Log);
  FLog := nil;
  Run(Action('Server', 'atlas.server.x', False), True, '');
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), Log);
end;

procedure TAtlasIdeCodeActionsTests.PartsWithoutDialogStopAction;
var
  mAction: TLspCodeAction;
begin
  mAction := Action('Umbau', '', True);
  SetLength(mAction.Choices, 1);
  Run(mAction, True, '');
  Assert.AreEqual('', Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeCodeActionsTests);

end.
