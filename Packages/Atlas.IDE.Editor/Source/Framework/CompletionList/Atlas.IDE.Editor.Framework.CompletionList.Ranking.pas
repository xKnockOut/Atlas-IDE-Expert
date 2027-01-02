/// <summary>Reihenfolge der Liste: Güte des Treffers, Lernzuschlag und Gruppen der Vorfahren.</summary>
/// <remarks>
/// Reihenfolge der Liste (#229, #418, #419, #422), ohne Fenster:
///   - Treffer nach Güte (TAtlasCompletionMatcher), dazu ein Lernzuschlag unter
///     100 Punkten, damit ein besserer Treffer immer vor einem gelernten bleibt.
///   - Ohne getipptes Präfix und mit GroupInherited: eigene Member zuerst, dann
///     je Vorfahr eine Gruppe mit Überschrift (in der Reihenfolge ein -1 vor dem
///     ersten Eintrag der Gruppe). Mit Präfix keine Überschriften; bei gleicher
///     Güte steht der eigene Member vor dem geerbten.
///   - Chips: Einschränkung auf eine Art (Methoden, Eigenschaften, ...).
///   - Erwarteter Typ (#417, #444): passende Einträge oben, darunter die
///     übrigen, je mit Überschrift, auch mit Präfix. Innerhalb der Gruppe wie
///     oben. Aktionen („Neue Methode …“) passen immer und stehen zuletzt.
///   - Werte einer erwarteten Aufzählung (#448) stehen in der passenden Gruppe
///     zuerst, ohne Präfix in Deklarationsreihenfolge (Ordinal), auch vor
///     Gelerntem.
///   - Angeheftete Einträge („Alle Werte einfügen“, #449) passen immer. Ohne
///     Präfix stehen sie ganz oben; mit Präfix hinter den Treffern, damit Enter
///     nach "skC" den Wert übernimmt und nicht alle Zweige.
///   - Deklarationen eines unbekannten Namens (#471) stehen als Aktionen am
///     Ende, unter der Überschrift cUnknownHeader („Name ist unbekannt“).
///   - Hinweise „n Methoden von I fehlen“ (#466) passen immer und stehen ganz oben, auch mit Präfix; der
///     Controller wählt sie nicht vor.
///   - Komponenten aus dem Formular (#455) stehen als eigene Gruppe mit Überschrift („Formular frmMain“) vor allen
///     übrigen Bezeichnern. Passt eine nur über ihren Typ ("button" → btnSave: TButton), hat der Server sie schon
///     gefiltert; sie bleibt sichtbar und steht hinter den Namenstreffern.
///   - Sender mit Typumwandlung (#480): eine Überschrift „Sender ist TButton · btnSave, btnLoad“ über der Liste.
///   - Typprüfungen (#2107): Mitglieder des geprüften Typs bzw. Nachfahren des Typs vor is stehen wie die
///     Formularkomponenten als eigene Gruppe mit Überschrift oben, die übrigen darunter unter „Weitere“.
///   - Nicht sichtbare Mitglieder (#2108, Item.Inaccessible) fehlen, bis ShowInaccessible sie zeigt; dann stehen sie
///     ganz am Ende mit einer Überschrift. Inaccessible nennt die passenden für die Fußzeile.
///   - uses-Abschnitt (#469, Item.UsesGroup): Projekt-Units vor RTL/VCL vor Drittanbietern, je Gruppe eine
///     Überschrift.
///   - Favoriten (#458, Item.Favorite): vor allen anderen Gruppen, auch vor Hinweisen und Formularkomponenten,
///     unabhängig von Lernen und Rang, aber nur, wenn sie zum getippten Präfix passen. Ohne Überschrift; die
///     Gruppen danach beginnen wie am Anfang der Liste.
///   - Typkonvertierung (#490): Ein Umwandlungseintrag (Conversion) steht direkt über seinem Original
///     (ConvertFrom) und nur, wenn das Original sichtbar ist; er zählt weder zu Gruppen noch zum Rest.
///   - Nachrangig bei gleicher Güte (ohne Präfix innerhalb der Gruppe einer Vererbungstiefe): Getter, Setter und
///     Felder einer Property, die ebenfalls in der Liste steht (AccessorOf), dann geschützte Mitglieder eines
///     fremden Objekts (Restricted), dann Einträge, die nur über Familie oder Vererbung zum erwarteten Typ passen
///     (FitsLoosely). Als deprecated markierte stehen am Ende ihrer Gruppe.
///   - Rest der Liste (#497, TAtlasListMode): Filter zeigt nur Treffer. All hängt mit Präfix die übrigen Einträge
///     des Kontexts ohne Überschrift hinter die Treffer, Rest unter der Überschrift cRestHeader („Weitere
///     Einträge“, gedämpft). Beide in Rang- und Namensfolge, ohne Aktionen, Hinweise und Tippfehler-Treffer,
///     vor der Gruppe des unbekannten Namens.
///   - Erwarteter Typ T (#3233, abschaltbar über ExpectedTypeGroups): „Passt zu T“, dann „Enthält T“ (Einträge mit
///     ContainsVia wie Memo1.Lines), dann „Weitere“. Ein Enthält-Eintrag hält die Gruppen auch ohne Passendes.
///     Nicht passende Formulareinträge stehen dann als Formularblock vor „Weitere“, passende bleiben oben.
///     Typ-Einträge, die nicht passen, blendet das Popup ab (UnfitType).
///   - Innerhalb von „Passt zu“ (#3248, FitRank): die bei Result := angelegte Variable (CreatedHere) und der
///     vorgeschlagene Owner (PreferredOwner) zuerst, ohne Präfix dann die zuletzt verwendeten Werte (RecentUse),
///     dann die übrigen, abstrakte Typen (AbstractType), freigegebene Werte (Released) und zuletzt Typen mit
///     .Create für ein schon belegtes Ziel (FitsLate). Mit Präfix ordnet RecentUse nur bei gleicher Güte.
/// </remarks>
unit Atlas.IDE.Editor.Framework.CompletionList.Ranking;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasChip = Atlas.Plugin.Completion.Contract.TAtlasChip;

  TAtlasChipCounts = Atlas.Plugin.Completion.Contract.TAtlasChipCounts;

  TAtlasListMode = Atlas.Plugin.Completion.Contract.TAtlasListMode;

  TAtlasListScope = Atlas.Plugin.Completion.Contract.TAtlasListScope;

  /// <summary>Schreibweise der Listenmodi in den Einstellungen.</summary>
  TAtlasListModes = class
  public const
    cModeNames: array[TAtlasListMode] of string = ('filter', 'all', 'rest');
    cScopeNames: array[TAtlasListScope] of string = ('members', 'everywhere');
  public
    /// <summary>Modus zu AName (ohne Groß-/Kleinschreibung); Filter bei Unbekanntem.</summary>
    class function ModeOf(const AName: string): TAtlasListMode; static;
    /// <summary>Geltungsbereich zu AName; Members bei Unbekanntem.</summary>
    class function ScopeOf(const AName: string): TAtlasListScope; static;
  end;

  /// <summary>Lernzuschlag 0..99 je Eintragsindex.</summary>
  TAtlasBoostFunc = reference to function(AIndex: Integer): Integer;

  TAtlasRankOptions = record
    GroupInherited: Boolean;
    Chip: TAtlasChip;
    Boost: TAtlasBoostFunc;
    /// <summary>Übrige Einträge mit Präfix (#497); Filter = nur Treffer.</summary>
    ListMode: TAtlasListMode;
    /// <summary>Nur wegen der Sichtbarkeit fehlende Mitglieder zeigen (#2108, zweites Strg+Leertaste).</summary>
    ShowInaccessible: Boolean;
    /// <summary>Gruppe „Enthält“, Formularblock, Reihenfolge nach dem Verlauf der Routine (#3233, #3248); Vorgabe
    /// an. Aus: Einträge mit ContainsVia fehlen, die Felder des Verlaufs zählen nicht.</summary>
    ExpectedTypeGroups: Boolean;
    /// <summary>Vorgaben der Rangfolge.</summary>
    class function Defaults: TAtlasRankOptions; static;
  end;

  TAtlasRanking = class
  public const
    /// <summary>Höchster Zuschlag aus der Verwendung im Projekt (#2109): unter dem kleinsten Lernzuschlag (15 für
    /// eine Übernahme, TAtlasUsage.Boost), damit die eigene Gewichtung immer vorgeht.</summary>
    cMaxProjectBoost = 14;
    /// <summary>Steigung des Zuschlags je Verdopplung der Stellen im Projekt (#2109).</summary>
    cProjectBoostPerDoubling = 1.5;
    /// <summary>Markiert in der Reihenfolge eine Gruppenüberschrift vor dem nächsten Eintrag.</summary>
    cHeader = -1;
    /// <summary>Überschrift „Meintest du“ vor den Tippfehler-Treffern (#485).</summary>
    cTypoHeader = -2;
    /// <summary>Überschrift „Name ist unbekannt“ vor den Deklarationen (#471).</summary>
    cUnknownHeader = -3;
    /// <summary>Überschrift „Weitere Einträge“ vor dem gedämpften Rest (#497, TAtlasListMode.Rest).</summary>
    cRestHeader = -4;
    /// <summary>Höchstens so viele Tippfehler-Treffer; nur bei weniger regulären als cMinRegular.</summary>
    cMaxTypos = 5;
    cMinRegular = 3;
  public
    /// <summary>Art des Eintrags für die Chips; nie All.</summary>
    class function ChipOf(const AItem: TAtlasCompletionItem): TAtlasChip; static;
    /// <summary>Gehört AItem zum Filter AChip? All passt immer.</summary>
    class function Matches(const AItem: TAtlasCompletionItem; AChip: TAtlasChip): Boolean; static;
    /// <summary>Ähnliche Namen zu APattern als cTypoHeader + Indizes (#485); leer ohne.</summary>
    class function Typos(const AItems: TAtlasCompletionItems; const APattern: string;
      const AOptions: TAtlasRankOptions; const AScores, ABoosts: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Anzeigereihenfolge: Indizes in AItems, cHeader (-1) vor Gruppen geerbter Member.</summary>
    class function Order(const AItems: TAtlasCompletionItems; const APattern: string;
      const AOptions: TAtlasRankOptions): TArray<Integer>; overload; static;
    /// <summary>Wie oben; ARestStart ist die Position des ersten Eintrags ohne Treffer (#497), -1 ohne.</summary>
    class function Order(const AItems: TAtlasCompletionItems; const APattern: string;
      const AOptions: TAtlasRankOptions; out ARestStart: Integer): TArray<Integer>; overload; static;
    /// <summary>Treffer je Chip für APattern (unabhängig vom gewählten Chip).</summary>
    class function ChipCounts(const AItems: TAtlasCompletionItems; const APattern: string): TAtlasChipCounts; static;
    /// <summary>Einträge ohne Überschriften.</summary>
    class function ItemCount(const AOrder: TArray<Integer>): Integer; static;
    /// <summary>Überschrift statt Eintrag (cHeader, cTypoHeader, cUnknownHeader, cRestHeader)?</summary>
    class function IsHeader(AValue: Integer): Boolean; static;
    /// <summary>Nur „Meintest du“-Einträge, kein regulärer Treffer (#485): Die Fußzeile nennt dann
    /// „Keine Treffer für ‚…‘“.</summary>
    class function OnlyTypos(const AOrder: TArray<Integer>): Boolean; static;
    /// <summary>Indizes der Einträge mit Inaccessible (#2108), deren Name auf APattern passt, nach Namen; leer
    /// ohne Präfix.</summary>
    class function Inaccessible(const AItems: TAtlasCompletionItems; const APattern: string): TArray<Integer>;
      static;
    /// <summary>Zuschlag für ACount Stellen im Projekt (#2109): 0 ohne, sonst 1 bis cMaxProjectBoost, logarithmisch
    /// (1 → 1, 8 → 5, 200 → 12).</summary>
    class function ProjectBoost(ACount: Integer): Integer; static;
    /// <summary>Passt ein Typ-Eintrag (Typ, Klasse, Interface) zum erwarteten Typ (#3233)? Einmal je Liste.
    /// </summary>
    class function AnyTypeFits(const AItems: TAtlasCompletionItems): Boolean; static;
    /// <summary>Typ-Eintrag, der weder zum erwarteten Typ passt noch ihn enthält (#3233): wird abgeblendet, aber
    /// nur, wenn AAnyTypeFits (die Erwartung ist eine Klasse bzw. ein Interface).</summary>
    class function UnfitType(const AItem: TAtlasCompletionItem; AAnyTypeFits: Boolean): Boolean; static;
    /// <summary>Steht AItem unter der Überschrift des Formulars (#455)? Ein Eintrag „Enthält …“ (#3233) steht
    /// unter seiner eigenen Gruppe.</summary>
    class function InFormGroup(const AItem: TAtlasCompletionItem): Boolean; static;
    /// <summary>Steht AItem in der Gruppe einer Typprüfung (#2107)? Ein Eintrag „Enthält …“ (#3233) nicht.
    /// </summary>
    class function InGuardGroup(const AItem: TAtlasCompletionItem): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Completion.Matching;

{ TAtlasRankOptions }

class function TAtlasRankOptions.Defaults: TAtlasRankOptions;
begin
  Result.GroupInherited := False;
  Result.Chip := TAtlasChip.All;
  Result.Boost := nil;
  Result.ListMode := TAtlasListMode.Filter;
  Result.ShowInaccessible := False;
  Result.ExpectedTypeGroups := True;
end;

{ TAtlasListModes }

class function TAtlasListModes.ModeOf(const AName: string): TAtlasListMode;
var
  mMode: TAtlasListMode;
begin
  Result := TAtlasListMode.Filter;
  for mMode := Low(TAtlasListMode) to High(TAtlasListMode) do
  begin
    if SameText(Trim(AName), cModeNames[mMode]) then
    begin
      Result := mMode;
    end;
  end;
end;

class function TAtlasListModes.ScopeOf(const AName: string): TAtlasListScope;
var
  mScope: TAtlasListScope;
begin
  Result := TAtlasListScope.Members;
  for mScope := Low(TAtlasListScope) to High(TAtlasListScope) do
  begin
    if SameText(Trim(AName), cScopeNames[mScope]) then
    begin
      Result := mScope;
    end;
  end;
end;

{ TAtlasRanking }

class function TAtlasRanking.ChipOf(const AItem: TAtlasCompletionItem): TAtlasChip;
begin
  case AItem.Kind of
    TAtlasItemKind.Method, TAtlasItemKind.Function_, TAtlasItemKind.Procedure_, TAtlasItemKind.Constructor_,
    TAtlasItemKind.Destructor_:
      Result := TAtlasChip.Methods;
    TAtlasItemKind.Property_, TAtlasItemKind.Field:
      Result := TAtlasChip.Properties;
    TAtlasItemKind.Event:
      Result := TAtlasChip.Events;
    TAtlasItemKind.Type_, TAtlasItemKind.Class_, TAtlasItemKind.Interface_, TAtlasItemKind.Record_,
    TAtlasItemKind.Enum:
      Result := TAtlasChip.Types;
    TAtlasItemKind.Snippet:
      Result := TAtlasChip.Snippets;
  else
    // Variablen, Konstanten, Units, Schlüsselwörter: nur unter "Alle".
    Result := TAtlasChip.All;
  end;
end;

class function TAtlasRanking.Matches(const AItem: TAtlasCompletionItem; AChip: TAtlasChip): Boolean;
begin
  Result := (AChip = TAtlasChip.All) or (ChipOf(AItem) = AChip);
end;

function NameOf(const AItem: TAtlasCompletionItem): string;
begin
  if AItem.FilterText <> '' then
  begin
    Result := AItem.FilterText;
  end
  else
  begin
    Result := AItem.Name;
  end;
end;

/// <summary>Güte von AItem zu APattern; cNoMatch ohne Treffer. Aktionen, Angeheftetes, Hinweise und nur über den Typ
/// Passendes bleiben unabhängig vom Getippten in der Liste.</summary>
function ScoreOf(const AItem: TAtlasCompletionItem; const APattern: string): Integer;
begin
  if AItem.IsAction or AItem.Pinned or AItem.Hint or AItem.ByType then
  begin
    Result := 0;
  end
  else
  begin
    Result := TAtlasCompletionMatcher.Score(APattern, NameOf(AItem));
  end;
end;

/// <summary>Bereichsstufe zum Sortieren (#488): ohne Angabe hinter allen Stufen.</summary>
function ScopeRank(const AItem: TAtlasCompletionItem): Integer;
const
  // Ohne Angabe nach allen bekannten Bereichen.
  cNoScopeRank = 9;
begin
  if AItem.Scope > 0 then
  begin
    Result := AItem.Scope;
  end
  else
  begin
    Result := cNoScopeRank;
  end;
end;

/// <summary>Gruppe im uses-Abschnitt (#469): 0 = Projekt (oder keine), 1 = RTL/VCL, 2 = Drittanbieter.</summary>
function UsesRank(const AItem: TAtlasCompletionItem): Integer;
begin
  if AItem.UsesGroup = 'rtl' then
  begin
    Result := 1;
  end
  else if AItem.UsesGroup = 'library' then
  begin
    Result := 2;
  end
  else
  begin
    Result := 0;
  end;
end;

/// <summary>Schlüssel einer aktiven Variante: Name und Unit.</summary>
function ActiveKey(const AItem: TAtlasCompletionItem): string;
begin
  Result := UpperCase(AItem.Name + #0 + AItem.DeclaringUnit);
end;

/// <summary>Schlüssel der aktiven Variante, zu der AItem gehört.</summary>
function OriginKey(const AItem: TAtlasCompletionItem): string;
begin
  Result := UpperCase(AItem.Name + #0 + AItem.SameNameOf);
end;

/// <summary>Hängt AIndex an die Liste zu AKey in AGroups an (legt sie bei Bedarf an).</summary>
procedure AddToGroup(AGroups: TObjectDictionary<string, TList<Integer>>; const AKey: string; AIndex: Integer);
var
  mList: TList<Integer>;
begin
  if not AGroups.TryGetValue(AKey, mList) then
  begin
    mList := TList<Integer>.Create;
    AGroups.Add(AKey, mList);
  end;
  mList.Add(AIndex);
end;

/// <summary>Hängt die Varianten zur aktiven mit dem Schlüssel AKey aus AVariants (Schlüssel -> Varianten in der
/// Reihenfolge von AFound) an AMoved.</summary>
procedure AddVariants(AVariants: TObjectDictionary<string, TList<Integer>>; AMoved: TList<Integer>;
  const AKey: string);
var
  mList: TList<Integer>;
begin
  if AVariants.TryGetValue(AKey, mList) then
  begin
    AMoved.AddRange(mList);
  end;
end;

/// <summary>Gleichnamige Varianten aus anderen Units (#475) direkt hinter die aktive, in ihrer Reihenfolge; ohne
/// aktive in der Liste bleiben sie, wo sie sind.</summary>
procedure MoveVariants(const AItems: TAtlasCompletionItems; AFound: TList<Integer>);
var
  mActives: TDictionary<string, Boolean>;
  mVariants: TObjectDictionary<string, TList<Integer>>;
  mMoved: TList<Integer>;
  mIndex: Integer;
begin
  mActives := TDictionary<string, Boolean>.Create;
  // Varianten je aktiver einmal gruppiert: Die Suche je aktiver über alle Treffer wuchs quadratisch (je Tastendruck).
  mVariants := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  mMoved := TList<Integer>.Create;
  try
    for mIndex in AFound do
    begin
      if AItems[mIndex].SameNameActive then
      begin
        mActives.AddOrSetValue(ActiveKey(AItems[mIndex]), True);
      end;
    end;
    if mActives.Count = 0 then
    begin
      Exit;
    end;
    for mIndex in AFound do
    begin
      if AItems[mIndex].SameNameOf <> '' then
      begin
        AddToGroup(mVariants, OriginKey(AItems[mIndex]), mIndex);
      end;
    end;
    for mIndex in AFound do
    begin
      if AItems[mIndex].SameNameOf = '' then
      begin
        mMoved.Add(mIndex);
        if AItems[mIndex].SameNameActive then
        begin
          AddVariants(mVariants, mMoved, ActiveKey(AItems[mIndex]));
        end;
      end
      else if not mActives.ContainsKey(OriginKey(AItems[mIndex])) then
      begin
        mMoved.Add(mIndex);
      end;
    end;
    AFound.Clear;
    AFound.AddRange(mMoved);
  finally
    mMoved.Free;
    mVariants.Free;
    mActives.Free;
  end;
end;

/// <summary>Nach "inherited " (#482): 0 = gleiche Parameter, 1 = andere Überladung, 2 = weiterer Konstruktor
/// bzw. Destruktor, 3 = übrige Einträge.</summary>
function InheritedRank(const AItem: TAtlasCompletionItem): Integer;
const
  cNoInheritedRank = 3;
begin
  if AItem.InheritedMatch = 'same' then
  begin
    Result := 0;
  end
  else if AItem.InheritedMatch = 'overload' then
  begin
    Result := 1;
  end
  else if AItem.InheritedMatch = 'other' then
  begin
    Result := 2;
  end
  else
  begin
    Result := cNoInheritedRank;
  end;
end;

/// <summary>Eintrag der Gruppe oben nach einer Typprüfung (#2107)?</summary>
function IsGuarded(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := TAtlasRanking.InGuardGroup(AItem);
end;

/// <summary>Eintrag der Formulargruppe (#455)?</summary>
function InForm(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := TAtlasRanking.InFormGroup(AItem);
end;

const
  /// <summary>Gruppen zum erwarteten Typ (#417, #3233).</summary>
  cGroupFitting = 0;
  cGroupContaining = 1;
  cGroupOther = 2;
  cGroupUntyped = 3;

/// <summary>Passt zum erwarteten Typ, enthält ihn (#3233), übrige, ohne erwarteten Typ.</summary>
function GroupOf(const AItem: TAtlasCompletionItem; AAnyFits: Boolean): Integer;
begin
  // Gruppen nur, wenn etwas passt oder den Typ enthält: Teilergebnisse (#616) behalten den erwarteten Typ, auch
  // wenn erst ein späteres Teil einen passenden Eintrag bringt.
  if not AAnyFits or (AItem.ExpectedType = '') then
  begin
    Result := cGroupUntyped;
  end
  else if AItem.Fits then
  begin
    Result := cGroupFitting;
  end
  else if AItem.ContainsVia <> '' then
  begin
    Result := cGroupContaining;
  end
  else
  begin
    Result := cGroupOther;
  end;
end;

const
  /// <summary>Stufen in „Passt zu“ (#3233, #3248), siehe FitRank.</summary>
  cFitLead = 0;
  cFitRecent = 1;
  cFitPlain = 2;
  cFitAbstract = 3;
  cFitReleased = 4;
  cFitLate = 5;

/// <summary>Stufe eines passenden Eintrags; ARecent: zuletzt verwendete Werte bilden eine eigene Stufe (ohne
/// Präfix).</summary>
function FitRank(const AItem: TAtlasCompletionItem; ARecent: Boolean): Integer;
begin
  if not AItem.Fits then
  begin
    Result := cFitPlain;
  end
  else if AItem.FitsLate then
  begin
    // Typen mit .Create für ein schon belegtes Ziel: ein zweites Create leckte (#3233, #3251).
    Result := cFitLate;
  end
  else if AItem.Released then
  begin
    Result := cFitReleased;
  end
  else if AItem.CreatedHere or AItem.PreferredOwner then
  begin
    Result := cFitLead;
  end
  else if AItem.AbstractType then
  begin
    Result := cFitAbstract;
  end
  else if ARecent and (AItem.RecentUse > 0) then
  begin
    Result := cFitRecent;
  end
  else
  begin
    Result := cFitPlain;
  end;
end;

/// <summary>Rang der letzten Verwendung zum Vergleichen: 1 zuerst, ohne Verwendung zuletzt.</summary>
function RecentKey(const AItem: TAtlasCompletionItem): Integer;
begin
  if AItem.Fits and (AItem.RecentUse > 0) then
  begin
    Result := AItem.RecentUse;
  end
  else
  begin
    Result := MaxInt;
  end;
end;

class function TAtlasRanking.Typos(const AItems: TAtlasCompletionItems; const APattern: string;
  const AOptions: TAtlasRankOptions; const AScores, ABoosts: TArray<Integer>): TArray<Integer>;
var
  mItems: TAtlasCompletionItems;
  mDistances: TArray<Integer>;
  mCandidates: TList<Integer>;
  mIndex, mLimit: Integer;
  mBoosts: TArray<Integer>;
begin
  Result := nil;
  mItems := AItems;
  mBoosts := ABoosts;
  mLimit := TAtlasCompletionMatcher.TypoLimit(APattern);
  SetLength(mDistances, Length(mItems));
  mCandidates := TList<Integer>.Create;
  try
    for mIndex := 0 to High(mItems) do
    begin
      // Nur, was nicht schon regulär passt; keine Aktionen.
      if mItems[mIndex].IsAction or not Matches(mItems[mIndex], AOptions.Chip) or (mItems[mIndex].Conversion <> '') or
        (AScores[mIndex] <> TAtlasCompletionMatcher.cNoMatch) or (mItems[mIndex].Inaccessible <> '') then
      begin
        Continue;
      end;
      mDistances[mIndex] := TAtlasCompletionMatcher.TypoDistance(APattern, NameOf(mItems[mIndex]));
      if mDistances[mIndex] <= mLimit then
      begin
        mCandidates.Add(mIndex);
      end;
    end;
    if mCandidates.Count = 0 then
    begin
      Exit;
    end;
    mCandidates.Sort(TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result := mDistances[A] - mDistances[B];
        if Result = 0 then
        begin
          Result := mBoosts[B] - mBoosts[A];
        end;
        if Result = 0 then
        begin
          Result := CompareText(mItems[A].Name, mItems[B].Name);
        end;
      end));
    Result := [cTypoHeader];
    for mIndex := 0 to Min(mCandidates.Count, cMaxTypos) - 1 do
    begin
      Result := Result + [mCandidates[mIndex]];
    end;
  finally
    mCandidates.Free;
  end;
end;

/// <summary>Weder Hinweis noch angeheftet noch Deklaration eines unbekannten Namens.</summary>
function IsPlainItem(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := not AItem.Hint and not AItem.Pinned and (AItem.Unknown = '') and (AItem.Inaccessible = '');
end;

/// <summary>Gehört AItem ohne Treffer (AScore) in den Rest der Liste (#497)?</summary>
function IsRestCandidate(const AItem: TAtlasCompletionItem; AChip: TAtlasChip; AScore: Integer): Boolean;
begin
  Result := (AScore = TAtlasCompletionMatcher.cNoMatch) and TAtlasRanking.Matches(AItem, AChip) and
    not AItem.IsAction and (AItem.Conversion = '') and IsPlainItem(AItem);
end;

/// <summary>Einträge ohne Treffer für den Rest der Liste (#497): passend zum Chip, keine Aktionen, Hinweise oder
/// angehefteten Einträge, nicht schon in AShown; in Rang- und Namensfolge.</summary>
function RestOf(const AItems: TAtlasCompletionItems; const AOptions: TAtlasRankOptions;
  const AScores, AShown: TArray<Integer>): TArray<Integer>;
var
  mItems: TAtlasCompletionItems;
  mShown: TArray<Boolean>;
  mRest: TList<Integer>;
  mIndex: Integer;
begin
  mItems := AItems;
  SetLength(mShown, Length(mItems));
  for mIndex in AShown do
  begin
    if mIndex >= 0 then
    begin
      mShown[mIndex] := True;
    end;
  end;
  mRest := TList<Integer>.Create;
  try
    for mIndex := 0 to High(mItems) do
    begin
      if not mShown[mIndex] and IsRestCandidate(mItems[mIndex], AOptions.Chip, AScores[mIndex]) then
      begin
        mRest.Add(mIndex);
      end;
    end;
    mRest.Sort(TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result := Ord(mItems[A].Unavailable) - Ord(mItems[B].Unavailable);
        if Result = 0 then
        begin
          Result := mItems[A].Rank - mItems[B].Rank;
        end;
        if Result = 0 then
        begin
          Result := CompareText(mItems[A].Name, mItems[B].Name);
        end;
        if Result = 0 then
        begin
          Result := A - B;
        end;
      end));
    Result := mRest.ToArray;
  finally
    mRest.Free;
  end;
end;

/// <summary>Erster noch nicht gesetzter Umwandlungseintrag aus ACandidates, der zum Filter passt; -1 ohne.</summary>
function FreeConversion(const AItems: TAtlasCompletionItems; ACandidates: TList<Integer>;
  const APlaced: TArray<Boolean>; const AOptions: TAtlasRankOptions): Integer;
var
  mConversion: Integer;
begin
  Result := -1;
  for mConversion in ACandidates do
  begin
    if not APlaced[mConversion] and TAtlasRanking.Matches(AItems[mConversion], AOptions.Chip) then
    begin
      Exit(mConversion);
    end;
  end;
end;

/// <summary>Umwandlungseinträge (#490) je direkt vor ihr Original in AOrder; jeder höchstens einmal.</summary>
function WithConversions(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>;
  const AOptions: TAtlasRankOptions): TArray<Integer>;
var
  mPlaced: TArray<Boolean>;
  mIndex, mConversion: Integer;
  // Umwandlungseinträge je Original (ConvertFrom groß) in Reihenfolge der Einträge: Die Suche je Eintrag über alle
  // Einträge wuchs quadratisch (je Tastendruck).
  mByOrigin: TObjectDictionary<string, TList<Integer>>;
  mCandidates: TList<Integer>;
  mResult: TList<Integer>;
begin
  mByOrigin := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  mResult := TList<Integer>.Create;
  try
    for mIndex := 0 to High(AItems) do
    begin
      if AItems[mIndex].Conversion <> '' then
      begin
        AddToGroup(mByOrigin, UpperCase(AItems[mIndex].ConvertFrom), mIndex);
      end;
    end;
    if mByOrigin.Count = 0 then
    begin
      Result := AOrder;
      Exit;
    end;
    SetLength(mPlaced, Length(AItems));
    for mIndex in AOrder do
    begin
      if (mIndex >= 0) and mByOrigin.TryGetValue(UpperCase(AItems[mIndex].Name), mCandidates) then
      begin
        mConversion := FreeConversion(AItems, mCandidates, mPlaced, AOptions);
        if mConversion >= 0 then
        begin
          mPlaced[mConversion] := True;
          mResult.Add(mConversion);
        end;
      end;
      mResult.Add(mIndex);
    end;
    Result := mResult.ToArray;
  finally
    mResult.Free;
    mByOrigin.Free;
  end;
end;

/// <summary>Überschrift vor AItem: cUnknownHeader vor den Deklarationen eines unbekannten Namens (#471), sonst
/// cHeader.</summary>
function HeaderOf(const AItem: TAtlasCompletionItem): Integer;
begin
  if AItem.Unknown <> '' then
  begin
    Result := TAtlasRanking.cUnknownHeader;
  end
  else
  begin
    Result := TAtlasRanking.cHeader;
  end;
end;

type
  /// <summary>Stand beim Einfügen der Überschriften: Gruppe, Tiefe und Klasse des vorigen Eintrags.</summary>
  TArrangeState = record
    Group: Integer;
    Depth: Integer;
    Container: string;
  end;

  /// <summary>Bewertet und ordnet die Einträge für TAtlasRanking.Order.</summary>
  TRanker = class
  private
    FItems: TAtlasCompletionItems;
    FOptions: TAtlasRankOptions;
    FScores: TArray<Integer>;
    FBoosts: TArray<Integer>;
    FAnyFits: Boolean;
    FNoPattern: Boolean;
    FGrouped: Boolean;
    /// <summary>Leerer Eintrag als Vorgänger des ersten nach den Favoriten.</summary>
    FNone: TAtlasCompletionItem;
    procedure Collect(const APattern: string; AFound: TList<Integer>);
    function FormLeads(const AItem: TAtlasCompletionItem): Boolean;
    function CompareFlow(A, B: Integer): Integer;
    function CompareKind(A, B: Integer): Integer;
    function CompareGroup(A, B: Integer): Integer;
    function CompareSecondary(A, B: Integer): Integer;
    function CompareGrouped(A, B: Integer): Integer;
    function CompareScored(A, B: Integer): Integer;
    function Compare(A, B: Integer): Integer;
    function NeedsHeader(const AItem, APrevious: TAtlasCompletionItem; AIsFirst: Boolean;
      const AState: TArrangeState): Boolean;
    function FollowingHeader(const AItem, APrevious: TAtlasCompletionItem; const AState: TArrangeState): Boolean;
    function Arrange(AFound: TList<Integer>): TArray<Integer>;
  public
    constructor Create(const AItems: TAtlasCompletionItems; const APattern: string;
      const AOptions: TAtlasRankOptions);
    /// <summary>Treffer sortiert, mit Überschriften, ohne Umwandlungen.</summary>
    function Order(const APattern: string): TArray<Integer>;
    property Scores: TArray<Integer> read FScores;
    property Boosts: TArray<Integer> read FBoosts;
  end;

{ TRanker }

constructor TRanker.Create(const AItems: TAtlasCompletionItems; const APattern: string;
  const AOptions: TAtlasRankOptions);
var
  mIndex: Integer;
begin
  inherited Create;
  FItems := AItems;
  FOptions := AOptions;
  SetLength(FScores, Length(FItems));
  SetLength(FBoosts, Length(FItems));
  FGrouped := FOptions.GroupInherited and (APattern = '');
  FNoPattern := APattern = '';
  FAnyFits := False;
  for mIndex := 0 to High(FItems) do
  begin
    // Ein Eintrag „Enthält …“ (#3233) hält die Gruppen auch ohne Passendes.
    if FItems[mIndex].Fits or (FOptions.ExpectedTypeGroups and (FItems[mIndex].ContainsVia <> '')) then
    begin
      FAnyFits := True;
      Break;
    end;
  end;
  FNone := Default(TAtlasCompletionItem);
end;

/// <summary>Bleibt AItem beim Sammeln außen vor? Umwandlungen (#490) setzt WithConversions vor ihr Original; nicht
/// sichtbare Mitglieder (#2108) erst auf Wunsch; Einträge „Enthält …“ (#3233) nur mit ExpectedTypeGroups.</summary>
function Skipped(const AItem: TAtlasCompletionItem; const AOptions: TAtlasRankOptions): Boolean;
begin
  Result := not TAtlasRanking.Matches(AItem, AOptions.Chip) or (AItem.Conversion <> '');
  if not Result then
  begin
    Result := ((AItem.Inaccessible <> '') and not AOptions.ShowInaccessible) or
      ((AItem.ContainsVia <> '') and not AOptions.ExpectedTypeGroups);
  end;
end;

procedure TRanker.Collect(const APattern: string; AFound: TList<Integer>);
const
  cMaxBoost = 99;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FItems) do
  begin
    FScores[mIndex] := TAtlasCompletionMatcher.cNoMatch;
    if Skipped(FItems[mIndex], FOptions) then
    begin
      Continue;
    end;
    FScores[mIndex] := ScoreOf(FItems[mIndex], APattern);
    if FScores[mIndex] = TAtlasCompletionMatcher.cNoMatch then
    begin
      Continue;
    end;
    if Assigned(FOptions.Boost) then
    begin
      FBoosts[mIndex] := EnsureRange(FOptions.Boost(mIndex), 0, cMaxBoost);
    end;
    // Ohne eigene Gewichtung ordnet die Verwendung im Projekt (#2109).
    if FBoosts[mIndex] = 0 then
    begin
      FBoosts[mIndex] := TAtlasRanking.ProjectBoost(FItems[mIndex].ProjectUses);
    end;
    AFound.Add(mIndex);
  end;
end;

/// <summary>Steht AItem in der Formulargruppe ganz oben? Bei erwartetem Typ (#3233) nur, wenn er passt; die
/// übrigen Formulareinträge folgen hinter „Passt zu“ und „Enthält“ als eigener Block.</summary>
function TRanker.FormLeads(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := InForm(AItem) and not (FOptions.ExpectedTypeGroups and FAnyFits and (AItem.ExpectedType <> '') and
    not AItem.Fits);
end;

/// <summary>Reihenfolge in „Passt zu“ nach dem Verlauf der Routine und der Art des Typs (#3233, #3248).</summary>
function TRanker.CompareFlow(A, B: Integer): Integer;
begin
  Result := 0;
  if not FOptions.ExpectedTypeGroups then
  begin
    Exit;
  end;
  // Nicht passende Formulareinträge als Block vorn in den übrigen.
  Result := Ord(InForm(FItems[B])) - Ord(InForm(FItems[A]));
  if (Result = 0) and InForm(FItems[A]) then
  begin
    Result := Ord(FItems[A].ByType) - Ord(FItems[B].ByType);
  end;
  if Result = 0 then
  begin
    Result := FitRank(FItems[A], FNoPattern) - FitRank(FItems[B], FNoPattern);
  end;
  if (Result = 0) and FNoPattern then
  begin
    Result := CompareValue(RecentKey(FItems[A]), RecentKey(FItems[B]));
  end;
end;

/// <summary>Art des Eintrags: Favoriten, Hinweise, Formular, Angeheftetes, Aktionen, Postfix, Verfügbarkeit.</summary>
function TRanker.CompareKind(A, B: Integer): Integer;
begin
  // Nicht sichtbare Mitglieder (#2108) ganz ans Ende, angeheftete Favoriten (#458) vor allem anderen.
  Result := Ord(FItems[A].Inaccessible <> '') - Ord(FItems[B].Inaccessible <> '');
  if Result = 0 then
  begin
    Result := Ord(FItems[B].Favorite) - Ord(FItems[A].Favorite);
  end;
  if Result = 0 then
  begin
    Result := Ord(FItems[B].Hint) - Ord(FItems[A].Hint);
  end;
  if Result = 0 then
  begin
    Result := Ord(FormLeads(FItems[B])) - Ord(FormLeads(FItems[A]));
  end;
  if (Result = 0) and FormLeads(FItems[A]) then
  begin
    Result := Ord(FItems[A].ByType) - Ord(FItems[B].ByType);
  end;
  if Result = 0 then
  begin
    Result := Ord(IsGuarded(FItems[B])) - Ord(IsGuarded(FItems[A]));
  end;
  if Result = 0 then
  begin
    Result := Ord(FItems[B].Pinned and FNoPattern) - Ord(FItems[A].Pinned and FNoPattern);
  end;
  if Result = 0 then
  begin
    Result := Ord(FItems[A].IsAction) - Ord(FItems[B].IsAction);
  end;
  // Echte Mitglieder immer vor Postfix-Vorlagen (#188).
  if Result = 0 then
  begin
    Result := Ord(FItems[A].Postfix) - Ord(FItems[B].Postfix);
  end;
  // In der aktiven Konfiguration nicht vorhanden: ans Ende (#476).
  if Result = 0 then
  begin
    Result := Ord(FItems[A].Unavailable) - Ord(FItems[B].Unavailable);
  end;
end;

/// <summary>Gruppe: erwarteter Typ, inherited-Aufrufe, uses-Abschnitt, Aufzählungswerte.</summary>
function TRanker.CompareGroup(A, B: Integer): Integer;
begin
  Result := GroupOf(FItems[A], FAnyFits) - GroupOf(FItems[B], FAnyFits);
  if Result = 0 then
  begin
    Result := CompareFlow(A, B);
  end;
  // Vollständige inherited-Aufrufe vor den Namen der Vorfahrmethoden (#482).
  if Result = 0 then
  begin
    Result := InheritedRank(FItems[A]) - InheritedRank(FItems[B]);
  end;
  // uses-Abschnitt (#469): Projekt vor RTL/VCL vor Drittanbietern.
  if Result = 0 then
  begin
    Result := UsesRank(FItems[A]) - UsesRank(FItems[B]);
  end;
  // Aufzählungswerte vor den übrigen passenden Einträgen, ohne Präfix in Deklarationsreihenfolge (#448).
  if Result = 0 then
  begin
    Result := Ord(FItems[B].Ordinal > 0) - Ord(FItems[A].Ordinal > 0);
  end;
  if (Result = 0) and (FItems[A].Ordinal > 0) and FNoPattern then
  begin
    Result := FItems[A].Ordinal - FItems[B].Ordinal;
  end;
  // deprecated ans Ende der Gruppe; ohne Präfix innerhalb der Gruppe einer Vererbungstiefe (CompareGrouped), sonst
  // stünde ein Eintrag hinter der Überschrift eines anderen Vorfahren.
  if (Result = 0) and not FGrouped then
  begin
    Result := Ord(FItems[A].Deprecated) - Ord(FItems[B].Deprecated);
  end;
end;

/// <summary>Bei gleicher Güte nachrangig: Zugriffe einer Property, geschützte Mitglieder eines fremden Objekts,
/// lose Passung zum erwarteten Typ.</summary>
function TRanker.CompareSecondary(A, B: Integer): Integer;
begin
  Result := Ord(FItems[A].AccessorOf <> '') - Ord(FItems[B].AccessorOf <> '');
  if Result = 0 then
  begin
    Result := Ord(FItems[A].Restricted) - Ord(FItems[B].Restricted);
  end;
  if Result = 0 then
  begin
    Result := Ord(FItems[A].Fits and FItems[A].FitsLoosely) - Ord(FItems[B].Fits and FItems[B].FitsLoosely);
  end;
end;

/// <summary>Ohne Präfix: nach Bereich (lokal vor Parameter vor Feld …, #488), dann Gruppen nach Tiefe, darin
/// Gelerntes zuerst; Nachrangiges (CompareSecondary) und deprecated stehen hinten.</summary>
function TRanker.CompareGrouped(A, B: Integer): Integer;
begin
  Result := ScopeRank(FItems[A]) - ScopeRank(FItems[B]);
  if Result = 0 then
  begin
    Result := FItems[A].Depth - FItems[B].Depth;
  end;
  if (Result = 0) and (FItems[A].Depth > 0) then
  begin
    Result := CompareText(FItems[A].DeclaringClass, FItems[B].DeclaringClass);
  end;
  if Result = 0 then
  begin
    Result := Ord(FItems[A].Deprecated) - Ord(FItems[B].Deprecated);
  end;
  if Result = 0 then
  begin
    Result := CompareSecondary(A, B);
  end;
  if Result = 0 then
  begin
    Result := FBoosts[B] - FBoosts[A];
  end;
end;

/// <summary>Güte, dann Nachrangiges, dann Bereich (#488), dann Gelerntes (#418).</summary>
function TRanker.CompareScored(A, B: Integer): Integer;
begin
  Result := FScores[B] - FScores[A];
  if Result = 0 then
  begin
    Result := CompareSecondary(A, B);
  end;
  // Mit Präfix ordnet die letzte Verwendung in der Routine (#3253) erst bei gleicher Güte.
  if (Result = 0) and FOptions.ExpectedTypeGroups then
  begin
    Result := CompareValue(RecentKey(FItems[A]), RecentKey(FItems[B]));
  end;
  if Result = 0 then
  begin
    Result := ScopeRank(FItems[A]) - ScopeRank(FItems[B]);
  end;
  if Result = 0 then
  begin
    Result := FBoosts[B] - FBoosts[A];
  end;
  if (Result = 0) and FOptions.GroupInherited then
  begin
    Result := FItems[A].Depth - FItems[B].Depth;
  end;
end;

function TRanker.Compare(A, B: Integer): Integer;
begin
  Result := CompareKind(A, B);
  if Result = 0 then
  begin
    Result := CompareGroup(A, B);
  end;
  if Result <> 0 then
  begin
    Exit;
  end;
  if FGrouped then
  begin
    Result := CompareGrouped(A, B);
  end
  else
  begin
    Result := CompareScored(A, B);
  end;
  if Result = 0 then
  begin
    Result := FItems[A].Rank - FItems[B].Rank;
  end;
  if Result = 0 then
  begin
    Result := CompareText(FItems[A].Name, FItems[B].Name);
  end;
  if Result = 0 then
  begin
    Result := A - B;
  end;
end;

/// <summary>Überschrift vor AItem? Je Gruppe zum erwarteten Typ (#417), sonst vor jeder Gruppe geerbter Member
/// (#419). APrevious ist der Eintrag davor, FNone vor dem ersten nach den Favoriten (AIsFirst).</summary>
function TRanker.NeedsHeader(const AItem, APrevious: TAtlasCompletionItem; AIsFirst: Boolean;
  const AState: TArrangeState): Boolean;
begin
  if AItem.Inaccessible <> '' then
  begin
    Result := AIsFirst or (APrevious.Inaccessible = '');
  end
  else if AItem.Unknown <> '' then
  begin
    Result := AIsFirst or (APrevious.Unknown = '');
  end
  else if InForm(AItem) then
  begin
    // Bei erwartetem Typ (#3233) bilden die nicht passenden Formulareinträge einen eigenen Block.
    Result := AIsFirst or not InForm(APrevious) or (FormLeads(AItem) <> FormLeads(APrevious));
  end
  else if IsGuarded(AItem) then
  begin
    Result := AIsFirst or not IsGuarded(APrevious);
  end
  // Sender (#480) und Typargumente (#450): eine Überschrift über der Liste.
  else if AIsFirst and ((AItem.Sender <> '') or (AItem.TypeParam <> '')) then
  begin
    Result := True;
  end
  // uses-Abschnitt (#469): eine Überschrift je Gruppe (Projekt, RTL/VCL, Drittanbieter).
  else if AItem.UsesGroup <> '' then
  begin
    Result := AIsFirst or (APrevious.UsesGroup <> AItem.UsesGroup);
  end
  else
  begin
    Result := FollowingHeader(AItem, APrevious, AState);
  end;
end;

function TRanker.FollowingHeader(const AItem, APrevious: TAtlasCompletionItem; const AState: TArrangeState): Boolean;
begin
  // Nach der Formulargruppe bzw. der Gruppe einer Typprüfung (#2107) eine Überschrift über dem Rest („Weitere“
  // bzw. die Gruppe zum erwarteten Typ).
  if InForm(APrevious) or IsGuarded(APrevious) then
  begin
    Result := True;
  end
  else if FAnyFits and (AItem.ExpectedType <> '') and not AItem.IsAction then
  begin
    Result := GroupOf(AItem, FAnyFits) <> AState.Group;
  end
  else
  begin
    Result := FGrouped and (AItem.Depth > 0) and ((AItem.Depth <> AState.Depth) or
      not SameText(AItem.DeclaringClass, AState.Container));
  end;
end;

function TRanker.Arrange(AFound: TList<Integer>): TArray<Integer>;
var
  mOrdered: TList<Integer>;
  mState: TArrangeState;
  mPosition, mFirst, mIndex: Integer;
  mHeader: Boolean;
begin
  mState.Group := -1;
  mState.Depth := 0;
  mState.Container := '';
  // Favoriten (#458) stehen vorne und ohne Überschrift; die übrigen Gruppen beginnen bei mFirst.
  mFirst := 0;
  while (mFirst < AFound.Count) and FItems[AFound[mFirst]].Favorite do
  begin
    Inc(mFirst);
  end;
  // In einer Liste sammeln: Anhängen an das Array kopierte es bei jedem Eintrag (#616).
  mOrdered := TList<Integer>.Create;
  try
    for mPosition := 0 to AFound.Count - 1 do
    begin
      mIndex := AFound[mPosition];
      if mPosition >= mFirst then
      begin
        if mPosition = mFirst then
        begin
          mHeader := NeedsHeader(FItems[mIndex], FNone, True, mState);
        end
        else
        begin
          mHeader := NeedsHeader(FItems[mIndex], FItems[AFound[mPosition - 1]], False, mState);
        end;
        if mHeader then
        begin
          mOrdered.Add(HeaderOf(FItems[mIndex]));
        end;
        mState.Group := GroupOf(FItems[mIndex], FAnyFits);
        mState.Depth := FItems[mIndex].Depth;
        mState.Container := FItems[mIndex].DeclaringClass;
      end;
      mOrdered.Add(mIndex);
    end;
    Result := mOrdered.ToArray;
  finally
    mOrdered.Free;
  end;
end;

function TRanker.Order(const APattern: string): TArray<Integer>;
var
  mFound: TList<Integer>;
begin
  mFound := TList<Integer>.Create;
  try
    Collect(APattern, mFound);
    mFound.Sort(TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result := Compare(A, B);
      end));
    MoveVariants(FItems, mFound);
    Result := Arrange(mFound);
  finally
    mFound.Free;
  end;
end;

/// <summary>Position der Überschrift cUnknownHeader (#471) in AOrder; Länge ohne.</summary>
function UnknownStart(const AOrder: TArray<Integer>): Integer;
var
  mPosition: Integer;
begin
  for mPosition := 0 to High(AOrder) do
  begin
    if AOrder[mPosition] = TAtlasRanking.cUnknownHeader then
    begin
      Exit(mPosition);
    end;
  end;
  Result := Length(AOrder);
end;

/// <summary>ARest vor der Gruppe des unbekannten Namens (#497): bei Rest unter cRestHeader. ARestStart wird die
/// Position des ersten Rest-Eintrags; ohne Rest bleibt alles, wie es ist.</summary>
function WithRest(const AOrder, ARest: TArray<Integer>; AMode: TAtlasListMode; var ARestStart: Integer):
  TArray<Integer>;
var
  mUnknown: Integer;
begin
  if Length(ARest) = 0 then
  begin
    Exit(AOrder);
  end;
  mUnknown := UnknownStart(AOrder);
  if AMode = TAtlasListMode.Rest then
  begin
    ARestStart := mUnknown + 1;
    Result := Copy(AOrder, 0, mUnknown) + [TAtlasRanking.cRestHeader] + ARest + Copy(AOrder, mUnknown, MaxInt);
  end
  else
  begin
    ARestStart := mUnknown;
    Result := Copy(AOrder, 0, mUnknown) + ARest + Copy(AOrder, mUnknown, MaxInt);
  end;
end;

class function TAtlasRanking.Order(const AItems: TAtlasCompletionItems; const APattern: string;
  const AOptions: TAtlasRankOptions): TArray<Integer>;
var
  mRestStart: Integer;
begin
  Result := Order(AItems, APattern, AOptions, mRestStart);
end;

class function TAtlasRanking.Order(const AItems: TAtlasCompletionItems; const APattern: string;
  const AOptions: TAtlasRankOptions; out ARestStart: Integer): TArray<Integer>;
var
  mRanker: TRanker;
  mUnknown: Integer;
begin
  ARestStart := -1;
  mRanker := TRanker.Create(AItems, APattern, AOptions);
  try
    Result := WithConversions(AItems, mRanker.Order(APattern), AOptions);
    // Tippfehler (#485): wenig reguläre Treffer, dann bis zu cMaxTypos ähnliche Namen unter „Meintest du“, vor
    // der Gruppe des unbekannten Namens (#471), die nicht als Treffer zählt.
    mUnknown := UnknownStart(Result);
    if (ItemCount(Copy(Result, 0, mUnknown)) < cMinRegular) and (TAtlasCompletionMatcher.TypoLimit(APattern) > 0) then
    begin
      Result := Copy(Result, 0, mUnknown) + Typos(AItems, APattern, AOptions, mRanker.Scores, mRanker.Boosts) +
        Copy(Result, mUnknown, MaxInt);
    end;
    // Rest der Liste (#497): hinter Treffern und Tippfehlern, vor dem unbekannten Namen.
    if (AOptions.ListMode <> TAtlasListMode.Filter) and (APattern <> '') then
    begin
      Result := WithRest(Result, RestOf(AItems, AOptions, mRanker.Scores, Result), AOptions.ListMode, ARestStart);
    end;
  finally
    mRanker.Free;
  end;
end;

class function TAtlasRanking.ChipCounts(const AItems: TAtlasCompletionItems;
  const APattern: string): TAtlasChipCounts;
var
  mChip: TAtlasChip;
  mItem: TAtlasCompletionItem;
begin
  for mChip := Low(TAtlasChip) to High(TAtlasChip) do
  begin
    Result[mChip] := 0;
  end;
  // Umwandlungen (#490) zählen nicht doppelt.
  for mItem in AItems do
  begin
    if (mItem.Conversion = '') and (mItem.Inaccessible = '') and
      (ScoreOf(mItem, APattern) <> TAtlasCompletionMatcher.cNoMatch) then
    begin
      Inc(Result[TAtlasChip.All]);
      if ChipOf(mItem) <> TAtlasChip.All then
      begin
        Inc(Result[ChipOf(mItem)]);
      end;
    end;
  end;
end;

class function TAtlasRanking.ItemCount(const AOrder: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex in AOrder do
  begin
    if not IsHeader(mIndex) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasRanking.AnyTypeFits(const AItems: TAtlasCompletionItems): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(AItems) do
  begin
    if AItems[mIndex].Fits and (AItems[mIndex].Kind in [TAtlasItemKind.Type_, TAtlasItemKind.Class_,
      TAtlasItemKind.Interface_]) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasRanking.UnfitType(const AItem: TAtlasCompletionItem; AAnyTypeFits: Boolean): Boolean;
begin
  Result := AAnyTypeFits and (AItem.Kind in [TAtlasItemKind.Type_, TAtlasItemKind.Class_, TAtlasItemKind.Interface_,
    TAtlasItemKind.Record_, TAtlasItemKind.Enum]) and (AItem.ExpectedType <> '') and not AItem.Fits and
    (AItem.ContainsVia = '');
end;

class function TAtlasRanking.InFormGroup(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := (AItem.Form <> '') and (AItem.ContainsVia = '');
end;

class function TAtlasRanking.InGuardGroup(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := ((AItem.Narrowed <> '') or (AItem.DescendantOf <> '')) and (AItem.ContainsVia = '');
end;

class function TAtlasRanking.IsHeader(AValue: Integer): Boolean;
begin
  Result := AValue < 0;
end;

class function TAtlasRanking.OnlyTypos(const AOrder: TArray<Integer>): Boolean;
begin
  Result := (Length(AOrder) > 1) and (AOrder[0] = cTypoHeader);
end;

class function TAtlasRanking.Inaccessible(const AItems: TAtlasCompletionItems;
  const APattern: string): TArray<Integer>;
var
  mItems: TAtlasCompletionItems;
  mFound: TList<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  if APattern = '' then
  begin
    Exit;
  end;
  mItems := AItems;
  mFound := TList<Integer>.Create;
  try
    for mIndex := 0 to High(mItems) do
    begin
      if (mItems[mIndex].Inaccessible <> '') and (TAtlasCompletionMatcher.Score(APattern, mItems[mIndex].Name) <>
        TAtlasCompletionMatcher.cNoMatch) then
      begin
        mFound.Add(mIndex);
      end;
    end;
    // Eindeutig: bei gleichem Namen nach Index.
    mFound.Sort(TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result := CompareText(mItems[A].Name, mItems[B].Name);
        if Result = 0 then
        begin
          Result := A - B;
        end;
      end));
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TAtlasRanking.ProjectBoost(ACount: Integer): Integer;
begin
  Result := 0;
  if ACount > 0 then
  begin
    Result := Min(cMaxProjectBoost, 1 + Trunc(cProjectBoostPerDoubling * Log2(ACount)));
  end;
end;

end.
