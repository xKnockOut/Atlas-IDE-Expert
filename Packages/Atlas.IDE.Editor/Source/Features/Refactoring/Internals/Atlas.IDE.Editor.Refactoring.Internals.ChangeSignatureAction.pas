/// <summary>Code-Aktion „Signatur ändern …“: Signatur holen, Dialog zeigen und die Änderung übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Signatur ändern …“ (#100): Der Server bietet sie als
/// Client-Befehl atlas.changeSignature mit URI und Position an. Atlas schickt
/// die offenen Puffer, holt die heutige Signatur
/// (atlas.server.changeSignature.prepare), zeigt den Dialog als Eingabemaske,
/// holt mit der neuen Liste das WorkspaceEdit (atlas.server.changeSignature),
/// zeigt die Vorschau wie beim Umbenennen mit den Warnungen des Servers und
/// übernimmt erst nach Bestätigung. Abbrüche (gebundener Bibliothekshandler,
/// im Rumpf benutzter Parameter, Kollision) meldet der Server als Fehler.
/// Abschaltbar über refactoring.changeSignature: Dann bietet der Server die
/// Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ChangeSignatureAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeChangeSignature = class
  public const
    cClientCommand = 'atlas.changeSignature';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Editor.Refactoring.Contract.Signature,
  Atlas.IDE.Editor.Refactoring.Internals.ChangeSignature,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  cPrepareCommand = 'atlas.server.changeSignature.prepare';
  cApplyCommand = 'atlas.server.changeSignature';
  // Alle Aufrufer im Projekt suchen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Modell der Signatur vom Server (gezählte Referenz: gleich einem Interface zuweisen); False mit Meldung,
/// wenn er scheitert.</summary>
function FetchModel(const AServices: TAtlasRefactoringServices; ASession: TLspSession; const AArgumentsJson: string;
  const AMessage: TProc<string>; out AModel: TAtlasSignatureModel): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AModel := nil;
  TAtlasIdeServerEdit.SyncOpenBuffers(AServices);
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
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigFailed, [E.Message]));
    end;
  end;
end;

/// <summary>Zeigt den Dialog; AApplyArguments sind die Argumente der Aktion mit der neuen Liste. False bei Abbruch
/// oder ohne Änderung (dann mit Meldung).</summary>
function ChooseSignature(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; const AMessage: TProc<string>; out AApplyArguments: string): Boolean;
var
  mObject: TAtlasSignatureModel;
  mModel: IAtlasSignatureModel;
  mDialogs: IAtlasRefactoringDialogs;
begin
  AApplyArguments := '';
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and FetchModel(AServices, ASession, AArgumentsJson, AMessage, mObject);
  if not Result then
  begin
    Exit;
  end;
  mModel := mObject;
  Result := mDialogs.ChangeSignature(mModel);
  if Result and not mModel.Changed then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SigNothing));
    Result := False;
  end;
  // Argumente der Aktion um die neue Liste ergänzen.
  Result := Result and TAtlasServerEdits.Appended(AArgumentsJson, mObject.RequestJson, AApplyArguments);
end;

{ TAtlasIdeChangeSignature }

class procedure TAtlasIdeChangeSignature.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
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
  if not ChooseSignature(AServices, ASession, AArgumentsJson, AMessage, mApplyArguments) or
    not TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(cApplyCommand, mApplyArguments,
      cTimeoutMs,
    TAtlasRefactoringTextId.SigFailed), nil, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SigNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Warnungen (Methodenzeiger, schreibgeschützte Aufrufer) im Hinweis.
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigPreviewHint, [mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) +
    TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.SigWarning);
  if not TAtlasIdeServerEdit.Confirm(AServices, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SigPreviewTitle),
    mHint, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SigPreviewApply), mReply.Edit) then
  begin
    Exit;
  end;
  // Warnungen auch dann, wenn das Übernehmen scheitert.
  if TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SigPreviewTitle),
    AMessage,
    mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigDone, [mOutcome.Edits, mOutcome.Files]));
  end;
  TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.SigWarning, AMessage);
end;

end.
