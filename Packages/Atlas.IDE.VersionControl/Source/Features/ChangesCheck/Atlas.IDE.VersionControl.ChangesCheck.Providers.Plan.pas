/// <summary>TAtlasChangesCheckPlan: Anfragen einer Prüfung der Änderungen, Zählung und die Frage, ob ihr Ergebnis noch
/// gilt (#2585).</summary>
/// <remarks>Reine Rechnung hinter IAtlasChangesCheckPlan; ohne Zustand, von jedem Thread. Nur Stamp und WrittenSince
/// lesen Größe und Schreibzeit von der Platte.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Providers.Plan;

interface

uses
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>IAtlasChangesCheckPlan.</summary>
  TAtlasChangesCheckPlan = class(TInterfacedObject, IAtlasChangesCheckPlan)
  private
    /// <inheritdoc/>
    function Command: string;
    /// <inheritdoc/>
    function Arguments(const ARequest: TAtlasChangesCheckRequest): string;
    /// <inheritdoc/>
    function Read(const AJson: string): TAtlasChangesCheckAnswer;
    /// <inheritdoc/>
    function FollowUp(const ARequest: TAtlasChangesCheckRequest; const AAnswer: TAtlasChangesCheckAnswer):
      TAtlasChangesCheckRequest;
    /// <inheritdoc/>
    function Joined(const AResult: TAtlasChangesCheckResult; const AAnswer: TAtlasChangesCheckAnswer):
      TAtlasChangesCheckResult;
    /// <inheritdoc/>
    function StatusOf(const AResult: TAtlasChangesCheckResult): TAtlasChangesCheckStatus;
    /// <inheritdoc/>
    function Unsent(const AModified, ASynced: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function Covers(const AResult: TAtlasChangesCheckResult; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Stamp(const AResult: TAtlasChangesCheckResult): string;
    /// <inheritdoc/>
    function WrittenSince(const AFileName: string; const AUtc: TDateTime): Boolean;
    /// <inheritdoc/>
    function AnyWrittenSince(const AResult: TAtlasChangesCheckResult; const AUtc: TDateTime): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.IDE.VersionControl.ChangesCheck.Internals.Protocol;

/// <summary>Größe und Schreibzeit von AFileName; „-“ ohne die Datei.</summary>
function FileStamp(const AFileName: string): string;
var
  mFound: TSearchRec;
begin
  Result := '-';
  if FindFirst(AFileName, faAnyFile, mFound) = 0 then
  begin
    try
      Result := Format('%d:%s', [mFound.Size, FormatDateTime('yyyymmddhhnnsszzz', mFound.TimeStamp)]);
    finally
      System.SysUtils.FindClose(mFound);
    end;
  end;
end;

/// <summary>Liest der Server den Text von AFileName? Projektdateien (.dproj) und anderes liest er nur von der Platte.
/// </summary>
function NeedsText(const AFileName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := ExtractFileExt(AFileName);
  Result := TAtlasSourceFiles.IsPascal(AFileName) or SameText(mExtension, '.dfm') or SameText(mExtension, '.fmx');
end;

/// <summary>Steht AFileName in AFiles?</summary>
function InList(const AFileName: string; const AFiles: TArray<string>): Boolean;
var
  mFileName: string;
begin
  Result := False;
  for mFileName in AFiles do
  begin
    Result := Result or TPathKeys.Same(mFileName, AFileName);
  end;
end;

{ TAtlasChangesCheckPlan }

function TAtlasChangesCheckPlan.Command: string;
begin
  Result := TAtlasChangesCheckProtocol.cCommand;
end;

function TAtlasChangesCheckPlan.Arguments(const ARequest: TAtlasChangesCheckRequest): string;
begin
  Result := TAtlasChangesCheckProtocol.Arguments(ARequest);
end;

function TAtlasChangesCheckPlan.Read(const AJson: string): TAtlasChangesCheckAnswer;
begin
  Result := TAtlasChangesCheckProtocol.Read(AJson);
end;

function TAtlasChangesCheckPlan.FollowUp(const ARequest: TAtlasChangesCheckRequest;
  const AAnswer: TAtlasChangesCheckAnswer): TAtlasChangesCheckRequest;
begin
  Result := ARequest;
  Result.From := AAnswer.Next;
  Result.Run := AAnswer.Run;
  Result.Texts := nil;
end;

function TAtlasChangesCheckPlan.Joined(const AResult: TAtlasChangesCheckResult;
  const AAnswer: TAtlasChangesCheckAnswer): TAtlasChangesCheckResult;
begin
  Result := AResult;
  Result.Root := AAnswer.Root;
  Result.Total := AAnswer.Total;
  Result.Widened := AAnswer.Widened;
  Result.Files := AResult.Files + AAnswer.Files;
end;

function TAtlasChangesCheckPlan.StatusOf(const AResult: TAtlasChangesCheckResult): TAtlasChangesCheckStatus;
var
  mFile: TAtlasChangesCheckFile;
  mFinding: TAtlasChangesCheckFinding;
begin
  Result := Default(TAtlasChangesCheckStatus);
  Result.Position := Length(AResult.Files);
  Result.Total := AResult.Total;
  for mFile in AResult.Files do
  begin
    if mFile.Checked then
    begin
      Result.State := TAtlasChangesCheckState.Clean;
    end;
    for mFinding in mFile.Findings do
    begin
      Inc(Result.Findings);
      Result.HasErrors := Result.HasErrors or (mFinding.Severity = TAtlasChangesCheckSeverity.Error);
    end;
  end;
  if Result.Findings > 0 then
  begin
    Result.State := TAtlasChangesCheckState.Findings;
  end;
end;

function TAtlasChangesCheckPlan.Unsent(const AModified, ASynced: TArray<string>): TArray<string>;
var
  mFileName: string;
begin
  Result := nil;
  for mFileName in AModified do
  begin
    if NeedsText(mFileName) and not InList(mFileName, ASynced) then
    begin
      Result := Result + [mFileName];
    end;
  end;
end;

function TAtlasChangesCheckPlan.Covers(const AResult: TAtlasChangesCheckResult; const AFileName: string): Boolean;
begin
  Result := SummaryInFolder(AFileName, AResult.Root);
end;

function TAtlasChangesCheckPlan.Stamp(const AResult: TAtlasChangesCheckResult): string;
var
  mStamps: TArray<string>;
  mIndex: Integer;
begin
  mStamps := nil;
  SetLength(mStamps, Length(AResult.Files));
  for mIndex := 0 to High(mStamps) do
  begin
    mStamps[mIndex] := FileStamp(AResult.Files[mIndex].FileName);
  end;
  Result := string.Join('|', mStamps);
end;

function TAtlasChangesCheckPlan.WrittenSince(const AFileName: string; const AUtc: TDateTime): Boolean;
var
  mWritten: TDateTime;
begin
  Result := TTextFiles.LastWriteUtc(AFileName, mWritten) and (CompareDateTime(mWritten, AUtc) > 0);
end;

function TAtlasChangesCheckPlan.AnyWrittenSince(const AResult: TAtlasChangesCheckResult;
  const AUtc: TDateTime): Boolean;
var
  mFile: TAtlasChangesCheckFile;
begin
  Result := False;
  for mFile in AResult.Files do
  begin
    Result := Result or WrittenSince(mFile.FileName, AUtc);
  end;
end;

end.
