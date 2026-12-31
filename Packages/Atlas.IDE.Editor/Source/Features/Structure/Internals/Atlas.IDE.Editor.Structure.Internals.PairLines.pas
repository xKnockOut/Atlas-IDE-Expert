/// <summary>Klammer- und Blockpaare (#514), Blocklinien und Bänder lokaler Routinen (#1788) je Zeile in
/// Editorspalten.</summary>
/// <remarks>
/// Ohne VCL und Open Tools API. Ein Stand wird einmal gerechnet und nicht mehr geändert. Der Abgleich mit dem Text, den
/// der Editor gerade zeichnet (RunMarks, LineMatches), hält Farben und Linien aus fremden Zeilen heraus: Die IDE meldet
/// beim Neuzeichnen von Teilbereichen nicht immer die Zeile des Laufs.</remarks>
unit Atlas.IDE.Editor.Structure.Internals.PairLines;

interface

uses
  Atlas.Plugin.Editor.Contract.Pairs,
  Atlas.IDE.Editor.Framework.PairColors.RoutineNesting,
  Atlas.IDE.Editor.Structure.Contract.PairLines;

type
  TAtlasPairLines = class(TInterfacedObject, IAtlasPairLines)
  private
    FSource: TAtlasPairSource;
    FNesting: TAtlasRoutineNesting;
    /// <summary>Je Zeile der Text wie im Editor (Tabs aufgelöst), zum Abgleich der Läufe.</summary>
    FDisplay: TArray<string>;
    /// <summary>Je Zeile die Paare, Character als 1-basierte Editorspalte.</summary>
    FTokens: TArray<TArray<TAtlasPairToken>>;
    FGuides: TArray<TArray<TAtlasPairLineGuide>>;
    FBands: TArray<TAtlasRoutineBand>;
    /// <summary>Je Zeile das innerste Band aus FBands; -1 = keins.</summary>
    FBandOf: TArray<Integer>;
    /// <summary>Paare je Zeile aus ATokens, Besitzer nur nach FSource.Owners.</summary>
    procedure AddTokens(const ALines: TArray<string>; const ATokens: TArray<TAtlasPairToken>);
    /// <summary>Blocklinien je Zeile aus ABlocks.</summary>
    procedure AddGuides(const ALines: TArray<string>; const ABlocks: TArray<TAtlasPairBlock>);
  public
    /// <summary>Analyse von ASource.</summary>
    constructor Create(const ASource: TAtlasPairSource);
    /// <inheritdoc/>
    function Current(const ASource: TAtlasPairSource): Boolean;
    /// <inheritdoc/>
    function RunMarks(ALine: Integer; const AText: string; AColumn: Integer;
      out AMarks: TArray<TAtlasPairMark>): Boolean;
    /// <inheritdoc/>
    function Guides(ALine: Integer): TArray<TAtlasPairLineGuide>;
    /// <inheritdoc/>
    function LineMatches(ALine: Integer; const AText: string): Boolean;
    /// <inheritdoc/>
    function BandAt(ALine: Integer; out ADepth, ARoutine: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Guides,
  Atlas.Plugin.Editor.Pairs,
  Atlas.Text.Columns,
  Atlas.IDE.Editor.Structure.Internals.StickyPlan;

{ TAtlasPairLines }

constructor TAtlasPairLines.Create(const ASource: TAtlasPairSource);
var
  mLines: TArray<string>;
  mTokens: TArray<TAtlasPairToken>;
  mBlocks: TArray<TAtlasPairBlock>;
  mIndex: Integer;
begin
  inherited Create;
  FSource := ASource;
  FNesting := TAtlasRoutineNesting.Create(ASource.RoutineStyle, ASource.RoutineBand);
  mLines := ASource.Text.Split([#10]);
  SetLength(FDisplay, Length(mLines));
  for mIndex := 0 to High(mLines) do
  begin
    FDisplay[mIndex] := TTextColumns.DisplayLine(mLines[mIndex], ASource.TabWidth);
  end;
  mTokens := TAtlasPairs.Analyze(ASource.Text, mBlocks);
  AddTokens(mLines, mTokens);
  AddGuides(mLines, mBlocks);
  FBands := FNesting.Bands(mBlocks);
  FBandOf := TAtlasRoutineNesting.BandOfLines(FBands, Length(mLines));
end;

procedure TAtlasPairLines.AddTokens(const ALines: TArray<string>; const ATokens: TArray<TAtlasPairToken>);
var
  mTokens: TArray<TAtlasPairToken>;
  mToken: TAtlasPairToken;
  mCount: Integer;
begin
  mTokens := nil;
  SetLength(mTokens, Length(ATokens));
  mCount := 0;
  for mToken in ATokens do
  begin
    if (mToken.Line <= High(ALines)) and (FSource.Owners or not mToken.Owner) then
    begin
      // Spalte der IDE statt Zeichenindex.
      mTokens[mCount] := mToken;
      mTokens[mCount].Character := TTextColumns.ColumnOf(ALines[mToken.Line], mToken.Character, FSource.TabWidth);
      Inc(mCount);
    end;
  end;
  SetLength(mTokens, mCount);
  FTokens := TAtlasStickyPlan.PairsPerLine(mTokens, Length(ALines));
end;

procedure TAtlasPairLines.AddGuides(const ALines: TArray<string>; const ABlocks: TArray<TAtlasPairBlock>);
var
  mGuide: TAtlasGuide;
  mLineGuide: TAtlasPairLineGuide;
  mLine: Integer;
begin
  SetLength(FGuides, Length(ALines));
  for mGuide in TAtlasGuides.FromBlocks(ALines, ABlocks, FSource.TabWidth, FSource.Owners) do
  begin
    for mLine := mGuide.FirstLine to mGuide.LastLine do
    begin
      mLineGuide.Column := mGuide.Column;
      mLineGuide.Depth := mGuide.Depth;
      mLineGuide.Routine := mGuide.Routine;
      mLineGuide.First := mLine = mGuide.FirstLine;
      mLineGuide.Last := (mLine = mGuide.LastLine) and not mLineGuide.First;
      FGuides[mLine] := FGuides[mLine] + [mLineGuide];
    end;
  end;
end;

function TAtlasPairLines.Current(const ASource: TAtlasPairSource): Boolean;
begin
  Result := (ASource.Text = FSource.Text) and (ASource.Owners = FSource.Owners) and
    (TAtlasRoutineNesting.StyleOf(ASource.RoutineStyle) = FNesting.Style) and (ASource.RoutineBand = FNesting.Band);
end;

function TAtlasPairLines.RunMarks(ALine: Integer; const AText: string; AColumn: Integer;
  out AMarks: TArray<TAtlasPairMark>): Boolean;
var
  mToken: TAtlasPairToken;
  mMark: TAtlasPairMark;
  mColumn: Integer;
begin
  AMarks := nil;
  Result := (ALine >= 0) and (ALine <= High(FDisplay)) and TTextColumns.RunMatches(FDisplay[ALine], AText, AColumn);
  if not Result then
  begin
    Exit;
  end;
  for mToken in FTokens[ALine] do
  begin
    mMark.Token := mToken;
    for mColumn := mToken.Character to mToken.Character + mToken.Length - 1 do
    begin
      mMark.Index := mColumn - AColumn;
      if (mMark.Index >= 0) and (mMark.Index < Length(AText)) then
      begin
        AMarks := AMarks + [mMark];
      end;
    end;
  end;
end;

function TAtlasPairLines.Guides(ALine: Integer): TArray<TAtlasPairLineGuide>;
begin
  Result := nil;
  if (ALine >= 0) and (ALine <= High(FGuides)) then
  begin
    Result := FGuides[ALine];
  end;
end;

function TAtlasPairLines.LineMatches(ALine: Integer; const AText: string): Boolean;
begin
  Result := (ALine >= 0) and (ALine <= High(FDisplay)) and
    (TrimRight(TTextColumns.DisplayLine(AText, FSource.TabWidth)) = TrimRight(FDisplay[ALine]));
end;

function TAtlasPairLines.BandAt(ALine: Integer; out ADepth, ARoutine: Integer): Boolean;
begin
  ADepth := 0;
  ARoutine := 0;
  Result := (ALine >= 0) and (ALine <= High(FBandOf)) and (FBandOf[ALine] >= 0);
  if Result then
  begin
    ADepth := FBands[FBandOf[ALine]].Depth;
    ARoutine := FBands[FBandOf[ALine]].Routine;
  end;
end;

end.
