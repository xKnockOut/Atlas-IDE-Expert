/// <summary>Eingaben der schnellen Lesezeichen ohne VCL und OTA: Akkorde, Zifferntasten, Spaltenbreite, Zeile unter der
/// Maus.</summary>
/// <remarks>
/// Eingaben der schnellen Lesezeichen (#1104) an der Oberfläche, ohne VCL und Open Tools API:
/// - Faltungsakkorde (Chord): Strg+Umschalt+K ist in der IDE der erste Teil
///   der Faltungsakkorde (Strg+Umschalt+K, dann U, E, A, T, O …). Atlas wartet
///   chordWait ms; ein Faltungsbuchstabe geht mit dem ersten Teil an die IDE,
///   Zeitüberschreitung oder eine andere Taste setzt bzw. entfernt das
///   Lesezeichen.
/// - Tasten für 1–9 (KeyFor, NumberOfKey): eine Grundtaste für die 1 (etwa
///   Strg+Umschalt+1), 2–9 mit denselben Umschalttasten.
/// - Breite der Spalte und Zeile unter der Maus (ColumnWidth, RowGuess).
/// - „Gehe zu Zeile …“ im Menü der Spalte (TryLineInput, #3331).</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Wait: weiter auf den zweiten Akkordteil warten; Toggle: Lesezeichen setzen bzw. entfernen;
  /// PassOn: Strg+Umschalt+K und die Taste an die Faltung der IDE weiterreichen.</summary>
  TAtlasChordAction = (Wait, Toggle, PassOn);
  {$SCOPEDENUMS OFF}

  TAtlasQuickInput = class
  public const
    /// <summary>Zweite Teile der Faltungsakkorde nach Strg+Umschalt+K in der Standard-Tastaturbelegung.</summary>
    cFoldLetters = 'ACEGMNOPRTU';
    cMinColumnWidth = 10;
  public
    /// <summary>„Gehe zu Zeile …“ im Menü der Spalte: AText (Zeile ab 1, Leerraum am Rand erlaubt) als
    /// 0-basierte Zeile in ALine. False ohne Zahl oder außerhalb 1..ALineCount (ALineCount 0 oder kleiner: ohne
    /// Obergrenze).</summary>
    class function TryLineInput(const AText: string; ALineCount: Integer; out ALine: Integer): Boolean; static;
    /// <summary>Entscheidung nach Strg+Umschalt+K: AWaitMs Wartezeit (0 = Atlas belegt die Taste nicht),
    /// AElapsedMs seit dem ersten Teil, AKey die nächste Taste (virtueller Tastencode, 0 = noch keine).</summary>
    class function Chord(AWaitMs, AElapsedMs: Integer; AKey: Word): TAtlasChordAction; static;
    /// <summary>Breite der Spalte in Pixeln zur Zeilenhöhe: Platz für Band und Ziffer, mindestens cMinColumnWidth.
    /// </summary>
    class function ColumnWidth(ALineHeight: Integer): Integer; static;
    /// <summary>Editorzeile unter der Höhe AY, geschätzt aus einer gezeichneten Zeile (AKnownLine, Oberkante
    /// AKnownTop, Höhe ALineHeight); auch über und unter ihr. Ohne Höhe AKnownLine.</summary>
    class function RowGuess(AKnownLine, AKnownTop, ALineHeight, AY: Integer): Integer; static;
    /// <summary>Taste für Nummer ANumber aus der Grundtaste ABase (Taste für 1); 0 ohne Grundtaste.</summary>
    class function KeyFor(ABase: Word; ANumber: Integer): Word; static;
    /// <summary>Nummer 1–9, wenn AShortCut die Grundtaste ABase mit einer anderen Ziffer ist; sonst 0.</summary>
    class function NumberOfKey(AShortCut, ABase: Word): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract;

const
  cKeyMask = $00FF;
  cModifierMask = $FF00;
  // Tasten darunter sind ASCII-Zeichen (Buchstaben der Faltungsakkorde).
  cFirstNonAscii = $80;
  // Breite der Spalte: vier Fünftel der Zeilenhöhe.
  cColumnShare = 4;
  cColumnShareOf = 5;
  // Umschalttasten selbst (VK_SHIFT, VK_CONTROL, VK_MENU, linke/rechte Varianten): Der Nutzer hält sie noch.
  cModifierKeys: array[0..8] of Word = ($10, $11, $12, $A0, $A1, $A2, $A3, $A4, $A5);

{ TAtlasQuickInput }

class function TAtlasQuickInput.TryLineInput(const AText: string; ALineCount: Integer; out ALine: Integer):
  Boolean;
const
  // Mehr Ziffern passen nicht sicher in Integer.
  cMaxLineDigits = 9;
var
  mText: string;
  mIndex, mValue: Integer;
begin
  ALine := -1;
  mText := Trim(AText);
  Result := False;
  // Nur Ziffern: StrToIntDef nähme auch Vorzeichen und $-Hexzahlen.
  if (mText = '') or (Length(mText) > cMaxLineDigits) then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(mText) do
  begin
    if not CharInSet(mText[mIndex], ['0'..'9']) then
    begin
      Exit;
    end;
  end;
  mValue := StrToInt(mText);
  if (mValue < 1) or ((ALineCount > 0) and (mValue > ALineCount)) then
  begin
    Exit;
  end;
  ALine := mValue - 1;
  Result := True;
end;

function IsModifierKey(AKey: Word): Boolean;
var
  mModifier: Word;
begin
  Result := False;
  for mModifier in cModifierKeys do
  begin
    if AKey = mModifier then
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasQuickInput.Chord(AWaitMs, AElapsedMs: Integer; AKey: Word): TAtlasChordAction;
var
  mLate: Boolean;
begin
  if AWaitMs <= 0 then
  begin
    Exit(TAtlasChordAction.Toggle);
  end;
  mLate := AElapsedMs >= AWaitMs;
  if (AKey = 0) or IsModifierKey(AKey) then
  begin
    if mLate then
    begin
      Result := TAtlasChordAction.Toggle;
    end
    else
    begin
      Result := TAtlasChordAction.Wait;
    end;
  end
  else if not mLate and (AKey < cFirstNonAscii) and (Pos(Char(AKey), cFoldLetters) > 0) then
  begin
    Result := TAtlasChordAction.PassOn;
  end
  else
  begin
    // Andere Taste oder zu spät: Lesezeichen, die Taste läuft danach normal weiter.
    Result := TAtlasChordAction.Toggle;
  end;
end;

class function TAtlasQuickInput.ColumnWidth(ALineHeight: Integer): Integer;
begin
  Result := (ALineHeight * cColumnShare) div cColumnShareOf;
  if Result < cMinColumnWidth then
  begin
    Result := cMinColumnWidth;
  end;
end;

class function TAtlasQuickInput.RowGuess(AKnownLine, AKnownTop, ALineHeight, AY: Integer): Integer;
var
  mOffset: Integer;
begin
  Result := AKnownLine;
  if ALineHeight <= 0 then
  begin
    Exit;
  end;
  // Abrunden auch oberhalb der bekannten Zeile (div rundet zur Null).
  mOffset := AY - AKnownTop;
  if mOffset >= 0 then
  begin
    Result := AKnownLine + mOffset div ALineHeight;
  end
  else
  begin
    Result := AKnownLine - (ALineHeight - 1 - mOffset) div ALineHeight;
  end;
end;

class function TAtlasQuickInput.KeyFor(ABase: Word; ANumber: Integer): Word;
begin
  Result := 0;
  if (ABase = 0) or (ANumber < 1) or (ANumber > cMaxBookmarkNumber) then
  begin
    Exit;
  end;
  Result := Word((ABase and cModifierMask) or (Ord('0') + ANumber));
end;

class function TAtlasQuickInput.NumberOfKey(AShortCut, ABase: Word): Integer;
var
  mDigit: Integer;
begin
  Result := 0;
  if (ABase = 0) or ((AShortCut and cModifierMask) <> (ABase and cModifierMask)) then
  begin
    Exit;
  end;
  mDigit := Integer(AShortCut and cKeyMask) - Ord('0');
  if (mDigit >= 1) and (mDigit <= cMaxBookmarkNumber) then
  begin
    Result := mDigit;
  end;
end;

end.
