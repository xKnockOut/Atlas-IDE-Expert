/// <summary>Gemeinsamer Teil der Code-Aktionen, die ein WorkspaceEdit vom Server holen: Befehl ausführen und Antwort
/// lesen.</summary>
/// <remarks>
/// Gemeinsamer Teil der Code-Aktionen, die ein WorkspaceEdit vom Server holen (#2929): Server-Befehl ausführen und
/// {"edit", "warnings", …} lesen, Argumente (JSON-Array) ergänzen. Ohne IDE und ohne Texte; die offenen Puffer
/// schickt der Aufrufer vorher, Meldungen formuliert er selbst.
/// </remarks>
unit Atlas.Plugin.Lsp.ServerEdits;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session;

type
  /// <summary>Was alle Antworten tragen: die Änderung und die Warnungen.</summary>
  TAtlasServerEditReply = record
    Edit: TLspWorkspaceEdit;
    Warnings: TArray<string>;
  end;

  /// <summary>Server-Befehl mit seinen Argumenten (JSON-Array) und der Wartezeit.</summary>
  TAtlasServerCommand = record
    Command: string;
    Arguments: string;
    TimeoutMs: Integer;
    /// <summary>Befehl ACommand mit den Argumenten AArguments (JSON-Array) und der Wartezeit ATimeoutMs.</summary>
    class function Create(const ACommand, AArguments: string; ATimeoutMs: Integer): TAtlasServerCommand; static;
  end;

  /// <summary>Liest weitere Werte aus der Antwort des Servers, solange sie lebt.</summary>
  TAtlasServerEditRead = reference to procedure(const AReply: TJSONObject);

  TAtlasServerEdits = class
  public
    /// <summary>Änderung und Warnungen aus AAnswer (darf nil oder kein Objekt sein), dann ARead (darf nil sein).
    /// </summary>
    class function ReadReply(const AAnswer: TJSONValue; const ARead: TAtlasServerEditRead): TAtlasServerEditReply;
      static;
    /// <summary>AValues (mindestens zwei Elemente) mit AName an dritter Stelle; ein drittes Element ersetzt AName.
    /// </summary>
    class function WithName(const AValues: TJSONArray; const AName: string): string; static;
    /// <summary>AArgumentsJson (ein JSON-Array) mit AValue als letztem Element; AValue gehört danach dieser Routine.
    /// False, wenn AArgumentsJson kein Array ist.</summary>
    class function Appended(const AArgumentsJson: string; AValue: TJSONValue; out AResult: string): Boolean; static;
    /// <summary>Führt ACommand aus und liest die Antwort (ARead darf nil sein). False, wenn der Server scheitert:
    /// Dann steht dessen Fehler in AError.</summary>
    class function Fetch(ASession: TLspSession; const ACommand: TAtlasServerCommand; const ARead: TAtlasServerEditRead;
      out AReply: TAtlasServerEditReply; out AError: string): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Client;

{ TAtlasServerCommand }

class function TAtlasServerCommand.Create(const ACommand, AArguments: string; ATimeoutMs: Integer):
  TAtlasServerCommand;
begin
  Result.Command := ACommand;
  Result.Arguments := AArguments;
  Result.TimeoutMs := ATimeoutMs;
end;

{ TAtlasServerEdits }

class function TAtlasServerEdits.ReadReply(const AAnswer: TJSONValue;
  const ARead: TAtlasServerEditRead): TAtlasServerEditReply;
var
  mReply: TJSONObject;
  mItem: TJSONValue;
begin
  Result.Edit := TLspWorkspaceEditReader.FromJson(nil);
  Result.Warnings := nil;
  if not (AAnswer is TJSONObject) then
  begin
    Exit;
  end;
  mReply := TJSONObject(AAnswer);
  Result.Edit := TLspWorkspaceEditReader.FromJson(mReply.GetValue('edit'));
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

class function TAtlasServerEdits.WithName(const AValues: TJSONArray; const AName: string): string;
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

class function TAtlasServerEdits.Appended(const AArgumentsJson: string; AValue: TJSONValue;
  out AResult: string): Boolean;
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

class function TAtlasServerEdits.Fetch(ASession: TLspSession; const ACommand: TAtlasServerCommand;
  const ARead: TAtlasServerEditRead; out AReply: TAtlasServerEditReply; out AError: string): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AReply := Default(TAtlasServerEditReply);
  AError := '';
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
      AError := E.Message;
    end;
  end;
end;

end.
