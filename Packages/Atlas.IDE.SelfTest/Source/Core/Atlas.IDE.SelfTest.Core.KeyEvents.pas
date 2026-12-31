/// <summary>Tastendruck als Folge von Windows-Ereignissen: Umschalttasten, Taste herunter und hinauf, erweiterte Tasten
/// gekennzeichnet.</summary>
/// <remarks>
/// Tastendruck als Ereignisse für Windows (#3638): Eine Taste mit Umschalttasten wird zu der Folge von Ereignissen, die
/// ein Mensch erzeugt: Umschalttasten herunter, Taste herunter und hinauf, Umschalttasten hinauf. Erweiterte Tasten
/// (Pfeile, Pos1, Ende, Bild auf/ab, Einfg, Entf) kennzeichnet das Ereignis, weil Windows sie sonst als die der
/// Zehnertastatur liest. Der Zugang zur IDE (Atlas.IDE.SelfTest.Core.KeyInput) macht daraus die Eingabe. Ohne VCL
/// und ohne Windows.</remarks>
unit Atlas.IDE.SelfTest.Core.KeyEvents;

interface

uses
  System.Classes;

type
  /// <summary>Ein Tastendruck oder -loslassen: Code der virtuellen Taste, Up = losgelassen, Extended = erweiterte
  /// Taste.</summary>
  TAtlasScenarioKeyEvent = record
    Code: Word;
    Up: Boolean;
    Extended: Boolean;
  end;

  TAtlasScenarioKeyEvents = class
  public
    /// <summary>Die Ereignisse, die die Taste ACode mit den Umschalttasten AModifiers drückt: Umschalttasten herunter
    /// (Ctrl, Shift, Alt), die Taste herunter und hinauf, Umschalttasten hinauf in umgekehrter Reihenfolge.</summary>
    class function ForKey(ACode: Word; AModifiers: TShiftState): TArray<TAtlasScenarioKeyEvent>; static;
  end;

implementation

const
  cVkShift = $10;
  cVkControl = $11;
  cVkMenu = $12;
  /// <summary>Bild auf bis Pfeil nach unten (VK_PRIOR bis VK_DOWN) sind erweiterte Tasten, dazu Einfg und Entf.
  /// </summary>
  cFirstNavigationKey = $21;
  cLastNavigationKey = $28;
  cVkInsert = $2D;
  cVkDelete = $2E;

/// <summary>Ereignis für ACode (Up = loslassen); erweitert, wo Windows es verlangt.</summary>
function KeyEvent(ACode: Word; AUp: Boolean): TAtlasScenarioKeyEvent;
begin
  Result.Code := ACode;
  Result.Up := AUp;
  Result.Extended := ((ACode >= cFirstNavigationKey) and (ACode <= cLastNavigationKey)) or (ACode = cVkInsert) or
    (ACode = cVkDelete);
end;

/// <summary>Die Umschalttasten AModifiers in der Reihenfolge Ctrl, Shift, Alt.</summary>
function ModifierCodes(AModifiers: TShiftState): TArray<Word>;
begin
  Result := nil;
  if ssCtrl in AModifiers then
  begin
    Result := Result + [cVkControl];
  end;
  if ssShift in AModifiers then
  begin
    Result := Result + [cVkShift];
  end;
  if ssAlt in AModifiers then
  begin
    Result := Result + [cVkMenu];
  end;
end;

{ TAtlasScenarioKeyEvents }

class function TAtlasScenarioKeyEvents.ForKey(ACode: Word; AModifiers: TShiftState): TArray<TAtlasScenarioKeyEvent>;
var
  mModifiers: TArray<Word>;
  mIndex: Integer;
begin
  mModifiers := ModifierCodes(AModifiers);
  Result := nil;
  for mIndex := 0 to High(mModifiers) do
  begin
    Result := Result + [KeyEvent(mModifiers[mIndex], False)];
  end;
  Result := Result + [KeyEvent(ACode, False), KeyEvent(ACode, True)];
  for mIndex := High(mModifiers) downto 0 do
  begin
    Result := Result + [KeyEvent(mModifiers[mIndex], True)];
  end;
end;

end.
