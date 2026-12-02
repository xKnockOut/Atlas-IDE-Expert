unit Atlas.IDE.Editor.ServerEdit;

// Gemeinsamer Ablauf der Code-Aktionen, die ein WorkspaceEdit vom Server
// holen (Umwandlungen, Verschieben, Extrahieren, Zugriffsmethoden …): offene
// Puffer schicken, Server-Befehl ausführen und {"edit", "warnings", …} lesen,
// Vorschau wie beim Umbenennen, nach Bestätigung übernehmen (je Datei ein
// Rückgängig-Schritt) und das Ergebnis melden, einmal für alle Aktionen; die Aktionen
// behalten nur ihre Texte und die Werte, die nur sie lesen.
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.UI.Editor.Strings,
  Atlas.Core.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Core.Editor.WorkspacePlan,
  Atlas.IDE.Editor.WorkspaceEdit;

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

  /// <summary>Was alle Antworten tragen: die Änderung und die Warnungen.</summary>
  TAtlasServerEditReply = record
    Edit: TLspWorkspaceEdit;
    Warnings: TArray<string>;
  end;

  /// <summary>Liest weitere Werte aus der Antwort des Servers, solange sie lebt.</summary>
  TAtlasServerEditRead = reference to procedure(const AReply: TJSONObject);

  TAtlasIdeServerEdit = class
  public
    /// <summary>Fragt nach einem Namen (Vorschlag: drittes Element von AArgumentsJson, einem JSON-Array) und liefert
    /// in AArguments die Argumente mit dem Namen an dritter Stelle. False bei Abbruch, leerem Namen oder weniger als
    /// drei Argumenten.</summary>
    class function AskName(const AArgumentsJson: string; ATitle, APrompt: TAtlasEditorTextId; out AName,
      AArguments: string): Boolean; static;
    /// <summary>AArgumentsJson (ein JSON-Array) mit AValue als letztem Element; AValue gehört danach dieser Routine.
    /// False, wenn AArgumentsJson kein Array ist.</summary>
    class function Appended(const AArgumentsJson: string; AValue: TJSONValue; out AResult: string): Boolean; static;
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
  System.Generics.Collections,
  Vcl.Dialogs,
  Atlas.Plugin.Lsp.Client,
  Atlas.Core.Results.Model,
  Atlas.UI.Results.View,
  Atlas.UI.Results.RenamePreview,
  Atlas.IDE.Editor.Rename,
  Atlas.Core.Editor.RenameReport,
  Atlas.IDE.Foundation.Navigation;

/// <summary>Liest Änderung und Warnungen aus AAnswer (darf nil oder kein Objekt sein), dann ARead.</summary>
function ReadReply(const AAnswer: TJSONValue; const ARead: TAtlasServerEditRead): TAtlasServerEditReply;
var
  mReply: TJSONObject;
  mItem: TJSONValue;
begin
  Result.Edit := TLspWorkspaceEdit.FromJson(nil);
  Result.Warnings := nil;
  if not (AAnswer is TJSONObject) then
  begin
    Exit;
  end;
  mReply := TJSONObject(AAnswer);
  Result.Edit := TLspWorkspaceEdit.FromJson(mReply.GetValue('edit'));
  if mReply.GetValue('warnings') is TJSONArray then
  begin
    for mItem in TJSONArray(mReply.GetValue('warnings')) do
    begin
      Result.Warnings := Result.Warnings + [mItem.Value];
    end;
  end;
  if Assigned(ARead) then
  begin
    ARead(mReply);
  end;
end;

{ TAtlasServerEditCommand }

class function TAtlasServerEditCommand.Create(const ACommand, AArguments: string; ATimeoutMs: Integer;
  AFailed: TAtlasEditorTextId): TAtlasServerEditCommand;
begin
  Result.Command := ACommand;
  Result.Arguments := AArguments;
  Result.TimeoutMs := ATimeoutMs;
  Result.Failed := AFailed;
end;

/// <summary>AValues mit AName an dritter Stelle.</summary>
function ReplaceName(const AValues: TJSONArray; const AName: string): string;
const
  // Ab hier folgen die übrigen Argumente
  cFirstRest = 3;
var
  mList: TJSONArray;
  mIndex: Integer;
begin
  mList := TJSONArray.Create;
  try
    mList.AddElement(AValues.Items[0].Clone as TJSONValue);
    mList.AddElement(AValues.Items[1].Clone as TJSONValue);
    mList.Add(AName);
    for mIndex := cFirstRest to AValues.Count - 1 do
    begin
      mList.AddElement(AValues.Items[mIndex].Clone as TJSONValue);
    end;
    Result := mList.ToJSON;
  finally
    mList.Free;
  end;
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
      AArguments := ReplaceName(TJSONArray(mArguments), AName);
    end;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasIdeServerEdit.Appended(const AArgumentsJson: string; AValue: TJSONValue; out AResult: string):
  Boolean;
var
  mArguments: TJSONValue;
begin
  AResult := '';
  mArguments := nil;
  try
    mArguments := TJSONObject.ParseJSONValue(AArgumentsJson);
    Result := mArguments is TJSONArray;
    if Result then
    begin
      TJSONArray(mArguments).AddElement(AValue);
      AValue := nil;
      AResult := mArguments.ToJSON;
    end;
  finally
    AValue.Free;
    mArguments.Free;
  end;
end;

class function TAtlasIdeServerEdit.Fetch(ASession: TLspSession; const ACommand: TAtlasServerEditCommand;
  const ARead: TAtlasServerEditRead; const AMessage: TProc<string>; out AReply: TAtlasServerEditReply): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AReply := Default(TAtlasServerEditReply);
  TAtlasIdeRename.SyncOpenBuffers(ASession);
  try
    mAnswer := ASession.RunCommand(ACommand.Command, ACommand.Arguments, ACommand.TimeoutMs);
    try
      AReply := ReadReply(mAnswer, ARead);
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      // Auch in der Benachrichtigungszentrale: Bei geschlossener Meldungsansicht passierte sonst sichtbar nichts
      // (#3433).
      TAtlasIdeRename.Report(TAtlasRenameOutcome.ServerFailed, 'Atlas',
        TAtlasEditorStrings.Fmt(ACommand.Failed, [E.Message]), AMessage);
    end;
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
  Result := TAtlasRenamePreview.Execute(ATitle, AHint, AApply, TAtlasResults.Group(mPreview), mOpen);
end;

class function TAtlasIdeServerEdit.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string; const AMessage: TProc<string>; out AOutcome: TAtlasWorkspaceEditResult): Boolean;
begin
  AOutcome := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
  Result := AOutcome.Error = '';
  if not Result then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.ApplyFailed, AAction,
      TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]), AMessage);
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
