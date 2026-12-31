/// <summary>Vertrag mehrerer Einfügemarken (#589) und des Umschließens der Markierung (#672): Marken, Tasten, Rahmen
/// mit Alt+Ziehen (#2290), fortlaufende Werte (#2559) und Sitzung.</summary>
/// <remarks>
/// Gerechnet wird in Atlas.IDE.Editor.MultiCursor.Internals.Carets, .Keys, .Wrap, .Box, .Sequence und .Session;
/// Atlas.IDE.Editor.MultiCursor.Providers.Rules stellt das dem Editorteil (Hosting.Editor, Hosting.Wrap) als
/// IAtlasMultiCursorRules bereit.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Contract;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Editor.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasCaretMove = (Left, Right, Up, Down, LineStart, LineEnd, WordLeft, WordRight);

  TAtlasCaretEditKind = (Insert, Backspace, Delete, NewLine);

  TAtlasOccurrence = (None, WordSelected, Added);

  /// <summary>Zeilen eines Rahmens (#2290), die seine linke Kante nicht erreichen: Marke am Zeilenende oder keine.
  /// </summary>
  TAtlasBoxShortLines = (LineEnd, Skip);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Marke, 0-basiert (Zeile, Zeichenindex im String; Tab = 1 Zeichen). Anker = Position ohne
  /// Markierung.</summary>
  TAtlasCaret = record
    Line, Character: Integer;
    AnchorLine, AnchorCharacter: Integer;
    /// <summary>Gewünschte Anzeigespalte für ↑/↓ (Tabs aufgelöst), -1 = aus Character.</summary>
    Column: Integer;
    /// <summary>Marke ohne Markierung an ALine/ACharacter.</summary>
    class function At(ALine, ACharacter: Integer): TAtlasCaret; static;
    /// <summary>Marke an ALine/ACharacter mit Anker an AAnchorLine/AAnchorCharacter.</summary>
    class function Range(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer): TAtlasCaret; static;
    /// <summary>Weicht der Anker von der Marke ab, die Marke markiert also Text?</summary>
    function HasSelection: Boolean;
    /// <summary>Anfang und Ende der Markierung in Textreihenfolge.</summary>
    procedure Bounds(out AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer);
  end;

  /// <summary>[0] = Hauptmarke, dann in der Reihenfolge des Hinzufügens.</summary>
  TAtlasCarets = TArray<TAtlasCaret>;

  /// <summary>Rahmen über Zeilen (#2290), 0-basiert in Anzeigespalten (Tabs aufgelöst): Start ist der Punkt, an dem
  /// das Ziehen begann, Stop die Maus bzw. das Ende nach den Tasten.</summary>
  TAtlasCaretBox = record
    StartLine, StartColumn: Integer;
    StopLine, StopColumn: Integer;
    /// <summary>Rahmen der Größe 0 an ALine/AColumn.</summary>
    class function At(ALine, AColumn: Integer): TAtlasCaretBox; static;
    /// <summary>Obere Zeile des Rahmens, gleich ob von oben oder von unten gezogen.</summary>
    function TopLine: Integer;
    /// <summary>Untere Zeile des Rahmens, gleich ob von oben oder von unten gezogen.</summary>
    function BottomLine: Integer;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Was eine Taste an allen Marken auslöst.</summary>
  TAtlasMultiCursorKeyAction = (None, Finish, Skip, Chord, Backspace, Delete, NewLine, Cut, Copy, Paste, Move);
  {$SCOPEDENUMS OFF}

  /// <summary>Ergebnis einer Taste: Action None, wenn sie der IDE bleibt.</summary>
  TAtlasMultiCursorKeyCommand = record
    Action: TAtlasMultiCursorKeyAction;
    Move: TAtlasCaretMove;
    /// <summary>Umschalt gedrückt: Bewegung erweitert die Markierung.</summary>
    Extend: Boolean;
  end;

  /// <summary>Ergebnis des Umschließens (#672).</summary>
  TAtlasWrapResult = record
    /// <summary>Neuer Text.</summary>
    Lines: TArray<string>;
    /// <summary>Markierungen danach, in der Reihenfolge der Eingabe.</summary>
    Selections: TArray<TLspRange>;
  end;

  /// <summary>Markierung des Editors, die umschlossen werden soll (#672), in Zeilen und Anzeigespalten der IDE (ab
  /// 1).</summary>
  TAtlasWrapBlock = record
    StartRow, StartColumn: Integer;
    EndRow, EndColumn: Integer;
    /// <summary>Spaltenblock: je Zeile nur der Ausschnitt zwischen den beiden Spalten.</summary>
    Columns: Boolean;
  end;

  /// <summary>Eingaben für fortlaufende Werte (#2559).</summary>
  TAtlasCaretSequenceInput = record
    /// <summary>Zahl der Marken.</summary>
    Count: Integer;
    Start: Int64;
    Step: Int64;
    /// <summary>0, 00, $0, A, a oder ein Muster mit # (Atlas.IDE.Editor.MultiCursor.Internals.Sequence).</summary>
    Format: string;
    /// <summary>Vom letzten Wert zum ersten.</summary>
    Reverse: Boolean;
  end;

  /// <summary>Laufende Marken über einem Editorpuffer (Atlas.IDE.Editor.MultiCursor.Internals.Session). Nur im
  /// Hauptthread.
  /// </summary>
  IAtlasMultiCursorSession = interface
    ['{D6CC6C00-7A4C-46C4-A0E5-5F5474219C25}']
    /// <summary>Mehr als eine Marke?</summary>
    function Active: Boolean;
    /// <summary>Zahl der Marken samt Hauptmarke.</summary>
    function Count: Integer;
    /// <summary>Stehen die Marken in der Datei AFileName?</summary>
    function ShowsFile(const AFileName: string): Boolean;
    /// <summary>Alle Marken und Schritte vergessen; meldet das Ende, wenn Zusatzmarken bestanden.</summary>
    procedure Finish;
    /// <summary>Zeile ALine (0-basiert) im bekannten Stand; '' außerhalb.</summary>
    function LineText(ALine: Integer): string;
    /// <summary>Der Puffer hat sich geändert: Marken nachziehen.</summary>
    procedure BufferChanged;
    /// <summary>Hauptmarke aus dem Puffer übernehmen, wenn sich der Text nicht geändert hat.</summary>
    procedure SyncMain;
    /// <summary>An allen Marken AInsert einfügen bzw. ein Zeichen löschen oder umbrechen (AKind), als ein
    /// Rückgängig-Schritt.</summary>
    procedure DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind; const AInsert: string);
    /// <summary>Markierungen an allen Marken mit AOpen umschließen (Zeichen AChars); False, wenn das Zeichen normal
    /// getippt wird.</summary>
    function DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char; const AChars: string): Boolean;
    /// <summary>Alle Marken um AMove bewegen; AExtend erweitert die Markierung.</summary>
    procedure DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove; AExtend: Boolean);
    /// <summary>Markierte Texte aller Marken für die Zwischenablage; False ohne Markierung.</summary>
    function Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
    /// <summary>AClipboard an allen Marken einfügen (je Marke eine Zeile, wenn die Zahl passt).</summary>
    procedure DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
    /// <summary>Strg+K, Strg+D: zuletzt hinzugefügte Marke entfernen und das nächste Vorkommen hinzufügen.</summary>
    procedure DoSkip(const ASurface: IAtlasEditSurface);
    /// <summary>Strg+D: Wort markieren bzw. nächstes Vorkommen hinzufügen; False gibt die Taste an die IDE.</summary>
    function Next(const ASurface: IAtlasEditSurface): Boolean;
    /// <summary>Marken an die Zeilenenden der Markierung; False ohne Markierung.</summary>
    function LineEnds(const ASurface: IAtlasEditSurface): Boolean;
    /// <summary>Marke in der Zeile darüber bzw. darunter.</summary>
    function Vertical(const ASurface: IAtlasEditSurface; AUp: Boolean): Boolean;
    /// <summary>Marke an ALine/ACharacter setzen bzw. entfernen; False, wenn AFileName nicht die Datei von ASurface
    /// ist.</summary>
    function Toggle(const ASurface: IAtlasEditSurface; const AFileName: string; ALine, ACharacter: Integer): Boolean;
    /// <summary>Marken ACarets setzen ([0] = Hauptmarke, in den Text geklemmt, überlappende zusammengelegt), etwa
    /// alle Treffer der Suche (#2284); False ohne Marken, ohne Puffer oder bei schreibgeschütztem Puffer.</summary>
    function Place(const ASurface: IAtlasEditSurface; const ACarets: TAtlasCarets): Boolean;
    /// <summary>Puffer der Marken; nil ohne.</summary>
    function Surface: IAtlasEditSurface;
    /// <summary>[0] = Hauptmarke.</summary>
    function Carets: TAtlasCarets;
    /// <summary>Schreibt die Sitzung gerade selbst in den Puffer?</summary>
    function Writing: Boolean;
  end;

  /// <summary>Rechnungen mehrerer Einfügemarken und des Umschließens für den Editorteil.</summary>
  IAtlasMultiCursorRules = interface
    ['{F2F26AC7-4DB9-48B8-B2F2-51250013EDDB}']
    /// <summary>Neue Sitzung; AOnFinish: die Zusatzmarken sind zu Ende, AOnRefresh: nach einem Schritt zeigen.
    /// </summary>
    function NewSession(const AOnFinish, AOnRefresh: TProc): IAtlasMultiCursorSession;
    /// <summary>Regel für AKey mit AShift; Action None, wenn die Taste der IDE bleibt.</summary>
    function Command(AKey: Word; AShift: TShiftState): TAtlasMultiCursorKeyCommand;
    /// <summary>Strg+K, dann ASkipKey (Kürzel wie TShortCut, 0 = aus): Skip, Chord oder None.</summary>
    function Chord(var AChord: Boolean; AKey: Word; AShift: TShiftState; ASkipKey: Integer):
      TAtlasMultiCursorKeyAction;
    /// <summary>Hohes Surrogat wartet in AHigh (False); sonst steht in AText, was einzufügen ist.</summary>
    function Compose(var AHigh: Char; ATyped: Char; out AText: string): Boolean;
    /// <summary>Steuerzeichen, die als WM_CHAR nichts einfügen.</summary>
    function IsControlChar(ATyped: Char): Boolean;
    /// <summary>Setzt ein Klick mit AShift eine Marke?</summary>
    function ClickWanted(AShift: TShiftState; ACtrl, AEnabled: Boolean): Boolean;
    /// <summary>Zeichen, die umschließen können, aus der Einstellung AChars, je einmal.</summary>
    function WrapChars(const AChars: string): string;
    /// <summary>Umschließt AChar nach AChars?</summary>
    function WrapAccepts(AChar: Char; const AChars: string): Boolean;
    /// <summary>Bereiche der Markierung ABlock in ALines: einer, im Spaltenblock je Zeile einer (zu kurze Zeilen
    /// fehlen).</summary>
    function WrapRanges(const ALines: TArray<string>; const ABlock: TAtlasWrapBlock;
      ATabWidth: Integer): TArray<TLspRange>;
    /// <summary>Umschließt die Bereiche ARanges mit AOpen; False, wenn das Zeichen normal getippt wird.</summary>
    function Wrap(const ALines: TArray<string>; const ARanges: TArray<TLspRange>; AOpen: Char; const AChars: string;
      out AResult: TAtlasWrapResult): Boolean;
    /// <summary>Marken zum Rahmen ABox (#2290); ALines sind die Zeilen ABox.TopLine bis ABox.BottomLine. Leer, wenn
    /// jede Zeile übersprungen wird.</summary>
    function Box(const ALines: TArray<string>; const ABox: TAtlasCaretBox; ATabWidth: Integer;
      AShortLines: TAtlasBoxShortLines): TAtlasCarets;
    /// <summary>Ende von ABox um eine Zeile bzw. Spalte verschoben, Zeilen in 0 bis ALineCount - 1.</summary>
    function BoxMoved(const ABox: TAtlasCaretBox; AMove: TAtlasCaretMove; ALineCount: Integer): TAtlasCaretBox;
    /// <summary>Fortlaufende Werte zu AInput (#2559) als Text zum Einfügen (eine Zeile je Marke, in
    /// Textreihenfolge) und die Werte selbst für die Vorschau; False bei Überlauf oder unbekanntem Format.</summary>
    function Sequence(const AInput: TAtlasCaretSequenceInput; out AValues: TArray<string>;
      out APasteText: string): Boolean;
    /// <summary>Startwert und Schritt aus den Eingabefeldern; False, wenn eines keine ganze Zahl ist.</summary>
    function SequenceNumbers(const AStartText, AStepText: string; out AStart, AStep: Int64): Boolean;
    /// <summary>Startwert aus dem markierten Text der Hauptmarke; False, wenn er keine ganze Zahl ist.</summary>
    function SequenceStart(const ASelected: string; out AStart: Int64): Boolean;
  end;

  /// <summary>Ereignis einer Editoransicht (IOTAEditView als IInterface; der Vertrag kennt die Open Tools API
  /// nicht).</summary>
  TAtlasMultiCursorViewEvent = TProc<IInterface>;
  TAtlasMultiCursorVertical = reference to function(AUp: Boolean): Boolean;
  /// <summary>Rahmen mit der Tastatur um eine Zeile bzw. Spalte ändern (#2290); False gibt die Taste an die IDE.
  /// </summary>
  TAtlasMultiCursorBoxStep = reference to function(AMove: TAtlasCaretMove): Boolean;
  /// <summary>Marken ACarets in der Datei AFileName setzen, wenn sie vorn im Editor steht (#2284); False sonst.
  /// </summary>
  TAtlasMultiCursorPlace = reference to function(const AFileName: string; const ACarets: TAtlasCarets): Boolean;

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasMultiCursorActions = record
    /// <summary>Marken beim Wechsel der Ansicht beenden.</summary>
    Dismiss: TProc;
    /// <summary>Fremde Änderung an der Ansicht nachziehen.</summary>
    Modified: TAtlasMultiCursorViewEvent;
    TryNext: TFunc<Boolean>;
    TryLineEnds: TFunc<Boolean>;
    TryVertical: TAtlasMultiCursorVertical;
    TryBox: TAtlasMultiCursorBoxStep;
    /// <summary>Leiste „Fortlaufende Werte“ öffnen (#2559); False gibt die Taste an die IDE.</summary>
    TrySequence: TFunc<Boolean>;
    /// <summary>TryVertical, wenn gesetzt; sonst False.</summary>
    function RunVertical(AUp: Boolean): Boolean;
    /// <summary>TryBox, wenn gesetzt; sonst False.</summary>
    function RunBox(AMove: TAtlasCaretMove): Boolean;
    /// <summary>TrySequence, wenn gesetzt; sonst False.</summary>
    function RunSequence: Boolean;
  end;

implementation

{ TAtlasCaret }

class function TAtlasCaret.At(ALine, ACharacter: Integer): TAtlasCaret;
begin
  Result := Range(ALine, ACharacter, ALine, ACharacter);
end;

class function TAtlasCaret.Range(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer): TAtlasCaret;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.AnchorLine := AAnchorLine;
  Result.AnchorCharacter := AAnchorCharacter;
  Result.Column := -1;
end;

function TAtlasCaret.HasSelection: Boolean;
begin
  Result := (AnchorLine <> Line) or (AnchorCharacter <> Character);
end;

procedure TAtlasCaret.Bounds(out AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer);
begin
  if (AnchorLine < Line) or ((AnchorLine = Line) and (AnchorCharacter <= Character)) then
  begin
    AStartLine := AnchorLine;
    AStartCharacter := AnchorCharacter;
    AEndLine := Line;
    AEndCharacter := Character;
  end
  else
  begin
    AStartLine := Line;
    AStartCharacter := Character;
    AEndLine := AnchorLine;
    AEndCharacter := AnchorCharacter;
  end;
end;

{ TAtlasCaretBox }

class function TAtlasCaretBox.At(ALine, AColumn: Integer): TAtlasCaretBox;
begin
  Result.StartLine := ALine;
  Result.StartColumn := AColumn;
  Result.StopLine := ALine;
  Result.StopColumn := AColumn;
end;

function TAtlasCaretBox.TopLine: Integer;
begin
  Result := StartLine;
  if StopLine < Result then
  begin
    Result := StopLine;
  end;
end;

function TAtlasCaretBox.BottomLine: Integer;
begin
  Result := StartLine;
  if StopLine > Result then
  begin
    Result := StopLine;
  end;
end;

{ TAtlasMultiCursorActions }

function TAtlasMultiCursorActions.RunVertical(AUp: Boolean): Boolean;
begin
  Result := Assigned(TryVertical) and TryVertical(AUp);
end;

function TAtlasMultiCursorActions.RunBox(AMove: TAtlasCaretMove): Boolean;
begin
  Result := Assigned(TryBox) and TryBox(AMove);
end;

function TAtlasMultiCursorActions.RunSequence: Boolean;
begin
  Result := Assigned(TrySequence) and TrySequence();
end;

end.
