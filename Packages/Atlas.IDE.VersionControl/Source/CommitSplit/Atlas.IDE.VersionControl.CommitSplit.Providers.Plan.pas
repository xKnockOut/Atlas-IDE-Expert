/// <summary>TAtlasCommitSplitPlan: Serverantwort lesen, Blöcke und Gruppen verschieben, Verteilung für git bzw. svn
/// (#2589).</summary>
/// <remarks>Reine Rechnung hinter IAtlasCommitSplitPlan; ohne Zustand.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Providers.Plan;

interface

uses
  System.JSON,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.IDE.VersionControl.CommitSplit.Contract;

type
  /// <summary>IAtlasCommitSplitPlan.</summary>
  TAtlasCommitSplitPlan = class(TInterfacedObject, IAtlasCommitSplitPlan)
  private
    /// <summary>Vorschlag aus dem Objekt AAnswer; Status Failed, wenn ein Index ins Leere zeigt.</summary>
    function Parsed(AAnswer: TJSONObject): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Arguments(const AUri: string; const AData: TAtlasCommitSplitData; ACheck: Boolean): string;
    /// <inheritdoc/>
    function Read(const AJson: string): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Merged(const AData, AAnswer: TAtlasCommitSplitData): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Moved(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
      AGroup: Integer): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Grouped(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
      const ATitle: string): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Worded(const AData: TAtlasCommitSplitData; AGroup: Integer;
      const AMessage: string): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function Shifted(const AData: TAtlasCommitSplitData; AGroup, ADelta: Integer): TAtlasCommitSplitData;
    /// <inheritdoc/>
    function ToPlan(const AData: TAtlasCommitSplitData): TAtlasVcsSplitPlan;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.VersionControl.Repository.Contract;

const
  /// <summary>Art der nicht aufgenommenen Blöcke und neuer Gruppen in der Anfrage; der Server kennt sie als gewöhnliche
  /// Änderung.</summary>
  cChange = 'change';

/// <summary>Steht die Gruppe AGroup von AData fest, weil sie der Index von Git ist?</summary>
function IsStaged(const AData: TAtlasCommitSplitData; AGroup: Integer): Boolean;
begin
  Result := (AGroup >= 0) and (AGroup <= High(AData.Groups)) and (AData.Groups[AGroup].Kind = cAtlasSplitStaged);
end;

/// <summary>Dateien aus AAnswer.</summary>
function FilesOf(AAnswer: TJSONObject): TArray<TAtlasSplitFile>;
var
  mEntry: TJSONObject;
  mFile: TAtlasSplitFile;
begin
  Result := nil;
  for mEntry in TJsonRead.Objects(AAnswer, 'files') do
  begin
    mFile.Path := TJsonRead.Text(mEntry, 'path');
    mFile.OldPath := TJsonRead.Text(mEntry, 'old');
    mFile.Staged := TJsonRead.Flag(mEntry, 'staged');
    mFile.Whole := TJsonRead.Flag(mEntry, 'whole');
    mFile.Stamp := TJsonRead.Text(mEntry, 'stamp');
    Result := Result + [mFile];
  end;
end;

/// <summary>Blöcke aus AAnswer.</summary>
function BlocksOf(AAnswer: TJSONObject): TArray<TAtlasSplitBlock>;
var
  mEntry: TJSONObject;
  mBlock: TAtlasSplitBlock;
begin
  Result := nil;
  for mEntry in TJsonRead.Objects(AAnswer, 'blocks') do
  begin
    mBlock.FileIndex := TJsonRead.Int(mEntry, 'file');
    mBlock.OldStart := TJsonRead.Int(mEntry, 'oldStart');
    mBlock.OldCount := TJsonRead.Int(mEntry, 'oldCount');
    mBlock.NewStart := TJsonRead.Int(mEntry, 'newStart');
    mBlock.NewCount := TJsonRead.Int(mEntry, 'newCount');
    mBlock.Symbol := TJsonRead.Text(mEntry, 'symbol');
    mBlock.Text := TJsonRead.Text(mEntry, 'text');
    Result := Result + [mBlock];
  end;
end;

/// <summary>Bezeichner aus anderen Gruppen, aus der Gruppe AEntry der Antwort.</summary>
function NeedsOf(AEntry: TJSONObject): TArray<TAtlasSplitNeed>;
var
  mEntry: TJSONObject;
  mNeed: TAtlasSplitNeed;
begin
  Result := nil;
  for mEntry in TJsonRead.Objects(AEntry, 'needs') do
  begin
    mNeed.Group := TJsonRead.Int(mEntry, 'group');
    mNeed.Name := TJsonRead.Text(mEntry, 'name');
    Result := Result + [mNeed];
  end;
end;

/// <summary>Gruppen aus AAnswer.</summary>
function GroupsOf(AAnswer: TJSONObject): TArray<TAtlasSplitGroup>;
var
  mEntry: TJSONObject;
  mGroup: TAtlasSplitGroup;
begin
  Result := nil;
  for mEntry in TJsonRead.Objects(AAnswer, 'groups') do
  begin
    mGroup.Kind := TJsonRead.Text(mEntry, 'kind');
    mGroup.Title := TJsonRead.Text(mEntry, 'title');
    mGroup.Reason := TJsonRead.Text(mEntry, 'reason');
    mGroup.Message := TJsonRead.Text(mEntry, 'message');
    mGroup.OwnMessage := False;
    mGroup.Blocks := TJsonRead.Ints(mEntry, 'blocks');
    mGroup.Needs := NeedsOf(mEntry);
    Result := Result + [mGroup];
  end;
end;

/// <summary>Zeigen alle Blöcke auf eine Datei und alle Gruppen auf Blöcke von AData?</summary>
function IndexesFit(const AData: TAtlasCommitSplitData): Boolean;
var
  mBlock: TAtlasSplitBlock;
  mGroup: TAtlasSplitGroup;
  mIndex: Integer;
begin
  Result := True;
  for mBlock in AData.Blocks do
  begin
    Result := Result and (mBlock.FileIndex >= 0) and (mBlock.FileIndex <= High(AData.Files));
  end;
  for mGroup in AData.Groups do
  begin
    for mIndex in mGroup.Blocks do
    begin
      Result := Result and (mIndex >= 0) and (mIndex <= High(AData.Blocks));
    end;
  end;
end;

/// <summary>Je Block von AData die Gruppe, sonst cAtlasSplitSkipped.</summary>
function HomesOf(const AData: TAtlasCommitSplitData): TArray<Integer>;
var
  mBlock, mGroup: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AData.Blocks));
  for mBlock := 0 to High(Result) do
  begin
    Result[mBlock] := cAtlasSplitSkipped;
  end;
  for mGroup := 0 to High(AData.Groups) do
  begin
    for mBlock in AData.Groups[mGroup].Blocks do
    begin
      Result[mBlock] := mGroup;
    end;
  end;
end;

/// <summary>Verteilt die Blöcke von AData nach AHomes neu; leere Gruppen fallen weg, Nachrichten und Abhängigkeiten
/// gelten danach nicht mehr.</summary>
procedure Settle(var AData: TAtlasCommitSplitData; const AHomes: TArray<Integer>);
var
  mBlocks: TArray<TArray<Integer>>;
  mGroups: TArray<TAtlasSplitGroup>;
  mBlock, mGroup: Integer;
begin
  mBlocks := nil;
  SetLength(mBlocks, Length(AData.Groups));
  AData.Skipped := nil;
  for mBlock := 0 to High(AHomes) do
  begin
    if AHomes[mBlock] = cAtlasSplitSkipped then
    begin
      AData.Skipped := AData.Skipped + [mBlock];
    end
    else
    begin
      mBlocks[AHomes[mBlock]] := mBlocks[AHomes[mBlock]] + [mBlock];
    end;
  end;
  mGroups := nil;
  for mGroup := 0 to High(AData.Groups) do
  begin
    if mBlocks[mGroup] <> nil then
    begin
      mGroups := mGroups + [AData.Groups[mGroup]];
      mGroups[High(mGroups)].Blocks := mBlocks[mGroup];
      mGroups[High(mGroups)].Needs := nil;
    end;
  end;
  AData.Groups := mGroups;
  AData.Dirty := True;
end;

/// <summary>Setzt in AHomes jeden Block von AData auf die erste Gruppe, in der seine Datei steht. False, wenn jede
/// Datei schon in einer Gruppe beisammen ist.</summary>
function JoinFiles(const AData: TAtlasCommitSplitData; var AHomes: TArray<Integer>): Boolean;
var
  mFirst: TArray<Integer>;
  mBlock, mFile: Integer;
begin
  Result := False;
  mFirst := nil;
  SetLength(mFirst, Length(AData.Files));
  for mFile := 0 to High(mFirst) do
  begin
    mFirst[mFile] := High(Integer);
  end;
  for mBlock := 0 to High(AHomes) do
  begin
    mFile := AData.Blocks[mBlock].FileIndex;
    if (AHomes[mBlock] <> cAtlasSplitSkipped) and (AHomes[mBlock] < mFirst[mFile]) then
    begin
      mFirst[mFile] := AHomes[mBlock];
    end;
  end;
  for mBlock := 0 to High(AHomes) do
  begin
    mFile := AData.Blocks[mBlock].FileIndex;
    if (mFirst[mFile] < High(Integer)) and (AHomes[mBlock] <> mFirst[mFile]) then
    begin
      AHomes[mBlock] := mFirst[mFile];
      Result := True;
    end;
  end;
end;

/// <summary>Setzt in AHomes die Blöcke ABlocks von AData auf AGroup, unter SVN alle Blöcke ihrer Dateien; Blöcke im
/// Index bleiben. False, wenn sich nichts ändert.</summary>
function Rehome(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>; AGroup: Integer;
  var AHomes: TArray<Integer>): Boolean;
var
  mWanted, mFiles: THashSet<Integer>;
  mBlock: Integer;
begin
  Result := False;
  mFiles := THashSet<Integer>.Create;
  mWanted := THashSet<Integer>.Create;
  try
    for mBlock in ABlocks do
    begin
      mWanted.Add(mBlock);
      if AData.Kind = TAtlasVcsKind.Svn then
      begin
        mFiles.Add(AData.Blocks[mBlock].FileIndex);
      end;
    end;
    for mBlock := 0 to High(AHomes) do
    begin
      if (mWanted.Contains(mBlock) or mFiles.Contains(AData.Blocks[mBlock].FileIndex)) and
        (AHomes[mBlock] <> AGroup) and not IsStaged(AData, AHomes[mBlock]) then
      begin
        AHomes[mBlock] := AGroup;
        Result := True;
      end;
    end;
  finally
    mWanted.Free;
    mFiles.Free;
  end;
end;

/// <summary>Erste Zeile von AText und in ARest alles danach samt Zeilentrenner.</summary>
function SplitFirstLine(const AText: string; out ARest: string): string;
var
  mAt: Integer;
begin
  mAt := AText.IndexOf(#10);
  if mAt < 0 then
  begin
    mAt := AText.Length;
  end;
  Result := AText.Substring(0, mAt);
  ARest := AText.Substring(mAt);
end;

/// <summary>Nachricht AMessage des Servers; ist die erste Zeile von AShown leer, mit leerer erster Zeile: Der Benutzer
/// hat den Titel gelöscht und schreibt gerade einen neuen.</summary>
function WithTitleOf(const AShown, AMessage: string): string;
var
  mRest: string;
begin
  Result := AMessage;
  if Trim(SplitFirstLine(AShown, mRest)) = '' then
  begin
    SplitFirstLine(AMessage, mRest);
    Result := mRest;
  end;
end;

/// <summary>Gruppe als Teil der Anfrage.</summary>
function GroupJson(const AKind, ATitle, AReason: string; const ABlocks: TArray<Integer>): TJSONObject;
var
  mBlocks: TJSONArray;
  mBlock: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', AKind);
  TJsonBuild.AddText(Result, 'title', ATitle);
  TJsonBuild.AddText(Result, 'reason', AReason);
  mBlocks := TJSONArray.Create;
  Result.AddPair('blocks', mBlocks);
  for mBlock in ABlocks do
  begin
    mBlocks.Add(mBlock);
  end;
end;

{ TAtlasCommitSplitPlan }

function TAtlasCommitSplitPlan.Arguments(const AUri: string; const AData: TAtlasCommitSplitData;
  ACheck: Boolean): string;
var
  mObject: TJSONObject;
  mGroups: TJSONArray;
  mGroup: TAtlasSplitGroup;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('uri', AUri);
  if AData.Stamp <> '' then
  begin
    mObject.AddPair('stamp', AData.Stamp);
    TJsonBuild.AddFlag(mObject, 'check', ACheck);
    mGroups := TJSONArray.Create;
    mObject.AddPair('groups', mGroups);
    for mGroup in AData.Groups do
    begin
      mGroups.AddElement(GroupJson(mGroup.Kind, mGroup.Title, mGroup.Reason, mGroup.Blocks));
    end;
    if AData.Skipped <> nil then
    begin
      mGroups.AddElement(GroupJson(cChange, '', '', AData.Skipped));
    end;
  end;
  Result := '[' + TJsonBuild.TextAndFree(mObject) + ']';
end;

function TAtlasCommitSplitPlan.Parsed(AAnswer: TJSONObject): TAtlasCommitSplitData;
var
  mHomes: TArray<Integer>;
begin
  Result := Default(TAtlasCommitSplitData);
  if not TJsonRead.Flag(AAnswer, 'vcs') then
  begin
    Result.Status := TAtlasCommitSplitStatus.NoVcs;
    Result.Reason := TJsonRead.Text(AAnswer, 'message');
    Exit;
  end;
  Result.Kind := TAtlasVcsKind.Git;
  if TJsonRead.Text(AAnswer, 'kind') = 'svn' then
  begin
    Result.Kind := TAtlasVcsKind.Svn;
  end;
  Result.Root := TJsonRead.Text(AAnswer, 'root');
  Result.Stamp := TJsonRead.Text(AAnswer, 'stamp');
  Result.StagedStamp := TJsonRead.Text(AAnswer, 'stagedStamp');
  Result.Stale := TJsonRead.Flag(AAnswer, 'stale');
  Result.Files := FilesOf(AAnswer);
  Result.Blocks := BlocksOf(AAnswer);
  Result.Groups := GroupsOf(AAnswer);
  Result.Status := TAtlasCommitSplitStatus.Ready;
  // Die Antwort auf eine geänderte Aufteilung nennt Dateien und Blöcke nicht noch einmal.
  if TJsonRead.Value(AAnswer, 'blocks') = nil then
  begin
    Exit;
  end;
  if not IndexesFit(Result) then
  begin
    Result.Status := TAtlasCommitSplitStatus.Failed;
  end
  else if Result.Kind = TAtlasVcsKind.Svn then
  begin
    mHomes := HomesOf(Result);
    if JoinFiles(Result, mHomes) then
    begin
      Settle(Result, mHomes);
    end;
  end;
end;

function TAtlasCommitSplitPlan.Read(const AJson: string): TAtlasCommitSplitData;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAtlasCommitSplitData);
  Result.Status := TAtlasCommitSplitStatus.Failed;
  mAnswer := TJsonRead.ParseObject(AJson);
  if mAnswer = nil then
  begin
    Exit;
  end;
  try
    Result := Parsed(mAnswer);
  finally
    mAnswer.Free;
  end;
end;

function TAtlasCommitSplitPlan.Merged(const AData, AAnswer: TAtlasCommitSplitData): TAtlasCommitSplitData;
var
  mGroup, mNeed: Integer;
begin
  Result := AData;
  if AAnswer.Status <> TAtlasCommitSplitStatus.Ready then
  begin
    Exit;
  end;
  if AAnswer.Stale then
  begin
    Exit(AAnswer);
  end;
  if Length(AAnswer.Groups) <> Length(AData.Groups) + Ord(AData.Skipped <> nil) then
  begin
    Exit;
  end;
  Result.Groups := Copy(AData.Groups);
  for mGroup := 0 to High(Result.Groups) do
  begin
    if not Result.Groups[mGroup].OwnMessage then
    begin
      Result.Groups[mGroup].Message := WithTitleOf(Result.Groups[mGroup].Message, AAnswer.Groups[mGroup].Message);
    end;
    Result.Groups[mGroup].Needs := Copy(AAnswer.Groups[mGroup].Needs);
    for mNeed := 0 to High(Result.Groups[mGroup].Needs) do
    begin
      if Result.Groups[mGroup].Needs[mNeed].Group > High(Result.Groups) then
      begin
        Result.Groups[mGroup].Needs[mNeed].Group := cAtlasSplitSkipped;
      end;
    end;
  end;
  Result.Dirty := False;
end;

function TAtlasCommitSplitPlan.Moved(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
  AGroup: Integer): TAtlasCommitSplitData;
var
  mHomes: TArray<Integer>;
begin
  Result := AData;
  mHomes := HomesOf(AData);
  if (AGroup <= High(AData.Groups)) and not IsStaged(AData, AGroup) and Rehome(AData, ABlocks, AGroup, mHomes) then
  begin
    Settle(Result, mHomes);
  end;
end;

function TAtlasCommitSplitPlan.Grouped(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
  const ATitle: string): TAtlasCommitSplitData;
var
  mGroup: TAtlasSplitGroup;
  mHomes: TArray<Integer>;
begin
  Result := AData;
  mHomes := HomesOf(AData);
  if Rehome(AData, ABlocks, Length(AData.Groups), mHomes) then
  begin
    mGroup := Default(TAtlasSplitGroup);
    mGroup.Kind := cChange;
    mGroup.Title := ATitle;
    mGroup.Message := ATitle;
    Result.Groups := AData.Groups + [mGroup];
    Settle(Result, mHomes);
  end;
end;

function TAtlasCommitSplitPlan.Worded(const AData: TAtlasCommitSplitData; AGroup: Integer;
  const AMessage: string): TAtlasCommitSplitData;
var
  mText, mTitle, mRest, mOldRest: string;
begin
  Result := AData;
  mText := TTextLines.NormalizeLineBreaks(AMessage, #10).TrimRight;
  mTitle := Trim(SplitFirstLine(mText, mRest));
  SplitFirstLine(AData.Groups[AGroup].Message.TrimRight, mOldRest);
  Result.Groups := Copy(AData.Groups);
  Result.Groups[AGroup].Message := mText;
  Result.Groups[AGroup].OwnMessage := AData.Groups[AGroup].OwnMessage or (mRest <> mOldRest);
  if mTitle <> '' then
  begin
    Result.Groups[AGroup].Title := mTitle;
  end;
end;

function TAtlasCommitSplitPlan.Shifted(const AData: TAtlasCommitSplitData; AGroup,
  ADelta: Integer): TAtlasCommitSplitData;
var
  mTarget, mGroup: Integer;
begin
  Result := AData;
  mTarget := AGroup + ADelta;
  if (mTarget < 0) or (mTarget > High(AData.Groups)) or IsStaged(AData, AGroup) or IsStaged(AData, mTarget) then
  begin
    Exit;
  end;
  Result.Groups := Copy(AData.Groups);
  Result.Groups[AGroup] := AData.Groups[mTarget];
  Result.Groups[mTarget] := AData.Groups[AGroup];
  // Die Nummern in den Abhängigkeiten passen nicht mehr.
  for mGroup := 0 to High(Result.Groups) do
  begin
    Result.Groups[mGroup].Needs := nil;
  end;
  Result.Dirty := True;
end;

function TAtlasCommitSplitPlan.ToPlan(const AData: TAtlasCommitSplitData): TAtlasVcsSplitPlan;
var
  mFiles: TArray<TAtlasVcsSplitFile>;
  mTaken: TArray<Boolean>;
  mHomes: TArray<Integer>;
  mBlock: TAtlasVcsSplitBlock;
  mIndex, mFile: Integer;
  mGroup: TAtlasSplitGroup;
  mRest: string;
begin
  Result := Default(TAtlasVcsSplitPlan);
  Result.StagedFirst := IsStaged(AData, 0);
  Result.StagedStamp := AData.StagedStamp;
  for mGroup in AData.Groups do
  begin
    Result.Messages := Result.Messages + [mGroup.Message];
    // Ohne erste Zeile nähme git die Liste darunter als Titel.
    if Trim(SplitFirstLine(mGroup.Message, mRest)) = '' then
    begin
      Result.Messages[High(Result.Messages)] := mGroup.Title + mRest.TrimRight;
    end;
  end;
  mFiles := nil;
  mTaken := nil;
  SetLength(mFiles, Length(AData.Files));
  SetLength(mTaken, Length(AData.Files));
  mHomes := HomesOf(AData);
  for mIndex := 0 to High(AData.Blocks) do
  begin
    mFile := AData.Blocks[mIndex].FileIndex;
    mBlock.OldStart := AData.Blocks[mIndex].OldStart;
    mBlock.OldCount := AData.Blocks[mIndex].OldCount;
    mBlock.NewStart := AData.Blocks[mIndex].NewStart;
    mBlock.NewCount := AData.Blocks[mIndex].NewCount;
    mBlock.Commit := mHomes[mIndex];
    mFiles[mFile].Blocks := mFiles[mFile].Blocks + [mBlock];
    mTaken[mFile] := mTaken[mFile] or (mHomes[mIndex] <> cAtlasSplitSkipped);
  end;
  for mFile := 0 to High(mFiles) do
  begin
    if mTaken[mFile] and not AData.Files[mFile].Staged then
    begin
      mFiles[mFile].Path := AData.Files[mFile].Path;
      mFiles[mFile].OldPath := AData.Files[mFile].OldPath;
      mFiles[mFile].Stamp := AData.Files[mFile].Stamp;
      Result.Files := Result.Files + [mFiles[mFile]];
    end;
  end;
end;

end.
