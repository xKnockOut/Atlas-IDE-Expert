/// <summary>„Symbol umbenennen…“: Symbol prüfen, neuen Namen erfragen und die Änderungen projektweit
/// übernehmen.</summary>
/// <remarks>
/// „Symbol umbenennen…“ (#397, erster Nutzer der WorkspaceEdits) im Menü
/// Atlas und in der Befehlspalette: Symbol am Cursor über prepareRename
/// prüfen, neuen Namen erfragen, textDocument/rename beim Server und die
/// Änderungen projektweit in die Puffer der IDE übernehmen
/// (TAtlasIdeWorkspaceEdit), je Datei ein Rückgängig-Schritt.
/// Vorher bekommt der Server den aktuellen Text aller offenen, schon
/// abgeglichenen Dateien, damit seine Positionen zu den Puffern passen.
/// Vor dem Übernehmen zeigt eine Vorschau alle betroffenen Zeilen vorher und
/// nachher (#400); erst „Umbenennen“ ändert etwas.
/// Ergebnis und Fehler als Zeile in der Meldungsansicht, nie als Dialog; Fehler und „nichts geändert“ zusätzlich in
/// der Benachrichtigungszentrale, jeder Ausgang mit Kennung in atlas.log (#3433, TAtlasRenameReport).
/// Über mehrere Dateien landet das Umbenennen als ein Satz im
/// Änderungsprotokoll (#721) und lässt sich mit Strg+Alt+Z ganz zurücknehmen.</remarks>
unit Atlas.ToolsApi.CodeEdits.Rename;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Notifications.RenameReport;

type
  /// <summary>Stelle des Namens unter dem Cursor und sein bisheriger Name.</summary>
  TAtlasRenameTarget = record
    /// <summary>Datei des Editors.</summary>
    FileName: string;
    /// <summary>Zeile, ab 0.</summary>
    Line: Integer;
    /// <summary>Zeichen in der Zeile, ab 0.</summary>
    Character: Integer;
    /// <summary>Bisheriger Name.</summary>
    OldName: string;
  end;

  TAtlasIdeRename = class
  public
    /// <summary>Schickt dem Server den aktuellen Text aller offenen, schon abgeglichenen Dateien und
    /// der im Designer offenen Formulare (#402).</summary>
    class procedure SyncOpenBuffers(ASession: TLspSession); static;
    /// <summary>ASession: liefert die laufende Sitzung oder nil, nach dem Dialog noch einmal gefragt; APolicy: nicht
    /// geöffnete Dateien öffnen oder auf die Platte schreiben; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const ASession: TFunc<TLspSession>; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
    /// <summary>Änderung des Servers für ATarget mit ANewName; False mit Meldung, wenn keiner läuft oder er
    /// scheitert. Holt die Sitzung erst hier: Während des Dialogs davor kann der Server neu gestartet und die
    /// vorige Sitzung freigegeben sein (#4694).</summary>
    class function FetchEdit(const ASession: TFunc<TLspSession>; const ATarget: TAtlasRenameTarget;
      const ANewName: string; const AMessage: TProc<string>; out AEdit: TLspWorkspaceEdit): Boolean; static;
    /// <summary>Vorschau von AEdit wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt (leer: die
    /// übliche Beschriftung „Übernehmen“).</summary>
    class function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean; static;
    /// <summary>Übernimmt AEdit als Aktion AAction; False mit Meldung in AMessage, wenn nichts geändert wurde.
    /// </summary>
    class function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy; const AAction: string;
      const AMessage: TProc<string>; out AOutcome: TAtlasWorkspaceEditResult): Boolean; static;
    /// <summary>Ausgang melden (#3433, TAtlasRenameReport.Report) mit dem Titel ATitle und „Meldungen öffnen“.
    /// </summary>
    class procedure Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Editor.EditorStrings,
  Atlas.Vcl.Results.RenamePreview,
  Atlas.Vcl.Results.View,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.Forms.FormDesigner,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Windows.Messages;

const
  // Projektweit über viele Units; deutlich länger als eine Hover-Anfrage.
  cRenameTimeoutMs = 60000;

{ TAtlasIdeRename }

class procedure TAtlasIdeRename.Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string;
  const AMessage: TProc<string>);
begin
  TAtlasRenameReport.Report(AOutcome, ATitle, AText, AMessage,
    procedure
    begin
      TAtlasIdeMessages.Show;
    end);
end;

/// <summary>Ausgang des Symbol-Umbenennens melden (Titel „Atlas: Umbenennen“).</summary>
procedure ReportRename(AOutcome: TAtlasRenameOutcome; const AText: string; const AMessage: TProc<string>);
begin
  TAtlasIdeRename.Report(AOutcome, TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameTitle), AText,
    AMessage);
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

/// <summary>Name unter dem Cursor von AView, den der Server umbenennen kann. False mit Meldung, wenn es keinen gibt
/// oder der Server scheitert.</summary>
function PrepareTarget(ASession: TLspSession; const AView: IOTAEditView; const AMessage: TProc<string>;
  out ATarget: TAtlasRenameTarget): Boolean;
var
  mText: string;
  mLines: TArray<string>;
  mCursor: TOTAEditPos;
begin
  Result := False;
  ATarget := Default(TAtlasRenameTarget);
  ATarget.FileName := AView.Buffer.FileName;
  TAtlasIdeRename.SyncOpenBuffers(ASession);
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mLines := mText.Split([#13#10, #10]);
  mCursor := AView.CursorPos;
  if (mCursor.Line < 1) or (mCursor.Line > Length(mLines)) then
  begin
    ReportRename(TAtlasRenameOutcome.Nothing,
      TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameNothing), AMessage);
    Exit;
  end;
  ATarget.Line := mCursor.Line - 1;
  ATarget.Character := TLspSession.ColumnToIndex(mLines[ATarget.Line], mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  try
    Result := ASession.PrepareRename(ATarget.FileName, mText, ATarget.Line, ATarget.Character, ATarget.OldName);
    if not Result then
    begin
      ReportRename(TAtlasRenameOutcome.Nothing,
        TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameNothing), AMessage);
    end;
  except
    on E: ELspClientError do
    begin
      ReportRename(TAtlasRenameOutcome.ServerFailed,
        TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenameFailed, [E.Message]), AMessage);
    end;
  end;
end;

/// <summary>Fragt nach dem neuen Namen; False bei Abbruch (still), leerem oder unverändertem Namen (gemeldet).
/// </summary>
function AskNewName(const AOldName: string; const AMessage: TProc<string>; out ANewName: string): Boolean;
begin
  ANewName := AOldName;
  Result := InputQuery(TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameTitle),
    TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenamePrompt,
    [AOldName]), ANewName);
  if not Result then
  begin
    ReportRename(TAtlasRenameOutcome.Cancelled, '', AMessage);
    Exit;
  end;
  ANewName := Trim(ANewName);
  Result := (ANewName <> '') and (ANewName <> AOldName);
  if not Result then
  begin
    ReportRename(TAtlasRenameOutcome.Unchanged,
      TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameUnchanged), AMessage);
  end;
end;

/// <summary>Meldet, dass kein Server läuft.</summary>
procedure ReportNoServer(const AMessage: TProc<string>);
begin
  ReportRename(TAtlasRenameOutcome.NoServer, TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), AMessage);
end;

class function TAtlasIdeRename.FetchEdit(const ASession: TFunc<TLspSession>; const ATarget: TAtlasRenameTarget;
  const ANewName: string; const AMessage: TProc<string>; out AEdit: TLspWorkspaceEdit): Boolean;
var
  mSession: TLspSession;
  mResponse: TJSONValue;
begin
  Result := False;
  AEdit := TLspWorkspaceEditReader.FromJson(nil);
  mSession := ASession();
  if mSession = nil then
  begin
    ReportNoServer(AMessage);
    Exit;
  end;
  try
    // Ein neuer Server kennt nur den zuletzt abgeglichenen Stand.
    SyncOpenBuffers(mSession);
    mResponse := mSession.Rename(ATarget.FileName, ATarget.Line, ATarget.Character, ANewName, cRenameTimeoutMs);
    try
      AEdit := TLspWorkspaceEditReader.FromJson(mResponse);
    finally
      mResponse.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      ReportRename(TAtlasRenameOutcome.ServerFailed,
        TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenameFailed, [E.Message]), AMessage);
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
  Result := TAtlasRenamePreview.Execute(
    TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenamePreviewTitle, [AOldName, ANewName]),
    TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenamePreviewHint, [AEdit.EditCount, Length(AEdit.Files)]),
    TAtlasResults.Group(mPreview), mOpen);
end;

/// <summary>Übernimmt AEdit und meldet das Ergebnis.</summary>
procedure ApplyRename(const AOldName, ANewName: string; const AEdit: TLspWorkspaceEdit;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mOutcome := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy,
    TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UndoActionRename, [AOldName, ANewName]));
  if mOutcome.Error <> '' then
  begin
    ReportRename(TAtlasRenameOutcome.ApplyFailed, TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]),
      AMessage);
  end
  else
  begin
    ReportRename(TAtlasRenameOutcome.Done,
      TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenameDone, [AOldName, ANewName,
      mOutcome.Edits, mOutcome.Files]), AMessage);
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

class procedure TAtlasIdeRename.Execute(const ASession: TFunc<TLspSession>; APolicy: TAtlasUnopenedPolicy;
  const AMessage: TProc<string>);
var
  mSession: TLspSession;
  mView: IOTAEditView;
  mTarget: TAtlasRenameTarget;
  mNewName: string;
  mEdit: TLspWorkspaceEdit;
begin
  mSession := ASession();
  if mSession = nil then
  begin
    ReportNoServer(AMessage);
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    ReportRename(TAtlasRenameOutcome.Nothing,
      TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameNothing), AMessage);
    Exit;
  end;
  if not PrepareTarget(mSession, mView, AMessage, mTarget) or not AskNewName(mTarget.OldName, AMessage, mNewName)
    or not FetchEdit(ASession, mTarget, mNewName, AMessage, mEdit) then
  begin
    Exit;
  end;
  if mEdit.IsEmpty then
  begin
    ReportRename(TAtlasRenameOutcome.Nothing,
      TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.RenameNothing), AMessage);
  end
  else if ConfirmRename(mTarget.OldName, mNewName, mEdit) then
  begin
    ApplyRename(mTarget.OldName, mNewName, mEdit, APolicy, AMessage);
  end
  else
  begin
    ReportRename(TAtlasRenameOutcome.Cancelled, '', AMessage);
  end;
end;

class function TAtlasIdeRename.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
var
  mPreview: TArray<TAtlasResultEntry>;
  mOpen: TAtlasResultsOpen;
begin
  mPreview := TAtlasResults.RenamePreview(AEdit,
    function(const AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end);
  mOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
    end;
  if AApply = '' then
  begin
    Result := TAtlasRenamePreview.Execute(ATitle, AHint, TAtlasResults.Group(mPreview), mOpen);
  end
  else
  begin
    Result := TAtlasRenamePreview.Execute(ATitle, AHint, AApply, TAtlasResults.Group(mPreview), mOpen);
  end;
end;

class function TAtlasIdeRename.ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string; const AMessage: TProc<string>; out AOutcome: TAtlasWorkspaceEditResult): Boolean;
begin
  AOutcome := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
  Result := AOutcome.Error = '';
  if not Result then
  begin
    Report(TAtlasRenameOutcome.ApplyFailed, AAction, TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]),
      AMessage);
  end;
end;

end.
