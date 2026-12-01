unit Atlas.IDE.Editor.Refactoring.ChangeSignatureAction;

// Code-Aktion „Signatur ändern …“ (#100): Der Server bietet sie als
// Client-Befehl atlas.changeSignature mit URI und Position an. Atlas schickt
// die offenen Puffer, holt die heutige Signatur
// (atlas.server.changeSignature.prepare), zeigt den Dialog als Eingabemaske,
// holt mit der neuen Liste das WorkspaceEdit (atlas.server.changeSignature),
// zeigt die Vorschau wie beim Umbenennen mit den Warnungen des Servers und
// übernimmt erst nach Bestätigung. Abbrüche (gebundener Bibliothekshandler,
// im Rumpf benutzter Parameter, Kollision) meldet der Server als Fehler.
// Abschaltbar über refactoring.changeSignature: Dann bietet der Server die
// Aktion nicht an. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeChangeSignature = class
  public const
    cClientCommand = 'atlas.changeSignature';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.UI.Editor.Strings,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Editor.Refactoring.ChangeSignature,
  Atlas.IDE.Editor.Refactoring.Hosting.ChangeSignatureDialog,
  Atlas.IDE.CodeEdits.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  cPrepareCommand = 'atlas.server.changeSignature.prepare';
  cApplyCommand = 'atlas.server.changeSignature';
  // Alle Aufrufer im Projekt suchen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Modell der Signatur vom Server; False mit Meldung, wenn er scheitert.</summary>
function FetchModel(ASession: TLspSession; const AArgumentsJson: string; const AMessage: TProc<string>;
  out AModel: TAtlasSignatureModel): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AModel := nil;
  TAtlasCodeEdits.SyncOpenBuffers(ASession);
  try
    mAnswer := ASession.RunCommand(cPrepareCommand, AArgumentsJson, cTimeoutMs);
    try
      AModel := TAtlasSignatureModel.Create(TJsonRead.AsObject(mAnswer));
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      AMessage(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.SigFailed, [E.Message]));
    end;
  end;
end;

/// <summary>Zeigt den Dialog; AApplyArguments sind die Argumente der Aktion mit der neuen Liste. False bei Abbruch
/// oder ohne Änderung (dann mit Meldung).</summary>
function ChooseSignature(ASession: TLspSession; const AArgumentsJson: string; const AMessage: TProc<string>;
  out AApplyArguments: string): Boolean;
var
  mModel: TAtlasSignatureModel;
begin
  AApplyArguments := '';
  Result := FetchModel(ASession, AArgumentsJson, AMessage, mModel);
  if not Result then
  begin
    Exit;
  end;
  try
    Result := TAtlasChangeSignatureDialog.Execute(mModel);
    if Result and not mModel.Changed then
    begin
      AMessage(TAtlasEditorStrings.Text(TAtlasEditorTextId.SigNothing));
      Result := False;
    end;
    // Argumente der Aktion um die neue Liste ergänzen.
    Result := Result and TAtlasServerEdits.Appended(AArgumentsJson, mModel.RequestJson, AApplyArguments);
  finally
    mModel.Free;
  end;
end;

{ TAtlasIdeChangeSignature }

class procedure TAtlasIdeChangeSignature.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mApplyArguments, mHint: string;
  mReply: TAtlasServerEditReply;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not ChooseSignature(ASession, AArgumentsJson, AMessage, mApplyArguments) or
    not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, mApplyArguments, cTimeoutMs,
    TAtlasEditorTextId.SigFailed), nil, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasEditorStrings.Text(TAtlasEditorTextId.SigNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Warnungen (Methodenzeiger, schreibgeschützte Aufrufer) im Hinweis.
  mHint := TAtlasEditorStrings.Fmt(TAtlasEditorTextId.SigPreviewHint, [mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) +
    TAtlasIdeServerEdit.WarningLines(mReply, TAtlasEditorTextId.SigWarning);
  if not TAtlasIdeServerEdit.Confirm(TAtlasEditorStrings.Text(TAtlasEditorTextId.SigPreviewTitle), mHint,
    TAtlasEditorStrings.Text(TAtlasEditorTextId.SigPreviewApply), mReply.Edit) then
  begin
    Exit;
  end;
  // Warnungen auch dann, wenn das Übernehmen scheitert.
  if TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy, TAtlasEditorStrings.Text(TAtlasEditorTextId.SigPreviewTitle),
    AMessage,
    mOutcome) then
  begin
    AMessage(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.SigDone, [mOutcome.Edits, mOutcome.Files]));
  end;
  TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasEditorTextId.SigWarning, AMessage);
end;

end.
