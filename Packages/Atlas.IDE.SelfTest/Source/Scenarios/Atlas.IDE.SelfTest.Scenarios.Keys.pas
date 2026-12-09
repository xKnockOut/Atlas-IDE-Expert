unit Atlas.IDE.SelfTest.Scenarios.Keys;

// Tastenkürzel in Szenarien des Selbsttests (#3638): „Ctrl+Space“, „Alt+Enter“, „Shift+F10“ als Text lesen und in
// eine virtuelle Taste mit Umschalttasten zerlegen. Der Leser der Szenarien weist einen unbekannten Text beim Lesen ab
// (Szenario ungültig), der Adapter der IDE drückt die Taste über Windows. Ohne VCL und ohne Windows.

interface

type
  /// <summary>Eine Taste: Code ist der Code der virtuellen Taste von Windows (VK_…), dazu die gehaltenen
  /// Umschalttasten.</summary>
  TAtlasScenarioKey = record
    Code: Word;
    Ctrl: Boolean;
    Shift: Boolean;
    Alt: Boolean;
  end;

  TAtlasScenarioKeys = class
  public
    /// <summary>Liest AText („Ctrl+Shift+F10“, ohne Groß- und Kleinschreibung): null bis drei Umschalttasten (Ctrl,
    /// Shift, Alt), dann die Taste: ein Buchstabe, eine Ziffer, F1 bis F24 oder ein Name (Space, Enter, Esc, Tab,
    /// Backspace, Delete, Insert, Home, End, PageUp, PageDown, Up, Down, Left, Right). False bei allem anderen.
    /// </summary>
    class function Parse(const AText: string; out AKey: TAtlasScenarioKey): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  cFirstLetter = Ord('A');
  cLastLetter = Ord('Z');
  cFirstDigit = Ord('0');
  cLastDigit = Ord('9');
  cFirstFunctionKey = $70;
  cFunctionKeyCount = 24;

type
  TModifier = (modCtrl, modControl, modShift, modAlt);

  TNamedKey = record
    Name: string;
    Code: Word;
  end;

const
  cModifierNames: array[TModifier] of string = ('ctrl', 'control', 'shift', 'alt');

  cNamedKeys: array[0..20] of TNamedKey = (
    (Name: 'space'; Code: $20), (Name: 'enter'; Code: $0D), (Name: 'return'; Code: $0D), (Name: 'esc'; Code: $1B),
    (Name: 'escape'; Code: $1B), (Name: 'tab'; Code: $09), (Name: 'backspace'; Code: $08),
    (Name: 'delete'; Code: $2E), (Name: 'del'; Code: $2E), (Name: 'insert'; Code: $2D), (Name: 'ins'; Code: $2D),
    (Name: 'home'; Code: $24), (Name: 'end'; Code: $23), (Name: 'pageup'; Code: $21), (Name: 'pgup'; Code: $21),
    (Name: 'pagedown'; Code: $22), (Name: 'pgdn'; Code: $22), (Name: 'up'; Code: $26), (Name: 'down'; Code: $28),
    (Name: 'left'; Code: $25),
    (Name: 'right'; Code: $27));

/// <summary>Code der Taste mit dem Namen AName (klein); False bei einem unbekannten Namen.</summary>
function NamedCode(const AName: string; out ACode: Word): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  ACode := 0;
  for mIndex := Low(cNamedKeys) to High(cNamedKeys) do
  begin
    if cNamedKeys[mIndex].Name = AName then
    begin
      ACode := cNamedKeys[mIndex].Code;
      Result := True;
      Exit;
    end;
  end;
end;

/// <summary>Code von „F1“ bis „F24“ (AName klein); False bei etwas anderem.</summary>
function FunctionCode(const AName: string; out ACode: Word): Boolean;
var
  mNumber: Integer;
begin
  ACode := 0;
  Result := (Length(AName) >= 2) and (AName[1] = 'f') and TryStrToInt(Copy(AName, 2, Length(AName)), mNumber) and
    (mNumber >= 1) and (mNumber <= cFunctionKeyCount);
  if Result then
  begin
    ACode := cFirstFunctionKey + mNumber - 1;
  end;
end;

/// <summary>Code eines einzelnen Zeichens (Buchstabe oder Ziffer) in ACode; False bei etwas anderem.</summary>
function CharCode(const AChar: Char; out ACode: Word): Boolean;
var
  mChar: Integer;
begin
  mChar := Ord(UpCase(AChar));
  ACode := mChar;
  Result := ((mChar >= cFirstLetter) and (mChar <= cLastLetter)) or
    ((mChar >= cFirstDigit) and (mChar <= cLastDigit));
end;

/// <summary>Code der Taste AName (klein): Buchstabe, Ziffer, Funktionstaste oder Name.</summary>
function KeyCode(const AName: string; out ACode: Word): Boolean;
begin
  if Length(AName) = 1 then
  begin
    Result := CharCode(AName[1], ACode);
  end
  else
  begin
    Result := FunctionCode(AName, ACode) or NamedCode(AName, ACode);
  end;
end;

/// <summary>Setzt die Umschalttaste AName (klein) in AKey; False, wenn AName keine ist.</summary>
function ApplyModifier(const AName: string; var AKey: TAtlasScenarioKey): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexStr(AName, cModifierNames);
  Result := mIndex >= 0;
  if Result then
  begin
    case TModifier(mIndex) of
      modCtrl, modControl:
        AKey.Ctrl := True;
      modShift:
        AKey.Shift := True;
      modAlt:
        AKey.Alt := True;
    end;
  end;
end;

{ TAtlasScenarioKeys }

class function TAtlasScenarioKeys.Parse(const AText: string; out AKey: TAtlasScenarioKey): Boolean;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  AKey := Default(TAtlasScenarioKey);
  mParts := AText.Trim.ToLower.Split(['+']);
  Result := Length(mParts) > 0;
  for mIndex := 0 to High(mParts) - 1 do
  begin
    Result := Result and ApplyModifier(mParts[mIndex].Trim, AKey);
  end;
  Result := Result and KeyCode(mParts[High(mParts)].Trim, AKey.Code);
  if not Result then
  begin
    AKey := Default(TAtlasScenarioKey);
  end;
end;

end.
