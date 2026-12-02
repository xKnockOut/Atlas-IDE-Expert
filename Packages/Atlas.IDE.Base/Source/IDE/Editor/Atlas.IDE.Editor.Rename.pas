unit Atlas.IDE.Editor.Rename;

// „Symbol umbenennen…“ (#397, erster Nutzer der WorkspaceEdits) im Menü
// Atlas und in der Befehlspalette: Symbol am Cursor über prepareRename
// prüfen, neuen Namen erfragen, textDocument/rename beim Server und die
// Änderungen projektweit in die Puffer der IDE übernehmen
// (TAtlasIdeWorkspaceEdit), je Datei ein Rückgängig-Schritt.
// Vorher bekommt der Server den aktuellen Text aller offenen, schon
// abgeglichenen Dateien, damit seine Positionen zu den Puffern passen.
// Vor dem Übernehmen zeigt eine Vorschau alle betroffenen Zeilen vorher und
// nachher (#400); erst „Umbenennen“ ändert etwas.
// Ergebnis und Fehler als Zeile in der Meldungsansicht, nie als Dialog; Fehler und „nichts geändert“ zusätzlich in
// der Benachrichtigungszentrale, jeder Ausgang mit Kennung in atlas.log (#3433, Report).
// Über mehrere Dateien landet das Umbenennen als ein Satz im
// Änderungsprotokoll (#721) und lässt sich mit Strg+Alt+Z ganz zurücknehmen.

interface

uses
  System.SysUtils,
  Atlas.Core.Lsp.Session,
  Atlas.Core.Editor.WorkspacePlan,
  Atlas.Core.Editor.RenameReport;

type
  TAtlasIdeRename = class
  public
    /// <summary>Schickt dem Server den aktuellen Text aller offenen, schon abgeglichenen Dateien und
    /// der im Designer offenen Formulare (#402).</summary>
    class procedure SyncOpenBuffers(ASession: TLspSession); static;
    /// <summary>ASession: laufende Sitzung oder nil; APolicy: nicht geöffnete Dateien öffnen
    /// oder auf die Platte schreiben; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(ASession: TLspSession; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
    /// <summary>Ausgang eines Umbenennens melden (#3433): AText als Zeile über AMessage (außer bei Abbrechen),
    /// Fehler und „nichts geändert“ zusätzlich in der Benachrichtigungszentrale mit „Meldungen öffnen“, die
    /// Kennung in atlas.log. Titel „Atlas: Rename“.</summary>
    class procedure Report(AOutcome: TAtlasRenameOutcome; const AText: string; const AMessage: TProc<string>);
      overload; static;
    /// <summary>Wie Report mit eigenem Titel der Benachrichtigung: gemeinsam für Symbol und Unit umbenennen und
    /// die Code-Aktionen mit Vorschau (TAtlasIdeServerEdit).</summary>
    class procedure Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string;
      const AMessage: TProc<string>); overload; static;
  end;

implementation

uses
  System.JSON,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Atlas.UI.Editor.Strings,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Core.Results.Model,
  Atlas.UI.Results.RenamePreview,
  Atlas.UI.Results.View,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.WorkspaceEdit,
  Atlas.IDE.Forms.Designer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Foundation.Navigation,
  Atlas.IDE.Foundation.Host;

const
  // Projektweit über viele Units; deutlich länger als eine Hover-Anfrage.
  cRenameTimeoutMs = 60000;

{ TAtlasIdeRename }

/// <summary>Meldungsansicht mit der Gruppe „Atlas“ zeigen.</summary>
procedure ShowAtlasMessages;
var
  mMessages: IOTAMessageServices;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.ShowMessageView(TAtlasIdeHost.MessageGroup(mMessages, 'Atlas'));
  end;
end;

class procedure TAtlasIdeRename.Report(AOutcome: TAtlasRenameOutcome; const AText: string;
  const AMessage: TProc<string>);
begin
  Report(AOutcome, TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameTitle), AText, AMessage);
end;

class procedure TAtlasIdeRename.Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string;
  const AMessage: TProc<string>);
var
  mSeverity: TAtlasNotificationSeverity;
begin
  TAtlasGuard.Log(TAtlasRenameReport.LogId(AOutcome));
  if TAtlasRenameReport.Listed(AOutcome) and (AText <> '') and Assigned(AMessage) then
  begin
    AMessage(AText);
  end;
  case TAtlasRenameReport.Notice(AOutcome) of
    TAtlasRenameNotice.Info:
      mSeverity := TAtlasNotificationSeverity.Info;
    TAtlasRenameNotice.Warning:
      mSeverity := TAtlasNotificationSeverity.Warning;
  else
    Exit;
  end;
  TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cRename, mSeverity, ATitle, AText,
    [TAtlasNotificationCenter.Action(TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameOpenMessages),
    ShowAtlasMessages)]);
end;

class procedure TAtlasIdeRename.SyncOpenBuffers(ASession: TLspSession);
var
  mFileName: string;
  mBuffer: IOTAEditBuffer;
begin
  for mFileName in ASession.SyncedFiles do
  begin
    mBuffer := TAtlasIdeFiles.BufferOf(mFileName);
    if mBuffer <> nil then
    begin
      ASession.Sync(mFileName, TAtlasEditorBuffer.Text(mBuffer));
    end;
  end;
  TAtlasIdeForms.SyncNow(ASession);
end;

type
  // Stelle des Namens unter dem Cursor und sein bisheriger Name.
  TRenameTarget = record
    FileName: string;
    Line: Integer;
    Character: Integer;
    OldName: string;
  end;

/// <summary>Name unter dem Cursor von AView, den der Server umbenennen kann. False mit Meldung, wenn es keinen gibt
/// oder der Server scheitert.</summary>
function PrepareTarget(ASession: TLspSession; const AView: IOTAEditView; const AMessage: TProc<string>;
  out ATarget: TRenameTarget): Boolean;
var
  mText: string;
  mLines: TArray<string>;
  mCursor: TOTAEditPos;
begin
  Result := False;
  ATarget := Default(TRenameTarget);
  ATarget.FileName := AView.Buffer.FileName;
  TAtlasIdeRename.SyncOpenBuffers(ASession);
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mLines := mText.Split([#13#10, #10]);
  mCursor := AView.CursorPos;
  if (mCursor.Line < 1) or (mCursor.Line > Length(mLines)) then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Nothing, TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameNothing),
      AMessage);
    Exit;
  end;
  ATarget.Line := mCursor.Line - 1;
  ATarget.Character := TLspSession.ColumnToIndex(mLines[ATarget.Line], mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  try
    Result := ASession.PrepareRename(ATarget.FileName, mText, ATarget.Line, ATarget.Character, ATarget.OldName);
    if not Result then
    begin
      TAtlasIdeRename.Report(TAtlasRenameOutcome.Nothing, TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameNothing),
        AMessage);
    end;
  except
    on E: ELspClientError do
    begin
      TAtlasIdeRename.Report(TAtlasRenameOutcome.ServerFailed,
        TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenameFailed, [E.Message]), AMessage);
    end;
  end;
end;

/// <summary>Fragt nach dem neuen Namen; False bei Abbruch (still), leerem oder unverändertem Namen (gemeldet).
/// </summary>
function AskNewName(const AOldName: string; const AMessage: TProc<string>; out ANewName: string): Boolean;
begin
  ANewName := AOldName;
  Result := InputQuery(TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameTitle),
    TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenamePrompt,
    [AOldName]), ANewName);
  if not Result then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Cancelled, '', AMessage);
    Exit;
  end;
  ANewName := Trim(ANewName);
  Result := (ANewName <> '') and (ANewName <> AOldName);
  if not Result then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Unchanged,
      TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameUnchanged), AMessage);
  end;
end;

/// <summary>Änderung des Servers für ATarget mit ANewName; False mit Meldung, wenn er scheitert.</summary>
function FetchEdit(ASession: TLspSession; const ATarget: TRenameTarget; const ANewName: string;
  const AMessage: TProc<string>; out AEdit: TLspWorkspaceEdit): Boolean;
var
  mResponse: TJSONValue;
begin
  Result := False;
  AEdit := TLspWorkspaceEdit.FromJson(nil);
  try
    mResponse := ASession.Rename(ATarget.FileName, ATarget.Line, ATarget.Character, ANewName, cRenameTimeoutMs);
    try
      AEdit := TLspWorkspaceEdit.FromJson(mResponse);
    finally
      mResponse.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      TAtlasIdeRename.Report(TAtlasRenameOutcome.ServerFailed,
        TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenameFailed, [E.Message]), AMessage);
    end;
  end;
end;

/// <summary>Vorschau (#400): alle betroffenen Zeilen vorher und nachher; True, wenn der Benutzer umbenennt.</summary>
function ConfirmRename(const AOldName, ANewName: string; const AEdit: TLspWorkspaceEdit): Boolean;
var
  mPreview: TArray<TAtlasResultEntry>;
  mOpen: TAtlasResultsOpen;
begin
  mPreview := TAtlasResults.RenamePreview(AEdit,
    function(const AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end);
  // Typisierte Variable: Execute ist überladen (Delphi und anonyme Methoden).
  mOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
    end;
  Result := TAtlasRenamePreview.Execute(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenamePreviewTitle, [AOldName,
    ANewName]),
    TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenamePreviewHint, [AEdit.EditCount, Length(AEdit.Files)]),
    TAtlasResults.Group(mPreview), mOpen);
end;

/// <summary>Übernimmt AEdit und meldet das Ergebnis.</summary>
procedure ApplyRename(const AOldName, ANewName: string; const AEdit: TLspWorkspaceEdit;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mOutcome := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy,
    TAtlasEditorStrings.Fmt(TAtlasEditorTextId.UndoActionRename, [AOldName, ANewName]));
  if mOutcome.Error <> '' then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.ApplyFailed, TAtlasStrings.Fmt(TAtlasTextId.EditFailed,
      [mOutcome.Error]), AMessage);
  end
  else
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Done, TAtlasEditorStrings.Fmt(TAtlasEditorTextId.RenameDone,
      [AOldName, ANewName, mOutcome.Edits, mOutcome.Files]), AMessage);
  end;
  if mOutcome.Written > 0 then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [mOutcome.Written]));
  end;
  if AEdit.Unsupported > 0 then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditUnsupported, [AEdit.Unsupported]));
  end;
end;

class procedure TAtlasIdeRename.Execute(ASession: TLspSession; APolicy: TAtlasUnopenedPolicy;
  const AMessage: TProc<string>);
var
  mView: IOTAEditView;
  mTarget: TRenameTarget;
  mNewName: string;
  mEdit: TLspWorkspaceEdit;
begin
  if ASession = nil then
  begin
    Report(TAtlasRenameOutcome.NoServer, TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), AMessage);
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Report(TAtlasRenameOutcome.Nothing, TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameNothing), AMessage);
    Exit;
  end;
  if not PrepareTarget(ASession, mView, AMessage, mTarget) or not AskNewName(mTarget.OldName, AMessage, mNewName)
    or not FetchEdit(ASession, mTarget, mNewName, AMessage, mEdit) then
  begin
    Exit;
  end;
  if mEdit.IsEmpty then
  begin
    Report(TAtlasRenameOutcome.Nothing, TAtlasEditorStrings.Text(TAtlasEditorTextId.RenameNothing), AMessage);
  end
  else if ConfirmRename(mTarget.OldName, mNewName, mEdit) then
  begin
    ApplyRename(mTarget.OldName, mNewName, mEdit, APolicy, AMessage);
  end
  else
  begin
    Report(TAtlasRenameOutcome.Cancelled, '', AMessage);
  end;
end;

end.
