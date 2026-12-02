unit Atlas.IDE.Editor.MultiCursor.Contract;

// Vertrag mehrerer Einfügemarken (#589) und des Umschließens der Markierung (#672): Marken, Tasten, das Ergebnis des
// Umschließens und die Sitzung, wie sie der Editorteil (Atlas.IDE.Editor.MultiCursor.Hosting.Editor, .Hosting.Wrap)
// braucht. Gerechnet wird in Atlas.IDE.Editor.MultiCursor.Carets, .Keys, .Wrap und .Session;
// Atlas.IDE.Editor.MultiCursor.Providers.Rules stellt das als IAtlasMultiCursorRules bereit.

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Editor.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasCaretMove = (Left, Right, Up, Down, LineStart, LineEnd, WordLeft, WordRight);

  TAtlasCaretEditKind = (Insert, Backspace, Delete, NewLine);

  TAtlasOccurrence = (None, WordSelected, Added);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Marke, 0-basiert (Zeile, Zeichenindex im String; Tab = 1 Zeichen). Anker = Position ohne
  /// Markierung.</summary>
  TAtlasCaret = record
    Line, Character: Integer;
    AnchorLine, AnchorCharacter: Integer;
    /// <summary>Gewünschte Anzeigespalte für ↑/↓ (Tabs aufgelöst), -1 = aus Character.</summary>
    Column: Integer;
    class function At(ALine, ACharacter: Integer): TAtlasCaret; static;
    class function Range(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer): TAtlasCaret; static;
    function HasSelection: Boolean;
    /// <summary>Anfang und Ende der Markierung in Textreihenfolge.</summary>
    procedure Bounds(out AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer);
  end;

  /// <summary>[0] = Hauptmarke, dann in der Reihenfolge des Hinzufügens.</summary>
  TAtlasCarets = TArray<TAtlasCaret>;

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

  /// <summary>Laufende Marken über einem Editorpuffer (Atlas.IDE.Editor.MultiCursor.Session). Nur im Hauptthread.
  /// </summary>
  IAtlasMultiCursorSession = interface
    ['{D6CC6C00-7A4C-46C4-A0E5-5F5474219C25}']
    /// <summary>Mehr als eine Marke?</summary>
    function Active: Boolean;
    function Count: Integer;
    /// <summary>Datei der Marken; '' ohne.</summary>
    function FileName: string;
    function ShowsFile(const AFileName: string): Boolean;
    /// <summary>Alle Marken und Schritte vergessen; meldet das Ende, wenn Zusatzmarken bestanden.</summary>
    procedure Finish;
    /// <summary>Zeile ALine (0-basiert) im bekannten Stand; '' außerhalb.</summary>
    function LineText(ALine: Integer): string;
    /// <summary>Der Puffer hat sich geändert: Marken nachziehen.</summary>
    procedure BufferChanged;
    /// <summary>Hauptmarke aus dem Puffer übernehmen, wenn sich der Text nicht geändert hat.</summary>
    procedure SyncMain;
    procedure DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind; const AInsert: string);
    /// <summary>Markierungen an allen Marken mit AOpen umschließen (Zeichen AChars); False, wenn das Zeichen normal
    /// getippt wird.</summary>
    function DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char; const AChars: string): Boolean;
    procedure DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove; AExtend: Boolean);
    /// <summary>Markierte Texte aller Marken für die Zwischenablage; False ohne Markierung.</summary>
    function Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
    /// <summary>AClipboard an allen Marken einfügen (je Marke eine Zeile, wenn die Zahl passt).</summary>
    procedure DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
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
    /// <summary>Umschließt die Bereiche ARanges mit AOpen; False, wenn das Zeichen normal getippt wird.</summary>
    function Wrap(const ALines: TArray<string>; const ARanges: TArray<TLspRange>; AOpen: Char; const AChars: string;
      out AResult: TAtlasWrapResult): Boolean;
  end;

  /// <summary>Ereignis einer Editoransicht (IOTAEditView als IInterface; der Vertrag kennt die Open Tools API
  /// nicht).</summary>
  TAtlasMultiCursorViewEvent = reference to procedure(const AView: IInterface);
  TAtlasMultiCursorVertical = reference to function(AUp: Boolean): Boolean;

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
    /// <summary>Ruft AAction, wenn gesetzt.</summary>
    class procedure Run(const AAction: TProc); static;
    /// <summary>Ruft AEvent mit der Ansicht AView, wenn gesetzt.</summary>
    class procedure RunView(const AEvent: TAtlasMultiCursorViewEvent; const AView: IInterface); static;
    /// <summary>Ruft AAction, wenn gesetzt; sonst False.</summary>
    class function Attempt(const AAction: TFunc<Boolean>): Boolean; static;
    /// <summary>TryVertical, wenn gesetzt; sonst False.</summary>
    function RunVertical(AUp: Boolean): Boolean;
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

{ TAtlasMultiCursorActions }

class procedure TAtlasMultiCursorActions.Run(const AAction: TProc);
begin
  if Assigned(AAction) then
  begin
    AAction();
  end;
end;

class procedure TAtlasMultiCursorActions.RunView(const AEvent: TAtlasMultiCursorViewEvent; const AView: IInterface);
begin
  if Assigned(AEvent) then
  begin
    AEvent(AView);
  end;
end;

class function TAtlasMultiCursorActions.Attempt(const AAction: TFunc<Boolean>): Boolean;
begin
  Result := Assigned(AAction) and AAction();
end;

function TAtlasMultiCursorActions.RunVertical(AUp: Boolean): Boolean;
begin
  Result := Assigned(TryVertical) and TryVertical(AUp);
end;

end.
