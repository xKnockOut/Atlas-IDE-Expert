/// <summary>Vergleicht zwei Stände derselben Unit nach Klassen und Methoden statt nach Zeilen, als flache Liste (#3954,
/// „Atlas (Struktur)“).</summary>
/// <remarks>
/// Beide Stände zerlegt TComparedStand in Teile oberster Ebene, TPartMatching ordnet sie einander zu. Den Baum im
/// Fenster „Atlas-Vergleich“ (#2055) liefert dagegen TStructuredTree.
///
/// - Gleich und verschoben: gleicher Text (Zeilenenden und Leerzeichen am Zeilenende zählen nicht). Verschoben
///   ist, was nicht zur längsten Folge der gemeinsamen Teile in gleicher Reihenfolge gehört.
/// - Geändert: gleicher Name, anderer Text, auch bei anderen Parametern; Relocated sagt, ob er zugleich verschoben
///   wurde.
/// - Neu und entfernt; ein entfernter und ein neuer Teil derselben Art mit fast gleichem Rumpf
///   (TSymbolSimilarity) werden zu einem Eintrag „umbenannt“.
/// - Was zu keinem Teil gehört (uses, Direktiven, lose Kommentare), hat keinen Eintrag; OtherChanged sagt, ob es sich
///   geändert hat.
/// - Lässt sich ein Stand nicht fehlerfrei parsen oder ist er keine Unit (NoUnit), ist Parsed False und Entries leer:
///   Der Aufrufer fällt auf den Zeilenvergleich zurück.
///
/// Reihenfolge der Einträge: Teile des neuen Stands in ihrer Reihenfolge, danach die entfernten in alter Reihenfolge.
/// Den Zeilenvergleich eines Eintrags liefert TTextDiff über OldSide.Text und NewSide.Text.</remarks>
unit Atlas.Common.History.StructuredDiff;

interface

uses
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.PartMatching,
  Atlas.Common.Pascal.DeclarationParts;

type
{$SCOPEDENUMS ON}
  /// <summary>Was aus einem Teil geworden ist.</summary>
  TStructuredState = (Same, Moved, Changed, Added, Removed, Renamed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Teil und sein Gegenstück.</summary>
  TStructuredEntry = record
    State: TStructuredState;
    Kind: TDeclarationPartKind;
    /// <summary>Deklaration, Rumpf oder Vorwärtsdeklaration.</summary>
    Role: TStructuredRole;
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
    /// <summary>Bei Changed und Renamed die Namen, die das Teil in beiden Ständen deklariert; sonst leer.</summary>
    OldNames: TDeclaredNames;
    NewNames: TDeclaredNames;
  end;

  /// <summary>Ergebnis des Vergleichs.</summary>
  TStructuredDiffResult = record
    /// <summary>Beide Stände ließen sich fehlerfrei parsen; sonst ist Entries leer.</summary>
    Parsed: Boolean;
    Entries: TArray<TStructuredEntry>;
    /// <summary>Außerhalb aller Teile hat sich etwas geändert (uses, Direktiven, lose Kommentare); False, wenn es einen
    /// der Stände nicht gibt.</summary>
    OtherChanged: Boolean;
    /// <summary>Parsed ist nur deshalb False, weil der Text keine Unit ist (Programm, Package).</summary>
    NoUnit: Boolean;
    /// <summary>Zahl der Einträge im Zustand AState (für die Kopfzeile).</summary>
    function Count(AState: TStructuredState): Integer;
  end;

  /// <summary>Vergleich zweier Stände einer Unit als flache Liste.</summary>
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
  Atlas.Text.Names;

type
  /// <summary>Zerlegung und Zuordnung beider Stände.</summary>
  TStructuredMatcher = class
  private
    FOldStand: TComparedStand;
    FNewStand: TComparedStand;
    FOld: TArray<TComparedPart>;
    FNew: TArray<TComparedPart>;
    /// <summary>Je Teil des neuen Stands sein Gegenstück im alten.</summary>
    FMatches: TArray<TPartMatch>;
    /// <summary>Je Teil des alten Stands, ob er einem neuen zugeordnet ist.</summary>
    FOldMatched: TArray<Boolean>;
    /// <summary>Je Teil des neuen Stands seine Lage gegenüber dem alten.</summary>
    FMoves: TArray<TPartMove>;
    procedure Match;
    /// <summary>Eintrag zum Teil AIndex des neuen Stands.</summary>
    function EntryOfNew(AIndex: Integer): TStructuredEntry;
    /// <summary>Eintrag zum Teil AIndex des alten Stands, der entfernt ist.</summary>
    function EntryOfOld(AIndex: Integer): TStructuredEntry;
    /// <summary>Zustand von AEntry, das beide Seiten hat; ASameText: Sein Text ist gleich geblieben.</summary>
    class function StateOf(const AEntry: TStructuredEntry; ASameText: Boolean): TStructuredState; static;
    /// <summary>Alle Einträge; setzt Match voraus.</summary>
    function Entries: TArray<TStructuredEntry>;
  public
    /// <summary>Zerlegt AOldText und ANewText.</summary>
    constructor Create(const AOldText, ANewText: string);
    destructor Destroy; override;
    /// <summary>Ordnet die Teile zu und liefert das Ergebnis.</summary>
    function Run: TStructuredDiffResult;
  end;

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

constructor TStructuredMatcher.Create(const AOldText, ANewText: string);
begin
  inherited Create;
  FOldStand := TComparedStand.Create(AOldText);
  FNewStand := TComparedStand.Create(ANewText);
  FOld := FOldStand.Parts;
  FNew := FNewStand.Parts;
end;

destructor TStructuredMatcher.Destroy;
begin
  FNewStand.Free;
  FOldStand.Free;
  inherited Destroy;
end;

/// <summary>Teile AParts für die Zuordnung; umbenannt gilt nur unter Teilen derselben Art und Rolle.</summary>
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
    Result[mIndex].Group := (Ord(High(TStructuredRole)) + 1) * Ord(AParts[mIndex].Part.Kind) +
      Ord(AParts[mIndex].Role);
    Result[mIndex].Body := AParts[mIndex].Side.Text;
    Result[mIndex].ShortName := TTextNames.LastPart(AParts[mIndex].Side.Name).ToLower;
    if AParts[mIndex].Part.Kind = TDeclarationPartKind.Routine then
    begin
      Result[mIndex].Name := AParts[mIndex].Section + '|' + AParts[mIndex].Side.Name.ToLower;
    end;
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
  Result.Role := FNew[AIndex].Role;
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
  Result.Relocated := (FMoves[AIndex] <> TPartMove.Stayed) or (FOld[mOld].Section <> FNew[AIndex].Section);
  Result.State := StateOf(Result, FOld[mOld].Normalized = FNew[AIndex].Normalized);
  if Result.State = TStructuredState.Renamed then
  begin
    Result.Similarity := FMatches[AIndex].Similarity;
  end;
  if Result.State in [TStructuredState.Changed, TStructuredState.Renamed] then
  begin
    Result.OldNames := FOldStand.DeclaredBy(mOld);
    Result.NewNames := FNewStand.DeclaredBy(AIndex);
  end;
end;

class function TStructuredMatcher.StateOf(const AEntry: TStructuredEntry; ASameText: Boolean): TStructuredState;
begin
  if not SameText(AEntry.OldSide.Name, AEntry.NewSide.Name) then
  begin
    Result := TStructuredState.Renamed;
  end
  else if not ASameText then
  begin
    Result := TStructuredState.Changed;
  end
  else if AEntry.Relocated then
  begin
    Result := TStructuredState.Moved;
  end
  else
  begin
    Result := TStructuredState.Same;
  end;
end;

function TStructuredMatcher.EntryOfOld(AIndex: Integer): TStructuredEntry;
begin
  Result := Default(TStructuredEntry);
  Result.State := TStructuredState.Removed;
  Result.Kind := FOld[AIndex].Part.Kind;
  Result.Role := FOld[AIndex].Role;
  Result.Owner := FOld[AIndex].Part.Owner;
  Result.Name := FOld[AIndex].Side.Name;
  Result.Key := FOld[AIndex].Key;
  Result.HasOld := True;
  Result.OldSide := FOld[AIndex].Side;
end;

function TStructuredMatcher.Entries: TArray<TStructuredEntry>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FNew) + Length(FOld));
  mCount := 0;
  for mIndex := 0 to High(FNew) do
  begin
    Result[mCount] := EntryOfNew(mIndex);
    Inc(mCount);
  end;
  for mIndex := 0 to High(FOld) do
  begin
    if not FOldMatched[mIndex] then
    begin
      Result[mCount] := EntryOfOld(mIndex);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TStructuredMatcher.Run: TStructuredDiffResult;
begin
  Result := Default(TStructuredDiffResult);
  Result.Parsed := FOldStand.Parsed and FNewStand.Parsed;
  Result.NoUnit := not Result.Parsed and (FOldStand.Parsed or FOldStand.NoUnit) and
    (FNewStand.Parsed or FNewStand.NoUnit);
  if not Result.Parsed then
  begin
    Exit;
  end;
  Match;
  Result.Entries := Entries;
  Result.OtherChanged := not FOldStand.IsBlank and not FNewStand.IsBlank and
    (FOldStand.OtherText <> FNewStand.OtherText);
end;

{ TStructuredDiff }

class function TStructuredDiff.Compare(const AOldText, ANewText: string): TStructuredDiffResult;
var
  mMatcher: TStructuredMatcher;
begin
  mMatcher := TStructuredMatcher.Create(AOldText, ANewText);
  try
    Result := mMatcher.Run;
  finally
    mMatcher.Free;
  end;
end;

end.
