/// <summary>Regeln des Eingabefelds für Abfragen (#2438), ohne VCL.</summary>
/// <remarks>
/// - Die Liste geht von selbst nur im Wort und direkt hinter dem Doppelpunkt
///   auf, sonst mit Strg+Leertaste; nie, wenn der einzige Vorschlag schon
///   dasteht (Enter gehört dann dem Dialog).
/// - Mit offener Liste wählen die Pfeile und Bild auf/ab, Enter und Tab
///   übernehmen, Esc schließt nur die Liste. Alle anderen Tasten laufen weiter.
/// - Eine Fehlerstelle bekommt erst dann ihre Wellenlinie, wenn dort nicht mehr
///   getippt wird oder es keine Vorschläge gibt; sonst flackert sie.
/// - „Meintest du …“ nennt den ähnlichsten Vorschlag der Stelle. Vorschläge gibt
///   es nur zu einer Einfügemarke und nur zu dem, was davor steht: Zum
///   fertigen Wort „Offn“ kennt YouTrack keinen. Gefragt wird deshalb hinter dem
///   ersten Zeichen der Stelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

interface

uses
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

{$SCOPEDENUMS ON}

type
  /// <summary>Was eine Taste im Feld bewirkt; None läuft weiter.</summary>
  TAtlasQueryKey = (None, Open, Up, Down, PageUp, PageDown, Accept, Close);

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
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Character,
  Atlas.Text.Fuzzy;

const
  /// <summary>Zeichen, die außer Buchstaben und Ziffern zu einem Wort gehören oder eines beginnen.</summary>
  cWordChars = '_-@#.{:';
  /// <summary>Ein Ersatz darf in einem von so vielen Zeichen abweichen.</summary>
  cCharsPerSlip = 3;

/// <summary>Steht ACaret in einem Wort oder direkt hinter „:“ bzw. „: “?</summary>
function InWord(const AText: string; ACaret: Integer): Boolean;
var
  mBefore: Char;
begin
  if (ACaret < 1) or (ACaret > Length(AText)) then
  begin
    Exit(False);
  end;
  mBefore := AText[ACaret];
  Result := mBefore.IsLetterOrDigit or (Pos(mBefore, cWordChars) > 0) or
    ((mBefore = ' ') and (ACaret > 1) and (AText[ACaret - 1] = ':'));
end;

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

{ TAtlasQueryEditPlan }

class function TAtlasQueryEditPlan.ShowsList(const AAnswer: TAtlasQueryAnswer; AOnDemand: Boolean): Boolean;
begin
  Result := (Length(AAnswer.Suggestions) > 0) and (AOnDemand or InWord(AAnswer.Text, AAnswer.Caret));
  if Result and (Length(AAnswer.Suggestions) = 1) then
  begin
    Result := not IsTyped(AAnswer.Text, AAnswer.Suggestions[0]);
  end;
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

end.
