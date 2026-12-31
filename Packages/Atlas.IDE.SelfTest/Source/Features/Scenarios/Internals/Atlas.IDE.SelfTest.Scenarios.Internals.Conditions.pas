/// <summary>Bedingungen an Prüfpunkte abgleichen (enthält, gleich, Eintrag, Anzahl, mindestens, leer, nicht
/// leer, unter, Zahl mindestens).</summary>
/// <remarks>
/// Bedingungen an Prüfpunkte abgleichen (#3638): Gilt „enthält“, „gleich“, „Eintrag“, „Anzahl“, „mindestens“, „leer“,
/// „nicht leer“, „unter“ oder „Zahl mindestens“ für den Wert eines Prüfpunkts? Verglichen wird ordinal und mit Groß-
/// und Kleinschreibung. Ein Text zählt als Wert mit der Anzahl 0 (leer) oder 1; eine Liste zählt ihre Einträge.
/// „unter“ und „Zahl mindestens“ lesen den Text als ganze Zahl; ist er keine, gelten beide nicht. Ein Wert, der noch
/// nicht bereit ist, erfüllt nichts (auch nicht „leer“): Der Ablauf wartet dann weiter. Dazu die Namen der Vergleiche
/// in der Szenariodatei und Texte für Vorgabe und Wert im Bericht. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Conditions;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioConditions = class
  public const
    /// <summary>So viele Einträge einer Liste nennt ValueText; der Rest steht als Zahl.</summary>
    cMaxItemsShown = 12;
    /// <summary>So viele Zeichen eines Textes nennt ValueText.</summary>
    cMaxTextShown = 300;
  public
    /// <summary>Einträge einer Liste; ein Text zählt 1, wenn er nicht leer ist, sonst 0.</summary>
    class function CountOf(const AValue: TAtlasSelfTestValue): Integer; static;
    /// <summary>Gilt ACondition für AValue? Ohne bereiten Wert False.</summary>
    class function Holds(const ACondition: TAtlasScenarioCondition; const AValue: TAtlasSelfTestValue): Boolean;
      static;
    /// <summary>Die Vorgabe als Text: der gesuchte Text, die Liste „[a, b]“ oder die Zahl; '' bei „leer“ und
    /// „nicht leer“.</summary>
    class function ExpectedText(const ACondition: TAtlasScenarioCondition): string; static;
    /// <summary>Den Wert als Text für Bericht und Fenster: Text gekürzt, Liste „[a, b]“ mit höchstens
    /// cMaxItemsShown Einträgen und „… (n more)“.</summary>
    class function ValueText(const AValue: TAtlasSelfTestValue): string; static;
    /// <summary>Name des Vergleichs in der Szenariodatei und im Bericht („contains“, „equals“, „item“,
    /// „count“, „countAtLeast“, „empty“, „notEmpty“, „below“, „atLeast“).</summary>
    class function CompareName(ACompare: TAtlasScenarioCompare): string; static;
    /// <summary>Alle Namen der Vergleiche in der Reihenfolge von TAtlasScenarioCompare.</summary>
    class function CompareNames: TArray<string>; static;
    /// <summary>Vergleich zum Namen AName; False bei unbekanntem Namen.</summary>
    class function TryCompareOf(const AName: string; out ACompare: TAtlasScenarioCompare): Boolean; static;
    /// <summary>Höchstzeit in ms, die ein Schritt „warten“ auf seine Bedingung wartet: die eigene, sonst die
    /// Zeitgrenze des Szenarios.</summary>
    class function StepTimeout(const AStep: TAtlasScenarioStep; const AScenario: TAtlasScenario): Int64; static;
  end;

implementation

uses
  System.SysUtils;

const
  cCompareNames: array[TAtlasScenarioCompare] of string = ('contains', 'equals', 'item', 'count', 'countAtLeast',
    'empty', 'notEmpty', 'below', 'atLeast');

/// <summary>Hat ein Eintrag der Liste (bei einem Text: der Text) AText als Teil?</summary>
function ContainsIn(const AValue: TAtlasSelfTestValue; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  if not AValue.IsList then
  begin
    Result := Pos(AText, AValue.Text) > 0;
    Exit;
  end;
  for mItem in AValue.Items do
  begin
    if Pos(AText, mItem) > 0 then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

/// <summary>Ist ein Eintrag der Liste (bei einem Text: der Text) gleich AText?</summary>
function HasEntry(const AValue: TAtlasSelfTestValue; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  if not AValue.IsList then
  begin
    Result := AValue.Text = AText;
    Exit;
  end;
  for mItem in AValue.Items do
  begin
    if mItem = AText then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

/// <summary>Sind beide Listen gleich lang und Eintrag für Eintrag gleich?</summary>
function SameItems(const AFirst, ASecond: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AFirst) = Length(ASecond);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AFirst) do
  begin
    if AFirst[mIndex] <> ASecond[mIndex] then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

/// <summary>„gleich“: Text gegen Text, Liste gegen Liste; ein Text ist nie gleich einer Liste.</summary>
function IsSame(const ACondition: TAtlasScenarioCondition; const AValue: TAtlasSelfTestValue): Boolean;
begin
  if ACondition.SameList then
  begin
    Result := AValue.IsList and SameItems(ACondition.Texts, AValue.Items);
  end
  else
  begin
    Result := not AValue.IsList and (AValue.Text = ACondition.Text);
  end;
end;

/// <summary>Der Wert als Zahl in ANumber: der Text als ganze Zahl bzw. die Anzahl der Einträge; False, wenn der Text
/// keine Zahl ist.</summary>
function TryNumber(const AValue: TAtlasSelfTestValue; out ANumber: Int64): Boolean;
begin
  if AValue.IsList then
  begin
    ANumber := Length(AValue.Items);
    Result := True;
  end
  else
  begin
    Result := TryStrToInt64(AValue.Text, ANumber);
  end;
end;

/// <summary>Liste in eckigen Klammern; ab cMaxItemsShown Einträgen gekürzt.</summary>
function ListText(const AItems: TArray<string>): string;
var
  mShown: TArray<string>;
begin
  if Length(AItems) <= TAtlasScenarioConditions.cMaxItemsShown then
  begin
    Result := '[' + string.Join(', ', AItems) + ']';
    Exit;
  end;
  mShown := Copy(AItems, 0, TAtlasScenarioConditions.cMaxItemsShown);
  Result := '[' + string.Join(', ', mShown) + ', … (' +
    IntToStr(Length(AItems) - TAtlasScenarioConditions.cMaxItemsShown) + ' more)]';
end;

{ TAtlasScenarioConditions }

class function TAtlasScenarioConditions.CountOf(const AValue: TAtlasSelfTestValue): Integer;
begin
  if AValue.IsList then
  begin
    Result := Length(AValue.Items);
  end
  else
  begin
    Result := 0;
    if AValue.Text <> '' then
    begin
      Result := 1;
    end;
  end;
end;

class function TAtlasScenarioConditions.Holds(const ACondition: TAtlasScenarioCondition;
  const AValue: TAtlasSelfTestValue): Boolean;
var
  mNumber: Int64;
begin
  Result := False;
  if not AValue.Ready then
  begin
    Exit;
  end;
  case ACondition.Compare of
    TAtlasScenarioCompare.Contains:
      Result := ContainsIn(AValue, ACondition.Text);
    TAtlasScenarioCompare.Same:
      Result := IsSame(ACondition, AValue);
    TAtlasScenarioCompare.HasItem:
      Result := HasEntry(AValue, ACondition.Text);
    TAtlasScenarioCompare.CountIs:
      Result := CountOf(AValue) = ACondition.Number;
    TAtlasScenarioCompare.CountAtLeast:
      Result := CountOf(AValue) >= ACondition.Number;
    TAtlasScenarioCompare.IsEmpty:
      Result := CountOf(AValue) = 0;
    TAtlasScenarioCompare.NotEmpty:
      Result := CountOf(AValue) > 0;
    TAtlasScenarioCompare.Below:
      Result := TryNumber(AValue, mNumber) and (mNumber < ACondition.Number);
    TAtlasScenarioCompare.AtLeast:
      Result := TryNumber(AValue, mNumber) and (mNumber >= ACondition.Number);
  end;
end;

class function TAtlasScenarioConditions.ExpectedText(const ACondition: TAtlasScenarioCondition): string;
begin
  Result := '';
  case ACondition.Compare of
    TAtlasScenarioCompare.Contains, TAtlasScenarioCompare.HasItem:
      Result := ACondition.Text;
    TAtlasScenarioCompare.Same:
      begin
        Result := ACondition.Text;
        if ACondition.SameList then
        begin
          Result := ListText(ACondition.Texts);
        end;
      end;
    TAtlasScenarioCompare.CountIs, TAtlasScenarioCompare.CountAtLeast, TAtlasScenarioCompare.Below,
      TAtlasScenarioCompare.AtLeast:
      Result := IntToStr(ACondition.Number);
    TAtlasScenarioCompare.IsEmpty, TAtlasScenarioCompare.NotEmpty:
      Result := '';
  end;
end;

class function TAtlasScenarioConditions.ValueText(const AValue: TAtlasSelfTestValue): string;
begin
  if AValue.IsList then
  begin
    Result := ListText(AValue.Items);
    Exit;
  end;
  Result := AValue.Text;
  if Length(Result) > cMaxTextShown then
  begin
    Result := Copy(Result, 1, cMaxTextShown) + '…';
  end;
end;

class function TAtlasScenarioConditions.CompareName(ACompare: TAtlasScenarioCompare): string;
begin
  Result := cCompareNames[ACompare];
end;

class function TAtlasScenarioConditions.CompareNames: TArray<string>;
var
  mCompare: TAtlasScenarioCompare;
begin
  Result := nil;
  SetLength(Result, Ord(High(TAtlasScenarioCompare)) + 1);
  for mCompare := Low(TAtlasScenarioCompare) to High(TAtlasScenarioCompare) do
  begin
    Result[Ord(mCompare)] := cCompareNames[mCompare];
  end;
end;

class function TAtlasScenarioConditions.TryCompareOf(const AName: string;
  out ACompare: TAtlasScenarioCompare): Boolean;
var
  mCompare: TAtlasScenarioCompare;
begin
  Result := False;
  ACompare := TAtlasScenarioCompare.Contains;
  for mCompare := Low(TAtlasScenarioCompare) to High(TAtlasScenarioCompare) do
  begin
    if cCompareNames[mCompare] = AName then
    begin
      ACompare := mCompare;
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasScenarioConditions.StepTimeout(const AStep: TAtlasScenarioStep;
  const AScenario: TAtlasScenario): Int64;
begin
  Result := AStep.TimeoutMs;
  if Result <= 0 then
  begin
    Result := AScenario.TimeoutMs;
  end;
end;

end.
