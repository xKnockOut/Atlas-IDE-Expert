/// <summary>Entscheidungen zu Merge-Konflikten im Editor (IAtlasConflictPlan).</summary>
/// <remarks>
/// Entscheidungen zu Merge-Konflikten (#1892): welche Zeile zu welcher Fassung gehört, Änderungen zu einem Knopf,
/// betroffene Dateien, Sprung zum nächsten Block und das Angebot nach dem letzten. Ohne VCL und Open Tools API,
/// damit die Tests sie ohne IDE prüfen.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Plan;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Entscheidungen zu Merge-Konflikten über den Blöcken aus Atlas.Text.ConflictMarkers.</summary>
  TAtlasConflictPlan = class(TInterfacedObject, IAtlasConflictPlan)
  public
    /// <inheritdoc/>
    function Blocks(const AText: string): TArray<TConflictBlock>;
    /// <inheritdoc/>
    function PartOf(const ABlocks: TArray<TConflictBlock>; ALine: Integer): TAtlasConflictPart;
    /// <inheritdoc/>
    function BlockStartingAt(const ABlocks: TArray<TConflictBlock>; ALine: Integer): Integer;
    /// <inheritdoc/>
    function Edits(const AText: string; ALine: Integer; AButton: TAtlasConflictButton): TArray<TLspTextEdit>;
    /// <inheritdoc/>
    function Rows(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>;
    /// <inheritdoc/>
    function Conflicted(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
    /// <inheritdoc/>
    function Listing(const AConflicted: TArray<string>;
      const AFound: TArray<TAtlasConflictFile>): TArray<TAtlasConflictFile>;
    /// <inheritdoc/>
    function WithOpen(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string;
      const ABlocks: TArray<TConflictBlock>): TArray<TAtlasConflictFile>;
    /// <inheritdoc/>
    function Count(const AFiles: TArray<TAtlasConflictFile>): Integer;
    /// <inheritdoc/>
    function Next(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string; ALine: Integer;
      out ASpot: TAtlasConflictSpot): Boolean;
    /// <inheritdoc/>
    function StrayLine(const AText: string): Integer;
    /// <inheritdoc/>
    function AfterResolving(const ASetting, AText: string; AConflicted: Boolean): TAtlasConflictResolve;
    /// <inheritdoc/>
    function ChecksBuild(AKind: TAtlasCompileKind; ABackground: Boolean): Boolean;
    /// <inheritdoc/>
    function BuildSources(const AFiles: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function FormsOf(const AFileName: string): TArray<string>;
    /// <inheritdoc/>
    function ProjectFileOf(const AFileName: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.VersionControl.Conflicts.Internals.Rows;

/// <summary>Index von AFileName in AFiles (Groß/klein egal); -1 ohne.</summary>
function IndexOfFile(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string): Integer;
begin
  for Result := 0 to High(AFiles) do
  begin
    if TPathKeys.Same(AFiles[Result].FileName, AFileName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Zeigt die IDE AFileName im Editor? Projektdateien nicht, für sie öffnet sie den Projektquelltext.</summary>
function IsShownAsText(const AFileName: string): Boolean;
begin
  Result := not MatchText(ExtractFileExt(AFileName), ['.dproj', '.groupproj']);
end;

{ TAtlasConflictPlan }

function TAtlasConflictPlan.Blocks(const AText: string): TArray<TConflictBlock>;
begin
  Result := TConflictMarkers.Find(AText);
end;

function TAtlasConflictPlan.PartOf(const ABlocks: TArray<TConflictBlock>; ALine: Integer): TAtlasConflictPart;
var
  mBlock: TConflictBlock;
begin
  Result := TAtlasConflictPart.None;
  for mBlock in ABlocks do
  begin
    if (ALine < mBlock.StartLine) or (ALine > mBlock.EndLine) then
    begin
      Continue;
    end;
    if (ALine = mBlock.StartLine) or (ALine = mBlock.BaseLine) or (ALine = mBlock.SeparatorLine) or
      (ALine = mBlock.EndLine) then
    begin
      Exit(TAtlasConflictPart.Marker);
    end;
    if ALine > mBlock.SeparatorLine then
    begin
      Exit(TAtlasConflictPart.Theirs);
    end;
    if (mBlock.BaseLine >= 0) and (ALine > mBlock.BaseLine) then
    begin
      Exit(TAtlasConflictPart.Base);
    end;
    Exit(TAtlasConflictPart.Mine);
  end;
end;

function TAtlasConflictPlan.BlockStartingAt(const ABlocks: TArray<TConflictBlock>; ALine: Integer): Integer;
begin
  for Result := 0 to High(ABlocks) do
  begin
    if ABlocks[Result].StartLine = ALine then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function TAtlasConflictPlan.Edits(const AText: string; ALine: Integer;
  AButton: TAtlasConflictButton): TArray<TLspTextEdit>;
const
  /// <summary>Fassung je Knopf zum Übernehmen.</summary>
  cChoices: array[TAtlasConflictButton.Mine..TAtlasConflictButton.Both] of TConflictChoice = (
    TConflictChoice.Mine, TConflictChoice.Theirs, TConflictChoice.Both);
var
  mBlocks: TArray<TConflictBlock>;
  mLines: TConflictLines;
  mEdit: TLspTextEdit;
  mIndex, mLineCount: Integer;
begin
  Result := nil;
  mBlocks := Blocks(AText);
  mIndex := BlockStartingAt(mBlocks, ALine);
  if (mIndex < 0) or (AButton = TAtlasConflictButton.Compare) then
  begin
    Exit;
  end;
  mLineCount := Length(TTextLines.SplitLines(AText));
  for mLines in TConflictMarkers.LinesToRemove(mBlocks[mIndex], cChoices[AButton]) do
  begin
    mEdit := Default(TLspTextEdit);
    mEdit.StartPos := TLspTextPosition.Create(mLines.First, 0);
    mEdit.EndPos := TLspTextPosition.Create(mLines.Next, 0);
    if mLines.Next >= mLineCount then
    begin
      // Die letzte Marke ohne Umbruch dahinter: Es gibt keine folgende Zeile.
      mEdit.EndPos := TLspTextPosition.Create(mBlocks[mIndex].EndLine, TConflictMarkers.EndLength(mBlocks[mIndex]));
    end;
    Result := Result + [mEdit];
  end;
end;

function TAtlasConflictPlan.Rows(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>;
begin
  Result := TAtlasConflictRows.Align(ABlock);
end;

function TAtlasConflictPlan.Conflicted(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mFiles: TList<string>;
  mChange: TAtlasVcsChange;
  mIndex: Integer;
begin
  mFiles := TList<string>.Create;
  try
    for mChange in AChanges do
    begin
      if mChange.Kind = TAtlasVcsChangeKind.Conflicted then
      begin
        mFiles.Add(mChange.Path);
      end;
    end;
    mFiles.Sort(TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareText(ALeft, ARight);
      end));
    for mIndex := mFiles.Count - 1 downto 1 do
    begin
      if TPathKeys.Same(mFiles[mIndex], mFiles[mIndex - 1]) then
      begin
        mFiles.Delete(mIndex);
      end;
    end;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

function TAtlasConflictPlan.Listing(const AConflicted: TArray<string>;
  const AFound: TArray<TAtlasConflictFile>): TArray<TAtlasConflictFile>;
var
  mIndex, mFound: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AConflicted));
  for mIndex := 0 to High(AConflicted) do
  begin
    Result[mIndex].FileName := AConflicted[mIndex];
    mFound := IndexOfFile(AFound, AConflicted[mIndex]);
    if mFound >= 0 then
    begin
      Result[mIndex].Lines := Copy(AFound[mFound].Lines);
    end;
  end;
end;

function TAtlasConflictPlan.WithOpen(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string;
  const ABlocks: TArray<TConflictBlock>): TArray<TAtlasConflictFile>;
var
  mIndex, mBlock: Integer;
begin
  Result := Copy(AFiles);
  mIndex := IndexOfFile(Result, AFileName);
  if (mIndex < 0) and ((ABlocks = nil) or (AFileName = '')) then
  begin
    Exit;
  end;
  if mIndex < 0 then
  begin
    mIndex := Length(Result);
    SetLength(Result, mIndex + 1);
    Result[mIndex].FileName := AFileName;
  end;
  // Eigenes Feld: Der Record in AFiles teilt sein Array.
  Result[mIndex].Lines := nil;
  SetLength(Result[mIndex].Lines, Length(ABlocks));
  for mBlock := 0 to High(ABlocks) do
  begin
    Result[mIndex].Lines[mBlock] := ABlocks[mBlock].StartLine;
  end;
end;

function TAtlasConflictPlan.Count(const AFiles: TArray<TAtlasConflictFile>): Integer;
var
  mFile: TAtlasConflictFile;
begin
  Result := 0;
  for mFile in AFiles do
  begin
    Inc(Result, Length(mFile.Lines));
  end;
end;

function TAtlasConflictPlan.Next(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string; ALine: Integer;
  out ASpot: TAtlasConflictSpot): Boolean;
var
  mAt, mStep, mFile, mLine: Integer;
begin
  ASpot := Default(TAtlasConflictSpot);
  mAt := IndexOfFile(AFiles, AFileName);
  if mAt >= 0 then
  begin
    for mLine in AFiles[mAt].Lines do
    begin
      if mLine > ALine then
      begin
        ASpot.FileName := AFiles[mAt].FileName;
        ASpot.Line := mLine;
        Exit(True);
      end;
    end;
  end;
  // Die übrigen Dateien reihum; zuletzt wieder die eigene von vorn.
  for mStep := 1 to Length(AFiles) do
  begin
    mFile := (mAt + mStep) mod Length(AFiles);
    if (AFiles[mFile].Lines <> nil) and IsShownAsText(AFiles[mFile].FileName) then
    begin
      ASpot.FileName := AFiles[mFile].FileName;
      ASpot.Line := AFiles[mFile].Lines[0];
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasConflictPlan.StrayLine(const AText: string): Integer;
var
  mLine: Integer;
begin
  Result := -1;
  for mLine in TConflictMarkers.StrayLines(AText) do
  begin
    if (Result < 0) or (mLine < Result) then
    begin
      Result := mLine;
    end;
  end;
end;

function TAtlasConflictPlan.AfterResolving(const ASetting, AText: string;
  AConflicted: Boolean): TAtlasConflictResolve;
const
  /// <summary>Wert von vcs.conflicts.markResolved: nie anbieten.</summary>
  cNever = 'never';
  /// <summary>Wert von vcs.conflicts.markResolved: ohne Frage markieren.</summary>
  cAlways = 'always';
begin
  Result := TAtlasConflictResolve.Skip;
  if not AConflicted or TConflictMarkers.HasMarkers(AText) or SameText(ASetting, cNever) then
  begin
    Exit;
  end;
  Result := TAtlasConflictResolve.Ask;
  if SameText(ASetting, cAlways) then
  begin
    Result := TAtlasConflictResolve.Mark;
  end;
end;

function TAtlasConflictPlan.ChecksBuild(AKind: TAtlasCompileKind; ABackground: Boolean): Boolean;
begin
  Result := not ABackground and not (AKind in [TAtlasCompileKind.Check, TAtlasCompileKind.Clean]);
end;

function TAtlasConflictPlan.BuildSources(const AFiles: TArray<string>): TArray<string>;
var
  mSources: TList<string>;
  mFile, mExtension: string;
begin
  mSources := TList<string>.Create;
  try
    for mFile in AFiles do
    begin
      mExtension := ExtractFileExt(mFile);
      if SameText(mExtension, '.dproj') then
      begin
        mSources.Add(ChangeFileExt(mFile, '.dpr'));
        mSources.Add(ChangeFileExt(mFile, '.dpk'));
      end
      else if SameText(mExtension, '.pas') or SameText(mExtension, '.inc') then
      begin
        mSources.Add(mFile);
        mSources.AddRange(FormsOf(mFile));
      end;
    end;
    Result := mSources.ToArray;
  finally
    mSources.Free;
  end;
end;

function TAtlasConflictPlan.FormsOf(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Result := TArray<string>.Create(ChangeFileExt(AFileName, '.dfm'), ChangeFileExt(AFileName, '.fmx'));
  end;
end;

function TAtlasConflictPlan.ProjectFileOf(const AFileName: string): string;
begin
  Result := '';
  if MatchText(ExtractFileExt(AFileName), ['.dpr', '.dpk']) then
  begin
    Result := ChangeFileExt(AFileName, '.dproj');
  end;
end;

end.
