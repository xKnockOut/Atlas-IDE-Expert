/// <summary>Inhalt des Fensters „Atlas-Commits aufteilen“ ohne VCL (#2589): Zeilen des Baums, Knopftext, Statuszeile
/// und Meldungen.</summary>
/// <remarks>Fenster (Hosting.Frame) und Ablauf (Hosting.Flow) zeigen nur an, was hier entsteht.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.IDE.VersionControl.CommitSplit.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Zeile des Baums: Gruppe oder „Nicht aufnehmen“ auf der obersten Ebene, darunter Abhängigkeiten und
  /// Blöcke (unter SVN Dateien).</summary>
  TAtlasSplitRowKind = (Group, Need, Block);

  /// <summary>Eine Zeile des Baums.</summary>
  TAtlasSplitRow = record
    /// <summary>Art; nur Group steht auf der obersten Ebene.</summary>
    Kind: TAtlasSplitRowKind;
    /// <summary>Index der Gruppe, zu der die Zeile gehört; cAtlasSplitSkipped: „Nicht aufnehmen“.</summary>
    Group: Integer;
    /// <summary>Blöcke der Zeile: einer, unter SVN alle der Datei, bei einer Gruppe alle.</summary>
    Blocks: TArray<Integer>;
    /// <summary>Abhängigkeit, mit der sich der Commit allein nicht bauen ließe.</summary>
    Warning: Boolean;
    /// <summary>Text.</summary>
    Text: string;
  end;

  /// <summary>Gewicht einer Meldung.</summary>
  TAtlasSplitNoteLevel = (Info, Warning, Error);

  /// <summary>Meldung über dem Baum; Text '': keine.</summary>
  TAtlasSplitNote = record
    /// <summary>Gewicht.</summary>
    Level: TAtlasSplitNoteLevel;
    /// <summary>Ein oder mehrere Sätze.</summary>
    Text: string;
    /// <summary>Meldung AText mit dem Gewicht ALevel.</summary>
    class function Create(ALevel: TAtlasSplitNoteLevel; const AText: string): TAtlasSplitNote; static;
  end;

  /// <summary>Texte zur Aufteilung. ACommits sind die angelegten Commits bzw. Änderungslisten je Gruppe, '' ohne, nil
  /// davor.</summary>
  TAtlasCommitSplitCells = class
  public
    /// <summary>Zeilen des Baums von oben nach unten.</summary>
    class function Rows(const AData: TAtlasCommitSplitData; const ACommits: TArray<string>): TArray<TAtlasSplitRow>;
      static;
    /// <summary>So viele Commits bzw. Änderungslisten aus ACommits gibt es wirklich.</summary>
    class function CreatedCount(const ACommits: TArray<string>): Integer; static;
    /// <summary>Beschriftung des Knopfs „Commits anlegen“.</summary>
    class function ApplyCaption(const AData: TAtlasCommitSplitData): string; static;
    /// <summary>„Commit 3“ bzw. „Liste 3“ zur Gruppe AGroup, „Nicht aufnehmen“ bei cAtlasSplitSkipped.</summary>
    class function PartName(AKind: TAtlasVcsKind; AGroup: Integer): string; static;
    /// <summary>Datei relativ zur Wurzel und Zeilen des Blocks ABlock auf der Platte.</summary>
    class function Place(const AData: TAtlasCommitSplitData; ABlock: Integer): string; static;
    /// <summary>Statuszeile; AName ist der Name des Projekts.</summary>
    class function Status(const AData: TAtlasCommitSplitData; const AName: string;
      const ACommits: TArray<string>): string; static;
    /// <summary>Text statt des Baums: keine Änderungen bzw. warum es keinen Vorschlag gibt; '' mit Baum.</summary>
    class function EmptyText(const AData: TAtlasCommitSplitData): string; static;
    /// <summary>Text beim Laden zum Schritt AStage des Servers (reading, symbols, messages) mit ADone von ATotal
    /// Dateien; ohne Zahl, solange der Server sie noch nicht kennt.</summary>
    class function LoadingText(const AStage: string; ADone, ATotal: Integer): string; static;
    /// <summary>Meldung zur Aufteilung: Commit, der sich allein nicht bauen ließe, sonst der Hinweis zu SVN bzw. dass
    /// der Vorschlag neu ist.</summary>
    class function DataNote(const AData: TAtlasCommitSplitData): TAtlasSplitNote; static;
    /// <summary>Meldung nach dem Anlegen von ACount Teilen; unter SVN mit den Dateien aus AResult, die außen vor
    /// blieben. Eine Warnung, wenn nichts entstand oder Dateien nur mit ihrem Ordner übertragbar sind.</summary>
    class function CreatedNote(AKind: TAtlasVcsKind; ACount: Integer;
      const AResult: TAtlasVcsSplitResult): TAtlasSplitNote; static;
    /// <summary>Meldung, warum nichts angelegt wurde und was seitdem anders ist.</summary>
    class function ApplyNote(AKind: TAtlasVcsKind; const AResult: TAtlasVcsSplitResult): TAtlasSplitNote; static;
    /// <summary>Meldung nach „Rückgängig“: was seitdem anders ist oder warum es nicht ging.</summary>
    class function UndoNote(const AResult: TAtlasVcsSplitResult): TAtlasSplitNote; static;
    /// <summary>Meldung, wenn git bzw. svn fehlt oder nicht antwortet.</summary>
    class function OutcomeNote(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome): TAtlasSplitNote; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.VersionControl.Repository.Tools,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

const
  /// <summary>Trenner zwischen den Teilen einer Zeile.</summary>
  cSeparator = ' · ';
  /// <summary>So viele Bezeichner nennt eine Abhängigkeit; der Rest wird gezählt.</summary>
  cMaxNames = 3;
  /// <summary>So viele Zeichen der Meldung von git bzw. svn stehen in einer Meldung.</summary>
  cMaxDetails = 200;
  /// <summary>Zeichen vor einem angelegten Commit.</summary>
  cDone = '✓ ';
  /// <summary>So viele Zeichen eines Hashs werden gezeigt.</summary>
  cShortHash = 7;

/// <summary>„1 Block“ bzw. „3 Blöcke“: AOne bei 1, sonst AMany mit ACount.</summary>
function Counted(AOne, AMany: TAtlasCommitSplitTextId; ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasCommitSplitTexts.Text(AOne);
  end
  else
  begin
    Result := TAtlasCommitSplitTexts.Fmt(AMany, [ACount]);
  end;
end;

/// <summary>„3 Blöcke“.</summary>
function BlockCount(ACount: Integer): string;
begin
  Result := Counted(TAtlasCommitSplitTextId.BlockOne, TAtlasCommitSplitTextId.BlockMany, ACount);
end;

/// <summary>„2 Dateien“.</summary>
function FileCount(ACount: Integer): string;
begin
  Result := Counted(TAtlasCommitSplitTextId.FileOne, TAtlasCommitSplitTextId.FileMany, ACount);
end;

/// <summary>„4 Commits“ bzw. „4 Änderungslisten“.</summary>
function PartCount(AKind: TAtlasVcsKind; ACount: Integer): string;
begin
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := Counted(TAtlasCommitSplitTextId.ListOne, TAtlasCommitSplitTextId.ListMany, ACount);
  end
  else
  begin
    Result := Counted(TAtlasCommitSplitTextId.CommitOne, TAtlasCommitSplitTextId.CommitMany, ACount);
  end;
end;

/// <summary>Pfad APath relativ zu ARoot, wenn er darunter liegt.</summary>
function Relative(const APath, ARoot: string): string;
var
  mRoot: string;
begin
  mRoot := ARoot.TrimRight(['/', '\']);
  Result := APath;
  if (mRoot <> '') and SameText(APath.Substring(0, mRoot.Length), mRoot) then
  begin
    Result := APath.Substring(mRoot.Length).TrimLeft(['/', '\']);
  end;
end;

/// <summary>Verschiedene Dateien der Blöcke ABlocks in der Reihenfolge des ersten Blocks; dieselbe Datei im Index und
/// daneben zählt einmal.</summary>
function PathsOf(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>): TArray<string>;
var
  mKnown: THashSet<string>;
  mBlock: Integer;
  mPath: string;
begin
  Result := nil;
  mKnown := THashSet<string>.Create;
  try
    for mBlock in ABlocks do
    begin
      mPath := AData.Files[AData.Blocks[mBlock].FileIndex].Path;
      if mKnown.Add(mPath) then
      begin
        Result := Result + [mPath];
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

/// <summary>Zeile der Gruppe AGroup.</summary>
function GroupRow(const AData: TAtlasCommitSplitData; AGroup: Integer;
  const ACommits: TArray<string>): TAtlasSplitRow;
var
  mBlocks, mFiles: string;
begin
  Result := Default(TAtlasSplitRow);
  Result.Kind := TAtlasSplitRowKind.Group;
  Result.Group := AGroup;
  Result.Blocks := AData.Skipped;
  if AGroup <> cAtlasSplitSkipped then
  begin
    Result.Blocks := AData.Groups[AGroup].Blocks;
  end;
  mBlocks := BlockCount(Length(Result.Blocks));
  mFiles := FileCount(Length(PathsOf(AData, Result.Blocks)));
  if AGroup = cAtlasSplitSkipped then
  begin
    Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Skip);
    if ACommits <> nil then
    begin
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Skipped);
    end;
  end
  else
  begin
    Result.Text := Format('%d  %s', [AGroup + 1, AData.Groups[AGroup].Title]);
  end;
  if (AGroup <> cAtlasSplitSkipped) and (AGroup <= High(ACommits)) and (ACommits[AGroup] <> '') then
  begin
    Result.Text := cDone + Result.Text;
    if AData.Kind <> TAtlasVcsKind.Svn then
    begin
      Result.Text := Result.Text + cSeparator + ACommits[AGroup].Substring(0, cShortHash);
    end;
  end;
  if AData.Kind <> TAtlasVcsKind.Svn then
  begin
    Result.Text := Result.Text + cSeparator + mBlocks;
  end;
  Result.Text := Result.Text + cSeparator + mFiles;
end;

/// <summary>Die ersten Einträge aus ANames mit Komma, bei mehr als cMaxNames mit der Zahl der übrigen.</summary>
function Enumerated(const ANames: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(ANames, 0, cMaxNames));
  if Length(ANames) > cMaxNames then
  begin
    Result := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.MoreNames, [Result, Length(ANames) - cMaxNames]);
  end;
end;

/// <summary>AText, dahinter der Text AId mit den Namen der Dateien APaths; ohne Dateien nur AText.</summary>
function WithFiles(const AText: string; AId: TAtlasCommitSplitTextId; const APaths: TArray<string>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  Result := AText;
  if APaths = nil then
  begin
    Exit;
  end;
  mNames := Copy(APaths);
  for mIndex := 0 to High(mNames) do
  begin
    mNames[mIndex] := ExtractFileName(ExcludeTrailingPathDelimiter(mNames[mIndex]));
  end;
  Result := Trim(AText + ' ' + TAtlasCommitSplitTexts.Fmt(AId, [Enumerated(mNames)]));
end;

/// <summary>AText, dahinter die seitdem geänderten Dateien aus AResult, wo der Stand davor liegt und was dort fehlt.
/// </summary>
function WithChanges(const AText: string; const AResult: TAtlasVcsSplitResult): string;
begin
  Result := WithFiles(AText, TAtlasCommitSplitTextId.FilesChanged, AResult.ChangedFiles);
  if AResult.Backup <> '' then
  begin
    Result := WithFiles(Result + ' ' + TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.BackupIn, [AResult.Backup]),
      TAtlasCommitSplitTextId.NotInBackup, AResult.NotInBackup);
  end;
end;

/// <summary>AText, dahinter, dass alles bzw. bis auf die geänderten Dateien alles wieder wie vorher ist.</summary>
function WithRestored(const AText: string; const AResult: TAtlasVcsSplitResult): string;
var
  mId: TAtlasCommitSplitTextId;
begin
  mId := TAtlasCommitSplitTextId.RestoredAll;
  if AResult.ChangedFiles <> nil then
  begin
    mId := TAtlasCommitSplitTextId.RestoredCommits;
  end;
  Result := WithChanges(AText + ' ' + TAtlasCommitSplitTexts.Text(mId), AResult);
end;

/// <summary>Meldung ohne Anlegen, weil sich eine Datei geändert hat.</summary>
function ChangedText(const AResult: TAtlasVcsSplitResult): string;
begin
  Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemChanged);
  if AResult.Details <> '' then
  begin
    Result := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ProblemChangedFile,
      [ExtractFileName(AResult.Details)]);
  end;
end;

/// <summary>Zeile einer Abhängigkeit der Gruppe AGroup von der Gruppe ANeeded mit den Bezeichnern ANames.</summary>
function NeedRow(AKind: TAtlasVcsKind; AGroup, ANeeded: Integer; const ANames: TArray<string>): TAtlasSplitRow;
var
  mNames: string;
begin
  mNames := Enumerated(ANames);
  Result := Default(TAtlasSplitRow);
  Result.Kind := TAtlasSplitRowKind.Need;
  Result.Group := AGroup;
  Result.Warning := (ANeeded = cAtlasSplitSkipped) or (ANeeded > AGroup);
  if ANeeded = cAtlasSplitSkipped then
  begin
    Result.Text := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.NeedSkipped, [mNames]);
  end
  else if ANeeded > AGroup then
  begin
    Result.Text := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.NeedLater,
      [mNames, TAtlasCommitSplitCells.PartName(AKind, ANeeded)]);
  end
  else
  begin
    Result.Text := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.NeedEarlier,
      [mNames, TAtlasCommitSplitCells.PartName(AKind, ANeeded)]);
  end;
end;

/// <summary>Abhängigkeiten der Gruppe AGroup, je anderer Gruppe eine Zeile in der Reihenfolge der Antwort.</summary>
function NeedRows(const AData: TAtlasCommitSplitData; AGroup: Integer): TArray<TAtlasSplitRow>;
var
  mNames: TDictionary<Integer, TArray<string>>;
  mOrder: TArray<Integer>;
  mNeed: TAtlasSplitNeed;
  mOwn: TArray<string>;
  mNeeded: Integer;
begin
  Result := nil;
  mOrder := nil;
  mNames := TDictionary<Integer, TArray<string>>.Create;
  try
    for mNeed in AData.Groups[AGroup].Needs do
    begin
      if not mNames.TryGetValue(mNeed.Group, mOwn) then
      begin
        mOwn := nil;
        mOrder := mOrder + [mNeed.Group];
      end;
      mNames.AddOrSetValue(mNeed.Group, mOwn + [mNeed.Name]);
    end;
    for mNeeded in mOrder do
    begin
      Result := Result + [NeedRow(AData.Kind, AGroup, mNeeded, mNames[mNeeded])];
    end;
  finally
    mNames.Free;
  end;
end;

/// <summary>„+2 −1“: neue und entfernte Zeilen von ABlock, „ganze Datei“ ohne Zeilen.</summary>
function LineCounts(const ABlock: TAtlasSplitBlock): string;
begin
  if ABlock.OldCount + ABlock.NewCount = 0 then
  begin
    Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.WholeFile);
  end
  else if ABlock.OldCount = 0 then
  begin
    Result := Format('+%d', [ABlock.NewCount]);
  end
  else if ABlock.NewCount = 0 then
  begin
    Result := Format('−%d', [ABlock.OldCount]);
  end
  else
  begin
    Result := Format('+%d −%d', [ABlock.NewCount, ABlock.OldCount]);
  end;
end;

/// <summary>Zeile des Blocks ABlock in der Gruppe AGroup.</summary>
function BlockRow(const AData: TAtlasCommitSplitData; AGroup, ABlock: Integer): TAtlasSplitRow;
var
  mBlock: TAtlasSplitBlock;
  mFile: TAtlasSplitFile;
begin
  mBlock := AData.Blocks[ABlock];
  mFile := AData.Files[mBlock.FileIndex];
  Result := Default(TAtlasSplitRow);
  Result.Kind := TAtlasSplitRowKind.Block;
  Result.Group := AGroup;
  Result.Blocks := TArray<Integer>.Create(ABlock);
  Result.Text := TAtlasCommitSplitCells.Place(AData, ABlock);
  if mBlock.Symbol <> '' then
  begin
    Result.Text := Result.Text + '  ' + mBlock.Symbol;
  end;
  Result.Text := Result.Text + cSeparator + LineCounts(mBlock);
  if mFile.OldPath <> '' then
  begin
    Result.Text := Result.Text + cSeparator + TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.WasNamed,
      [Relative(mFile.OldPath, AData.Root)]);
  end;
end;

/// <summary>Zeilen der Dateien einer Gruppe unter SVN.</summary>
function FileRows(const AData: TAtlasCommitSplitData; AGroup: Integer;
  const ABlocks: TArray<Integer>): TArray<TAtlasSplitRow>;
var
  mRows: TDictionary<Integer, Integer>;
  mBlock, mRow: Integer;
  mNew: TAtlasSplitRow;
begin
  Result := nil;
  mRows := TDictionary<Integer, Integer>.Create;
  try
    for mBlock in ABlocks do
    begin
      if not mRows.TryGetValue(AData.Blocks[mBlock].FileIndex, mRow) then
      begin
        mNew := Default(TAtlasSplitRow);
        mNew.Kind := TAtlasSplitRowKind.Block;
        mNew.Group := AGroup;
        mNew.Text := Relative(AData.Files[AData.Blocks[mBlock].FileIndex].Path, AData.Root);
        mRow := Length(Result);
        Result := Result + [mNew];
        mRows.Add(AData.Blocks[mBlock].FileIndex, mRow);
      end;
      Result[mRow].Blocks := Result[mRow].Blocks + [mBlock];
    end;
  finally
    mRows.Free;
  end;
  for mRow := 0 to High(Result) do
  begin
    Result[mRow].Text := Result[mRow].Text + cSeparator + BlockCount(Length(Result[mRow].Blocks));
  end;
end;

/// <summary>Zeilen unter der Gruppe AGroup mit den Blöcken ABlocks.</summary>
function BlockRows(const AData: TAtlasCommitSplitData; AGroup: Integer;
  const ABlocks: TArray<Integer>): TArray<TAtlasSplitRow>;
var
  mIndex: Integer;
begin
  if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Exit(FileRows(AData, AGroup, ABlocks));
  end;
  Result := nil;
  SetLength(Result, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    Result[mIndex] := BlockRow(AData, AGroup, ABlocks[mIndex]);
  end;
end;

/// <summary>Erste Zeilen der Meldung ADetails als eine Zeile ohne Punkt am Ende, höchstens cMaxDetails Zeichen.
/// </summary>
function ShortDetails(const ADetails: string): string;
begin
  Result := TTextLines.CollapseSpace(ADetails).TrimRight(['.']);
  if Result.Length > cMaxDetails then
  begin
    Result := Result.Substring(0, cMaxDetails) + ' …';
  end;
end;

{ TAtlasSplitNote }

class function TAtlasSplitNote.Create(ALevel: TAtlasSplitNoteLevel; const AText: string): TAtlasSplitNote;
begin
  Result.Level := ALevel;
  Result.Text := AText;
end;

{ TAtlasCommitSplitCells }

class function TAtlasCommitSplitCells.Rows(const AData: TAtlasCommitSplitData;
  const ACommits: TArray<string>): TArray<TAtlasSplitRow>;
var
  mGroup: Integer;
begin
  Result := nil;
  for mGroup := 0 to High(AData.Groups) do
  begin
    Result := Result + [GroupRow(AData, mGroup, ACommits)];
    if ACommits = nil then
    begin
      Result := Result + NeedRows(AData, mGroup);
    end;
    Result := Result + BlockRows(AData, mGroup, AData.Groups[mGroup].Blocks);
  end;
  // Davor ist „Nicht aufnehmen“ auch leer ein Ziel zum Ziehen.
  if (AData.Skipped <> nil) or ((ACommits = nil) and (AData.Blocks <> nil)) then
  begin
    Result := Result + [GroupRow(AData, cAtlasSplitSkipped, ACommits)];
    Result := Result + BlockRows(AData, cAtlasSplitSkipped, AData.Skipped);
  end;
end;

class function TAtlasCommitSplitCells.CreatedCount(const ACommits: TArray<string>): Integer;
var
  mCommit: string;
begin
  Result := 0;
  for mCommit in ACommits do
  begin
    if mCommit <> '' then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasCommitSplitCells.ApplyCaption(const AData: TAtlasCommitSplitData): string;
begin
  if AData.Groups = nil then
  begin
    Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ApplyNone);
  end
  else if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Result := Counted(TAtlasCommitSplitTextId.ApplyListOne, TAtlasCommitSplitTextId.ApplyListMany,
      Length(AData.Groups));
  end
  else
  begin
    Result := Counted(TAtlasCommitSplitTextId.ApplyOne, TAtlasCommitSplitTextId.ApplyMany, Length(AData.Groups));
  end;
end;

class function TAtlasCommitSplitCells.PartName(AKind: TAtlasVcsKind; AGroup: Integer): string;
begin
  if AGroup = cAtlasSplitSkipped then
  begin
    Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Skip);
  end
  else if AKind = TAtlasVcsKind.Svn then
  begin
    Result := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ListNumber, [AGroup + 1]);
  end
  else
  begin
    Result := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.CommitNumber, [AGroup + 1]);
  end;
end;

class function TAtlasCommitSplitCells.Place(const AData: TAtlasCommitSplitData; ABlock: Integer): string;
var
  mBlock: TAtlasSplitBlock;
begin
  mBlock := AData.Blocks[ABlock];
  Result := Relative(AData.Files[mBlock.FileIndex].Path, AData.Root);
  if mBlock.NewCount > 1 then
  begin
    Result := Format('%s:%d–%d', [Result, mBlock.NewStart + 1, mBlock.NewStart + mBlock.NewCount]);
  end
  else if mBlock.OldCount + mBlock.NewCount > 0 then
  begin
    Result := Format('%s:%d', [Result, mBlock.NewStart + 1]);
  end;
end;

class function TAtlasCommitSplitCells.Status(const AData: TAtlasCommitSplitData; const AName: string;
  const ACommits: TArray<string>): string;
var
  mGroup: TAtlasSplitGroup;
  mAll: TArray<Integer>;
begin
  Result := AName;
  if AData.Status <> TAtlasCommitSplitStatus.Ready then
  begin
    Exit;
  end;
  if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Result := Result + ' (SVN)';
  end
  else
  begin
    Result := Result + ' (Git)';
  end;
  if AData.Blocks = nil then
  begin
    Exit;
  end;
  mAll := AData.Skipped;
  for mGroup in AData.Groups do
  begin
    mAll := mAll + mGroup.Blocks;
  end;
  if ACommits = nil then
  begin
    Result := Result + cSeparator + BlockCount(Length(mAll)) + cSeparator + FileCount(Length(PathsOf(AData, mAll))) +
      cSeparator + PartCount(AData.Kind, Length(AData.Groups));
  end
  else
  begin
    Result := Result + cSeparator + PartCount(AData.Kind, CreatedCount(ACommits)) + cSeparator +
      TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.Remaining, [BlockCount(Length(AData.Skipped))]);
  end;
end;

class function TAtlasCommitSplitCells.EmptyText(const AData: TAtlasCommitSplitData): string;
begin
  Result := '';
  case AData.Status of
    TAtlasCommitSplitStatus.Ready:
      if AData.Blocks = nil then
      begin
        Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Empty);
      end;
    TAtlasCommitSplitStatus.NoVcs:
      Result := TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.NoProposal, [AData.Reason]);
    TAtlasCommitSplitStatus.Failed:
      Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Failed);
  else
    // Noch nichts geladen: Dafür hat das Fenster seinen eigenen Text.
  end;
end;

class function TAtlasCommitSplitCells.LoadingText(const AStage: string; ADone, ATotal: Integer): string;
var
  mText: TAtlasCommitSplitTextId;
begin
  if ATotal <= 0 then
  begin
    Exit(TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Loading));
  end;
  mText := TAtlasCommitSplitTextId.LoadingFiles;
  if AStage = 'symbols' then
  begin
    mText := TAtlasCommitSplitTextId.LoadingSymbols;
  end
  else if AStage = 'messages' then
  begin
    mText := TAtlasCommitSplitTextId.LoadingMessages;
  end;
  Result := TAtlasCommitSplitTexts.Fmt(mText, [ADone, ATotal]);
end;

class function TAtlasCommitSplitCells.DataNote(const AData: TAtlasCommitSplitData): TAtlasSplitNote;
var
  mGroup: Integer;
  mNeed: TAtlasSplitNeed;
begin
  for mGroup := 0 to High(AData.Groups) do
  begin
    for mNeed in AData.Groups[mGroup].Needs do
    begin
      if mNeed.Group > mGroup then
      begin
        Exit(TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning, TAtlasCommitSplitTexts.Fmt(
          TAtlasCommitSplitTextId.WarnLater, [PartName(AData.Kind, mGroup)])));
      end;
      if mNeed.Group = cAtlasSplitSkipped then
      begin
        Exit(TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning, TAtlasCommitSplitTexts.Fmt(
          TAtlasCommitSplitTextId.WarnSkipped, [PartName(AData.Kind, mGroup)])));
      end;
    end;
  end;
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Info, '');
  if AData.Stale then
  begin
    Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Stale);
  end
  else if (AData.Kind = TAtlasVcsKind.Svn) and (AData.Groups <> nil) then
  begin
    Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.SvnHint);
  end;
end;

class function TAtlasCommitSplitCells.CreatedNote(AKind: TAtlasVcsKind; ACount: Integer;
  const AResult: TAtlasVcsSplitResult): TAtlasSplitNote;
var
  mId: TAtlasCommitSplitTextId;
begin
  mId := TAtlasCommitSplitTextId.Created;
  if AKind = TAtlasVcsKind.Svn then
  begin
    mId := TAtlasCommitSplitTextId.CreatedLists;
  end;
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Info, '');
  if (ACount = 0) or (AResult.NeedFolder <> nil) then
  begin
    Result.Level := TAtlasSplitNoteLevel.Warning;
  end;
  if ACount > 0 then
  begin
    Result.Text := TAtlasCommitSplitTexts.Fmt(mId, [PartCount(AKind, ACount)]);
  end;
  if AResult.Skipped <> nil then
  begin
    Result.Text := Trim(Result.Text + ' ' + TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.LeftOut,
      [FileCount(Length(AResult.Skipped))]));
  end;
  Result.Text := WithFiles(Result.Text, TAtlasCommitSplitTextId.NeedFolder, AResult.NeedFolder);
end;

class function TAtlasCommitSplitCells.ApplyNote(AKind: TAtlasVcsKind;
  const AResult: TAtlasVcsSplitResult): TAtlasSplitNote;
var
  mPart, mDetails: string;
begin
  mPart := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Creating);
  if AResult.FailedCommit >= 0 then
  begin
    mPart := PartName(AKind, AResult.FailedCommit);
  end;
  mDetails := ShortDetails(AResult.Details);
  if mDetails = '' then
  begin
    mDetails := TAtlasVcsTools.ProgramName(AKind);
  end;
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Error, '');
  case AResult.Problem of
    TAtlasVcsSplitProblem.Changed:
      Result.Text := ChangedText(AResult);
    TAtlasVcsSplitProblem.Busy:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemBusy);
    TAtlasVcsSplitProblem.NoCommit:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemNoCommit);
    TAtlasVcsSplitProblem.HookChanged:
      Result.Text := WithRestored(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ProblemHook, [mPart]), AResult);
    TAtlasVcsSplitProblem.Interrupted:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemInterrupted);
    TAtlasVcsSplitProblem.NotRestored:
      Result.Text := WithChanges(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ProblemNotRestored,
        [mPart, mDetails]), AResult);
    TAtlasVcsSplitProblem.HeadMoved:
      Result.Text := WithChanges(TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemHeadMoved), AResult);
  else
    Result.Text := WithRestored(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ProblemRejected,
      [mPart, mDetails]), AResult);
  end;
end;

class function TAtlasCommitSplitCells.UndoNote(const AResult: TAtlasVcsSplitResult): TAtlasSplitNote;
begin
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Error, '');
  case AResult.Problem of
    TAtlasVcsSplitProblem.None:
      Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Info,
        WithChanges(TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Undone), AResult));
    TAtlasVcsSplitProblem.NotRestored:
      Result.Text := WithChanges(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.ProblemUndoStopped,
        [ShortDetails(AResult.Details)]), AResult);
    TAtlasVcsSplitProblem.Busy:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemBusy);
    TAtlasVcsSplitProblem.NotLatest:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemNotLatest);
    TAtlasVcsSplitProblem.Published:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemPublished);
    TAtlasVcsSplitProblem.IndexChanged:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemIndexChanged);
    TAtlasVcsSplitProblem.Nothing:
      Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemNothing);
  else
    Result.Text := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemUndo);
  end;
end;

class function TAtlasCommitSplitCells.OutcomeNote(AKind: TAtlasVcsKind;
  AOutcome: TAtlasVcsOutcome): TAtlasSplitNote;
var
  mId: TAtlasCommitSplitTextId;
begin
  case AOutcome of
    TAtlasVcsOutcome.ToolMissing:
      mId := TAtlasCommitSplitTextId.ReasonTool;
    TAtlasVcsOutcome.TimedOut:
      mId := TAtlasCommitSplitTextId.ReasonTimeout;
  else
    mId := TAtlasCommitSplitTextId.ReasonFailed;
  end;
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Error,
    TAtlasCommitSplitTexts.Fmt(mId, [TAtlasVcsTools.ProgramName(AKind)]));
end;

end.
