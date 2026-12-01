unit Atlas.IDE.Editor.Refactoring.ServerEdit;

// Gemeinsamer Ablauf der Code-Aktionen, die ein WorkspaceEdit vom Server
// holen (Umwandlungen, Verschieben, Extrahieren, Zugriffsmethoden …): offene
// Puffer schicken, Server-Befehl ausführen und {"edit", "warnings", …} lesen,
// Vorschau wie beim Umbenennen, nach Bestätigung übernehmen (je Datei ein
// Rückgängig-Schritt) und das Ergebnis melden, einmal für alle Aktionen; die Aktionen
// behalten nur ihre Texte und die Werte, die nur sie lesen. Puffer, Vorschau und Übernehmen über
// IAtlasCodeEdits (TAtlasCodeEdits, #2929), Befehl und Antwort über TAtlasServerEdits (Atlas.Plugin).
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.UI.Editor.Strings,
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
    Failed: TAtlasEditorTextId;
    class function Create(const ACommand, AArguments: string; ATimeoutMs: Integer; AFailed: TAtlasEditorTextId):
      TAtlasServerEditCommand; static;
  end;

  TAtlasIdeServerEdit = class
  public
    /// <summary>Fragt nach einem Namen (Vorschlag: drittes Element von AArgumentsJson, einem JSON-Array) und liefert
    /// in AArguments die Argumente mit dem Namen an dritter Stelle. False bei Abbruch, leerem Namen oder weniger als
    /// drei Argumenten.</summary>
    class function AskName(const AArgumentsJson: string; ATitle, APrompt: TAtlasEditorTextId; out AName,
      AArguments: string): Boolean; static;
    /// <summary>Schickt die offenen Puffer und führt ACommand aus; ARead (darf nil sein) liest weitere Werte. False,
    /// wenn der Server scheitert: Dann steht ACommand.Failed mit dessen Fehler in AMessage.</summary>
    class function Fetch(ASession: TLspSession; const ACommand: TAtlasServerEditCommand;
      const ARead: TAtlasServerEditRead; const AMessage: TProc<string>; out AReply: TAtlasServerEditReply): Boolean;
      static;
    /// <summary>Je Warnung von AReply eine Zeile AWarning (%s), jede mit Zeilenumbruch davor.</summary>
    class function WarningLines(const AReply: TAtlasServerEditReply; AWarning: TAtlasEditorTextId): string; static;
    /// <summary>Vorschau wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt.</summary>
    class function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean; static;
    /// <summary>Übernimmt AEdit als Aktion AAction; False mit Meldung in AMessage, wenn nichts geändert wurde.
    /// </summary>
    class function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy; const AAction: string;
      const AMessage: TProc<string>; out AOutcome: TAtlasWorkspaceEditResult): Boolean; static;
    /// <summary>Nach dem Übernehmen: je Warnung eine Zeile AWarning (%s), dann die direkt geschriebenen Dateien.
    /// </summary>
    class procedure ReportAfter(const AReply: TAtlasServerEditReply; const AOutcome: TAtlasWorkspaceEditResult;
      AWarning: TAtlasEditorTextId; const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Vcl.Dialogs,
  Atlas.IDE.CodeEdits.Access;

{ TAtlasServerEditCommand }

class function TAtlasServerEditCommand.Create(const ACommand, AArguments: string; ATimeoutMs: Integer;
  AFailed: TAtlasEditorTextId): TAtlasServerEditCommand;
begin
  Result.Command := ACommand;
  Result.Arguments := AArguments;
  Result.TimeoutMs := ATimeoutMs;
  Result.Failed := AFailed;
end;

{ TAtlasIdeServerEdit }

class function TAtlasIdeServerEdit.AskName(const AArgumentsJson: string; ATitle, APrompt: TAtlasEditorTextId; out AName,
  AArguments: string): Boolean;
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
    Result := InputQuery(TAtlasEditorStrings.Text(ATitle), TAtlasEditorStrings.Text(APrompt), AName);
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

class function TAtlasIdeServerEdit.Fetch(ASession: TLspSession; const ACommand: TAtlasServerEditCommand;
  const ARead: TAtlasServerEditRead; const AMessage: TProc<string>; out AReply: TAtlasServerEditReply): Boolean;
var
  mError: string;
begin
  TAtlasCodeEdits.SyncOpenBuffers(ASession);
  Result := TAtlasServerEdits.Fetch(ASession, TAtlasServerCommand.Create(ACommand.Command, ACommand.Arguments,
    ACommand.TimeoutMs), ARead, AReply, mError);
  if not Result then
  begin
    AMessage(TAtlasEditorStrings.Fmt(ACommand.Failed, [mError]));
  end;
end;

class function TAtlasIdeServerEdit.WarningLines(const AReply: TAtlasServerEditReply;
  AWarning: TAtlasEditorTextId): string;
var
  mWarning: string;
begin
  Result := '';
  for mWarning in AReply.Warnings do
  begin
    Result := Result + sLineBreak + TAtlasEditorStrings.Fmt(AWarning, [mWarning]);
  end;
end;

class function TAtlasIdeServerEdit.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit):
  Boolean;
begin
  Result := TAtlasCodeEdits.Confirm(ATitle, AHint, AApply, AEdit);
end;

class function TAtlasIdeServerEdit.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string; const AMessage: TProc<string>; out AOutcome: TAtlasWorkspaceEditResult): Boolean;
begin
  AOutcome := TAtlasCodeEdits.Apply(AEdit, APolicy, AAction);
  Result := AOutcome.Error = '';
  if not Result then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]));
  end;
end;

class procedure TAtlasIdeServerEdit.ReportAfter(const AReply: TAtlasServerEditReply;
  const AOutcome: TAtlasWorkspaceEditResult; AWarning: TAtlasEditorTextId; const AMessage: TProc<string>);
var
  mWarning: string;
begin
  for mWarning in AReply.Warnings do
  begin
    AMessage(TAtlasEditorStrings.Fmt(AWarning, [mWarning]));
  end;
  if AOutcome.Written > 0 then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [AOutcome.Written]));
  end;
end;

end.
