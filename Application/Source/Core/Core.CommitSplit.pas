/// <summary>Vorschlag, die lokalen Änderungen in sinnvolle Commits aufzuteilen (#2589): Blöcke in Gruppen mit
/// Begründung und Nachricht, ohne etwas zu committen.</summary>
/// <remarks>
/// Host-Rolle Core: Gruppierung für das Aufteilen in Commits (#2589), ohne Dateizugriff, Git und Bau. Die Blöcke und
/// ihre Kopplung kommen aus Core.BreakingChange.Blocks (#4003), die Nachricht je Gruppe aus
/// Atlas.Common.CommitMessage.Text (#2587). Reihenfolge der Gruppen:
/// - Umbenennung: Blöcke, deren Wörter sich nur in derselben Ersetzung eines Namens unterscheiden (cTimeout →
///   cTimeoutMs), je Ersetzung eine Gruppe über alle Dateien. Erst ab zwei Blöcken; eine einzelne Ersetzung ist
///   eine gewöhnliche Änderung.
/// - Änderung: die übrigen Blöcke, gekoppelt wie bei find_breaking_change (Deklaration und Verwendung, uses).
///   Eine Gruppe nur aus Blöcken einer Testunit (Kasse.Belege.Tests) kommt zur Gruppe der geprüften Unit
///   (Kasse.Belege), wenn es sie gibt.
/// - Doku: Markdown- und Textdateien (auch Changelog-Fragmente); bei genau einer Änderungsgruppe gehören sie zu
///   ihr, sonst bilden sie eine eigene Gruppe.
/// - Formatierung: Blöcke, deren Wörter und Zeichen gleich bleiben (nur Leerraum).
/// Die Nachricht einer Gruppe vergleicht den Stand nach den Gruppen davor mit dem Stand nach ihr, so wie die
/// Commits nacheinander entstünden.</remarks>
unit Core.CommitSplit;

interface

uses
  Core.BreakingChange.Blocks;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Gruppe: Umbenennung, Änderung, Doku oder Formatierung.</summary>
  TCommitSplitKind = (Rename, Change, Docs, Formatting);
{$SCOPEDENUMS OFF}

  /// <summary>Ein vorgeschlagener Commit: Blöcke (Indizes in die Blöcke des Aufrufers, aufsteigend), Titel,
  /// Begründung und Nachricht im Aufbau von suggest_commit_message.</summary>
  TCommitSplitGroup = record
    Kind: TCommitSplitKind;
    Blocks: TArray<Integer>;
    Title: string;
    Reason: string;
    Message: string;
  end;

  /// <summary>Teilt Änderungsblöcke in Gruppen für einzelne Commits auf.</summary>
  TCommitSplit = class
  public
    /// <summary>Gruppen zu den Blöcken ABlocks (aus TBreakingChangeBlocks.Split) der Dateien AFiles, in der
    /// Reihenfolge der Commits; jeder Block steht in genau einer Gruppe.</summary>
    class function Propose(const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>): TArray<TCommitSplitGroup>; static;
    /// <summary>Vorschlag als Text: je Commit Titel, Begründung, Blöcke (Pfad relativ zu ARoot:Zeile im neuen
    /// Stand) und Nachricht; Zeilen durch LF getrennt.</summary>
    class function Text(const AGroups: TArray<TCommitSplitGroup>; const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>; const ARoot: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.CommitMessage.Symbols,
  Atlas.Common.CommitMessage.Text,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TCommitSplitText = (RenameTitle, RenameReason, ChangeTitle, ChangeReason, TestReason, DocsTitle, DocsReason,
    FormattingTitle, FormattingReason, Header, NoChanges, CommitLine, ReasonLine, BlocksLine, MessageLine);
{$SCOPEDENUMS OFF}

  /// <summary>Einordnung eines Blocks vor dem Gruppieren.</summary>
  TBlockClass = record
    Kind: TCommitSplitKind;
    /// <summary>Bei einer Umbenennung: alter und neuer Name wie geschrieben.</summary>
    OldName: string;
    NewName: string;
    /// <summary>Bei einer Umbenennung: die Ersetzung klein geschrieben, zum Vergleich.</summary>
    Key: string;
  end;

const
  cTexts: array[TCommitSplitText] of TAtlasText = (
    (De: 'Umbenennung %s → %s'; En: 'Rename %s → %s'),
    (De: 'dieselbe Ersetzung in %d Blöcken'; En: 'the same replacement in %d blocks'),
    (De: 'Änderung an %s'; En: 'Change to %s'),
    (De: '%d Blöcke, die nur zusammen übersetzen (Deklaration und Verwendung, uses)';
     En: '%d blocks that only compile together (declaration and use, uses)'),
    (De: ', mit den Tests der geänderten Unit'; En: ', with the tests of the changed unit'),
    (De: 'Doku und Changelog'; En: 'Docs and changelog'),
    (De: 'Doku und Changelog-Fragmente neben mehreren Änderungsgruppen';
     En: 'docs and changelog fragments beside several change groups'),
    (De: 'Formatierung'; En: 'Formatting'),
    (De: 'nur Leerraum in %d Blöcken'; En: 'whitespace only in %d blocks'),
    (De: 'Vorgeschlagene Commits: %d, übernommen wird nichts.'; En: 'Proposed commits: %d, nothing is committed.'),
    (De: 'Keine Änderungen.'; En: 'No changes.'),
    (De: 'Commit %d von %d: %s'; En: 'Commit %d of %d: %s'),
    (De: 'Grund: %s'; En: 'Reason: %s'),
    (De: 'Blöcke: %s'; En: 'Blocks: %s'),
    (De: 'Nachricht:'; En: 'Message:'));
  /// <summary>Endungen des Unit-Namens einer Testunit, die längste zuerst.</summary>
  cTestSuffixes: array[0..3] of string = ('.Tests', '.Test', 'Tests', 'Test');
  /// <summary>Endungen von Doku (Changelog-Fragmente eingeschlossen).</summary>
  cDocsExtensions: array[0..1] of string = ('.md', '.txt');

/// <summary>Buchstabe, Ziffer oder Unterstrich?</summary>
function IsWordChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

/// <summary>Beginnt AWord einen Namen (Buchstabe oder Unterstrich)?</summary>
function IsName(const AWord: string): Boolean;
begin
  Result := CharInSet(AWord[1], ['A'..'Z', 'a'..'z', '_']);
end;

/// <summary>Wörter und einzelne Zeichen außer Leerraum der Zeilen AStart..AStart+ACount-1, wie geschrieben.
/// Kommentare und Strings zählen mit: eine Änderung darin ist kein Leerraum.</summary>
function WordsOf(const ALines: TArray<string>; AStart, ACount: Integer): TArray<string>;
var
  mLine: Integer;
  mText: string;
  mIndex: Integer;
  mStart: Integer;
begin
  Result := nil;
  for mLine := AStart to AStart + ACount - 1 do
  begin
    mText := ALines[mLine];
    mIndex := 1;
    while mIndex <= Length(mText) do
    begin
      mStart := mIndex;
      while (mIndex <= Length(mText)) and IsWordChar(mText[mIndex]) do
      begin
        Inc(mIndex);
      end;
      if mIndex > mStart then
      begin
        Result := Result + [Copy(mText, mStart, mIndex - mStart)];
        Continue;
      end;
      if mText[mIndex] > ' ' then
      begin
        Result := Result + [string(mText[mIndex])];
      end;
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Unterscheiden sich AOld und ANew nur darin, dass derselbe Name AFrom überall durch denselben anderen
/// Namen ATo ersetzt ist (mindestens einmal)?</summary>
function IsReplacement(const AOld, ANew: TArray<string>; out AFrom, ATo: string): Boolean;
var
  mIndex: Integer;
begin
  AFrom := '';
  ATo := '';
  if Length(AOld) <> Length(ANew) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(AOld) do
  begin
    if AOld[mIndex] = ANew[mIndex] then
    begin
      Continue;
    end;
    if not IsName(AOld[mIndex]) or not IsName(ANew[mIndex]) or ((AFrom <> '') and
      not (SameText(AFrom, AOld[mIndex]) and SameText(ATo, ANew[mIndex]))) then
    begin
      Exit(False);
    end;
    AFrom := AOld[mIndex];
    ATo := ANew[mIndex];
  end;
  Result := (AFrom <> '') and not SameText(AFrom, ATo);
end;

/// <summary>Dateiname ohne Ordner (Trenner / und \, unabhängig von der Plattform).</summary>
function FileNameOf(const APath: string): string;
var
  mPath: string;
begin
  mPath := APath.Replace('\', '/');
  Result := mPath.Substring(mPath.LastIndexOf('/') + 1);
end;

/// <summary>Dateiname ohne Ordner und Endung.</summary>
function UnitNameOf(const APath: string): string;
begin
  Result := ChangeFileExt(FileNameOf(APath), '');
end;

/// <summary>Ist APath Doku (Markdown, Text)?</summary>
function IsDocs(const APath: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(FileNameOf(APath)), cDocsExtensions);
end;

/// <summary>Ist APath eine Testunit? Dann steht der Name der geprüften Unit in ATested.</summary>
function IsTestUnit(const APath: string; out ATested: string): Boolean;
var
  mName: string;
  mSuffix: string;
begin
  mName := UnitNameOf(APath);
  for mSuffix in cTestSuffixes do
  begin
    if EndsText(mSuffix, mName) and (Length(mName) > Length(mSuffix)) then
    begin
      ATested := Copy(mName, 1, Length(mName) - Length(mSuffix));
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Einordnung des Blocks ABlock: Doku, Formatierung, mögliche Umbenennung oder Änderung.</summary>
function ClassOf(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock): TBlockClass;
var
  mOld: TArray<string>;
  mNew: TArray<string>;
begin
  Result := Default(TBlockClass);
  Result.Kind := TCommitSplitKind.Change;
  if IsDocs(AFile.Path) then
  begin
    Result.Kind := TCommitSplitKind.Docs;
    Exit;
  end;
  mOld := WordsOf(AFile.OldLines, ABlock.OldStart, ABlock.OldCount);
  mNew := WordsOf(AFile.NewLines, ABlock.NewStart, ABlock.NewCount);
  if string.Join(#0, mOld) = string.Join(#0, mNew) then
  begin
    Result.Kind := TCommitSplitKind.Formatting;
  end
  else if IsReplacement(mOld, mNew, Result.OldName, Result.NewName) then
  begin
    Result.Kind := TCommitSplitKind.Rename;
    Result.Key := LowerCase(Result.OldName) + #0 + LowerCase(Result.NewName);
  end;
end;

/// <summary>Einordnung aller Blöcke; Umbenennungen, deren Ersetzung nur ein Block zeigt, sind Änderungen.</summary>
function ClassesOf(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>): TArray<TBlockClass>;
var
  mIndex: Integer;
  mCount: Integer;
  mCounts: TDictionary<string, Integer>;
begin
  SetLength(Result, Length(ABlocks));
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(ABlocks) do
    begin
      Result[mIndex] := ClassOf(AFiles[ABlocks[mIndex].FileIndex], ABlocks[mIndex]);
      if Result[mIndex].Kind = TCommitSplitKind.Rename then
      begin
        if not mCounts.TryGetValue(Result[mIndex].Key, mCount) then
        begin
          mCount := 0;
        end;
        mCounts.AddOrSetValue(Result[mIndex].Key, mCount + 1);
      end;
    end;
    for mIndex := 0 to High(Result) do
    begin
      if (Result[mIndex].Kind = TCommitSplitKind.Rename) and (mCounts[Result[mIndex].Key] < 2) then
      begin
        Result[mIndex].Kind := TCommitSplitKind.Change;
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

/// <summary>Indizes der Blöcke der Art AKind.</summary>
function BlocksOfKind(const AClasses: TArray<TBlockClass>; AKind: TCommitSplitKind): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AClasses) do
  begin
    if AClasses[mIndex].Kind = AKind then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

/// <summary>Gruppe der Art AKind mit den Blöcken ABlocks (aufsteigend sortiert).</summary>
function GroupOf(AKind: TCommitSplitKind; const ABlocks: TArray<Integer>; const ATitle,
  AReason: string): TCommitSplitGroup;
begin
  Result.Kind := AKind;
  Result.Blocks := Copy(ABlocks);
  TArray.Sort<Integer>(Result.Blocks);
  Result.Title := ATitle;
  Result.Reason := AReason;
  Result.Message := '';
end;

/// <summary>Je Ersetzung eine Gruppe, in der Reihenfolge ihres ersten Blocks.</summary>
function RenameGroups(const AClasses: TArray<TBlockClass>): TArray<TCommitSplitGroup>;
var
  mIndex: Integer;
  mOther: Integer;
  mBlocks: TArray<Integer>;
  mDone: TArray<Boolean>;
begin
  Result := nil;
  SetLength(mDone, Length(AClasses));
  for mIndex := 0 to High(AClasses) do
  begin
    if (AClasses[mIndex].Kind <> TCommitSplitKind.Rename) or mDone[mIndex] then
    begin
      Continue;
    end;
    mBlocks := nil;
    for mOther := mIndex to High(AClasses) do
    begin
      if (AClasses[mOther].Kind = TCommitSplitKind.Rename) and (AClasses[mOther].Key = AClasses[mIndex].Key) then
      begin
        mBlocks := mBlocks + [mOther];
        mDone[mOther] := True;
      end;
    end;
    Result := Result + [GroupOf(TCommitSplitKind.Rename, mBlocks, cTexts[TCommitSplitText.RenameTitle].Fmt(
      [AClasses[mIndex].OldName, AClasses[mIndex].NewName]), cTexts[TCommitSplitText.RenameReason].Fmt(
      [Length(mBlocks)]))];
  end;
end;

/// <summary>Gekoppelte Gruppen der Blöcke AChange, als Indizes in die Blöcke des Aufrufers.</summary>
function CoupledGroups(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AChange: TArray<Integer>): TArray<TArray<Integer>>;
var
  mSubset: TArray<TBreakingChangeBlock>;
  mIndex: Integer;
  mGroup: Integer;
begin
  SetLength(mSubset, Length(AChange));
  for mIndex := 0 to High(AChange) do
  begin
    mSubset[mIndex] := ABlocks[AChange[mIndex]];
  end;
  Result := TBreakingChangeBlocks.Couple(AFiles, mSubset, nil);
  for mGroup := 0 to High(Result) do
  begin
    for mIndex := 0 to High(Result[mGroup]) do
    begin
      Result[mGroup][mIndex] := AChange[Result[mGroup][mIndex]];
    end;
  end;
end;

/// <summary>Name der geprüften Unit, wenn alle Blöcke der Gruppe AGroup in Testunits liegen; sonst ''.</summary>
function TestedUnitOf(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroup: TArray<Integer>): string;
var
  mBlock: Integer;
  mTested: string;
begin
  Result := '';
  for mBlock in AGroup do
  begin
    if not IsTestUnit(AFiles[ABlocks[mBlock].FileIndex].Path, mTested) then
    begin
      Exit('');
    end;
    Result := mTested;
  end;
end;

/// <summary>Index der Gruppe außer AExcept mit einem Block in der Unit AUnitName; -1 ohne.</summary>
function GroupWithUnit(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroups: TArray<TArray<Integer>>; const AUnitName: string; AExcept: Integer): Integer;
var
  mGroup: Integer;
  mBlock: Integer;
begin
  for mGroup := 0 to High(AGroups) do
  begin
    for mBlock in AGroups[mGroup] do
    begin
      if (mGroup <> AExcept) and SameText(UnitNameOf(AFiles[ABlocks[mBlock].FileIndex].Path), AUnitName) then
      begin
        Exit(mGroup);
      end;
    end;
  end;
  Result := -1;
end;

/// <summary>Legt Gruppen nur aus Testunits mit der Gruppe der geprüften Unit zusammen; leere Gruppen entfallen.
/// </summary>
function JoinTests(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroups: TArray<TArray<Integer>>): TArray<TArray<Integer>>;
var
  mGroups: TArray<TArray<Integer>>;
  mGroup: Integer;
  mTarget: Integer;
  mTested: string;
begin
  mGroups := Copy(AGroups);
  for mGroup := 0 to High(mGroups) do
  begin
    mTested := TestedUnitOf(AFiles, ABlocks, mGroups[mGroup]);
    mTarget := -1;
    if mTested <> '' then
    begin
      mTarget := GroupWithUnit(AFiles, ABlocks, mGroups, mTested, mGroup);
    end;
    if mTarget >= 0 then
    begin
      mGroups[mTarget] := mGroups[mTarget] + mGroups[mGroup];
      mGroups[mGroup] := nil;
    end;
  end;
  Result := nil;
  for mGroup := 0 to High(mGroups) do
  begin
    if mGroups[mGroup] <> nil then
    begin
      Result := Result + [mGroups[mGroup]];
    end;
  end;
end;

/// <summary>Namen der Units der Gruppe ohne Testunits und Doku, je einmal; ohne solche alle.</summary>
function UnitNames(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroup: TArray<Integer>; out AHasTests: Boolean): string;
var
  mBlock: Integer;
  mPath: string;
  mTested: string;
  mNames: TArray<string>;
  mAll: TArray<string>;
begin
  mNames := nil;
  mAll := nil;
  AHasTests := False;
  for mBlock in AGroup do
  begin
    mPath := AFiles[ABlocks[mBlock].FileIndex].Path;
    if not MatchText(UnitNameOf(mPath), mAll) then
    begin
      mAll := mAll + [UnitNameOf(mPath)];
    end;
    AHasTests := AHasTests or IsTestUnit(mPath, mTested);
    if not IsDocs(mPath) and not IsTestUnit(mPath, mTested) and not MatchText(UnitNameOf(mPath), mNames) then
    begin
      mNames := mNames + [UnitNameOf(mPath)];
    end;
  end;
  if mNames = nil then
  begin
    mNames := mAll;
  end;
  Result := string.Join(', ', mNames);
end;

/// <summary>Änderungsgruppe zu den Blöcken AGroup mit Titel und Begründung.</summary>
function ChangeGroup(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroup: TArray<Integer>): TCommitSplitGroup;
var
  mHasTests: Boolean;
  mNames: string;
  mReason: string;
begin
  mNames := UnitNames(AFiles, ABlocks, AGroup, mHasTests);
  mReason := cTexts[TCommitSplitText.ChangeReason].Fmt([Length(AGroup)]);
  if mHasTests then
  begin
    mReason := mReason + cTexts[TCommitSplitText.TestReason].Text;
  end;
  Result := GroupOf(TCommitSplitKind.Change, AGroup, cTexts[TCommitSplitText.ChangeTitle].Fmt([mNames]), mReason);
end;

/// <summary>Änderungsgruppen samt Tests; bei genau einer gehören die Doku-Blöcke ADocs dazu (dann leer).</summary>
function ChangeGroups(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AChange: TArray<Integer>; var ADocs: TArray<Integer>): TArray<TCommitSplitGroup>;
var
  mGroups: TArray<TArray<Integer>>;
  mGroup: TArray<Integer>;
begin
  Result := nil;
  if AChange = nil then
  begin
    Exit;
  end;
  mGroups := JoinTests(AFiles, ABlocks, CoupledGroups(AFiles, ABlocks, AChange));
  if Length(mGroups) = 1 then
  begin
    mGroups[0] := mGroups[0] + ADocs;
    ADocs := nil;
  end;
  for mGroup in mGroups do
  begin
    Result := Result + [ChangeGroup(AFiles, ABlocks, mGroup)];
  end;
end;

/// <summary>Zeilen als Text.</summary>
function TextOf(const ALines: TArray<string>): string;
begin
  Result := string.Join(sLineBreak, ALines);
end;

/// <summary>Hat die Gruppe AGroup einen Block in der Datei AFileIndex?</summary>
function Touches(const ABlocks: TArray<TBreakingChangeBlock>; const AGroup: TArray<Integer>;
  AFileIndex: Integer): Boolean;
var
  mBlock: Integer;
begin
  Result := False;
  for mBlock in AGroup do
  begin
    if ABlocks[mBlock].FileIndex = AFileIndex then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Die Dateien der Gruppe AGroup mit dem Stand vor ihr (ABefore behalten) und nach ihr (AAfter);
/// gelöschte Dateien zählen wie bei suggest_commit_message nicht.</summary>
function CommitFiles(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroup: TArray<Integer>; const ABefore, AAfter: TArray<Boolean>): TArray<TCommitFile>;
var
  mFile: Integer;
  mOld: TArray<string>;
  mNew: TArray<string>;
begin
  Result := nil;
  for mFile := 0 to High(AFiles) do
  begin
    if not Touches(ABlocks, AGroup, mFile) then
    begin
      Continue;
    end;
    mOld := TBreakingChangeBlocks.Compose(AFiles[mFile], mFile, ABlocks, ABefore);
    mNew := TBreakingChangeBlocks.Compose(AFiles[mFile], mFile, ABlocks, AAfter);
    if mOld = nil then
    begin
      Result := Result + [TCommitFile.Added(AFiles[mFile].Path, TextOf(mNew))];
    end
    else if mNew <> nil then
    begin
      Result := Result + [TCommitFile.Changed(AFiles[mFile].Path, TextOf(mOld), TextOf(mNew))];
    end;
  end;
end;

/// <summary>Setzt die Nachricht jeder Gruppe: Stand nach den Gruppen davor gegen den Stand nach ihr.</summary>
procedure AddMessages(var AGroups: TArray<TCommitSplitGroup>; const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>);
var
  mGroup: Integer;
  mBlock: Integer;
  mBefore: TArray<Boolean>;
  mAfter: TArray<Boolean>;
begin
  SetLength(mAfter, Length(ABlocks));
  for mGroup := 0 to High(AGroups) do
  begin
    mBefore := Copy(mAfter);
    for mBlock in AGroups[mGroup].Blocks do
    begin
      mAfter[mBlock] := True;
    end;
    AGroups[mGroup].Message := TCommitMessage.Build(AGroups[mGroup].Title,
      CommitFiles(AFiles, ABlocks, AGroups[mGroup].Blocks, mBefore, mAfter));
  end;
end;

/// <summary>APath relativ zu ARoot (ohne Rücksicht auf Groß-/Kleinschreibung), mit Schrägstrich.</summary>
function RelativePath(const APath, ARoot: string): string;
var
  mRoot: string;
begin
  Result := APath.Replace('\', '/');
  mRoot := ARoot.Replace('\', '/');
  if (mRoot <> '') and not EndsStr('/', mRoot) then
  begin
    mRoot := mRoot + '/';
  end;
  if (mRoot <> '') and StartsText(mRoot, Result) then
  begin
    Result := Result.Substring(Length(mRoot));
  end;
end;

/// <summary>Ort des Blocks ABlock: Pfad:Zeile bzw. Pfad:Von-Bis im neuen Stand (1-basiert).</summary>
function PlaceOf(const AFiles: TArray<TBreakingChangeFile>; const ABlock: TBreakingChangeBlock;
  const ARoot: string): string;
begin
  Result := RelativePath(AFiles[ABlock.FileIndex].Path, ARoot) + ':' + IntToStr(ABlock.NewStart + 1);
  if ABlock.NewCount > 1 then
  begin
    Result := Result + '-' + IntToStr(ABlock.NewStart + ABlock.NewCount);
  end;
end;

/// <summary>Zeilen eines Commits: Titel, Grund, Blöcke, Nachricht.</summary>
function GroupText(const AGroup: TCommitSplitGroup; ANumber, ACount: Integer;
  const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>; const ARoot: string): string;
var
  mPlaces: TArray<string>;
  mBlock: Integer;
begin
  mPlaces := nil;
  for mBlock in AGroup.Blocks do
  begin
    mPlaces := mPlaces + [PlaceOf(AFiles, ABlocks[mBlock], ARoot)];
  end;
  Result := cTexts[TCommitSplitText.CommitLine].Fmt([ANumber, ACount, AGroup.Title]) + #10 +
    cTexts[TCommitSplitText.ReasonLine].Fmt([AGroup.Reason]) + #10 +
    cTexts[TCommitSplitText.BlocksLine].Fmt([string.Join(', ', mPlaces)]) + #10 +
    cTexts[TCommitSplitText.MessageLine].Text + #10 + AGroup.Message;
end;

{ TCommitSplit }

class function TCommitSplit.Propose(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>): TArray<TCommitSplitGroup>;
var
  mClasses: TArray<TBlockClass>;
  mDocs: TArray<Integer>;
  mFormatting: TArray<Integer>;
begin
  mClasses := ClassesOf(AFiles, ABlocks);
  mDocs := BlocksOfKind(mClasses, TCommitSplitKind.Docs);
  mFormatting := BlocksOfKind(mClasses, TCommitSplitKind.Formatting);
  Result := RenameGroups(mClasses) + ChangeGroups(AFiles, ABlocks, BlocksOfKind(mClasses,
    TCommitSplitKind.Change), mDocs);
  if mDocs <> nil then
  begin
    Result := Result + [GroupOf(TCommitSplitKind.Docs, mDocs, cTexts[TCommitSplitText.DocsTitle].Text,
      cTexts[TCommitSplitText.DocsReason].Text)];
  end;
  if mFormatting <> nil then
  begin
    Result := Result + [GroupOf(TCommitSplitKind.Formatting, mFormatting,
      cTexts[TCommitSplitText.FormattingTitle].Text, cTexts[TCommitSplitText.FormattingReason].Fmt(
      [Length(mFormatting)]))];
  end;
  AddMessages(Result, AFiles, ABlocks);
end;

class function TCommitSplit.Text(const AGroups: TArray<TCommitSplitGroup>; const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>; const ARoot: string): string;
var
  mGroup: Integer;
begin
  if AGroups = nil then
  begin
    Exit(cTexts[TCommitSplitText.NoChanges].Text);
  end;
  Result := cTexts[TCommitSplitText.Header].Fmt([Length(AGroups)]);
  for mGroup := 0 to High(AGroups) do
  begin
    Result := Result + #10#10 + GroupText(AGroups[mGroup], mGroup + 1, Length(AGroups), AFiles, ABlocks, ARoot);
  end;
end;

end.
