/// <summary>„Sicher löschen“ im Editor: Alt+Entf und die Code-Aktion des Servers.</summary>
/// <remarks>
/// „Sicher löschen“ (#716) im Editor: Alt+Entf (keys.safeDelete) und die
/// Code-Aktion des Servers (Client-Befehl atlas.safeDelete mit URI und
/// Position) landen hier. Atlas schickt die offenen Puffer, lässt den Server
/// prüfen (atlas.server.safeDelete.prepare) und fragt nach den Einstellungen
/// refactoring.safeDeleteIncludeOverrides und refactoring.safeDeleteCascade
/// (ask: Rückfrage, always, never), ob Überschreibungen und Freigewordenes
/// mitgehen. Bleiben Verwendungen, wählt der Benutzer Abbrechen, Anzeigen
/// (Fundstellen im Ergebnisfenster) oder Trotzdem löschen. Dann holt Atlas das
/// WorkspaceEdit (atlas.server.safeDelete) und übernimmt es sofort oder nach
/// der Vorschau (mit Verwendungen, bei einer Unit oder mit
/// refactoring.safeDeletePreviewWhenUnused), je Datei ein Rückgängig-Schritt;
/// eine gelöschte Unit wandert in den Papierkorb und aus dem Projekt. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.SafeDeleteAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeSafeDelete = class
  public const
    cClientCommand = 'atlas.safeDelete';
  public
    /// <summary>AArgumentsJson: [uri, position]; ASession: laufende Sitzung oder nil; AMessage: Zeile für die
    /// Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Editor.Refactoring.Internals.SafeDelete,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  // Referenzsuche im Projekt, Nachfahren und uses aller Units: dauert.
  cTimeoutMs = 120000;
  // Zeilen in einer Rückfrage.
  cMaxListed = 12;

function Ask(const AServices: TAtlasRefactoringServices; const AText: string): Boolean;
var
  mDialogs: IAtlasRefactoringDialogs;
begin
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and mDialogs.Confirm(AText);
end;

/// <summary>Wahl nach der Einstellung AMode; bei ask die Rückfrage AText.</summary>
function Decide(const AServices: TAtlasRefactoringServices; const AMode, AText: string): Boolean;
begin
  case TAtlasSafeDelete.AnswerOf(AMode) of
    TAtlasSafeDeleteAnswer.Always:
      Result := True;
    TAtlasSafeDeleteAnswer.Never:
      Result := False;
  else
    Result := Ask(AServices, AText);
  end;
end;

function Lines(const AUsages: TArray<TAtlasSafeDeleteUsage>): TArray<string>;
const
  // Datei:Zeile  Text
  cUsageFormat = '%s:%d  %s';
var
  mUsage: TAtlasSafeDeleteUsage;
begin
  Result := nil;
  for mUsage in AUsages do
  begin
    Result := Result + [Format(cUsageFormat, [ExtractFileName(mUsage.FileName), mUsage.Line + 1, mUsage.Text])];
  end;
end;

function Entries(const AUsages: TArray<TAtlasSafeDeleteUsage>): TArray<TAtlasRefactoringEntry>;
var
  mUsage: TAtlasSafeDeleteUsage;
begin
  Result := nil;
  for mUsage in AUsages do
  begin
    Result := Result + [TAtlasRefactoringEntry.Create(mUsage.FileName, mUsage.Line, mUsage.Character, mUsage.Text)];
  end;
end;

/// <summary>Abbrechen, Anzeigen oder Trotzdem löschen.</summary>
function ChooseOnUsages(const AServices: TAtlasRefactoringServices; const AInfo: TAtlasSafeDeleteInfo;
  const AUsages: TArray<TAtlasSafeDeleteUsage>): TAtlasUsageChoice;
var
  mDialogs: IAtlasRefactoringDialogs;
  mQuestion: TAtlasUsageQuestion;
begin
  mDialogs := AServices.Dialogs;
  if mDialogs = nil then
  begin
    Exit(TAtlasUsageChoice.Cancel);
  end;
  mQuestion.Caption := TAtlasStrings.Text(TAtlasTextId.SafeDeleteCommand);
  mQuestion.Text := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeleteUsages, [AInfo.Name,
    Length(AUsages)]) + sLineBreak + sLineBreak + TAtlasSafeDelete.Listing(Lines(AUsages), cMaxListed,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteMore));
  mQuestion.ShowLabel := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteShow);
  mQuestion.ForceLabel := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteForce);
  mQuestion.CancelLabel := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteCancel);
  Result := mDialogs.ChooseOnUsages(mQuestion);
end;

/// <summary>Verwendungen im Ergebnisfenster.</summary>
procedure ShowUsages(const AServices: TAtlasRefactoringServices; const AInfo: TAtlasSafeDeleteInfo;
  const AUsages: TArray<TAtlasSafeDeleteUsage>);
var
  mShow: TAtlasRefactoringShowResults;
begin
  mShow := AServices.ShowResults;
  if Assigned(mShow) then
  begin
    mShow(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeleteUsagesTitle, [AInfo.Name]),
      Entries(AUsages));
  end;
end;

/// <summary>Was der Server zum Element sagt (Name, Überschreibungen, Verwendungen …); False mit Meldung, wenn er
/// scheitert.</summary>
function FetchInfo(const AServices: TAtlasRefactoringServices; ASession: TLspSession; const AArgumentsJson: string;
  const AMessage: TProc<string>; out AInfo: TAtlasSafeDeleteInfo): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  TAtlasIdeServerEdit.SyncOpenBuffers(AServices);
  try
    mAnswer := ASession.RunCommand(TAtlasSafeDelete.cPrepareCommand, AArgumentsJson, cTimeoutMs);
    try
      AInfo := TAtlasSafeDeleteInfo.FromJson(mAnswer);
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeleteFailed, [E.Message]));
    end;
  end;
end;

/// <summary>Fragt (je nach Einstellung) nach Überschreibungen, verbleibenden Verwendungen und abhängigen Elementen.
/// False, wenn der Benutzer abbricht oder die Verwendungen anzeigen lässt.</summary>
function AskOptions(const AServices: TAtlasRefactoringServices; const AInfo: TAtlasSafeDeleteInfo;
  out AOverrides, ACascade, AForced: Boolean): Boolean;
var
  mBlocking: TArray<TAtlasSafeDeleteUsage>;
begin
  ACascade := False;
  AForced := False;
  // Erst die Überschreibungen: Bleiben sie, zählen sie als Verwendung.
  AOverrides := (AInfo.Overrides <> nil) and Decide(AServices, AInfo.OverridesMode, TAtlasRefactoringStrings.Fmt(
    TAtlasRefactoringTextId.SafeDeleteAskOverrides, [AInfo.Name, Length(AInfo.Overrides), sLineBreak,
    TAtlasSafeDelete.Listing(Lines(AInfo.Overrides), cMaxListed,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteMore)),
    sLineBreak + sLineBreak]));
  mBlocking := AInfo.Blocking(AOverrides);
  Result := mBlocking = nil;
  if not Result then
  begin
    case ChooseOnUsages(AServices, AInfo, mBlocking) of
      TAtlasUsageChoice.Show:
        ShowUsages(AServices, AInfo, mBlocking);
      TAtlasUsageChoice.Force:
        begin
          AForced := True;
          Result := True;
        end;
    else
      // Abbrechen: nichts tun.
    end;
  end;
  if Result then
  begin
    ACascade := (AInfo.Cascade <> nil) and Decide(AServices, AInfo.CascadeMode, TAtlasRefactoringStrings.Fmt(
      TAtlasRefactoringTextId.SafeDeleteAskCascade, [sLineBreak, TAtlasSafeDelete.Listing(AInfo.Cascade, cMaxListed,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteMore)), sLineBreak + sLineBreak]));
  end;
end;

{ TAtlasIdeSafeDelete }

class procedure TAtlasIdeSafeDelete.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mInfo: TAtlasSafeDeleteInfo;
  mOverrides, mCascade, mForced: Boolean;
  mTitle, mHint: string;
  mDeleted: Integer;
  mReply: TAtlasServerEditReply;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not FetchInfo(AServices, ASession, AArgumentsJson, AMessage, mInfo) or
    not AskOptions(AServices, mInfo, mOverrides, mCascade, mForced) then
  begin
    Exit;
  end;
  mTitle := mInfo.Title;
  if mTitle = '' then
  begin
    mTitle := TAtlasStrings.Text(TAtlasTextId.SafeDeleteCommand);
  end;
  mDeleted := 0;
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(TAtlasSafeDelete.cApplyCommand,
    TAtlasSafeDelete.ApplyArguments(AArgumentsJson, mOverrides, mCascade, mForced), cTimeoutMs,
    TAtlasRefactoringTextId.SafeDeleteFailed),
    procedure(const AReply: TJSONObject)
    begin
      mDeleted := TJsonRead.Int(AReply, 'deleted');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeleteFailed, [mTitle]));
    Exit;
  end;
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeletePreviewHint, [mDeleted, mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.SafeDeleteWarning);
  if (not mInfo.NeedsPreview(mForced) or TAtlasIdeServerEdit.Confirm(AServices, mTitle, mHint,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.SafeDeleteApply),
    mReply.Edit)) and TAtlasIdeServerEdit.Apply(AServices, mReply.Edit,
    APolicy, TAtlasStrings.Text(TAtlasTextId.SafeDeleteCommand), AMessage, mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SafeDeleteDone, [mDeleted, mOutcome.Edits,
      mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.SafeDeleteWarning, AMessage);
  end;
end;

end.
