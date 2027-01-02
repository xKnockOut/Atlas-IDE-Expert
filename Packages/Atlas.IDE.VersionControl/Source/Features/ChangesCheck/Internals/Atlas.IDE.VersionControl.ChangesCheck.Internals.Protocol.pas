/// <summary>JSON von atlas.server.checkChanges (#2585): Argumente bauen, Antwort lesen.</summary>
/// <remarks>Ohne VCL, Open Tools API und Zustand. Was die Felder bedeuten, steht im Vertrag des Features; die Form gibt
/// der Server vor (Lsp.Adapters.ChangesCheck).</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Internals.Protocol;

interface

uses
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>Anfrage und Antwort als JSON.</summary>
  TAtlasChangesCheckProtocol = class
  public const
    /// <summary>Befehl des Servers.</summary>
    cCommand = 'atlas.server.checkChanges';
    /// <summary>Zeitgrenze einer Scheibe in ms; mindestens eine Datei prüft der Server immer.</summary>
    cBudgetMs = 2500;
  public
    /// <summary>Argumente zu ARequest: JSON-Array mit einem Objekt.</summary>
    class function Arguments(const ARequest: TAtlasChangesCheckRequest): string; static;
    /// <summary>Antwort aus AJson; Failed ohne lesbares Objekt.</summary>
    class function Read(const AJson: string): TAtlasChangesCheckAnswer; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

const
  /// <summary>Namen in der Antwort des Servers; None steht nicht darin.</summary>
  cErrorNames: array[TAtlasChangesCheckError] of string = ('', 'noWorkingCopy', 'toolMissing', 'indexLoading',
    'failed', 'expired');
  cSeverityNames: array[TAtlasChangesCheckSeverity] of string = ('error', 'warning', 'info', 'hint');
  cKindNames: array[TAtlasChangesCheckKind] of string = ('modified', 'added', 'renamed', 'deleted');

/// <summary>Fehler zu AName; Failed bei einem unbekannten.</summary>
function ErrorOf(const AName: string): TAtlasChangesCheckError;
var
  mError: TAtlasChangesCheckError;
begin
  Result := TAtlasChangesCheckError.Failed;
  for mError := Low(TAtlasChangesCheckError) to High(TAtlasChangesCheckError) do
  begin
    if SameText(cErrorNames[mError], AName) then
    begin
      Result := mError;
    end;
  end;
end;

/// <summary>Schwere zu AName; Warning bei einer unbekannten.</summary>
function SeverityOf(const AName: string): TAtlasChangesCheckSeverity;
var
  mSeverity: TAtlasChangesCheckSeverity;
begin
  Result := TAtlasChangesCheckSeverity.Warning;
  for mSeverity := Low(TAtlasChangesCheckSeverity) to High(TAtlasChangesCheckSeverity) do
  begin
    if SameText(cSeverityNames[mSeverity], AName) then
    begin
      Result := mSeverity;
    end;
  end;
end;

/// <summary>Art der Änderung zu AName; Modified bei einer unbekannten.</summary>
function KindOf(const AName: string): TAtlasChangesCheckKind;
var
  mKind: TAtlasChangesCheckKind;
begin
  Result := TAtlasChangesCheckKind.Modified;
  for mKind := Low(TAtlasChangesCheckKind) to High(TAtlasChangesCheckKind) do
  begin
    if SameText(cKindNames[mKind], AName) then
    begin
      Result := mKind;
    end;
  end;
end;

/// <summary>Befunde der Datei AFile.</summary>
function FindingsOf(AFile: TJSONObject): TArray<TAtlasChangesCheckFinding>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AFile, 'findings');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].Rule := TJsonRead.Text(mItems[mIndex], 'rule');
    Result[mIndex].Severity := SeverityOf(TJsonRead.Text(mItems[mIndex], 'severity'));
    Result[mIndex].Line := TJsonRead.Int(mItems[mIndex], 'line');
    Result[mIndex].Message := TJsonRead.Text(mItems[mIndex], 'message');
  end;
end;

/// <summary>Dateien der Scheibe AAnswer.</summary>
function FilesOf(AAnswer: TJSONObject): TArray<TAtlasChangesCheckFile>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AAnswer, 'files');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := TJsonRead.Text(mItems[mIndex], 'file');
    Result[mIndex].Kind := KindOf(TJsonRead.Text(mItems[mIndex], 'kind'));
    Result[mIndex].Checked := TJsonRead.Flag(mItems[mIndex], 'checked');
    Result[mIndex].Findings := FindingsOf(mItems[mIndex]);
  end;
end;

/// <summary>ATexts als JSON-Array; gehört dem Aufrufer.</summary>
function TextsJson(const ATexts: TArray<TAtlasChangesCheckText>): TJSONArray;
var
  mText: TAtlasChangesCheckText;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mText in ATexts do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('file', mText.FileName);
    mItem.AddPair('text', mText.Text);
    Result.AddElement(mItem);
  end;
end;

{ TAtlasChangesCheckProtocol }

class function TAtlasChangesCheckProtocol.Arguments(const ARequest: TAtlasChangesCheckRequest): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('folder', ARequest.Folder);
  TJsonBuild.AddFlag(mObject, 'changedLines', ARequest.ChangedLines);
  mObject.AddPair('from', TJSONNumber.Create(ARequest.From));
  mObject.AddPair('budgetMs', TJSONNumber.Create(cBudgetMs));
  TJsonBuild.AddText(mObject, 'run', ARequest.Run);
  TJsonBuild.AddFlag(mObject, 'release', ARequest.Release);
  if (ARequest.From = 0) and (ARequest.Texts <> nil) then
  begin
    mObject.AddPair('texts', TextsJson(ARequest.Texts));
  end;
  Result := '[' + TJsonBuild.TextAndFree(mObject) + ']';
end;

class function TAtlasChangesCheckProtocol.Read(const AJson: string): TAtlasChangesCheckAnswer;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAtlasChangesCheckAnswer);
  Result.Error := TAtlasChangesCheckError.Failed;
  mAnswer := TJsonRead.ParseObject(AJson);
  if mAnswer = nil then
  begin
    Exit;
  end;
  try
    Result.Error := ErrorOf(TJsonRead.Text(mAnswer, 'error'));
    Result.Reason := TJsonRead.Text(mAnswer, 'message');
    Result.Run := TJsonRead.Text(mAnswer, 'run');
    Result.Root := TJsonRead.Text(mAnswer, 'root');
    Result.Total := TJsonRead.Int(mAnswer, 'total');
    Result.Next := TJsonRead.Int(mAnswer, 'next');
    Result.Done := TJsonRead.Flag(mAnswer, 'done');
    Result.Widened := TJsonRead.Strings(mAnswer, 'widened');
    Result.Files := FilesOf(mAnswer);
  finally
    mAnswer.Free;
  end;
end;

end.
