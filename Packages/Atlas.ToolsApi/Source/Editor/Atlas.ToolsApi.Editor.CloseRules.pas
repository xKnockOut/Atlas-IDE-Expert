/// <summary>Schließregeln der Atlas-Fenster (Popup, Parameter-Hint, Tooltip) je Ereignis, ohne IDE und VCL
/// (#414).</summary>
/// <remarks>
/// Schließlogik der Atlas-Fenster (#414) ohne IDE und ohne VCL:
///
/// | Ereignis                          | Popup    | Parameter-Hint                     | Tooltip           |
/// |-----------------------------------|----------|------------------------------------|-------------------|
/// | Esc                               | schließt | schließt (wenn kein Popup offen)   | schließt          |
/// | Übernahme eines Eintrags          | schließt | bleibt bzw. öffnet (#429)          | –                 |
/// | Cursor verlässt Wort bzw. Aufruf  | schließt | schließt                           | schließt          |
/// | Fokus weg, IDE inaktiv            | schließt | schließt                           | schließt          |
/// | Editor scrollt                    | schließt | wandert mit, schließt außer Sicht  | schließt          |
/// | Größe ändert sich, Tab-Wechsel    | schließt | schließt                           | schließt          |
/// | Maus verlässt Bezeichner und Tip  | –        | –                                  | nach 300 ms       |
///
/// Tooltips an Symbolen in Rinne und Atlas-Spalte (TAtlasSymbolTipLeave) schließen
/// ebenso erst 300 ms, nachdem die Maus Symbol und Tooltip verlassen hat: So
/// erreicht sie die Links im Tooltip („Alle Code-Aktionen …“).
///
/// Die Editor-Units lesen den Zustand (Application.Active, GetFocus, TopRow …)
/// und fragen hier, ob und warum geschlossen wird. Esc und Übernahme regeln
/// der Controller der Vervollständigung und die Tastenreihenfolge (#410).</remarks>
unit Atlas.ToolsApi.Editor.CloseRules;

interface

uses
  System.Types;

{$SCOPEDENUMS ON}

type
  TAtlasCloseReason = (None, Inactive, FocusLost, OtherFile, Resized, Scrolled, OutOfView, OtherLine, BeforeWord,
    NonIdentifier);

  /// <summary>Was die Editor-Units beim Öffnen und bei jeder Prüfung ablesen.</summary>
  TAtlasEditorWindowState = record
    /// <summary>Die IDE ist die aktive Anwendung.</summary>
    AppActive: Boolean;
    /// <summary>Fenster mit dem Fokus (HWND als Zahl), 0 ohne.</summary>
    Focus: NativeUInt;
    FileName: string;
    /// <summary>Oberste sichtbare Zeile, ab 1 wie TOTAEditView.TopRow.</summary>
    TopRow: Integer;
    /// <summary>Sichtbare Zeilen.</summary>
    Rows: Integer;
    Size: TPoint;
  end;

  /// <summary>Schritt für den Tooltip eines Symbols: stehen lassen, auf die Maus warten oder schließen.</summary>
  TAtlasSymbolTipStep = (Stay, Wait, Close);

  /// <summary>Tooltip an einem Symbol (Rinne, Atlas-Spalte): Verlässt die Maus Symbol und Tooltip, bleibt ein
  /// gezeigter Tooltip TAtlasCloseRules.cTooltipHideDelayMs stehen, damit sie hinüberfahren kann (wie der Hover im
  /// Text); ein noch nicht gezeigter wird sofort verworfen. Kehrt sie zurück, beginnt die Frist neu.</summary>
  TAtlasSymbolTipLeave = record
  private
    FLeft: Boolean;
    FLeftMs: UInt64;
  public
    /// <summary>AInside: Maus über dem Symbol oder dem Tooltip; AShown: Tooltip steht.</summary>
    function Step(AInside, AShown: Boolean; ANowMs: UInt64): TAtlasSymbolTipStep;
    /// <summary>Neues Symbol bzw. Tooltip zu: Frist vergessen.</summary>
    procedure Reset;
  end;

  TAtlasCloseRules = record
  public const
    /// <summary>So lange bleibt der Tooltip, nachdem die Maus Bezeichner und Tooltip verlassen hat.</summary>
    cTooltipHideDelayMs = 300;
    /// <summary>So lange verweilt die Maus, bevor ein Tooltip erscheint (Atlas-Tooltip, Issue-Kennungen #1265).
    /// </summary>
    cTooltipShowDelayMs = 500;
  private
    /// <summary>Gemeinsame Prüfung aller Fenster gegen den Stand beim Öffnen, in dieser Reihenfolge: IDE inaktiv, Fokus
    /// gewechselt, andere Datei, Größe geändert; None, wenn nichts davon.</summary>
    class function Window(const AOpened, ANow: TAtlasEditorWindowState): TAtlasCloseReason; static;
  public
    /// <summary>Popup der Vervollständigung: IDE inaktiv, Fokus, Tab, Größe, Scrollen.</summary>
    class function Popup(const AOpened, ANow: TAtlasEditorWindowState): TAtlasCloseReason; static;
    /// <summary>Wort verlassen: andere Zeile, Cursor vor dem Wortanfang oder ein Zeichen, das kein Bezeichner ist.
    /// AWordStart und ACharacter 0-basiert; AIndex ist dann die Stelle des Zeichens (1-basiert in ALineText).
    /// </summary>
    class function PopupWord(ALineSame: Boolean; const ALineText: string; AWordStart, ACharacter: Integer;
      out AIndex: Integer): TAtlasCloseReason; static;
    /// <summary>Verzögertes Öffnen der Liste (#227): Nach der Wartezeit öffnet sie nur, wenn das Fenster
    /// unverändert ist und seit dem Auslösen an ACharacterAtStart nur Bezeichnerzeichen getippt wurden.</summary>
    class function DelayedOpen(const AOpened, ANow: TAtlasEditorWindowState; ALineSame: Boolean;
      const ALineText: string; ACharacterAtStart, ACharacter: Integer): Boolean; static;
    /// <summary>Parameter-Hint. Gescrollt mit sichtbarer Ankerzeile (Zeile der Klammer beim Öffnen, ab 1) ist
    /// kein Grund: Der Hint wandert dann mit (AMove).</summary>
    class function Hint(const AOpened, ANow: TAtlasEditorWindowState; AAnchorLine: Integer;
      out AMove: Boolean): TAtlasCloseReason; static;
    /// <summary>Tooltip. Angeheftet oder mit der Maus darüber bleibt er bei Fokus- und Tab-Wechsel, nicht aber,
    /// wenn die IDE inaktiv wird.</summary>
    class function Tooltip(const AOpened, ANow: TAtlasEditorWindowState; APinned, AMouseOver: Boolean)
      : TAtlasCloseReason; static;
    /// <summary>Für das Protokoll.</summary>
    class function Name(AReason: TAtlasCloseReason): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.Word;

{ TAtlasCloseRules }

class function TAtlasCloseRules.Window(const AOpened, ANow: TAtlasEditorWindowState): TAtlasCloseReason;
begin
  Result := TAtlasCloseReason.None;
  if not ANow.AppActive then
  begin
    Result := TAtlasCloseReason.Inactive;
  end
  else if ANow.Focus <> AOpened.Focus then
  begin
    Result := TAtlasCloseReason.FocusLost;
  end
  else if not TPathKeys.Same(ANow.FileName, AOpened.FileName) then
  begin
    Result := TAtlasCloseReason.OtherFile;
  end
  else if ANow.Size <> AOpened.Size then
  begin
    Result := TAtlasCloseReason.Resized;
  end;
end;

class function TAtlasCloseRules.Popup(const AOpened, ANow: TAtlasEditorWindowState): TAtlasCloseReason;
begin
  Result := Window(AOpened, ANow);
  if (Result = TAtlasCloseReason.None) and (ANow.TopRow <> AOpened.TopRow) then
  begin
    Result := TAtlasCloseReason.Scrolled;
  end;
end;

class function TAtlasCloseRules.PopupWord(ALineSame: Boolean; const ALineText: string; AWordStart,
  ACharacter: Integer; out AIndex: Integer): TAtlasCloseReason;
var
  mIndex: Integer;
begin
  AIndex := 0;
  if not ALineSame then
  begin
    Exit(TAtlasCloseReason.OtherLine);
  end;
  if ACharacter < AWordStart then
  begin
    Exit(TAtlasCloseReason.BeforeWord);
  end;
  for mIndex := AWordStart + 1 to ACharacter do
  begin
    if (mIndex > Length(ALineText)) or not TAtlasWord.IsIdentifierChar(ALineText[mIndex]) then
    begin
      AIndex := mIndex;
      Exit(TAtlasCloseReason.NonIdentifier);
    end;
  end;
  Result := TAtlasCloseReason.None;
end;

class function TAtlasCloseRules.DelayedOpen(const AOpened, ANow: TAtlasEditorWindowState; ALineSame: Boolean;
  const ALineText: string; ACharacterAtStart, ACharacter: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := (Popup(AOpened, ANow) = TAtlasCloseReason.None) and
    (PopupWord(ALineSame, ALineText, ACharacterAtStart, ACharacter, mIndex) = TAtlasCloseReason.None);
end;

class function TAtlasCloseRules.Hint(const AOpened, ANow: TAtlasEditorWindowState; AAnchorLine: Integer;
  out AMove: Boolean): TAtlasCloseReason;
begin
  AMove := False;
  Result := Window(AOpened, ANow);
  if (Result <> TAtlasCloseReason.None) or (ANow.TopRow = AOpened.TopRow) then
  begin
    Exit;
  end;
  // Die Klammer, an der der Hint hängt, entscheidet, nicht der Caret.
  if (AAnchorLine < ANow.TopRow) or (AAnchorLine >= ANow.TopRow + ANow.Rows) then
  begin
    Result := TAtlasCloseReason.OutOfView;
  end
  else
  begin
    AMove := True;
  end;
end;

class function TAtlasCloseRules.Tooltip(const AOpened, ANow: TAtlasEditorWindowState; APinned,
  AMouseOver: Boolean): TAtlasCloseReason;
begin
  Result := Window(AOpened, ANow);
  if (Result = TAtlasCloseReason.None) and (ANow.TopRow <> AOpened.TopRow) then
  begin
    Result := TAtlasCloseReason.Scrolled;
  end;
  // Angeheftet oder mit der Maus darüber: Fokus- und Tab-Wechsel lassen ihn stehen.
  if (APinned or AMouseOver) and (Result in [TAtlasCloseReason.FocusLost, TAtlasCloseReason.OtherFile]) then
  begin
    Result := TAtlasCloseReason.None;
  end;
end;

class function TAtlasCloseRules.Name(AReason: TAtlasCloseReason): string;
const
  cNames: array[TAtlasCloseReason] of string = ('keiner', 'IDE inaktiv', 'Fokus woanders', 'anderer Tab',
    'Größe geändert', 'gescrollt', 'außer Sicht', 'andere Zeile', 'Cursor vor dem Wortanfang',
    'Zeichen getippt');
begin
  Result := cNames[AReason];
end;

{ TAtlasSymbolTipLeave }

function TAtlasSymbolTipLeave.Step(AInside, AShown: Boolean; ANowMs: UInt64): TAtlasSymbolTipStep;
begin
  if AInside or not AShown then
  begin
    Reset;
    if AInside then
    begin
      Result := TAtlasSymbolTipStep.Stay;
    end
    else
    begin
      Result := TAtlasSymbolTipStep.Close;
    end;
    Exit;
  end;
  if not FLeft then
  begin
    FLeft := True;
    FLeftMs := ANowMs;
  end;
  Result := TAtlasSymbolTipStep.Wait;
  if ANowMs - FLeftMs >= TAtlasCloseRules.cTooltipHideDelayMs then
  begin
    Reset;
    Result := TAtlasSymbolTipStep.Close;
  end;
end;

procedure TAtlasSymbolTipLeave.Reset;
begin
  FLeft := False;
  FLeftMs := 0;
end;

end.
