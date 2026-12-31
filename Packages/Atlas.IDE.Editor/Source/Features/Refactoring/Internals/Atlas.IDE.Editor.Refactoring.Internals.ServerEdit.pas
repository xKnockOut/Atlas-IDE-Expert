/// <summary>Gemeinsamer Ablauf der Code-Aktionen, die eine Änderung vom Server holen, zeigen und übernehmen.</summary>
/// <remarks>
/// Für alle Code-Aktionen, die ein WorkspaceEdit holen: offene Puffer schicken, Befehl ausführen und {"edit",
/// "warnings", …} lesen, Vorschau wie beim Umbenennen, nach Bestätigung übernehmen (je Datei ein Rückgängig-Schritt),
/// melden und zum Ziel springen. Die Aktionen behalten ihre Texte und die Werte, die nur sie lesen. Puffer, Vorschau
/// und Übernehmen laufen über IAtlasCodeEdits, Frage nach dem Namen und Sprung über IAtlasRefactoringDialogs und
/// IAtlasRefactoringEditor (alle aus TAtlasRefactoringServices), Befehl und Antwort über TAtlasServerEdits. Ohne
/// Dienste geschieht nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ServerEdit;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  /// <summary>Server-Befehl mit seinen Argumenten, der Wartezeit und dem Text bei Fehlschlag (%s: Fehler des
  /// Servers).</summary>
  TAtlasServerEditCommand = record
    Command: string;
    Arguments: string;
    TimeoutMs: Integer;
    Failed: TAtlasRefactoringTextId;
    /// <summary>Befehl ACommand mit den Argumenten AArguments, der Wartezeit ATimeoutMs und dem Text AFailed bei
    /// Fehlschlag.</summary>
    class function Create(const ACommand, AArguments: string; ATimeoutMs: Integer; AFailed: TAtlasRefactoringTextId):
      TAtlasServerEditCommand; static;
  end;

  TAtlasIdeServerEdit = class
  public
    /// <summary>Fragt nach einem Namen (Vorschlag: drittes Element von AArgumentsJson, einem JSON-Array) und liefert
    /// in AArguments die Argumente mit dem Namen an dritter Stelle. False bei Abbruch, leerem Namen oder weniger als
    /// drei Argumenten.</summary>
    class function AskName(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
      ATitle, APrompt: TAtlasRefactoringTextId; out AName, AArguments: string): Boolean; static;
    /// <summary>Schickt der laufenden Sitzung den Text der offenen Puffer.</summary>
    class procedure SyncOpenBuffers(const AServices: TAtlasRefactoringServices); static;
    /// <summary>Übernimmt AEdit als Aktion AAction; ohne Dienst ein Ergebnis mit Fehler.</summary>
    class function ApplyEdit(const AServices: TAtlasRefactoringServices; const AEdit: TLspWorkspaceEdit;
      APolicy: TAtlasUnopenedPolicy; const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Schickt die offenen Puffer und führt ACommand aus; ARead (darf nil sein) liest weitere Werte. False,
    /// wenn der Server scheitert: Dann steht ACommand.Failed mit dessen Fehler in AMessage.</summary>
    class function Fetch(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const ACommand: TAtlasServerEditCommand; const ARead: TAtlasServerEditRead; const AMessage: TProc<string>;
      out AReply: TAtlasServerEditReply): Boolean;
      static;
    /// <summary>Je Warnung von AReply eine Zeile AWarning (%s), jede mit Zeilenumbruch davor.</summary>
    class function WarningLines(const AReply: TAtlasServerEditReply; AWarning: TAtlasRefactoringTextId): string; static;
    /// <summary>Vorschau wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt.</summary>
    class function Confirm(const AServices: TAtlasRefactoringServices; const ATitle, AHint, AApply: string;
      const AEdit: TLspWorkspaceEdit): Boolean; static;
    /// <summary>Übernimmt AEdit als Aktion AAction; False mit Meldung in AMessage, wenn nichts geändert wurde.
    /// </summary>
    class function Apply(const AServices: TAtlasRefactoringServices; const AEdit: TLspWorkspaceEdit;
      APolicy: TAtlasUnopenedPolicy; const AAction: string; const AMessage: TProc<string>;
      out AOutcome: TAtlasWorkspaceEditResult): Boolean; static;
    /// <summary>Nach dem Übernehmen: je Warnung eine Zeile AWarning (%s), dann die direkt geschriebenen Dateien.
    /// </summary>
    class procedure ReportAfter(const AReply: TAtlasServerEditReply; const AOutcome: TAtlasWorkspaceEditResult;
      AWarning: TAtlasRefactoringTextId; const AMessage: TProc<string>); static;
    /// <summary>Zeigt AFileName ab ALine (0-basiert); ohne Datei oder Dienst geschieht nichts.</summary>
    class procedure GoToTarget(const AServices: TAtlasRefactoringServices; const AFileName: string; ALine: Integer);
      static;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Notifications.RenameReport;

{ TAtlasServerEditCommand }

class function TAtlasServerEditCommand.Create(const ACommand, AArguments: string; ATimeoutMs: Integer;
  AFailed: TAtlasRefactoringTextId): TAtlasServerEditCommand;
begin
  Result.Command := ACommand;
  Result.Arguments := AArguments;
  Result.TimeoutMs := ATimeoutMs;
  Result.Failed := AFailed;
end;

{ TAtlasIdeServerEdit }

class function TAtlasIdeServerEdit.AskName(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
  ATitle, APrompt: TAtlasRefactoringTextId; out AName, AArguments: string): Boolean;
const
  cMinArguments = 3;
var
  mArguments: TJSONValue;
begin
  AName := '';
  AArguments := '';
  mArguments := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    Result := (mArguments is TJSONArray) and (TJSONArray(mArguments).Count >= cMinArguments);
    if not Result then
    begin
      Exit;
    end;
    AName := TJSONArray(mArguments).Items[2].Value;
    Result := (AServices.Dialogs <> nil) and
      AServices.Dialogs.AskText(TAtlasRefactoringStrings.Text(ATitle),
      TAtlasRefactoringStrings.Text(APrompt), AName);
    AName := Trim(AName);
    Result := Result and (AName <> '');
    if Result then
    begin
      AArguments := TAtlasServerEdits.WithName(TJSONArray(mArguments), AName);
    end;
  finally
    mArguments.Free;
  end;
end;

class procedure TAtlasIdeServerEdit.SyncOpenBuffers(const AServices: TAtlasRefactoringServices);
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := AServices.CodeEdits;
  if mEdits <> nil then
  begin
    mEdits.SyncOpenBuffers;
  end;
end;

class function TAtlasIdeServerEdit.ApplyEdit(const AServices: TAtlasRefactoringServices; const AEdit: TLspWorkspaceEdit;
  APolicy: TAtlasUnopenedPolicy; const AAction: string): TAtlasWorkspaceEditResult;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := AServices.CodeEdits;
  if mEdits = nil then
  begin
    Result := Default(TAtlasWorkspaceEditResult);
    Result.Error := TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer);
    Exit;
  end;
  Result := mEdits.Apply(AEdit, APolicy, AAction);
end;

class function TAtlasIdeServerEdit.Fetch(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const ACommand: TAtlasServerEditCommand; const ARead: TAtlasServerEditRead; const AMessage: TProc<string>;
  out AReply: TAtlasServerEditReply): Boolean;
var
  mError: string;
begin
  SyncOpenBuffers(AServices);
  Result := TAtlasServerEdits.Fetch(ASession, TAtlasServerCommand.Create(ACommand.Command, ACommand.Arguments,
    ACommand.TimeoutMs), ARead, AReply, mError);
  if not Result then
  begin
    // Auch in der Benachrichtigungszentrale: Bei geschlossener Meldungsansicht passierte sonst sichtbar nichts
    // (#3433).
    TAtlasRenameReport.Report(TAtlasRenameOutcome.ServerFailed, 'Atlas',
      TAtlasRefactoringStrings.Fmt(ACommand.Failed, [mError]), AMessage, AServices.ShowMessages);
  end;
end;

class function TAtlasIdeServerEdit.WarningLines(const AReply: TAtlasServerEditReply;
  AWarning: TAtlasRefactoringTextId): string;
var
  mWarning: string;
begin
  Result := '';
  for mWarning in AReply.Warnings do
  begin
    Result := Result + sLineBreak + TAtlasRefactoringStrings.Fmt(AWarning, [mWarning]);
  end;
end;

class function TAtlasIdeServerEdit.Confirm(const AServices: TAtlasRefactoringServices;
  const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := AServices.CodeEdits;
  Result := (mEdits <> nil) and mEdits.Confirm(ATitle, AHint, AApply, AEdit);
end;

class function TAtlasIdeServerEdit.Apply(const AServices: TAtlasRefactoringServices; const AEdit: TLspWorkspaceEdit;
  APolicy: TAtlasUnopenedPolicy; const AAction: string; const AMessage: TProc<string>;
  out AOutcome: TAtlasWorkspaceEditResult): Boolean;
begin
  AOutcome := ApplyEdit(AServices, AEdit, APolicy, AAction);
  Result := AOutcome.Error = '';
  if not Result then
  begin
    TAtlasRenameReport.Report(TAtlasRenameOutcome.ApplyFailed, AAction,
      TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]), AMessage,
      AServices.ShowMessages);
  end;
end;

class procedure TAtlasIdeServerEdit.ReportAfter(const AReply: TAtlasServerEditReply;
  const AOutcome: TAtlasWorkspaceEditResult; AWarning: TAtlasRefactoringTextId; const AMessage: TProc<string>);
var
  mWarning: string;
begin
  for mWarning in AReply.Warnings do
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(AWarning, [mWarning]));
  end;
  if AOutcome.Written > 0 then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [AOutcome.Written]));
  end;
end;

class procedure TAtlasIdeServerEdit.GoToTarget(const AServices: TAtlasRefactoringServices; const AFileName: string;
  ALine: Integer);
var
  mEditor: IAtlasRefactoringEditor;
begin
  mEditor := AServices.Editor;
  if (AFileName <> '') and (mEditor <> nil) then
  begin
    mEditor.GoToLocation(AFileName, ALine, 0);
  end;
end;

end.
