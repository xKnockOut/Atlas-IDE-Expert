/// <summary>Regeln des Eingabefelds für Abfragen (#2438), ohne VCL.</summary>
/// <remarks>
/// - Die Liste geht von selbst nur im Wort und direkt hinter dem Doppelpunkt
///   auf, sonst mit Strg+Leertaste. Steht einer der Vorschläge schon ganz da,
///   gehört Enter dem Dialog: Dann geht sie nur auf Verlangen auf, und nur,
///   wenn es noch andere gibt.
/// - Nach dem Übernehmen bleibt sie zu, bis weitergetippt wird; nur hinter
///   einem Feld („Status: “) folgen gleich dessen Werte.
/// - Mit offener Liste wählen die Pfeile und Bild auf/ab, Enter und Tab
///   übernehmen, Esc schließt nur die Liste. Alle anderen Tasten laufen weiter.
/// - Eine Fehlerstelle bekommt erst dann ihre Wellenlinie, wenn dort nicht mehr
///   getippt wird oder es keine Vorschläge gibt; sonst flackert sie.
/// - „Meintest du …“ nennt den ähnlichsten Vorschlag der Stelle. Vorschläge gibt
///   es nur zu einer Einfügemarke und nur zu dem, was davor steht: Zum
///   fertigen Wort „Offn“ kennt YouTrack keinen. Gefragt wird deshalb hinter dem
///   ersten Zeichen der Stelle.
/// - Beim Weitertippen gelten Vorschläge und Fehlerstellen weiter, soweit sie
///   noch passen, bis die nächste Antwort kommt; sonst verschwände die Liste mit
///   jedem Zeichen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

interface

uses
  System.Classes,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

{$SCOPEDENUMS ON}

type
  /// <summary>Was eine Taste im Feld bewirkt; None läuft weiter.</summary>
  TAtlasQueryKey = (None, Open, Up, Down, PageUp, PageDown, Accept, Close);

  /// <summary>Schon ermittelter Ersatz je Fehlerstelle eines Textes; mit Default(…) leer.</summary>
  TAtlasQueryReplacements = record
  private
    /// <summary>Text, zu dem die Einträge gehören.</summary>
    FText: string;
    /// <summary>Anfang der Fehlerstellen.</summary>
    FStarts: TArray<Integer>;
    /// <summary>Ersatz dazu; '' = keiner.</summary>
    FValues: TArray<string>;
  public
    /// <summary>Ersatz AValue für ARange in AText ('' = keiner); False, wenn noch nicht gefragt wurde.</summary>
    function Find(const AText: string; const ARange: TAtlasQueryRange; out AValue: string): Boolean;
    /// <summary>Merkt AValue; ein anderer Text vergisst die alten Einträge.</summary>
    procedure Put(const AText: string; const ARange: TAtlasQueryRange; const AValue: string);
  end;

  /// <summary>Entscheidungen des Eingabefelds.</summary>
  TAtlasQueryEditPlan = class
  public const
    // Virtuelle Tastencodes wie in Windows (VK_…); System.UITypes von FPC kennt sie nicht.
    /// <summary>Tabulator.</summary>
    cKeyTab = 9;
    /// <summary>Eingabetaste.</summary>
    cKeyReturn = 13;
    /// <summary>Esc.</summary>
    cKeyEscape = 27;
    /// <summary>Leertaste.</summary>
    cKeySpace = 32;
    /// <summary>Bild auf.</summary>
    cKeyPrior = 33;
    /// <summary>Bild ab.</summary>
    cKeyNext = 34;
    /// <summary>Pfeil auf.</summary>
    cKeyUp = 38;
    /// <summary>Pfeil ab.</summary>
    cKeyDown = 40;
    /// <summary>So viele Zeilen zeigt die Liste auf einmal; Bild auf/ab bewegt um so viele.</summary>
    cVisibleRows = 8;
  public
    /// <summary>Soll die Liste zu AAnswer aufgehen? AOnDemand: mit Strg+Leertaste verlangt.</summary>
    class function ShowsList(const AAnswer: TAtlasQueryAnswer; AOnDemand: Boolean): Boolean; static;
    /// <summary>Folgen nach dem Übernehmen von AItem gleich weitere Vorschläge (Feld mit Doppelpunkt)?</summary>
    class function GoesOn(const AItem: TAtlasQuerySuggestion): Boolean; static;
    /// <summary>Wirkung der Taste AKey (virtueller Code) mit AShift; AListShown: die Liste ist offen.</summary>
    class function KeyAction(AKey: Word; AShift: TShiftState; AListShown: Boolean): TAtlasQueryKey; static;
    /// <summary>Gewählte Zeile nach AAction bei ACount Zeilen; endet an den Rändern.</summary>
    class function Moved(AAction: TAtlasQueryKey; ASelected, ACount: Integer): Integer; static;
    /// <summary>Gehört AAnswer zum angezeigten Text AText? Antworten zu einem früheren Text zählen nicht.</summary>
    class function BelongsTo(const AAnswer: TAtlasQueryAnswer; const AText: string): Boolean; static;
    /// <summary>Fehlerstellen, die bei Einfügemarke ACaret eine Wellenlinie bekommen.</summary>
    class function VisibleErrors(const AAnswer: TAtlasQueryAnswer; ACaret: Integer): TArray<TAtlasQueryRange>; static;
    /// <summary>Fehlerstelle mit dem Zeichen AIndex (ab 0); False ohne.</summary>
    class function ErrorAt(const AErrors: TArray<TAtlasQueryRange>; AIndex: Integer;
      out ARange: TAtlasQueryRange): Boolean; static;
    /// <summary>Ersatz für die Fehlerstelle ARange: der ähnlichste Vorschlag von AAnswer zu dieser Stelle, höchstens
    /// ein Drittel der Zeichen anders (mindestens eines); '' ohne.</summary>
    class function BestMatch(const AAnswer: TAtlasQueryAnswer; const ARange: TAtlasQueryRange): string; static;
    /// <summary>Einfügemarke, mit der nach einem Ersatz für ARange gefragt wird.</summary>
    class function ProbeCaret(const ARange: TAtlasQueryRange): Integer; static;
    /// <summary>AAnswer nach dem Weitertippen zu AText mit Einfügemarke ACaret: was an der alten Einfügemarke
    /// getippt oder gelöscht wurde, gehört zum Wort der Vorschläge; Fehlerstellen dahinter wandern mit. Leer, wenn
    /// sich der Text anders geändert hat.</summary>
    class function Carried(const AAnswer: TAtlasQueryAnswer; const AText: string; ACaret: Integer): TAtlasQueryAnswer;
      static;
    /// <summary>Wellenlinie von ALeft bis ARight über der Unterkante ABottom; AStep = Weite und Höhe eines Strichs.
    /// </summary>
    class function WavePoints(ALeft, ARight, ABottom, AStep: Integer): TArray<TPoint>; static;
    /// <summary>Lage der Liste im Formular der Größe AForm: am linken Rand von AField (Einfügemarke, Höhe des
    /// Felds) darunter, ohne Platz dort darüber; ASize = gewünschte Größe.</summary>
    class function ListPlace(const AField: TRect; const ASize, AForm: TSize): TRect; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Fuzzy;

const
  /// <summary>Ein Ersatz darf in einem von so vielen Zeichen abweichen.</summary>
  cCharsPerSlip = 3;

/// <summary>AText ohne geschweifte Klammern und Anführungszeichen am Rand.</summary>
function Bare(const AText: string): string;
begin
  Result := AText.Trim([' ', '{', '}', '"']);
end;

/// <summary>Zeichen von AText an der Stelle ARange.</summary>
function PlaceText(const AText: string; const ARange: TAtlasQueryRange): string;
begin
  Result := Copy(AText, ARange.Start + 1, ARange.Length);
end;

/// <summary>Steht AItem in AText schon da?</summary>
function IsTyped(const AText: string; const AItem: TAtlasQuerySuggestion): Boolean;
var
  mTyped: string;
begin
  mTyped := PlaceText(AText, AItem.Completion);
  Result := SameText(mTyped, AItem.Option) or SameText(mTyped, Trim(AItem.Inserted));
end;

/// <summary>Liegt ACaret in ARange oder an deren Rand?</summary>
function Touches(const ARange: TAtlasQueryRange; ACaret: Integer): Boolean;
begin
  Result := (ACaret >= ARange.Start) and (ACaret <= ARange.Finish);
end;

{ TAtlasQueryReplacements }

function TAtlasQueryReplacements.Find(const AText: string; const ARange: TAtlasQueryRange;
  out AValue: string): Boolean;
var
  mIndex: Integer;
begin
  AValue := '';
  Result := False;
  if AText = FText then
  begin
    for mIndex := 0 to High(FStarts) do
    begin
      if FStarts[mIndex] = ARange.Start then
      begin
        AValue := FValues[mIndex];
        Result := True;
      end;
    end;
  end;
end;

procedure TAtlasQueryReplacements.Put(const AText: string; const ARange: TAtlasQueryRange; const AValue: string);
begin
  if AText <> FText then
  begin
    FText := AText;
    FStarts := nil;
    FValues := nil;
  end;
  // Der letzte Eintrag einer Stelle gilt.
  FStarts := FStarts + [ARange.Start];
  FValues := FValues + [AValue];
end;

{ TAtlasQueryEditPlan }

class function TAtlasQueryEditPlan.ShowsList(const AAnswer: TAtlasQueryAnswer; AOnDemand: Boolean): Boolean;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := (Length(AAnswer.Suggestions) > 0) and (AOnDemand or AAnswer.CompletesWord);
  if Result and (not AOnDemand or (Length(AAnswer.Suggestions) = 1)) then
  begin
    for mItem in AAnswer.Suggestions do
    begin
      Result := Result and not IsTyped(AAnswer.Text, mItem);
    end;
  end;
end;

class function TAtlasQueryEditPlan.GoesOn(const AItem: TAtlasQuerySuggestion): Boolean;
begin
  Result := AItem.Inserted.TrimRight.EndsWith(':');
end;

/// <summary>Tasten, solange die Liste offen ist.</summary>
function ListKey(AKey: Word; AShift: TShiftState): TAtlasQueryKey;
begin
  Result := TAtlasQueryKey.None;
  if AShift <> [] then
  begin
    Exit;
  end;
  case AKey of
    TAtlasQueryEditPlan.cKeyUp:
      Result := TAtlasQueryKey.Up;
    TAtlasQueryEditPlan.cKeyDown:
      Result := TAtlasQueryKey.Down;
    TAtlasQueryEditPlan.cKeyPrior:
      Result := TAtlasQueryKey.PageUp;
    TAtlasQueryEditPlan.cKeyNext:
      Result := TAtlasQueryKey.PageDown;
    TAtlasQueryEditPlan.cKeyReturn, TAtlasQueryEditPlan.cKeyTab:
      Result := TAtlasQueryKey.Accept;
    TAtlasQueryEditPlan.cKeyEscape:
      Result := TAtlasQueryKey.Close;
  end;
end;

class function TAtlasQueryEditPlan.KeyAction(AKey: Word; AShift: TShiftState; AListShown: Boolean): TAtlasQueryKey;
begin
  Result := TAtlasQueryKey.None;
  if (AKey = cKeySpace) and (AShift = [ssCtrl]) then
  begin
    Result := TAtlasQueryKey.Open;
  end
  else if AListShown then
  begin
    Result := ListKey(AKey, AShift);
  end;
end;

class function TAtlasQueryEditPlan.Moved(AAction: TAtlasQueryKey; ASelected, ACount: Integer): Integer;
begin
  Result := ASelected;
  case AAction of
    TAtlasQueryKey.Up:
      Dec(Result);
    TAtlasQueryKey.Down:
      Inc(Result);
    TAtlasQueryKey.PageUp:
      Dec(Result, cVisibleRows);
    TAtlasQueryKey.PageDown:
      Inc(Result, cVisibleRows);
    TAtlasQueryKey.None, TAtlasQueryKey.Open, TAtlasQueryKey.Accept, TAtlasQueryKey.Close:
      // bewegen die Auswahl nicht
      ;
  end;
  // Leere Liste: -1.
  Result := Min(Max(Result, 0), ACount - 1);
end;

class function TAtlasQueryEditPlan.BelongsTo(const AAnswer: TAtlasQueryAnswer; const AText: string): Boolean;
begin
  Result := AAnswer.Text = AText;
end;

class function TAtlasQueryEditPlan.VisibleErrors(const AAnswer: TAtlasQueryAnswer;
  ACaret: Integer): TArray<TAtlasQueryRange>;
var
  mRange: TAtlasQueryRange;
begin
  Result := nil;
  for mRange in AAnswer.Errors do
  begin
    if (Length(AAnswer.Suggestions) = 0) or not Touches(mRange, ACaret) or not Touches(mRange, AAnswer.Caret) then
    begin
      Result := Result + [mRange];
    end;
  end;
end;

class function TAtlasQueryEditPlan.ErrorAt(const AErrors: TArray<TAtlasQueryRange>; AIndex: Integer;
  out ARange: TAtlasQueryRange): Boolean;
var
  mRange: TAtlasQueryRange;
begin
  ARange := TAtlasQueryRange.Create(0, 0);
  Result := False;
  for mRange in AErrors do
  begin
    if not Result and (AIndex >= mRange.Start) and (AIndex < mRange.Finish) then
    begin
      ARange := mRange;
      Result := True;
    end;
  end;
end;

class function TAtlasQueryEditPlan.BestMatch(const AAnswer: TAtlasQueryAnswer;
  const ARange: TAtlasQueryRange): string;
var
  mItem: TAtlasQuerySuggestion;
  mTyped: string;
  mBest, mValue: Integer;
begin
  Result := '';
  mTyped := Bare(PlaceText(AAnswer.Text, ARange));
  mBest := Max(1, Length(mTyped) div cCharsPerSlip) + 1;
  for mItem in AAnswer.Suggestions do
  begin
    if (mItem.Completion.Start <= ARange.Finish) and (mItem.Completion.Finish >= ARange.Start) and
      (Bare(mItem.Option) <> mTyped) then
    begin
      mValue := TTextFuzzy.EditDistance(mTyped, Bare(mItem.Option), mBest);
      if mValue < mBest then
      begin
        mBest := mValue;
        Result := mItem.Option;
      end;
    end;
  end;
end;

class function TAtlasQueryEditPlan.ProbeCaret(const ARange: TAtlasQueryRange): Integer;
begin
  Result := Min(ARange.Start + 1, ARange.Finish);
end;

/// <summary>Unterscheiden sich AAnswer.Text und AText nur durch Zeichen an der Einfügemarke?</summary>
function IsTypedOn(const AAnswer: TAtlasQueryAnswer; const AText: string; ACaret: Integer): Boolean;
var
  mFirst: Integer;
begin
  mFirst := Min(AAnswer.Caret, ACaret);
  Result := (ACaret - AAnswer.Caret = Length(AText) - Length(AAnswer.Text)) and
    (Copy(AText, 1, mFirst) = Copy(AAnswer.Text, 1, mFirst)) and
    (Copy(AText, ACaret + 1, MaxInt) = Copy(AAnswer.Text, AAnswer.Caret + 1, MaxInt));
end;

/// <summary>Vorschlag AItem nach ADelta getippten Zeichen; False, wenn er nicht mehr passt.</summary>
function CarryItem(var AItem: TAtlasQuerySuggestion; const AText: string; ACaret, ADelta: Integer): Boolean;
var
  mTyped: string;
begin
  Result := (AItem.Completion.Start <= ACaret) and (AItem.Completion.Start <= ACaret - ADelta) and
    (AItem.Completion.Finish >= ACaret - ADelta);
  if Result then
  begin
    Inc(AItem.Completion.Length, ADelta);
    mTyped := Bare(Copy(AText, AItem.Completion.Start + 1, ACaret - AItem.Completion.Start));
    // ContainsText findet den leeren Text in Delphi nie.
    Result := (mTyped = '') or ContainsText(AItem.Option, mTyped);
  end;
end;

/// <summary>Fehlerstelle ARange nach ADelta an ACaret getippten Zeichen; False an der getippten Stelle.</summary>
function CarryError(var ARange: TAtlasQueryRange; ACaret, ADelta: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := ACaret - ADelta;
  Result := True;
  if ARange.Start > mBefore then
  begin
    Inc(ARange.Start, ADelta);
  end
  else
  begin
    Result := ARange.Finish < Min(mBefore, ACaret);
  end;
end;

class function TAtlasQueryEditPlan.Carried(const AAnswer: TAtlasQueryAnswer; const AText: string;
  ACaret: Integer): TAtlasQueryAnswer;
var
  mItem: TAtlasQuerySuggestion;
  mRange: TAtlasQueryRange;
  mIndex, mDelta: Integer;
begin
  Result := TAtlasQueryAnswer.None(AText, ACaret);
  mDelta := ACaret - AAnswer.Caret;
  if AText = AAnswer.Text then
  begin
    // Nur die Einfügemarke steht woanders: Die Vorschläge gehören zur alten Stelle.
    Result.Errors := AAnswer.Errors;
    if mDelta = 0 then
    begin
      Result.Suggestions := AAnswer.Suggestions;
    end;
  end
  else if IsTypedOn(AAnswer, AText, ACaret) then
  begin
    for mIndex := 0 to High(AAnswer.Suggestions) do
    begin
      mItem := AAnswer.Suggestions[mIndex];
      if CarryItem(mItem, AText, ACaret, mDelta) then
      begin
        Result.Suggestions := Result.Suggestions + [mItem];
      end;
    end;
    for mIndex := 0 to High(AAnswer.Errors) do
    begin
      mRange := AAnswer.Errors[mIndex];
      if CarryError(mRange, ACaret, mDelta) then
      begin
        Result.Errors := Result.Errors + [mRange];
      end;
    end;
  end;
end;

class function TAtlasQueryEditPlan.WavePoints(ALeft, ARight, ABottom, AStep: Integer): TArray<TPoint>;
var
  mX, mCount: Integer;
begin
  Result := nil;
  if ARight <= ALeft then
  begin
    Exit;
  end;
  mCount := 0;
  mX := ALeft;
  while mX < ARight do
  begin
    // Unten beginnen, jeder zweite Punkt liegt oben.
    Result := Result + [Point(mX, ABottom - (mCount mod 2) * AStep)];
    Inc(mCount);
    Inc(mX, AStep);
  end;
  Result := Result + [Point(ARight, ABottom - (mCount mod 2) * AStep)];
end;

class function TAtlasQueryEditPlan.ListPlace(const AField: TRect; const ASize, AForm: TSize): TRect;
var
  mWidth, mHeight, mLeft, mTop, mBelow: Integer;
begin
  mWidth := Min(ASize.cx, AForm.cx);
  mLeft := EnsureRange(AField.Left, 0, AForm.cx - mWidth);
  mBelow := AForm.cy - AField.Bottom;
  if (ASize.cy <= mBelow) or (mBelow >= AField.Top) then
  begin
    mTop := AField.Bottom;
    mHeight := Min(ASize.cy, Max(0, mBelow));
  end
  else
  begin
    mHeight := Min(ASize.cy, AField.Top);
    mTop := AField.Top - mHeight;
  end;
  Result := Rect(mLeft, mTop, mLeft + mWidth, mTop + mHeight);
end;

end.
