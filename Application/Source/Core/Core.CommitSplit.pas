/// <summary>Vorschlag, die lokalen Änderungen in sinnvolle Commits aufzuteilen (#2589): Blöcke in Gruppen mit
/// Begründung und Nachricht, ohne etwas zu committen.</summary>
/// <remarks>
/// Host-Rolle Core: Gruppierung für das Aufteilen in Commits (#2589), ohne Dateizugriff, Git und Bau. Die Blöcke und
/// ihre Kopplung kommen aus Core.BreakingChange.Blocks (#4003), die Nachricht je Gruppe aus
/// Atlas.Common.CommitMessage.Text (#2587). Reihenfolge der Gruppen:
/// - Schon ausgewählt: was im Index von Git steht, als feste erste Gruppe; alle anderen Blöcke gelten gegenüber dem
///   Index.
/// - Umbenennung: Blöcke, deren Wörter sich nur in derselben Ersetzung eines Namens unterscheiden (cTimeout →
///   cTimeoutMs), je Ersetzung eine Gruppe über alle Dateien. Erst ab zwei Blöcken; eine einzelne Ersetzung ist
///   eine gewöhnliche Änderung.
/// - Änderung: die übrigen Blöcke, gekoppelt wie bei find_breaking_change (Deklaration und Verwendung, uses).
///   Eine Gruppe nur aus Blöcken einer Testunit (Kasse.Belege.Tests) kommt zur Gruppe der geprüften Unit
///   (Kasse.Belege), wenn es sie gibt.
/// - Andere Dateien: Dateien ohne Zeilen (Bilder, Bibliotheken, nur verschobene); wie Doku bei genau einer
///   Änderungsgruppe ein Teil von ihr.
/// - Doku: Markdown- und Textdateien (auch Changelog-Fragmente); bei genau einer Änderungsgruppe gehören sie zu
///   ihr, sonst bilden sie eine eigene Gruppe.
/// - Formatierung: Blöcke, deren Wörter und Zeichen gleich bleiben (nur Leerraum).
/// Die Nachricht einer Gruppe vergleicht den Stand nach den Gruppen davor mit dem Stand nach ihr, so wie die
/// Commits nacheinander entstünden. Arrange rechnet Nachrichten und Abhängigkeiten (Core.CommitSplit.Needs) auch zu
/// einer Aufteilung, die der Benutzer geändert hat.</remarks>
unit Core.CommitSplit;

interface

uses
  Atlas.Common.CommitMessage.Progress,
  Core.BreakingChange.Blocks,
  Core.CommitSplit.Needs;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Gruppe: Änderung (Vorgabe, auch für eigene Gruppen des Benutzers), schon im Index, Umbenennung,
  /// Dateien ohne Zeilen, Doku oder Formatierung.</summary>
  TCommitSplitKind = (Change, Staged, Rename, Files, Docs, Formatting);
{$SCOPEDENUMS OFF}

  /// <summary>Geänderte Dateien und ihre Blöcke.</summary>
  TCommitSplitInput = record
    /// <summary>Zuerst die Staged Dateien im Index (HEAD gegen Index), dann die übrigen (Index gegen Platte); dieselbe
    /// Datei kann in beiden Teilen stehen.</summary>
    Files: TArray<TBreakingChangeFile>;
    /// <summary>Blöcke aller Dateien; eine Datei ohne Zeilen oder mit gleichen Zeilen (nur Zeilenenden geändert) ist
    /// ein Block mit 0 Zeilen.</summary>
    Blocks: TArray<TBreakingChangeBlock>;
    /// <summary>So viele Dateien am Anfang stehen schon im Index.</summary>
    Staged: Integer;
    /// <summary>Je Datei die Kennung ihres Inhalts auf der Platte, '' im Index und ohne die Datei; leer, wenn niemand
    /// sie gesetzt hat. Der Vorschlag gibt sie nur weiter.</summary>
    Stamps: TArray<string>;
    /// <summary>Eingabe zu AFiles, von denen die ersten AStaged im Index stehen.</summary>
    class function Create(const AFiles: TArray<TBreakingChangeFile>; AStaged: Integer): TCommitSplitInput; static;
    /// <summary>Indizes der Blöcke im Index (AStaged) bzw. der übrigen.</summary>
    function BlocksOf(AStaged: Boolean): TArray<Integer>;
  end;

  /// <summary>Ein vorgeschlagener Commit: Blöcke (Indizes in die Blöcke der Eingabe, aufsteigend), Titel,
  /// Begründung und Nachricht im Aufbau von suggest_commit_message.</summary>
  TCommitSplitGroup = record
    Kind: TCommitSplitKind;
    Blocks: TArray<Integer>;
    Title: string;
    Reason: string;
    Message: string;
    /// <summary>Bezeichner, die erst andere Gruppen einführen.</summary>
    Needs: TArray<TCommitSplitNeed>;
  end;

  /// <summary>Teilt Änderungsblöcke in Gruppen für einzelne Commits auf.</summary>
  TCommitSplit = class
  public
    /// <summary>Gruppen zu den Blöcken von AInput in der Reihenfolge der Commits; jeder Block steht in genau einer
    /// Gruppe. AStep (nil erlaubt) hört, für wie viele Dateien die Nachrichten stehen; seine Ausnahme bricht ab.
    /// </summary>
    class function Propose(const AInput: TCommitSplitInput;
      const AStep: TCommitStep = nil): TArray<TCommitSplitGroup>; static;
    /// <summary>Eigene Aufteilung AGroups (Titel und Blöcke) mit Nachrichten und Abhängigkeiten. Unbekannte und
    /// doppelte Blöcke fallen weg. Die Gruppe Staged enthält immer genau die Blöcke im Index und steht vorn; fehlt sie,
    /// kommt sie dazu. AStep wie bei Propose.</summary>
    class function Arrange(const AInput: TCommitSplitInput; const AGroups: TArray<TCommitSplitGroup>;
      const AStep: TCommitStep = nil): TArray<TCommitSplitGroup>; static;
    /// <summary>Vorschlag als Text: je Commit Titel, Begründung, Blöcke (Pfad relativ zu ARoot:Zeile im neuen
    /// Stand), Abhängigkeiten und Nachricht; Zeilen durch LF getrennt.</summary>
    class function Text(const AGroups: TArray<TCommitSplitGroup>; const AInput: TCommitSplitInput;
      const ARoot: string): string; static;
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
  TCommitSplitText = (StagedTitle, StagedReason, RenameTitle, RenameReason, ChangeTitle, ChangeReason, OneChange,
    TestReason, WithDocs, WithFiles, FilesTitle, FilesReason, OneFile, DocsTitle, DocsReason, OnlyDocs,
    FormattingTitle, FormattingReason, OneFormatting, Header, NoChanges, CommitLine,
    ReasonLine, BlocksLine, NeedsEarlier, NeedsLater, MessageLine);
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
    (De: 'Schon ausgewählt'; En: 'Already staged'),
    (De: 'steht schon im Index (git add)'; En: 'already in the index (git add)'),
    (De: 'Umbenennung %s → %s'; En: 'Rename %s → %s'),
    (De: 'dieselbe Ersetzung in %d Blöcken'; En: 'the same replacement in %d blocks'),
    (De: 'Änderung an %s'; En: 'Change to %s'),
    (De: '%d Blöcke, die nur zusammen übersetzen (Deklaration und Verwendung, uses)';
     En: '%d blocks that only compile together (declaration and use, uses)'),
    (De: 'eine zusammenhängende Änderung'; En: 'one coherent change'),
    (De: ', mit den Tests der geänderten Unit'; En: ', with the tests of the changed unit'),
    (De: ', dazu Doku und Changelog'; En: ', along with docs and changelog'),
    (De: ', dazu Dateien ohne Text'; En: ', along with files without text'),
    (De: 'Andere Dateien'; En: 'Other files'),
    (De: '%d Dateien ohne Text (Bilder, Bibliotheken, verschobene)';
     En: '%d files without text (images, libraries, moved ones)'),
    (De: 'eine Datei ohne Text (Bild, Bibliothek, verschoben)';
     En: 'one file without text (image, library, moved)'),
    (De: 'Doku und Changelog'; En: 'Docs and changelog'),
    (De: 'Doku und Changelog-Fragmente neben mehreren Änderungsgruppen';
     En: 'docs and changelog fragments beside several change groups'),
    (De: 'nur Doku und Changelog-Fragmente'; En: 'docs and changelog fragments only'),
    (De: 'Formatierung'; En: 'Formatting'),
    (De: 'nur Leerraum in %d Blöcken'; En: 'whitespace only in %d blocks'),
    (De: 'nur Leerraum in einem Block'; En: 'whitespace only in one block'),
    (De: 'Vorgeschlagene Commits: %d, übernommen wird nichts.'; En: 'Proposed commits: %d, nothing is committed.'),
    (De: 'Keine Änderungen.'; En: 'No changes.'),
    (De: 'Commit %d von %d: %s'; En: 'Commit %d of %d: %s'),
    (De: 'Grund: %s'; En: 'Reason: %s'),
    (De: 'Blöcke: %s'; En: 'Blocks: %s'),
    (De: 'Verwendet %s aus Commit %d'; En: 'Uses %s from commit %d'),
    (De: 'Achtung: verwendet %s, eingeführt erst in Commit %d'; En: 'Caution: uses %s, introduced only in commit %d'),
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

/// <summary>Steht ABlock für eine ganze Datei (ohne Zeilen oder nur mit anderen Zeilenenden)?</summary>
function IsWhole(const ABlock: TBreakingChangeBlock): Boolean;
begin
  Result := (ABlock.OldCount = 0) and (ABlock.NewCount = 0);
end;

/// <summary>Einordnung des Blocks ABlock: Doku, Datei ohne Zeilen, Formatierung, mögliche Umbenennung oder Änderung.
/// </summary>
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
  if IsWhole(ABlock) then
  begin
    Result.Kind := TCommitSplitKind.Files;
    if AFile.OldLines <> nil then
    begin
      Result.Kind := TCommitSplitKind.Formatting;
    end;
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
function ClassesOf(const AInput: TCommitSplitInput): TArray<TBlockClass>;
var
  mIndex: Integer;
  mCount: Integer;
  mCounts: TDictionary<string, Integer>;
begin
  SetLength(Result, Length(AInput.Blocks));
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(AInput.Blocks) do
    begin
      if AInput.Blocks[mIndex].FileIndex < AInput.Staged then
      begin
        Result[mIndex].Kind := TCommitSplitKind.Staged;
        Continue;
      end;
      Result[mIndex] := ClassOf(AInput.Files[AInput.Blocks[mIndex].FileIndex], AInput.Blocks[mIndex]);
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
  Result := Default(TCommitSplitGroup);
  Result.Kind := AKind;
  Result.Blocks := Copy(ABlocks);
  TArray.Sort<Integer>(Result.Blocks);
  Result.Title := ATitle;
  Result.Reason := AReason;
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

/// <summary>Je Unit (klein geschrieben) die erste der Gruppen AGroups mit einem Block darin; der Aufrufer gibt die
/// Tabelle frei.</summary>
function GroupsByUnit(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroups: TArray<TArray<Integer>>): TDictionary<string, Integer>;
var
  mGroup, mBlock: Integer;
  mName: string;
begin
  Result := TDictionary<string, Integer>.Create;
  for mGroup := 0 to High(AGroups) do
  begin
    for mBlock in AGroups[mGroup] do
    begin
      mName := LowerCase(UnitNameOf(AFiles[ABlocks[mBlock].FileIndex].Path));
      // Bei .gitignore ist alles Endung; '' heißt bei TestedUnitOf „keine Testunit“ und darf nichts finden.
      if (mName <> '') and not Result.ContainsKey(mName) then
      begin
        Result.Add(mName, mGroup);
      end;
    end;
  end;
end;

/// <summary>Gruppe, in der die Blöcke der Gruppe AGroup jetzt stehen; AMoved nennt je Gruppe die, in die sie kam, -1
/// ohne.</summary>
function CurrentPlace(const AMoved: TArray<Integer>; AGroup: Integer): Integer;
begin
  Result := AGroup;
  while AMoved[Result] >= 0 do
  begin
    Result := AMoved[Result];
  end;
end;

/// <summary>Legt Gruppen nur aus Testunits mit der Gruppe der geprüften Unit zusammen; leere Gruppen entfallen.
/// </summary>
function JoinTests(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroups: TArray<TArray<Integer>>): TArray<TArray<Integer>>;
var
  mGroups: TArray<TArray<Integer>>;
  mMoved: TArray<Integer>;
  mHomes: TDictionary<string, Integer>;
  mGroup: Integer;
  mTarget: Integer;
begin
  mGroups := Copy(AGroups);
  SetLength(mMoved, Length(mGroups));
  for mGroup := 0 to High(mGroups) do
  begin
    mMoved[mGroup] := -1;
  end;
  mHomes := GroupsByUnit(AFiles, ABlocks, mGroups);
  try
    for mGroup := 0 to High(mGroups) do
    begin
      if not mHomes.TryGetValue(LowerCase(TestedUnitOf(AFiles, ABlocks, mGroups[mGroup])), mTarget) then
      begin
        Continue;
      end;
      mTarget := CurrentPlace(mMoved, mTarget);
      if mTarget <> mGroup then
      begin
        mGroups[mTarget] := mGroups[mTarget] + mGroups[mGroup];
        mGroups[mGroup] := nil;
        mMoved[mGroup] := mTarget;
      end;
    end;
  finally
    mHomes.Free;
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

/// <summary>Begründung zu ACount Blöcken: AOne für einen, sonst AMany mit der Zahl.</summary>
function CountReason(AOne, AMany: TCommitSplitText; ACount: Integer): string;
begin
  Result := cTexts[AOne].Text;
  if ACount <> 1 then
  begin
    Result := cTexts[AMany].Fmt([ACount]);
  end;
end;

/// <summary>Änderungsgruppe zu den Blöcken AGroup mit Titel und Begründung; ACount davon übersetzen nur zusammen, die
/// übrigen sind beigelegt.</summary>
function ChangeGroup(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroup: TArray<Integer>; ACount: Integer): TCommitSplitGroup;
var
  mHasTests: Boolean;
  mNames: string;
  mReason: string;
begin
  mNames := UnitNames(AFiles, ABlocks, AGroup, mHasTests);
  mReason := CountReason(TCommitSplitText.OneChange, TCommitSplitText.ChangeReason, ACount);
  if mHasTests then
  begin
    mReason := mReason + cTexts[TCommitSplitText.TestReason].Text;
  end;
  Result := GroupOf(TCommitSplitKind.Change, AGroup, cTexts[TCommitSplitText.ChangeTitle].Fmt([mNames]), mReason);
end;

/// <summary>Änderungsgruppen samt Tests; bei genau einer gehören die Doku-Blöcke ADocs und die Dateien ohne Zeilen
/// AWhole dazu (dann beide leer).</summary>
function ChangeGroups(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AChange: TArray<Integer>; var ADocs, AWhole: TArray<Integer>): TArray<TCommitSplitGroup>;
var
  mGroups: TArray<TArray<Integer>>;
  mGroup: TArray<Integer>;
  mAlong: string;
  mCount: Integer;
begin
  Result := nil;
  if AChange = nil then
  begin
    Exit;
  end;
  mGroups := JoinTests(AFiles, ABlocks, CoupledGroups(AFiles, ABlocks, AChange));
  if Length(mGroups) > 1 then
  begin
    for mGroup in mGroups do
    begin
      Result := Result + [ChangeGroup(AFiles, ABlocks, mGroup, Length(mGroup))];
    end;
    Exit;
  end;
  mAlong := '';
  if ADocs <> nil then
  begin
    mAlong := cTexts[TCommitSplitText.WithDocs].Text;
  end;
  if AWhole <> nil then
  begin
    mAlong := mAlong + cTexts[TCommitSplitText.WithFiles].Text;
  end;
  mCount := Length(mGroups[0]);
  Result := [ChangeGroup(AFiles, ABlocks, mGroups[0] + ADocs + AWhole, mCount)];
  Result[0].Reason := Result[0].Reason + mAlong;
  ADocs := nil;
  AWhole := nil;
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

/// <summary>Hat einer der Blöcke mit ADone[Block] die Datei AFileIndex geändert?</summary>
function Started(const ABlocks: TArray<TBreakingChangeBlock>; const ADone: TArray<Boolean>;
  AFileIndex: Integer): Boolean;
var
  mBlock: Integer;
begin
  Result := False;
  for mBlock := 0 to High(ABlocks) do
  begin
    if ADone[mBlock] and (ABlocks[mBlock].FileIndex = AFileIndex) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Die Dateien der Gruppe AGroup mit dem Stand vor ihr (ABefore behalten) und nach ihr (AAfter). Umbenannt ist
/// eine Datei nur in der ersten Gruppe, die sie ändert.</summary>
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
    if (AFiles[mFile].OldPath <> '') and not Started(ABlocks, ABefore, mFile) then
    begin
      Result := Result + [TCommitFile.Moved(AFiles[mFile].OldPath, AFiles[mFile].Path, TextOf(mOld), TextOf(mNew))];
    end
    else if (mOld = nil) and (mNew <> nil) then
    begin
      Result := Result + [TCommitFile.Added(AFiles[mFile].Path, TextOf(mNew))];
    end
    else if (mNew = nil) and (mOld <> nil) then
    begin
      Result := Result + [TCommitFile.Removed(AFiles[mFile].Path, TextOf(mOld))];
    end
    else if mNew <> nil then
    begin
      Result := Result + [TCommitFile.Changed(AFiles[mFile].Path, TextOf(mOld), TextOf(mNew))];
    end;
  end;
end;

/// <summary>Zahl der Dateien von AInput je Gruppe aus AGroups, zusammengezählt; eine Datei in zwei Gruppen zählt
/// doppelt.</summary>
function TouchedFiles(const AInput: TCommitSplitInput; const AGroups: TArray<TCommitSplitGroup>): Integer;
var
  mGroup, mBlock, mFile: Integer;
  mLast: TArray<Integer>;
begin
  Result := 0;
  mLast := nil;
  // Je Datei die letzte Gruppe, die sie gezählt hat, ab 1.
  SetLength(mLast, Length(AInput.Files));
  for mGroup := 0 to High(AGroups) do
  begin
    for mBlock in AGroups[mGroup].Blocks do
    begin
      mFile := AInput.Blocks[mBlock].FileIndex;
      if mLast[mFile] <> mGroup + 1 then
      begin
        mLast[mFile] := mGroup + 1;
        Inc(Result);
      end;
    end;
  end;
end;

/// <summary>Setzt Nachricht (Stand nach den Gruppen davor gegen den Stand nach ihr) und Abhängigkeiten jeder Gruppe;
/// AStep hört die Zahl der Dateien, deren Nachricht steht.</summary>
procedure Complete(var AGroups: TArray<TCommitSplitGroup>; const AInput: TCommitSplitInput;
  const AStep: TCommitStep);
var
  mTotal, mDone: Integer;
  mFiles: TArray<TCommitFile>;
  mGroup: Integer;
  mBlock: Integer;
  mBefore: TArray<Boolean>;
  mAfter: TArray<Boolean>;
  mMembers: TArray<TArray<Integer>>;
  mNeeds: TArray<TArray<TCommitSplitNeed>>;
begin
  mTotal := TouchedFiles(AInput, AGroups);
  mDone := 0;
  SetLength(mAfter, Length(AInput.Blocks));
  SetLength(mMembers, Length(AGroups));
  for mGroup := 0 to High(AGroups) do
  begin
    mBefore := Copy(mAfter);
    for mBlock in AGroups[mGroup].Blocks do
    begin
      mAfter[mBlock] := True;
    end;
    mFiles := CommitFiles(AInput.Files, AInput.Blocks, AGroups[mGroup].Blocks, mBefore, mAfter);
    AGroups[mGroup].Message := TCommitMessage.Build(AGroups[mGroup].Title, mFiles,
      TCommitProgress.Part(AStep, mDone, mTotal));
    Inc(mDone, Length(mFiles));
    mMembers[mGroup] := AGroups[mGroup].Blocks;
  end;
  mNeeds := TCommitSplitNeeds.Between(AInput.Files, AInput.Blocks, mMembers);
  for mGroup := 0 to High(AGroups) do
  begin
    AGroups[mGroup].Needs := mNeeds[mGroup];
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

/// <summary>Ort des Blocks ABlock: Pfad:Zeile bzw. Pfad:Von-Bis im neuen Stand (1-basiert), ohne Zeilen der Pfad.
/// </summary>
function PlaceOf(const AFiles: TArray<TBreakingChangeFile>; const ABlock: TBreakingChangeBlock;
  const ARoot: string): string;
begin
  Result := RelativePath(AFiles[ABlock.FileIndex].Path, ARoot);
  if IsWhole(ABlock) then
  begin
    Exit;
  end;
  Result := Result + ':' + IntToStr(ABlock.NewStart + 1);
  if ABlock.NewCount > 1 then
  begin
    Result := Result + '-' + IntToStr(ABlock.NewStart + ABlock.NewCount);
  end;
end;

/// <summary>Zeilen zu den Abhängigkeiten der Gruppe ANumber (1-basiert), je andere Gruppe eine; jede endet mit LF.
/// </summary>
function NeedsText(const ANeeds: TArray<TCommitSplitNeed>; ANumber: Integer): string;
var
  mIndex: Integer;
  mOther: Integer;
  mNames: TArray<string>;
  mDone: TArray<Boolean>;
  mText: TCommitSplitText;
begin
  Result := '';
  SetLength(mDone, Length(ANeeds));
  for mIndex := 0 to High(ANeeds) do
  begin
    if mDone[mIndex] then
    begin
      Continue;
    end;
    mNames := nil;
    for mOther := mIndex to High(ANeeds) do
    begin
      if ANeeds[mOther].Group = ANeeds[mIndex].Group then
      begin
        mNames := mNames + [ANeeds[mOther].Name];
        mDone[mOther] := True;
      end;
    end;
    mText := TCommitSplitText.NeedsEarlier;
    if ANeeds[mIndex].Group + 1 > ANumber then
    begin
      mText := TCommitSplitText.NeedsLater;
    end;
    Result := Result + cTexts[mText].Fmt([string.Join(', ', mNames), ANeeds[mIndex].Group + 1]) + #10;
  end;
end;

/// <summary>Zeilen eines Commits: Titel, Grund, Blöcke, Abhängigkeiten, Nachricht.</summary>
function GroupText(const AGroup: TCommitSplitGroup; ANumber, ACount: Integer; const AInput: TCommitSplitInput;
  const ARoot: string): string;
var
  mPlaces: TArray<string>;
  mBlock: Integer;
begin
  mPlaces := nil;
  for mBlock in AGroup.Blocks do
  begin
    mPlaces := mPlaces + [PlaceOf(AInput.Files, AInput.Blocks[mBlock], ARoot)];
  end;
  Result := cTexts[TCommitSplitText.CommitLine].Fmt([ANumber, ACount, AGroup.Title]) + #10 +
    cTexts[TCommitSplitText.ReasonLine].Fmt([AGroup.Reason]) + #10 +
    cTexts[TCommitSplitText.BlocksLine].Fmt([string.Join(', ', mPlaces)]) + #10 + NeedsText(AGroup.Needs, ANumber) +
    cTexts[TCommitSplitText.MessageLine].Text + #10 + AGroup.Message;
end;

/// <summary>Die feste Gruppe mit allem, was in AInput im Index steht.</summary>
function StagedGroup(const AInput: TCommitSplitInput): TCommitSplitGroup;
begin
  Result := GroupOf(TCommitSplitKind.Staged, AInput.BlocksOf(True), cTexts[TCommitSplitText.StagedTitle].Text,
    cTexts[TCommitSplitText.StagedReason].Text);
end;

/// <summary>Blöcke aus AWanted, die es gibt und die in ATaken noch frei sind; sie sind danach vergeben.</summary>
function FreeBlocks(const AWanted: TArray<Integer>; var ATaken: TArray<Boolean>): TArray<Integer>;
var
  mBlock: Integer;
begin
  Result := nil;
  for mBlock in AWanted do
  begin
    if (mBlock >= 0) and (mBlock <= High(ATaken)) and not ATaken[mBlock] then
    begin
      ATaken[mBlock] := True;
      Result := Result + [mBlock];
    end;
  end;
end;

{ TCommitSplitInput }

class function TCommitSplitInput.Create(const AFiles: TArray<TBreakingChangeFile>;
  AStaged: Integer): TCommitSplitInput;
var
  mFile: Integer;
  mBlock, mWhole: TBreakingChangeBlock;
  mHasBlock: TArray<Boolean>;
begin
  Result.Files := AFiles;
  Result.Staged := AStaged;
  Result.Stamps := nil;
  Result.Blocks := TBreakingChangeBlocks.Split(AFiles);
  SetLength(mHasBlock, Length(AFiles));
  for mBlock in Result.Blocks do
  begin
    mHasBlock[mBlock.FileIndex] := True;
  end;
  mWhole := Default(TBreakingChangeBlock);
  for mFile := 0 to High(AFiles) do
  begin
    if not mHasBlock[mFile] then
    begin
      mWhole.FileIndex := mFile;
      Result.Blocks := Result.Blocks + [mWhole];
    end;
  end;
end;

function TCommitSplitInput.BlocksOf(AStaged: Boolean): TArray<Integer>;
var
  mBlock: Integer;
begin
  Result := nil;
  for mBlock := 0 to High(Blocks) do
  begin
    if (Blocks[mBlock].FileIndex < Staged) = AStaged then
    begin
      Result := Result + [mBlock];
    end;
  end;
end;

{ TCommitSplit }

class function TCommitSplit.Propose(const AInput: TCommitSplitInput;
  const AStep: TCommitStep): TArray<TCommitSplitGroup>;
var
  mClasses: TArray<TBlockClass>;
  mChange, mDocs, mWhole, mFormatting: TArray<Integer>;
  mDocsReason: TCommitSplitText;
begin
  mClasses := ClassesOf(AInput);
  mChange := BlocksOfKind(mClasses, TCommitSplitKind.Change);
  mDocs := BlocksOfKind(mClasses, TCommitSplitKind.Docs);
  mWhole := BlocksOfKind(mClasses, TCommitSplitKind.Files);
  mFormatting := BlocksOfKind(mClasses, TCommitSplitKind.Formatting);
  Result := nil;
  if AInput.Staged > 0 then
  begin
    Result := [StagedGroup(AInput)];
  end;
  Result := Result + RenameGroups(mClasses) + ChangeGroups(AInput.Files, AInput.Blocks, mChange, mDocs, mWhole);
  if mWhole <> nil then
  begin
    Result := Result + [GroupOf(TCommitSplitKind.Files, mWhole, cTexts[TCommitSplitText.FilesTitle].Text,
      CountReason(TCommitSplitText.OneFile, TCommitSplitText.FilesReason, Length(mWhole)))];
  end;
  if mDocs <> nil then
  begin
    mDocsReason := TCommitSplitText.DocsReason;
    if mChange = nil then
    begin
      mDocsReason := TCommitSplitText.OnlyDocs;
    end;
    Result := Result + [GroupOf(TCommitSplitKind.Docs, mDocs, cTexts[TCommitSplitText.DocsTitle].Text,
      cTexts[mDocsReason].Text)];
  end;
  if mFormatting <> nil then
  begin
    Result := Result + [GroupOf(TCommitSplitKind.Formatting, mFormatting,
      cTexts[TCommitSplitText.FormattingTitle].Text, CountReason(TCommitSplitText.OneFormatting,
      TCommitSplitText.FormattingReason, Length(mFormatting)))];
  end;
  Complete(Result, AInput, AStep);
end;

class function TCommitSplit.Arrange(const AInput: TCommitSplitInput; const AGroups: TArray<TCommitSplitGroup>;
  const AStep: TCommitStep): TArray<TCommitSplitGroup>;
var
  mTaken: TArray<Boolean>;
  mGroup, mStaged: TCommitSplitGroup;
  mBlock: Integer;
begin
  Result := nil;
  SetLength(mTaken, Length(AInput.Blocks));
  mStaged := StagedGroup(AInput);
  for mBlock in mStaged.Blocks do
  begin
    mTaken[mBlock] := True;
  end;
  for mGroup in AGroups do
  begin
    if mGroup.Kind = TCommitSplitKind.Staged then
    begin
      mStaged.Title := mGroup.Title;
      Continue;
    end;
    Result := Result + [GroupOf(mGroup.Kind, FreeBlocks(mGroup.Blocks, mTaken), mGroup.Title, mGroup.Reason)];
  end;
  if AInput.Staged > 0 then
  begin
    Insert(mStaged, Result, 0);
  end;
  Complete(Result, AInput, AStep);
end;

class function TCommitSplit.Text(const AGroups: TArray<TCommitSplitGroup>; const AInput: TCommitSplitInput;
  const ARoot: string): string;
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
    Result := Result + #10#10 + GroupText(AGroups[mGroup], mGroup + 1, Length(AGroups), AInput, ARoot);
  end;
end;

end.
