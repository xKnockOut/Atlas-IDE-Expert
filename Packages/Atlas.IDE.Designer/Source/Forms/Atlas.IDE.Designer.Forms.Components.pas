/// <summary>Designer-Leiste, ohne VCL und Windows: Suche, Zeilengruppen und Ausrichten der Komponenten.</summary>
/// <remarks>
/// Designer-Leiste (#1442), ohne VCL und Windows:
/// - TAtlasDesignerSearch: Suche im Fenster „Komponenten suchen“ über die
///   Komponenten des Formulars im Designer, ohne Groß-/Kleinschreibung, in
///   Name, Caption/Text und Klasse (wählbar). Reihenfolge: gleicher Name,
///   Name beginnt mit dem Suchwort, Wortanfang im Namen (nach „_“ oder vor
///   einem Großbuchstaben, „OK“ in „btnOK“), irgendwo im Namen; danach Treffer
///   nur in Caption/Text, dann nur in der Klasse. Unscharf (#539,
///   designer.fuzzySearch): stehen die Zeichen des Suchworts nur in ihrer
///   Reihenfolge in Name oder Caption („bspei“ in „btnSpeichern“), kommt der
///   Treffer nach allen anderen. Bei Gleichstand nach Namen,
///   dann nach Lage im Formular. Ohne Suchwort: alle Komponenten der Art nach
///   Namen. Art: alle, Steuerelemente, nichtvisuelle, Container.
/// - TAtlasDesignerRowGroups: Zeilen der Liste mit Gruppenköpfen nach
///   Elternelement (Hierarchie), nach Klasse oder flach; Gruppen in der
///   Reihenfolge ihres besten Treffers.
/// - TAtlasDesignerAlign: Ausrichten der Auswahl (experimentell). Bezug ist die
///   zuerst gewählte Komponente; Abstände verteilen hält die äußeren fest.
///   StartsGroup gliedert das Menü am Pfeil.
/// - EventMethod: Methode, die „zum Ereignis springen“ im Suchfenster zeigt.</remarks>
unit Atlas.IDE.Designer.Forms.Components;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Components;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie gut ein Text zum Suchwort passt; None = gar nicht.</summary>
  TAtlasDesignerMatch = (Exact, Prefix, WordStart, Contains, Fuzzy, None);
{$SCOPEDENUMS OFF}

  TAtlasDesignerSearch = class
  public
    /// <summary>Wie gut passt AText zu APattern (ohne Groß-/Kleinschreibung)? Leeres Suchwort: None. Fuzzy nur
    /// mit AFuzzy und ab zwei Zeichen.</summary>
    class function MatchOf(const AText, APattern: string; AFuzzy: Boolean): TAtlasDesignerMatch; overload; static;
    /// <summary>MatchOf ohne unscharfe Treffer.</summary>
    class function MatchOf(const AText, APattern: string): TAtlasDesignerMatch; overload; static;
    /// <summary>Gehört AItem zur Art AKind?</summary>
    class function OfKind(const AItem: TAtlasDesignerItem; AKind: TAtlasDesignerKind): Boolean; static;
    /// <summary>Indizes der Treffer in AItems, beste zuerst. Ohne Suchwort alle der Art nach Namen. AFuzzy
    /// nimmt unscharfe Treffer in Name und Caption dazu.</summary>
    class function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind; AFuzzy: Boolean): TArray<Integer>; overload; static;
    /// <summary>Find ohne unscharfe Treffer.</summary>
    class function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind): TArray<Integer>; overload; static;
    /// <summary>Nächster Index von AIndex aus um ADelta, am Rand stehen bleiben; -1 ohne Zeilen.</summary>
    class function Step(AIndex, ACount, ADelta: Integer): Integer; static;
    /// <summary>Methode zum Ereignis OnClick, sonst zum ersten belegten Ereignis („OnX = Methode“); '' ohne.</summary>
    class function EventMethod(const AEvents: TArray<string>): string; static;
  end;

  TAtlasDesignerRowGroups = class
  public
    /// <summary>Zeilen für die Treffer AHits (beste zuerst); flach ohne Köpfe. ARootName heißt die Gruppe ohne
    /// Elternelement.</summary>
    class function Rows(const AItems: TArray<TAtlasDesignerItem>; const AHits: TArray<Integer>;
      AGrouping: TAtlasDesignerGrouping; const ARootName: string): TArray<TAtlasDesignerRow>; static;
  end;

  TAtlasDesignerAlign = class
  public
    /// <summary>Neue Lage der Auswahl ARects (ARects[0] = Bezug); AParent = Client des gemeinsamen Elternelements.
    /// Abstände verteilen braucht mindestens drei.</summary>
    class function Apply(AKind: TAtlasAlignKind; const ARects: TArray<TRect>; const AParent: TRect): TArray<TRect>;
      static;
    /// <summary>Wirkt AKind auf ACount gewählte Steuerelemente?</summary>
    class function Applicable(AKind: TAtlasAlignKind; ACount: Integer): Boolean; static;
    /// <summary>Beginnt mit AKind eine neue Gruppe im Menü (Kanten, Mitten, im Elternelement, Größe,
    /// Abstände)? Davor steht ein Trennstrich.</summary>
    class function StartsGroup(AKind: TAtlasAlignKind): Boolean; static;
  end;

  /// <summary>IAtlasDesignerAlign über die Klassenmethoden von TAtlasDesignerAlign (für das Hosting).</summary>
  TAtlasDesignerAlignService = class(TInterfacedObject, IAtlasDesignerAlign)
  public
    /// <inheritdoc/>
    function Apply(AKind: TAtlasAlignKind; const ARects: TArray<TRect>; const AParent: TRect): TArray<TRect>;
    /// <inheritdoc/>
    function Applicable(AKind: TAtlasAlignKind; ACount: Integer): Boolean;
    /// <inheritdoc/>
    function StartsGroup(AKind: TAtlasAlignKind): Boolean;
  end;

  /// <summary>IAtlasDesignerRowGroups über die Klassenmethoden von TAtlasDesignerRowGroups (für das Hosting).</summary>
  TAtlasDesignerRowGroupsService = class(TInterfacedObject, IAtlasDesignerRowGroups)
  public
    /// <inheritdoc/>
    function Rows(const AItems: TArray<TAtlasDesignerItem>; const AHits: TArray<Integer>;
      AGrouping: TAtlasDesignerGrouping; const ARootName: string): TArray<TAtlasDesignerRow>;
  end;

  /// <summary>IAtlasDesignerSearch über die Klassenmethoden von TAtlasDesignerSearch (für das Hosting).</summary>
  TAtlasDesignerSearchService = class(TInterfacedObject, IAtlasDesignerSearch)
  public
    /// <inheritdoc/>
    function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind; AFuzzy: Boolean): TArray<Integer>; overload;
    /// <inheritdoc/>
    function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind): TArray<Integer>; overload;
    /// <inheritdoc/>
    function EventMethod(const AEvents: TArray<string>): string;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections;

function Key(const AText: string): string;
begin
  Result := LowerCase(AText);
end;

{ TAtlasDesignerSearch }

function IsUpper(AChar: Char): Boolean;
begin
  Result := (AChar >= 'A') and (AChar <= 'Z');
end;

function IsLower(AChar: Char): Boolean;
begin
  Result := ((AChar >= 'a') and (AChar <= 'z')) or ((AChar >= '0') and (AChar <= '9'));
end;

/// <summary>Beginnt an APos (1-basiert) ein Wort: Anfang, nach „_“ oder Leerzeichen, Großbuchstabe nach
/// Kleinbuchstaben.</summary>
function WordStartsAt(const AText: string; APos: Integer): Boolean;
begin
  if APos <= 1 then
  begin
    Exit(True);
  end;
  if (AText[APos - 1] = '_') or (AText[APos - 1] = ' ') then
  begin
    Exit(True);
  end;
  Result := IsUpper(AText[APos]) and IsLower(AText[APos - 1]);
end;

/// <summary>Treffer ab APos in AKey (Schlüssel von AText): Zählt ein Vorkommen an einem Wortanfang, ist es ein
/// Wortanfang-Treffer, sonst ein Teiltreffer.</summary>
function LaterMatch(const AText, AKey, APattern: string; APos: Integer): TAtlasDesignerMatch;
var
  mPos: Integer;
begin
  Result := TAtlasDesignerMatch.Contains;
  mPos := APos;
  while mPos > 0 do
  begin
    if WordStartsAt(AText, mPos) then
    begin
      Exit(TAtlasDesignerMatch.WordStart);
    end;
    mPos := Pos(APattern, AKey, mPos + 1);
  end;
end;

const
  /// <summary>Kürzestes Suchwort für unscharfe Treffer; ein Zeichen fände fast alles.</summary>
  cMinFuzzy = 2;

/// <summary>Stehen alle Zeichen von APattern (ohne Leerzeichen) in dieser Reihenfolge in AKey?</summary>
function InOrder(const AKey, APattern: string): Boolean;
var
  mText, mChar: Integer;
begin
  mText := 1;
  for mChar := 1 to Length(APattern) do
  begin
    if APattern[mChar] = ' ' then
    begin
      Continue;
    end;
    while (mText <= Length(AKey)) and (AKey[mText] <> APattern[mChar]) do
    begin
      Inc(mText);
    end;
    if mText > Length(AKey) then
    begin
      Exit(False);
    end;
    Inc(mText);
  end;
  Result := True;
end;

{ TAtlasDesignerSearch }

class function TAtlasDesignerSearch.MatchOf(const AText, APattern: string; AFuzzy: Boolean): TAtlasDesignerMatch;
var
  mText, mPattern: string;
  mPos: Integer;
begin
  Result := TAtlasDesignerMatch.None;
  mPattern := Key(Trim(APattern));
  if (mPattern = '') or (AText = '') then
  begin
    Exit;
  end;
  mText := Key(AText);
  mPos := Pos(mPattern, mText);
  if mText = mPattern then
  begin
    Result := TAtlasDesignerMatch.Exact;
  end
  else if mPos = 1 then
  begin
    Result := TAtlasDesignerMatch.Prefix;
  end
  else if mPos > 1 then
  begin
    Result := LaterMatch(AText, mText, mPattern, mPos);
  end
  else if AFuzzy and (Length(mPattern) >= cMinFuzzy) and InOrder(mText, mPattern) then
  begin
    Result := TAtlasDesignerMatch.Fuzzy;
  end;
end;

class function TAtlasDesignerSearch.MatchOf(const AText, APattern: string): TAtlasDesignerMatch;
begin
  Result := MatchOf(AText, APattern, False);
end;

function FieldText(const AItem: TAtlasDesignerItem; AField: TAtlasDesignerField): string;
begin
  case AField of
    TAtlasDesignerField.Caption:
      Result := AItem.Caption;
    TAtlasDesignerField.ClassName:
      Result := AItem.TypeName;
  else
    Result := AItem.Name;
  end;
end;

/// <summary>Rang eines Treffers: 0–3 im Namen, 4–7 nur in Caption/Text, 8–11 nur in der Klasse, danach unscharf
/// 12 im Namen, 13 in Caption/Text (nie in der Klasse); -1 kein Treffer.</summary>
function RankOf(const AItem: TAtlasDesignerItem; const APattern: string; AFields: TAtlasDesignerFields;
  AFuzzy: Boolean): Integer;
const
  cPerField = Ord(TAtlasDesignerMatch.Fuzzy);
  cFuzzyBase = cPerField * (Ord(High(TAtlasDesignerField)) + 1);
var
  mField: TAtlasDesignerField;
  mMatch: TAtlasDesignerMatch;
begin
  Result := -1;
  for mField := Low(TAtlasDesignerField) to High(TAtlasDesignerField) do
  begin
    if not (mField in AFields) then
    begin
      Continue;
    end;
    mMatch := TAtlasDesignerSearch.MatchOf(FieldText(AItem, mField), APattern,
      AFuzzy and (mField <> TAtlasDesignerField.ClassName));
    if mMatch = TAtlasDesignerMatch.Fuzzy then
    begin
      if Result < 0 then
      begin
        Result := cFuzzyBase + Ord(mField);
      end;
    end
    else if mMatch <> TAtlasDesignerMatch.None then
    begin
      Exit(cPerField * Ord(mField) + Ord(mMatch));
    end;
  end;
end;

class function TAtlasDesignerSearch.OfKind(const AItem: TAtlasDesignerItem; AKind: TAtlasDesignerKind): Boolean;
begin
  case AKind of
    TAtlasDesignerKind.Controls:
      Result := AItem.Visual;
    TAtlasDesignerKind.NonVisual:
      Result := not AItem.Visual;
    TAtlasDesignerKind.Containers:
      Result := AItem.Visual and AItem.Container;
  else
    Result := True;
  end;
end;

class function TAtlasDesignerSearch.Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
  AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind; AFuzzy: Boolean): TArray<Integer>;
var
  mHits: TList<Integer>;
  mRanks: TArray<Integer>;
  mIndex: Integer;
  mItems: TArray<TAtlasDesignerItem>;
  mAll: Boolean;
begin
  Result := nil;
  mItems := AItems;
  mAll := Trim(APattern) = '';
  SetLength(mRanks, Length(AItems));
  mHits := TList<Integer>.Create;
  try
    for mIndex := 0 to High(AItems) do
    begin
      if (AItems[mIndex].Name = '') or not OfKind(AItems[mIndex], AKind) then
      begin
        Continue;
      end;
      if mAll then
      begin
        mRanks[mIndex] := 0;
      end
      else
      begin
        mRanks[mIndex] := RankOf(AItems[mIndex], APattern, AFields, AFuzzy);
      end;
      if mRanks[mIndex] >= 0 then
      begin
        mHits.Add(mIndex);
      end;
    end;
    // Sort ist nicht stabil: bei Gleichstand eindeutig nach Name, dann nach Lage.
    mHits.Sort(TComparer<Integer>.Construct(
      function(const ALeft, ARight: Integer): Integer
      begin
        Result := mRanks[ALeft] - mRanks[ARight];
        if Result = 0 then
        begin
          Result := CompareText(mItems[ALeft].Name, mItems[ARight].Name);
        end;
        if Result = 0 then
        begin
          Result := ALeft - ARight;
        end;
      end));
    Result := mHits.ToArray;
  finally
    mHits.Free;
  end;
end;

class function TAtlasDesignerSearch.Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
  AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind): TArray<Integer>;
begin
  Result := Find(AItems, APattern, AFields, AKind, False);
end;

class function TAtlasDesignerSearch.Step(AIndex, ACount, ADelta: Integer): Integer;
begin
  if ACount <= 0 then
  begin
    Exit(-1);
  end;
  Result := EnsureRange(AIndex + ADelta, 0, ACount - 1);
end;

class function TAtlasDesignerSearch.EventMethod(const AEvents: TArray<string>): string;
const
  cAssign = ' = ';
var
  mEvent, mItem: string;
  mPos: Integer;
begin
  Result := '';
  if Length(AEvents) = 0 then
  begin
    Exit;
  end;
  mEvent := AEvents[0];
  for mItem in AEvents do
  begin
    if mItem.StartsWith('OnClick ', True) then
    begin
      mEvent := mItem;
    end;
  end;
  mPos := Pos(cAssign, mEvent);
  if mPos > 0 then
  begin
    Result := Copy(mEvent, mPos + Length(cAssign), MaxInt);
  end;
end;

{ TAtlasDesignerRowGroups }

function ItemRow(AItem: Integer): TAtlasDesignerRow;
begin
  Result := Default(TAtlasDesignerRow);
  Result.Item := AItem;
end;

function HeaderRow(const ACaption: string; ACount: Integer): TAtlasDesignerRow;
begin
  Result := Default(TAtlasDesignerRow);
  Result.Header := True;
  Result.Caption := ACaption;
  Result.Count := ACount;
  Result.Item := -1;
end;

/// <summary>Gruppe eines Treffers: Klasse oder Elternelement; ohne Elternelement das Formular.</summary>
function GroupOf(const AItem: TAtlasDesignerItem; AGrouping: TAtlasDesignerGrouping; const ARootName: string): string;
begin
  if AGrouping = TAtlasDesignerGrouping.ClassName then
  begin
    Result := AItem.TypeName;
  end
  else
  begin
    Result := AItem.ParentName;
  end;
  if Result = '' then
  begin
    Result := ARootName;
  end;
end;

/// <summary>Kopfzeile je Gruppe in der Reihenfolge des ersten Treffers, darunter ihre Treffer.</summary>
procedure AddGroupedRows(ARows: TList<TAtlasDesignerRow>; const AItems: TArray<TAtlasDesignerItem>;
  const AHits: TArray<Integer>; AGrouping: TAtlasDesignerGrouping; const ARootName: string);
var
  mOrder: TList<string>;
  mGroups: TObjectDictionary<string, TList<Integer>>;
  mList: TList<Integer>;
  mHit, mItem: Integer;
  mGroup: string;
begin
  mOrder := TList<string>.Create;
  mGroups := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    for mHit in AHits do
    begin
      mGroup := GroupOf(AItems[mHit], AGrouping, ARootName);
      if not mGroups.TryGetValue(mGroup, mList) then
      begin
        mList := TList<Integer>.Create;
        mGroups.Add(mGroup, mList);
        mOrder.Add(mGroup);
      end;
      mList.Add(mHit);
    end;
    for mGroup in mOrder do
    begin
      mList := mGroups[mGroup];
      ARows.Add(HeaderRow(mGroup, mList.Count));
      for mItem in mList do
      begin
        ARows.Add(ItemRow(mItem));
      end;
    end;
  finally
    mGroups.Free;
    mOrder.Free;
  end;
end;

{ TAtlasDesignerRowGroups }

class function TAtlasDesignerRowGroups.Rows(const AItems: TArray<TAtlasDesignerItem>; const AHits: TArray<Integer>;
  AGrouping: TAtlasDesignerGrouping; const ARootName: string): TArray<TAtlasDesignerRow>;
var
  mHit: Integer;
  mRows: TList<TAtlasDesignerRow>;
begin
  mRows := TList<TAtlasDesignerRow>.Create;
  try
    if AGrouping = TAtlasDesignerGrouping.Flat then
    begin
      for mHit in AHits do
      begin
        mRows.Add(ItemRow(mHit));
      end;
    end
    else
    begin
      AddGroupedRows(mRows, AItems, AHits, AGrouping, ARootName);
    end;
    Result := mRows.ToArray;
  finally
    mRows.Free;
  end;
end;

{ TAtlasDesignerAlign }

class function TAtlasDesignerAlign.StartsGroup(AKind: TAtlasAlignKind): Boolean;
begin
  Result := AKind in [TAtlasAlignKind.CentersH, TAtlasAlignKind.CenterInParentH, TAtlasAlignKind.SameWidth,
    TAtlasAlignKind.SpaceH];
end;

class function TAtlasDesignerAlign.Applicable(AKind: TAtlasAlignKind; ACount: Integer): Boolean;
const
  /// <summary>Verteilen braucht zwei äußere Steuerelemente, die bleiben, und eins dazwischen.</summary>
  cMinForSpacing = 3;
begin
  case AKind of
    TAtlasAlignKind.CenterInParentH, TAtlasAlignKind.CenterInParentV:
      Result := ACount >= 1;
    TAtlasAlignKind.SpaceH, TAtlasAlignKind.SpaceV:
      Result := ACount >= cMinForSpacing;
  else
    Result := ACount >= 2;
  end;
end;

function Moved(const ARect: TRect; ALeft, ATop: Integer): TRect;
begin
  Result := Rect(ALeft, ATop, ALeft + ARect.Width, ATop + ARect.Height);
end;

/// <summary>Breite (waagrecht) bzw. Höhe (senkrecht).</summary>
function Extent(const ARect: TRect; AHorizontal: Boolean): Integer;
begin
  if AHorizontal then
  begin
    Result := ARect.Width;
  end
  else
  begin
    Result := ARect.Height;
  end;
end;

/// <summary>Linke bzw. obere Kante.</summary>
function StartOf(const ARect: TRect; AHorizontal: Boolean): Integer;
begin
  if AHorizontal then
  begin
    Result := ARect.Left;
  end
  else
  begin
    Result := ARect.Top;
  end;
end;

/// <summary>Rechte bzw. untere Kante.</summary>
function EndOf(const ARect: TRect; AHorizontal: Boolean): Integer;
begin
  if AHorizontal then
  begin
    Result := ARect.Right;
  end
  else
  begin
    Result := ARect.Bottom;
  end;
end;

/// <summary>ARect mit der linken bzw. oberen Kante an APos.</summary>
function PlacedAt(const ARect: TRect; APos: Integer; AHorizontal: Boolean): TRect;
begin
  if AHorizontal then
  begin
    Result := Moved(ARect, APos, ARect.Top);
  end
  else
  begin
    Result := Moved(ARect, ARect.Left, APos);
  end;
end;

/// <summary>Indizes von ARects nach Lage; bei Gleichstand nach Index.</summary>
function SortedOrder(const ARects: TArray<TRect>; AHorizontal: Boolean): TArray<Integer>;
var
  mIndex: Integer;
  mRects: TArray<TRect>;
begin
  mRects := ARects;
  SetLength(Result, Length(ARects));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mIndex;
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := StartOf(mRects[ALeft], AHorizontal) - StartOf(mRects[ARight], AHorizontal);
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
end;

/// <summary>Abstände zwischen den Rechtecken gleich verteilen; die äußeren (nach Lage) bleiben.</summary>
function Spaced(const ARects: TArray<TRect>; AHorizontal: Boolean): TArray<TRect>;
var
  mOrder: TArray<Integer>;
  mIndex, mTotal, mSpan, mGap, mRest, mPos: Integer;
  mRect: TRect;
begin
  Result := Copy(ARects);
  mOrder := SortedOrder(ARects, AHorizontal);
  mTotal := 0;
  for mRect in ARects do
  begin
    Inc(mTotal, Extent(mRect, AHorizontal));
  end;
  mPos := StartOf(ARects[mOrder[0]], AHorizontal);
  mSpan := EndOf(ARects[mOrder[High(mOrder)]], AHorizontal) - mPos;
  // Ganzzahlig: Der Rest geht an die ersten Lücken, damit das letzte genau an seiner Stelle bleibt.
  mGap := (mSpan - mTotal) div High(mOrder);
  mRest := (mSpan - mTotal) mod High(mOrder);
  for mIndex := 0 to High(mOrder) - 1 do
  begin
    mRect := ARects[mOrder[mIndex]];
    Result[mOrder[mIndex]] := PlacedAt(mRect, mPos, AHorizontal);
    mPos := mPos + Extent(mRect, AHorizontal) + mGap;
    if mIndex < mRest then
    begin
      Inc(mPos);
    end;
  end;
end;

/// <summary>Die Auswahl als Ganzes in der Mitte von AParent; ihre Abstände untereinander bleiben.</summary>
function CenteredInParent(AKind: TAtlasAlignKind; const ARects: TArray<TRect>; const AParent: TRect): TArray<TRect>;
var
  mIndex, mDX, mDY: Integer;
  mBox: TRect;
begin
  SetLength(Result, Length(ARects));
  mBox := ARects[0];
  for mIndex := 1 to High(ARects) do
  begin
    mBox.Union(ARects[mIndex]);
  end;
  mDX := 0;
  mDY := 0;
  if AKind = TAtlasAlignKind.CenterInParentH then
  begin
    mDX := AParent.Left + (AParent.Width - mBox.Width) div 2 - mBox.Left;
  end
  else
  begin
    mDY := AParent.Top + (AParent.Height - mBox.Height) div 2 - mBox.Top;
  end;
  for mIndex := 0 to High(ARects) do
  begin
    Result[mIndex] := Moved(ARects[mIndex], ARects[mIndex].Left + mDX, ARects[mIndex].Top + mDY);
  end;
end;

/// <summary>ARect am Bezugselement ARef ausgerichtet.</summary>
function AlignedTo(AKind: TAtlasAlignKind; const ARef, ARect: TRect): TRect;
begin
  // Ohne Bezugselement (Mitte im Elternelement, Abstände): in TAtlasDesignerAlign.Apply erledigt.
  Result := ARect;
  case AKind of
    TAtlasAlignKind.Lefts:
      Result := Moved(ARect, ARef.Left, ARect.Top);
    TAtlasAlignKind.Rights:
      Result := Moved(ARect, ARef.Right - ARect.Width, ARect.Top);
    TAtlasAlignKind.Tops:
      Result := Moved(ARect, ARect.Left, ARef.Top);
    TAtlasAlignKind.Bottoms:
      Result := Moved(ARect, ARect.Left, ARef.Bottom - ARect.Height);
    TAtlasAlignKind.CentersH:
      Result := Moved(ARect, ARef.Left + (ARef.Width - ARect.Width) div 2, ARect.Top);
    TAtlasAlignKind.CentersV:
      Result := Moved(ARect, ARect.Left, ARef.Top + (ARef.Height - ARect.Height) div 2);
    TAtlasAlignKind.SameWidth:
      Result := Rect(ARect.Left, ARect.Top, ARect.Left + ARef.Width, ARect.Bottom);
    TAtlasAlignKind.SameHeight:
      Result := Rect(ARect.Left, ARect.Top, ARect.Right, ARect.Top + ARef.Height);
    TAtlasAlignKind.CenterInParentH, TAtlasAlignKind.CenterInParentV, TAtlasAlignKind.SpaceH,
    TAtlasAlignKind.SpaceV:
      ;
  end;
end;

class function TAtlasDesignerAlign.Apply(AKind: TAtlasAlignKind; const ARects: TArray<TRect>;
  const AParent: TRect): TArray<TRect>;
var
  mIndex: Integer;
begin
  Result := Copy(ARects);
  if not Applicable(AKind, Length(ARects)) then
  begin
    Exit;
  end;
  case AKind of
    TAtlasAlignKind.SpaceH:
      Result := Spaced(ARects, True);
    TAtlasAlignKind.SpaceV:
      Result := Spaced(ARects, False);
    TAtlasAlignKind.CenterInParentH, TAtlasAlignKind.CenterInParentV:
      Result := CenteredInParent(AKind, ARects, AParent);
    // Ausrichten am ersten Element.
    TAtlasAlignKind.Lefts, TAtlasAlignKind.Rights, TAtlasAlignKind.Tops, TAtlasAlignKind.Bottoms,
    TAtlasAlignKind.CentersH, TAtlasAlignKind.CentersV, TAtlasAlignKind.SameWidth, TAtlasAlignKind.SameHeight:
      begin
        for mIndex := 1 to High(ARects) do
        begin
          Result[mIndex] := AlignedTo(AKind, ARects[0], ARects[mIndex]);
        end;
      end;
  end;
end;

{ TAtlasDesignerAlignService }

function TAtlasDesignerAlignService.Apply(AKind: TAtlasAlignKind; const ARects: TArray<TRect>;
    const AParent: TRect): TArray<TRect>;
begin
  Result := TAtlasDesignerAlign.Apply(AKind, ARects, AParent);
end;

function TAtlasDesignerAlignService.Applicable(AKind: TAtlasAlignKind; ACount: Integer): Boolean;
begin
  Result := TAtlasDesignerAlign.Applicable(AKind, ACount);
end;

function TAtlasDesignerAlignService.StartsGroup(AKind: TAtlasAlignKind): Boolean;
begin
  Result := TAtlasDesignerAlign.StartsGroup(AKind);
end;

{ TAtlasDesignerRowGroupsService }

function TAtlasDesignerRowGroupsService.Rows(const AItems: TArray<TAtlasDesignerItem>; const AHits: TArray<Integer>;
    AGrouping: TAtlasDesignerGrouping; const ARootName: string): TArray<TAtlasDesignerRow>;
begin
  Result := TAtlasDesignerRowGroups.Rows(AItems, AHits, AGrouping, ARootName);
end;

{ TAtlasDesignerSearchService }

function TAtlasDesignerSearchService.Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
    AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind; AFuzzy: Boolean): TArray<Integer>;
begin
  Result := TAtlasDesignerSearch.Find(AItems, APattern, AFields, AKind, AFuzzy);
end;

function TAtlasDesignerSearchService.Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
    AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind): TArray<Integer>;
begin
  Result := TAtlasDesignerSearch.Find(AItems, APattern, AFields, AKind);
end;

function TAtlasDesignerSearchService.EventMethod(const AEvents: TArray<string>): string;
begin
  Result := TAtlasDesignerSearch.EventMethod(AEvents);
end;

end.
