/// <summary>Kommentare über dem Abschnitt eines Typs beim Ordnen der Rümpfe und der neue Text mit Herkunft je
/// Zeile.</summary>
/// <remarks>
/// Kommentare über dem Abschnitt eines Typs beim Ordnen der Rümpfe (#1835) und der neue Text mit Herkunft je Zeile.
/// </remarks>
unit Editing.MethodOrder.Headers;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TypeComments,
  Editing.MethodOrder.Types,
  Editing.MethodOrder.Blocks;

type
  /// <summary>Neuer Text mit der alten Zeile je Zeile (-1 = eingefügt).</summary>
  TOrderText = record
    Lines: TArray<string>;
    Origins: TArray<Integer>;
    // Belegte Einträge beim Aufbau mit Add; Close kürzt Lines und Origins darauf.
    Count: Integer;
    /// <summary>Hängt ALine mit der Herkunftszeile AOrigin an (-1 für neue Zeilen).</summary>
    procedure Add(const ALine: string; AOrigin: Integer);
    /// <summary>Beendet den Aufbau mit Add: Lines und Origins haben danach genau Count Einträge.</summary>
    procedure Close;
    /// <summary>Hängt die Zeilen des Rumpfs ABlock aus ALines mit ihrer Herkunft an.</summary>
    procedure AddBlock(const ALines: TArray<string>; const ABlock: TBlock);
    /// <summary>Stelle der alten Zeile AOrigin; -1 ohne.</summary>
    function IndexOf(AOrigin: Integer): Integer;
    /// <summary>Fügt ALines als neue Zeilen (Herkunft -1) an AIndex ein.</summary>
    procedure Insert(AIndex: Integer; const ALines: TArray<string>);
  end;

  /// <summary>Kommentar über dem Abschnitt eines Typs beim Ordnen (#1835).</summary>
  THeader = record
    TypeName: string;
    /// <summary>Fundstelle im alten Text; ohne bei einem neu angelegten.</summary>
    Comment: TTypeComment;
    /// <summary>Leerzeile hinter dem Kopf bzw. vor {$ENDREGION} im alten Text (fällt mit weg).</summary>
    OldGapAfter, OldGapBefore: Boolean;
    /// <summary>Kopfzeilen, wie sie wieder eingesetzt werden, und {$ENDREGION} ('' ohne).</summary>
    Lines: TArray<string>;
    EndLine: string;
    GapAfter, GapBefore: Boolean;
  end;

  THeaders = TArray<THeader>;

/// <summary>Setzt die Kommentare AHeaders vor den jeweils ersten Rumpf ihres Typs in AText.</summary>
procedure ApplyHeaders(var AText: TOrderText; const AHeaders: THeaders; const ABlocks: TBlocks);

/// <summary>Rümpfe mit Rang und Kommentaren der Typen; Regionen, die Typkommentare sind, halten nichts fest.
/// </summary>
function PreparedBlocks(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  out AHeaders: THeaders): TBlocks;

/// <summary>Zeilen der alten Kommentare (mit ihrer Leerzeile), die beim Neuaufbau wegfallen.</summary>
function SkipOf(const AHeaders: THeaders; ALineCount: Integer): TArray<Boolean>;

/// <summary>AText, bei AOptions.BlankLines mit angeglichenen Leerzeilen (SpacedText).</summary>
function FinalText(const ALines: TArray<string>; const AText: TOrderText; const ABlocks: TBlocks;
  const AOptions: TMethodOrderOptions): TOrderText;

/// <summary>Kommentar über dem ersten Rumpf ABlocks[AFirst]: getrennt durch Leerzeilen oder als oberster Teil der
/// Kommentare, die am Rumpf hängen (dann beginnt der Rumpf danach).</summary>
function CommentAbove(const ALines: TArray<string>; var ABlocks: TBlocks; AFirst, ALast: Integer;
  const ATypeName: string): TTypeComment;

/// <summary>Erster (nach Zeilen) und letzter Rumpf des Typs ATypeName in ABlocks; False ohne.</summary>
function TypeRange(const ABlocks: TBlocks; const ATypeName: string; out AFirst, ALast: Integer): Boolean;

/// <summary>Typen, deren Rümpfe alle neu sind (Strg+Umschalt+C, Atlas-Aktion): Kommentar in der eingestellten
/// Form anlegen bzw. den vorhandenen (etwa { TKunde } der IDE) in diese bringen.</summary>
procedure FreshHeaders(ATree: TSyntaxTree; const ALines: TArray<string>; const ABlocks, ANews: TBlocks;
  const AOptions: TMethodOrderOptions; var AHeaders: THeaders);

/// <summary>Index des Kommentars zum Typ ATypeName; -1 ohne.</summary>
function IndexOfHeader(const AHeaders: THeaders; const ATypeName: string): Integer;

/// <summary>Setzt die Zeilen von AHeader auf die Form AOptions.TypeComment.</summary>
procedure Restyle(var AHeader: THeader; const AOptions: TMethodOrderOptions; const ASummary: string);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Atlas.Common.Semantics.ClassCompletion,
  Atlas.Common.Pascal.BodySpacing;

type

  /// <summary>Einfügung eines Kommentarteils an einer Stelle des neuen Texts.</summary>
  THeaderInsert = record
    Index: Integer;
    /// <summary>Ende einer Region: kommt bei gleicher Stelle vor den Kopf des nächsten Typs.</summary>
    RegionEnd: Boolean;
    Lines: TArray<string>;
  end;

{ TOrderText }

procedure TOrderText.Add(const ALine: string; AOrigin: Integer);
begin
  // Je Zeile anhängen kopierte das Array jedes Mal; die Prüfung baut den Text je Typ neu auf.
  if Count = Length(Lines) then
  begin
    SetLength(Lines, 2 * Count + 64);
    SetLength(Origins, Length(Lines));
  end;
  Lines[Count] := ALine;
  Origins[Count] := AOrigin;
  Inc(Count);
end;

procedure TOrderText.Close;
begin
  SetLength(Lines, Count);
  SetLength(Origins, Count);
end;

procedure TOrderText.AddBlock(const ALines: TArray<string>; const ABlock: TBlock);
var
  mLine: Integer;
begin
  for mLine := ABlock.First to ABlock.Last do
  begin
    Add(ALines[mLine], mLine);
  end;
end;

function TOrderText.IndexOf(AOrigin: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Origins) do
  begin
    if Origins[mIndex] = AOrigin then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TOrderText.Insert(AIndex: Integer; const ALines: TArray<string>);
var
  mOrigins: TArray<Integer>;
  mIndex: Integer;
begin
  SetLength(mOrigins, Length(ALines));
  for mIndex := 0 to High(mOrigins) do
  begin
    mOrigins[mIndex] := -1;
  end;
  Lines := Copy(Lines, 0, AIndex) + ALines + Copy(Lines, AIndex, MaxInt);
  Origins := Copy(Origins, 0, AIndex) + mOrigins + Copy(Origins, AIndex, MaxInt);
  Count := Length(Lines);
end;

function IsBlank(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result := (ALine >= 0) and (ALine <= High(ALines)) and (Trim(ALines[ALine]) = '');
end;

/// <summary>Erster (nach Zeilen) und letzter Rumpf des Typs ATypeName in ABlocks; False ohne.</summary>
function TypeRange(const ABlocks: TBlocks; const ATypeName: string; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  AFirst := -1;
  ALast := -1;
  for mIndex := 0 to High(ABlocks) do
  begin
    if not SameText(ABlocks[mIndex].TypeName, ATypeName) then
    begin
      Continue;
    end;
    if (AFirst < 0) or (ABlocks[mIndex].First < ABlocks[AFirst].First) then
    begin
      AFirst := mIndex;
    end;
    if (ALast < 0) or (ABlocks[mIndex].Last > ABlocks[ALast].Last) then
    begin
      ALast := mIndex;
    end;
  end;
  Result := AFirst >= 0;
end;

/// <summary>Liegen in der Region AComment nur Rümpfe von ATypeName?</summary>
function RegionOnlyOf(const ABlocks: TBlocks; const AComment: TTypeComment; const ATypeName: string): Boolean;
var
  mBlock: TBlock;
begin
  for mBlock in ABlocks do
  begin
    if (mBlock.Header > AComment.First) and (mBlock.Header < AComment.RegionEnd) and
      not SameText(mBlock.TypeName, ATypeName) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Kommentar über dem ersten Rumpf ABlocks[AFirst]: getrennt durch Leerzeilen oder als oberster Teil der
/// Kommentare, die am Rumpf hängen (dann beginnt der Rumpf danach).</summary>
function CommentAbove(const ALines: TArray<string>; var ABlocks: TBlocks; AFirst, ALast: Integer;
  const ATypeName: string): TTypeComment;
var
  mLine: Integer;
begin
  Result := TTypeComments.Find(ALines, ABlocks[AFirst].First, ABlocks[ALast].Last, ATypeName);
  mLine := ABlocks[AFirst].First + 1;
  while not Result.Found and (mLine <= ABlocks[AFirst].Header) do
  begin
    Result := TTypeComments.Find(ALines, mLine, ABlocks[ALast].Last, ATypeName);
    if Result.Found and ((Result.Last <> mLine - 1) or (Result.First < ABlocks[AFirst].First)) then
    begin
      Result := TTypeComment.None;
    end;
    Inc(mLine);
  end;
  if Result.Found and (Result.Last >= ABlocks[AFirst].First) then
  begin
    ABlocks[AFirst].First := Result.Last + 1;
  end;
end;

function HeaderOf(const ALines: TArray<string>; const ATypeName: string; const AComment: TTypeComment): THeader;
begin
  Result := Default(THeader);
  Result.TypeName := ATypeName;
  Result.Comment := AComment;
  Result.Lines := Copy(ALines, AComment.First, AComment.Last - AComment.First + 1);
  Result.OldGapAfter := IsBlank(ALines, AComment.Last + 1);
  Result.GapAfter := Result.OldGapAfter;
  if AComment.Style = TTypeCommentStyle.Region then
  begin
    Result.EndLine := ALines[AComment.RegionEnd];
    Result.OldGapBefore := IsBlank(ALines, AComment.RegionEnd - 1);
    Result.GapBefore := Result.OldGapBefore;
  end;
end;

/// <summary>Kommentare über den Abschnitten der Typen in ABlocks; setzt den Anfang eines Rumpfs hinter einen
/// Kommentar, der an ihm hängt.</summary>
function DetectHeaders(const ALines: TArray<string>; var ABlocks: TBlocks): THeaders;
var
  mDone: TDictionary<string, Boolean>;
  mBlock: TBlock;
  mFirst, mLast: Integer;
  mComment: TTypeComment;
begin
  Result := nil;
  mDone := TDictionary<string, Boolean>.Create;
  try
    for mBlock in Copy(ABlocks) do
    begin
      if mDone.ContainsKey(LowerCase(mBlock.TypeName)) then
      begin
        Continue;
      end;
      mDone.Add(LowerCase(mBlock.TypeName), True);
      TypeRange(ABlocks, mBlock.TypeName, mFirst, mLast);
      mComment := CommentAbove(ALines, ABlocks, mFirst, mLast, mBlock.TypeName);
      if mComment.Found and ((mComment.Style <> TTypeCommentStyle.Region) or
        RegionOnlyOf(ABlocks, mComment, mBlock.TypeName)) then
      begin
        Result := Result + [HeaderOf(ALines, mBlock.TypeName, mComment)];
      end;
    end;
  finally
    mDone.Free;
  end;
end;

/// <summary>Zeilen der Regionen, die Typkommentare sind; nil ohne.</summary>
function IgnoreOf(const AHeaders: THeaders; ALineCount: Integer): TArray<Boolean>;
var
  mHeader: THeader;
begin
  Result := nil;
  for mHeader in AHeaders do
  begin
    if mHeader.Comment.Style = TTypeCommentStyle.Region then
    begin
      SetLength(Result, ALineCount);
      Result[mHeader.Comment.First] := True;
      Result[mHeader.Comment.RegionEnd] := True;
    end;
  end;
end;

/// <summary>Zeilen der alten Kommentare (mit ihrer Leerzeile), die beim Neuaufbau wegfallen.</summary>
function SkipOf(const AHeaders: THeaders; ALineCount: Integer): TArray<Boolean>;
var
  mHeader: THeader;
  mLine: Integer;
begin
  SetLength(Result, ALineCount);
  for mHeader in AHeaders do
  begin
    if not mHeader.Comment.Found then
    begin
      Continue;
    end;
    for mLine := mHeader.Comment.First to mHeader.Comment.Last do
    begin
      Result[mLine] := True;
    end;
    Result[mHeader.Comment.Last + 1] := Result[mHeader.Comment.Last + 1] or mHeader.OldGapAfter;
    if mHeader.Comment.RegionEnd >= 0 then
    begin
      Result[mHeader.Comment.RegionEnd] := True;
      Result[mHeader.Comment.RegionEnd - 1] := Result[mHeader.Comment.RegionEnd - 1] or mHeader.OldGapBefore;
    end;
  end;
end;

/// <summary>Stelle des ersten (AFirst) bzw. hinter dem letzten Rumpf von ATypeName im neuen Text; -1 ohne.</summary>
function TypeEdge(const AText: TOrderText; const ABlocks: TBlocks; const ATypeName: string; AFirst: Boolean): Integer;
var
  mBlock: TBlock;
  mIndex: Integer;
begin
  Result := -1;
  for mBlock in ABlocks do
  begin
    if not SameText(mBlock.TypeName, ATypeName) then
    begin
      Continue;
    end;
    if AFirst then
    begin
      mIndex := AText.IndexOf(mBlock.First);
      if (mIndex >= 0) and ((Result < 0) or (mIndex < Result)) then
      begin
        Result := mIndex;
      end;
    end
    else
    begin
      Result := Max(Result, AText.IndexOf(mBlock.Last) + 1);
    end;
  end;
end;

function InsertOf(AIndex: Integer; ARegionEnd: Boolean; const ALines: TArray<string>): THeaderInsert;
begin
  Result.Index := AIndex;
  Result.RegionEnd := ARegionEnd;
  Result.Lines := ALines;
end;

/// <summary>Einfügungen der Kommentare AHeaders vor den ersten bzw. hinter den letzten Rumpf ihres Typs.</summary>
function HeaderInserts(const AText: TOrderText; const AHeaders: THeaders; const ABlocks: TBlocks):
  TArray<THeaderInsert>;
var
  mHeader: THeader;
  mIndex: Integer;
  mLines: TArray<string>;
begin
  Result := nil;
  for mHeader in AHeaders do
  begin
    mIndex := TypeEdge(AText, ABlocks, mHeader.TypeName, True);
    if (mIndex < 0) or (mHeader.Lines = nil) then
    begin
      Continue;
    end;
    mLines := mHeader.Lines;
    if mHeader.GapAfter then
    begin
      mLines := mLines + [''];
    end;
    Result := Result + [InsertOf(mIndex, False, mLines)];
    if mHeader.EndLine <> '' then
    begin
      mLines := TArray<string>.Create(mHeader.EndLine);
      if mHeader.GapBefore then
      begin
        mLines := TArray<string>.Create('', mHeader.EndLine);
      end;
      Result := Result + [InsertOf(TypeEdge(AText, ABlocks, mHeader.TypeName, False), True, mLines)];
    end;
  end;
end;

/// <summary>Soll AInsert vor AOther eingesetzt werden? Von hinten nach vorn; bei gleicher Stelle das Ende einer
/// Region zuletzt, damit es vor dem Kopf des nächsten Typs steht.</summary>
function InsertsEarlier(const AInsert, AOther: THeaderInsert): Boolean;
begin
  Result := (AInsert.Index > AOther.Index) or ((AInsert.Index = AOther.Index) and not AInsert.RegionEnd and
    AOther.RegionEnd);
end;

/// <summary>Setzt die Kommentare AHeaders vor den jeweils ersten Rumpf ihres Typs in AText.</summary>
procedure ApplyHeaders(var AText: TOrderText; const AHeaders: THeaders; const ABlocks: TBlocks);
var
  mInserts: TArray<THeaderInsert>;
  mIndex, mTarget: Integer;
  mItem: THeaderInsert;
begin
  mInserts := HeaderInserts(AText, AHeaders, ABlocks);
  for mIndex := 1 to High(mInserts) do
  begin
    mItem := mInserts[mIndex];
    mTarget := mIndex - 1;
    while (mTarget >= 0) and InsertsEarlier(mItem, mInserts[mTarget]) do
    begin
      mInserts[mTarget + 1] := mInserts[mTarget];
      Dec(mTarget);
    end;
    mInserts[mTarget + 1] := mItem;
  end;
  for mItem in mInserts do
  begin
    AText.Insert(mItem.Index, mItem.Lines);
  end;
end;

/// <summary>Rümpfe mit Rang und Kommentaren der Typen; Regionen, die Typkommentare sind, halten nichts fest.
/// </summary>
function PreparedBlocks(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  out AHeaders: THeaders): TBlocks;
var
  mIgnore: TArray<Boolean>;
begin
  Result := CollectBlocks(ATree, AText, ALines, nil);
  AHeaders := DetectHeaders(ALines, Result);
  mIgnore := IgnoreOf(AHeaders, Length(ALines));
  if mIgnore <> nil then
  begin
    Result := CollectBlocks(ATree, AText, ALines, mIgnore);
    AHeaders := DetectHeaders(ALines, Result);
  end;
end;

/// <summary>Zeilen von AText, die nicht aus ALines stammen, aber Inhalt haben: Beginnt bzw. endet hier ein
/// eingefügter Abschnitt (Typkommentar, {$ENDREGION})?</summary>
function InsertedEdge(const AText: TOrderText; AIndex, AStep: Integer): Boolean;
var
  mNeighbour: Integer;
begin
  mNeighbour := AIndex + AStep;
  Result := (mNeighbour < 0) or (mNeighbour > High(AText.Lines)) or (AText.Origins[mNeighbour] >= 0) or
    (Trim(AText.Lines[mNeighbour]) = '');
end;

type
  /// <summary>Grenzen der Rümpfe im neuen Text für TBodySpacing (#1839).</summary>
  TBodyEdges = record
    Starts, Ends: TArray<Boolean>;
    /// <summary>Zeilen von ALines, die in einem Rumpf liegen.</summary>
    Inside: TArray<Boolean>;
    procedure Mark(const ALines: TArray<string>; const AText: TOrderText; const ABlocks: TBlocks);
    /// <summary>Erweitert AFirst bis ALast auf ganze Rümpfe: Der geänderte Bereich endet oft mitten in einem
    /// (gleiche Zeilen am Ende).</summary>
    procedure Widen(const AText: TOrderText; var AFirst, ALast: Integer);
  end;

{ TBodyEdges }

procedure TBodyEdges.Mark(const ALines: TArray<string>; const AText: TOrderText; const ABlocks: TBlocks);
var
  mIsFirst, mIsLast: TArray<Boolean>;
  mBlock: TBlock;
  mIndex, mOrigin: Integer;
begin
  SetLength(mIsFirst, Length(ALines));
  SetLength(mIsLast, Length(ALines));
  SetLength(Inside, Length(ALines));
  for mBlock in ABlocks do
  begin
    mIsFirst[mBlock.First] := True;
    mIsLast[mBlock.Last] := True;
    for mIndex := mBlock.First to mBlock.Last do
    begin
      Inside[mIndex] := True;
    end;
  end;
  SetLength(Starts, Length(AText.Lines));
  SetLength(Ends, Length(AText.Lines));
  for mIndex := 0 to High(AText.Lines) do
  begin
    mOrigin := AText.Origins[mIndex];
    if mOrigin >= 0 then
    begin
      Starts[mIndex] := mIsFirst[mOrigin];
      Ends[mIndex] := mIsLast[mOrigin];
    end
    else if Trim(AText.Lines[mIndex]) <> '' then
    begin
      Starts[mIndex] := InsertedEdge(AText, mIndex, -1);
      Ends[mIndex] := InsertedEdge(AText, mIndex, 1);
    end;
  end;
end;

procedure TBodyEdges.Widen(const AText: TOrderText; var AFirst, ALast: Integer);
begin
  while (AFirst > 0) and (AFirst <= High(AText.Lines)) and not Starts[AFirst] and (AText.Origins[AFirst] >= 0) and
    Inside[AText.Origins[AFirst]] do
  begin
    Dec(AFirst);
  end;
  while (ALast >= 0) and (ALast < High(AText.Lines)) and not Ends[ALast] and (AText.Origins[ALast] >= 0) and
    Inside[AText.Origins[ALast]] do
  begin
    Inc(ALast);
  end;
end;

/// <summary>AText mit angeglichenen Leerzeilen (#1839) an den Grenzen der Rümpfe ABlocks und der eingefügten
/// Kommentare, soweit sie den gegenüber ALines geänderten Bereich berühren.</summary>
function SpacedText(const ALines: TArray<string>; const AText: TOrderText; const ABlocks: TBlocks): TOrderText;
var
  mEdges: TBodyEdges;
  mSources: TArray<Integer>;
  mSpaced: TArray<string>;
  mFirst, mLast, mIndex, mOrigin: Integer;
begin
  Result := AText;
  if not TBodySpacing.ChangedRange(ALines, AText.Lines, mFirst, mLast) then
  begin
    Exit;
  end;
  mEdges := Default(TBodyEdges);
  mEdges.Mark(ALines, AText, ABlocks);
  mEdges.Widen(AText, mFirst, mLast);
  mSpaced := TBodySpacing.Spaced(AText.Lines, mEdges.Starts, mEdges.Ends, mFirst, mLast, mSources);
  Result := Default(TOrderText);
  for mIndex := 0 to High(mSpaced) do
  begin
    mOrigin := -1;
    if mSources[mIndex] >= 0 then
    begin
      mOrigin := AText.Origins[mSources[mIndex]];
    end;
    Result.Add(mSpaced[mIndex], mOrigin);
  end;
  Result.Close;
end;

/// <summary>AText, bei AOptions.BlankLines mit angeglichenen Leerzeilen (SpacedText).</summary>
function FinalText(const ALines: TArray<string>; const AText: TOrderText; const ABlocks: TBlocks;
  const AOptions: TMethodOrderOptions): TOrderText;
begin
  Result := AText;
  if AOptions.BlankLines then
  begin
    Result := SpacedText(ALines, AText, ABlocks);
  end;
end;

/// <summary>Sind alle Rümpfe von ATypeName in ABlocks neu (ANews)?</summary>
function AllNew(const ABlocks, ANews: TBlocks; const ATypeName: string): Boolean;
var
  mBlock: TBlock;
begin
  for mBlock in ABlocks do
  begin
    if SameText(mBlock.TypeName, ATypeName) and (IndexOfBlock(ANews, mBlock) < 0) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function IndexOfHeader(const AHeaders: THeaders; const ATypeName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AHeaders) do
  begin
    if SameText(AHeaders[mIndex].TypeName, ATypeName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Setzt die Zeilen von AHeader auf die Form AOptions.TypeComment.</summary>
procedure Restyle(var AHeader: THeader; const AOptions: TMethodOrderOptions; const ASummary: string);
begin
  AHeader.Lines := TTypeComments.Header(AOptions.TypeComment, AHeader.TypeName, ASummary, AOptions.LineLength);
  AHeader.EndLine := '';
  AHeader.GapAfter := AOptions.TypeComment <> TTypeCommentStyle.Region;
  AHeader.GapBefore := False;
  if AOptions.TypeComment = TTypeCommentStyle.Region then
  begin
    AHeader.EndLine := TTypeComments.cRegionEndText;
  end;
end;

/// <summary>Typen, deren Rümpfe alle neu sind (Strg+Umschalt+C, Atlas-Aktion): Kommentar in der eingestellten
/// Form anlegen bzw. den vorhandenen (etwa { TKunde } der IDE) in diese bringen.</summary>
procedure FreshHeaders(ATree: TSyntaxTree; const ALines: TArray<string>; const ABlocks, ANews: TBlocks;
  const AOptions: TMethodOrderOptions; var AHeaders: THeaders);
var
  mBlock: TBlock;
  mIndex: Integer;
  mHeader: THeader;
  mUnit: TUnitIndex;
begin
  if AOptions.TypeComment = TTypeCommentStyle.Off then
  begin
    Exit;
  end;
  mUnit := TIndexExtractor.Extract(ATree, '');
  for mBlock in ANews do
  begin
    mIndex := IndexOfHeader(AHeaders, mBlock.TypeName);
    if not AllNew(ABlocks, ANews, mBlock.TypeName) or
      ((mIndex >= 0) and (AHeaders[mIndex].Comment.Style = AOptions.TypeComment)) then
    begin
      Continue;
    end;
    if mIndex < 0 then
    begin
      mHeader := Default(THeader);
      mHeader.TypeName := mBlock.TypeName;
      mHeader.Comment := TTypeComment.None;
      AHeaders := AHeaders + [mHeader];
      mIndex := High(AHeaders);
    end;
    Restyle(AHeaders[mIndex], AOptions, TTypeShape.Read(mUnit, ALines, mBlock.TypeName).Summary);
    // Je Typ nur einmal.
    AHeaders[mIndex].Comment.Style := AOptions.TypeComment;
  end;
end;

end.
