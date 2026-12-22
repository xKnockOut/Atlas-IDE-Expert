/// <summary>Vergleicht zwei Stände derselben Unit nach Klassen und Methoden statt nach Zeilen (#2055,
/// „Atlas-Vergleich“).</summary>
/// <remarks>
/// Vergleich zweier Stände derselben Unit nach Klassen und Methoden statt nach Zeilen (#2055, „Atlas-Vergleich“).
/// Beide Stände werden mit TDeclarationParts in Teile oberster Ebene zerlegt (Typen samt Klassendeklaration,
/// Routinen und Methodenrümpfe, Konstanten, Variablen, initialization/finalization). Schlüssel ist Art, Abschnitt
/// (interface, implementation, Rumpf) und Name samt Parametertypen, so bleiben Überladungen getrennt.
///
/// - Gleich und verschoben: gleicher Text (Zeilenenden und Leerzeichen am Zeilenende zählen nicht). Verschoben
///   ist, was nicht zur längsten Folge der gemeinsamen Teile in gleicher Reihenfolge gehört.
/// - Geändert: gleicher Schlüssel, anderer Text; Relocated sagt, ob er zugleich verschoben wurde.
/// - Neu und entfernt; ein entfernter und ein neuer Teil derselben Art mit fast gleichem Rumpf
///   (TSymbolSimilarity) werden zu einem Eintrag „umbenannt“.
/// - Lässt sich ein Stand nicht fehlerfrei parsen, ist Parsed False und Entries leer: Der Aufrufer fällt auf den
///   Zeilenvergleich zurück.
///
/// Reihenfolge der Einträge: Teile des neuen Stands in ihrer Reihenfolge, danach die entfernten in alter Reihenfolge.
/// Den Zeilenvergleich eines Eintrags liefert TTextDiff über OldSide.Text und NewSide.Text.</remarks>
unit Atlas.Common.History.StructuredDiff;

interface

uses
  Atlas.Common.History.PartMatching,
  Atlas.Common.Pascal.DeclarationParts;

type
{$SCOPEDENUMS ON}
  TStructuredState = (Same, Moved, Changed, Added, Removed, Renamed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Teil in einem der beiden Stände.</summary>
  TStructuredSide = record
    /// <summary>Name wie deklariert (TFoo.Bar).</summary>
    Name: string;
    /// <summary>Erste und letzte Zeile ab 0, samt Kommentaren über der Deklaration.</summary>
    StartLine: Integer;
    EndLine: Integer;
    /// <summary>Quelltext des Teils.</summary>
    Text: string;
  end;

  TStructuredEntry = record
    State: TStructuredState;
    Kind: TDeclarationPartKind;
    /// <summary>Name auf oberster Ebene (TFoo bei TFoo.Bar), zum Gruppieren im Baum.</summary>
    Owner: string;
    /// <summary>Anzeigename: neuer Name, bei entfernten Teilen der alte.</summary>
    Name: string;
    /// <summary>Schlüssel der Zuordnung: Art, Abschnitt, Name und Parametertypen in Kleinschreibung.</summary>
    Key: string;
    /// <summary>Steht in beiden Ständen an anderer Stelle (bei Same nie, bei Moved immer).</summary>
    Relocated: Boolean;
    /// <summary>Bei Renamed die Ähnlichkeit der Rümpfe (0–1), sonst 0.</summary>
    Similarity: Double;
    HasOld: Boolean;
    HasNew: Boolean;
    OldSide: TStructuredSide;
    NewSide: TStructuredSide;
  end;

  TStructuredDiffResult = record
    /// <summary>Beide Stände ließen sich fehlerfrei parsen; sonst ist Entries leer.</summary>
    Parsed: Boolean;
    Entries: TArray<TStructuredEntry>;
    /// <summary>Zahl der Einträge im Zustand AState (für die Kopfzeile).</summary>
    function Count(AState: TStructuredState): Integer;
  end;

  TStructuredDiff = class
  public const
    /// <summary>Ab dieser Ähnlichkeit der Rümpfe gilt ein entfernter und ein neuer Teil als umbenannt.</summary>
    cRenameSimilarity = TPartMatching.cRenameSimilarity;
  public
    /// <summary>Vergleicht AOldText mit ANewText (zwei Stände derselben Unit).</summary>
    class function Compare(const AOldText, ANewText: string): TStructuredDiffResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

type
  /// <summary>Teil eines Stands mit Schlüssel und vergleichbarem Text.</summary>
  TComparedPart = record
    Part: TDeclarationPart;
    Key: string;
    Side: TStructuredSide;
    /// <summary>Text ohne Leerzeichen am Zeilenende, Zeilen durch LF getrennt.</summary>
    Normalized: string;
  end;

  /// <summary>Zerlegung und Zuordnung beider Stände.</summary>
  TStructuredMatcher = class
  private
    FOld: TArray<TComparedPart>;
    FNew: TArray<TComparedPart>;
    /// <summary>Je Teil des neuen Stands sein Gegenstück im alten.</summary>
    FMatches: TArray<TPartMatch>;
    /// <summary>Je Teil des alten Stands, ob er einem neuen zugeordnet ist.</summary>
    FOldMatched: TArray<Boolean>;
    /// <summary>Je Teil des neuen Stands seine Lage gegenüber dem alten.</summary>
    FMoves: TArray<TPartMove>;
    class function Decompose(const AText: string; out AParts: TArray<TComparedPart>): Boolean; static;
    class function KeyOf(const AText: string; const APart: TDeclarationPart): string; static;
    class function ParamTypes(const AHeader: string): string; static;
    procedure Match;
    function EntryOfNew(AIndex: Integer): TStructuredEntry;
    function EntryOfOld(AIndex: Integer): TStructuredEntry;
  public
    function Run(const AOldText, ANewText: string; out AEntries: TArray<TStructuredEntry>): Boolean;
  end;

const
  /// <summary>Abschnitt im Schlüssel: Rumpf, interface, implementation.</summary>
  cSectionBody = 'body';
  cSectionInterface = 'interface';
  cSectionImplementation = 'implementation';

{ TStructuredDiffResult }

function TStructuredDiffResult.Count(AState: TStructuredState): Integer;
var
  mEntry: TStructuredEntry;
begin
  Result := 0;
  for mEntry in Entries do
  begin
    if mEntry.State = AState then
    begin
      Inc(Result);
    end;
  end;
end;

{ TStructuredMatcher }

class function TStructuredMatcher.ParamTypes(const AHeader: string): string;
var
  mOpen, mIndex, mDepth: Integer;
begin
  Result := '';
  mOpen := Pos('(', AHeader);
  if mOpen = 0 then
  begin
    Exit;
  end;
  mDepth := 0;
  mIndex := mOpen;
  while mIndex <= Length(AHeader) do
  begin
    case AHeader[mIndex] of
      '(': Inc(mDepth);
      ')': Dec(mDepth);
    end;
    if mDepth = 0 then
    begin
      Break;
    end;
    Inc(mIndex);
  end;
  Result := string.Join(',', TStructuredParts.ParamTypes(Copy(AHeader, mOpen + 1, mIndex - mOpen - 1)))
    .ToLower.Replace(' ', '', [rfReplaceAll]);
end;

class function TStructuredMatcher.KeyOf(const AText: string; const APart: TDeclarationPart): string;
var
  mSection, mParams: string;
begin
  if APart.IsBody then
  begin
    mSection := cSectionBody;
  end
  else if APart.InInterface then
  begin
    mSection := cSectionInterface;
  end
  else
  begin
    mSection := cSectionImplementation;
  end;
  mParams := '';
  if APart.Kind = TDeclarationPartKind.Routine then
  begin
    mParams := '(' + ParamTypes(Copy(AText, APart.DeclOffset + 1, APart.HeaderEndOffset - APart.DeclOffset)) + ')';
  end;
  Result := Format('%d|%s|%s%s', [Ord(APart.Kind), mSection, APart.Name.ToLower, mParams]);
end;

class function TStructuredMatcher.Decompose(const AText: string; out AParts: TArray<TComparedPart>): Boolean;
var
  mTree: TSyntaxTree;
  mParts: TArray<TDeclarationPart>;
  mSeen: TDictionary<string, Integer>;
  mIndex, mCount: Integer;
begin
  AParts := nil;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := Length(mTree.Diagnostics) = 0;
    if not Result then
    begin
      Exit;
    end;
    mParts := TDeclarationParts.Collect(mTree);
  finally
    mTree.Free;
  end;
  SetLength(AParts, Length(mParts));
  mSeen := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(mParts) do
    begin
      AParts[mIndex].Part := mParts[mIndex];
      AParts[mIndex].Key := KeyOf(AText, mParts[mIndex]);
      // Gleicher Schlüssel zweimal (etwa in Zweigen von $IFDEF): der zweite bekommt eine laufende Nummer.
      mSeen.TryGetValue(AParts[mIndex].Key, mCount);
      mSeen.AddOrSetValue(AParts[mIndex].Key, mCount + 1);
      if mCount > 0 then
      begin
        AParts[mIndex].Key := AParts[mIndex].Key + '#' + IntToStr(mCount + 1);
      end;
      AParts[mIndex].Side.Name := mParts[mIndex].Name;
      AParts[mIndex].Side.StartLine := mParts[mIndex].StartLine;
      AParts[mIndex].Side.EndLine := mParts[mIndex].EndLine;
      AParts[mIndex].Side.Text := Copy(AText, mParts[mIndex].StartOffset + 1,
        mParts[mIndex].EndOffset - mParts[mIndex].StartOffset);
      AParts[mIndex].Normalized := TStructuredParts.Normalize(AParts[mIndex].Side.Text);
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Teile AParts für die Zuordnung; umbenannt gilt nur unter Teilen derselben Art.</summary>
function MatchPartsOf(const AParts: TArray<TComparedPart>): TArray<TMatchPart>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AParts));
  for mIndex := 0 to High(AParts) do
  begin
    Result[mIndex] := Default(TMatchPart);
    Result[mIndex].Key := AParts[mIndex].Key;
    Result[mIndex].Group := Ord(AParts[mIndex].Part.Kind);
    Result[mIndex].Body := AParts[mIndex].Side.Text;
  end;
end;

procedure TStructuredMatcher.Match;
var
  mOldIndexes: TArray<Integer>;
  mIndex: Integer;
begin
  FMatches := TPartMatching.Match(MatchPartsOf(FOld), MatchPartsOf(FNew));
  SetLength(FOldMatched, Length(FOld));
  SetLength(mOldIndexes, Length(FNew));
  for mIndex := 0 to High(FNew) do
  begin
    mOldIndexes[mIndex] := FMatches[mIndex].Old;
    if FMatches[mIndex].Old >= 0 then
    begin
      FOldMatched[FMatches[mIndex].Old] := True;
    end;
  end;
  FMoves := TPartMatching.Moves(mOldIndexes);
end;

function TStructuredMatcher.EntryOfNew(AIndex: Integer): TStructuredEntry;
var
  mOld: Integer;
begin
  Result := Default(TStructuredEntry);
  Result.Kind := FNew[AIndex].Part.Kind;
  Result.Owner := FNew[AIndex].Part.Owner;
  Result.Name := FNew[AIndex].Side.Name;
  Result.Key := FNew[AIndex].Key;
  Result.HasNew := True;
  Result.NewSide := FNew[AIndex].Side;
  mOld := FMatches[AIndex].Old;
  if mOld < 0 then
  begin
    Result.State := TStructuredState.Added;
    Exit;
  end;
  Result.HasOld := True;
  Result.OldSide := FOld[mOld].Side;
  Result.Relocated := FMoves[AIndex] <> TPartMove.Stayed;
  Result.Similarity := FMatches[AIndex].Similarity;
  if Result.Similarity > 0 then
  begin
    Result.State := TStructuredState.Renamed;
  end
  else if FOld[mOld].Normalized <> FNew[AIndex].Normalized then
  begin
    Result.State := TStructuredState.Changed;
  end
  else if Result.Relocated then
  begin
    Result.State := TStructuredState.Moved;
  end
  else
  begin
    Result.State := TStructuredState.Same;
  end;
end;

function TStructuredMatcher.EntryOfOld(AIndex: Integer): TStructuredEntry;
begin
  Result := Default(TStructuredEntry);
  Result.State := TStructuredState.Removed;
  Result.Kind := FOld[AIndex].Part.Kind;
  Result.Owner := FOld[AIndex].Part.Owner;
  Result.Name := FOld[AIndex].Side.Name;
  Result.Key := FOld[AIndex].Key;
  Result.HasOld := True;
  Result.OldSide := FOld[AIndex].Side;
end;

function TStructuredMatcher.Run(const AOldText, ANewText: string; out AEntries: TArray<TStructuredEntry>): Boolean;
var
  mIndex, mCount: Integer;
begin
  AEntries := nil;
  Result := Decompose(AOldText, FOld) and Decompose(ANewText, FNew);
  if not Result then
  begin
    Exit;
  end;
  Match;
  SetLength(AEntries, Length(FNew) + Length(FOld));
  mCount := 0;
  for mIndex := 0 to High(FNew) do
  begin
    AEntries[mCount] := EntryOfNew(mIndex);
    Inc(mCount);
  end;
  for mIndex := 0 to High(FOld) do
  begin
    if not FOldMatched[mIndex] then
    begin
      AEntries[mCount] := EntryOfOld(mIndex);
      Inc(mCount);
    end;
  end;
  SetLength(AEntries, mCount);
end;

{ TStructuredDiff }

class function TStructuredDiff.Compare(const AOldText, ANewText: string): TStructuredDiffResult;
var
  mMatcher: TStructuredMatcher;
begin
  Result := Default(TStructuredDiffResult);
  mMatcher := TStructuredMatcher.Create;
  try
    Result.Parsed := mMatcher.Run(AOldText, ANewText, Result.Entries);
  finally
    mMatcher.Free;
  end;
end;

end.
