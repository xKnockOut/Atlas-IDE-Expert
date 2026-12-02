unit Atlas.IDE.Editor.LinkedEditing.Contract;

// Vertrag von „Bezeichner live mitziehen“ (#658): Vorkommen, Konflikte, Tasten und die Sitzung, wie sie der
// Editorteil (Atlas.IDE.Editor.LinkedEditing.Hosting.Editor, .Hosting.Query) braucht. Gerechnet wird in
// Atlas.IDE.Editor.LinkedEditing.Ranges, .Keys und .Session; Atlas.IDE.Editor.LinkedEditing.Providers.Rules stellt
// das als IAtlasLinkedEditingRules bereit.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Editor.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasLinkedKey = (Insert, Backspace, Delete);

  TAtlasLinkedProblem = (None, Reserved, Visible);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Vorkommen: Zeile, erstes Zeichen und Länge (0-basiert, UTF-16 wie im LSP).</summary>
  TAtlasLinkedRange = record
    Line: Integer;
    Character: Integer;
    Length: Integer;
    class function Create(ALine, ACharacter, ALength: Integer): TAtlasLinkedRange; static;
    function EndCharacter: Integer;
    /// <summary>(ALine, ACharacter) im Bereich, beide Ränder eingeschlossen.</summary>
    function Contains(ALine, ACharacter: Integer): Boolean;
  end;

  TAtlasLinkedRanges = TArray<TAtlasLinkedRange>;

  /// <summary>Sichtbarer Name, mit dem ein neuer Name zusammenstieße, und seine Beschreibung vom Server.</summary>
  TAtlasLinkedConflict = record
    Name: string;
    Detail: string;
  end;

  TAtlasLinkedConflicts = TArray<TAtlasLinkedConflict>;

  {$SCOPEDENUMS ON}
  /// <summary>Was eine Taste (WM_KEYDOWN) auslöst.</summary>
  TAtlasLinkedKeyStep = (
    /// <summary>Taste geht unverändert an die IDE.</summary>
    Pass,
    /// <summary>Sitzung beenden, Taste verschlucken.</summary>
    Finish,
    /// <summary>Alten Namen wiederherstellen, dann beenden; Taste verschlucken.</summary>
    RestoreAndFinish,
    Backspace,
    Delete);

  /// <summary>Was ein Zeichen (WM_CHAR) auslöst.</summary>
  TAtlasLinkedCharStep = (
    /// <summary>Steuerzeichen: nichts tun.</summary>
    Ignore,
    /// <summary>Hohes Surrogat: auf das tiefe warten.</summary>
    HighSurrogate,
    /// <summary>Tiefes Surrogat zu einem wartenden hohen: das Paar einfügen.</summary>
    LowSurrogate,
    /// <summary>Zeichen eines Bezeichners: in den Namen schreiben.</summary>
    Insert,
    /// <summary>Anderes Zeichen: Sitzung beenden, das Zeichen schreibt die IDE.</summary>
    Finish);
  {$SCOPEDENUMS OFF}

  /// <summary>Laufende Sitzung: schreibt den Namen in alle Vorkommen und merkt Konflikte.</summary>
  IAtlasLinkedSession = interface
    ['{1BAEBFD2-A4DC-4DC7-A1AC-281F03797A07}']
    /// <summary>Läuft eine Sitzung?</summary>
    function Active: Boolean;
    function FileName: string;
    /// <summary>Bereich des bearbeiteten Vorkommens.</summary>
    function PrimaryRange: TAtlasLinkedRange;
    /// <summary>Name im bearbeiteten Vorkommen.</summary>
    function PrimaryName: string;
    /// <summary>Zeilen des bekannten Stands.</summary>
    function Lines: TArray<string>;
    function Ranges: TAtlasLinkedRanges;
    /// <summary>Beginnt eine Sitzung in AFileName mit Text AText; False, wenn die Vorkommen nicht passen.</summary>
    function Start(const ASurface: IAtlasEditSurface; const AFileName, AText: string;
      const ARanges: TAtlasLinkedRanges; const AConflicts: TAtlasLinkedConflicts): Boolean;
    /// <summary>Taste im Namen; False, wenn die Sitzung sie nicht übernimmt.</summary>
    function Key(const ASurface: IAtlasEditSurface; AKind: TAtlasLinkedKey; const AInsert: string): Boolean;
    /// <summary>Takt: Änderungen der IDE am Namen nachziehen.</summary>
    procedure Check(const ASurface: IAtlasEditSurface);
    /// <summary>Puffer geändert: beim nächsten Takt prüfen.</summary>
    procedure BufferChanged;
    /// <summary>Alten Namen wiederherstellen.</summary>
    procedure Restore;
    procedure Finish;
    function Problem: TAtlasLinkedProblem;
    function Detail: string;
    /// <summary>Schreibt die Sitzung gerade selbst?</summary>
    function Writing: Boolean;
  end;

  /// <summary>Rechnungen des Features für den Editorteil.</summary>
  IAtlasLinkedEditingRules = interface
    ['{B4231D71-9C44-4A5E-BB12-0E515F2F9FB3}']
    /// <summary>Antwort des Servers lesen; False bei fremder Antwort.</summary>
    function FromJson(const AValue: TJSONValue; out ARanges: TAtlasLinkedRanges;
      out AConflicts: TAtlasLinkedConflicts): Boolean;
    /// <summary>Index des Vorkommens an (ALine, ACharacter); -1 ohne.</summary>
    function IndexAt(const ARanges: TAtlasLinkedRanges; ALine, ACharacter: Integer): Integer;
    /// <summary>Was eine Taste auslöst.</summary>
    function KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
    /// <summary>Was ein Zeichen auslöst.</summary>
    function CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
    /// <summary>Neue Sitzung; AOnRefresh nach jeder Änderung, AOnFinish an ihrem Ende.</summary>
    function NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
  end;

  /// <summary>Ereignis einer Editoransicht (IOTAEditView als IInterface; der Vertrag kennt die Open Tools API
  /// nicht).</summary>
  TAtlasLinkedEditingViewEvent = reference to procedure(const AView: IInterface);

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasLinkedEditingActions = record
    /// <summary>Mitziehen beim Wechsel der Ansicht beenden.</summary>
    Dismiss: TProc;
    /// <summary>Änderungen der IDE am Namen nachziehen.</summary>
    Modified: TAtlasLinkedEditingViewEvent;
    /// <summary>Ruft AAction, wenn gesetzt.</summary>
    class procedure Run(const AAction: TProc); static;
    /// <summary>Ruft AEvent mit der Ansicht AView, wenn gesetzt.</summary>
    class procedure RunView(const AEvent: TAtlasLinkedEditingViewEvent; const AView: IInterface); static;
  end;

implementation

{ TAtlasLinkedRange }

class function TAtlasLinkedRange.Create(ALine, ACharacter, ALength: Integer): TAtlasLinkedRange;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.Length := ALength;
end;

function TAtlasLinkedRange.EndCharacter: Integer;
begin
  Result := Character + Length;
end;

function TAtlasLinkedRange.Contains(ALine, ACharacter: Integer): Boolean;
begin
  Result := (ALine = Line) and (ACharacter >= Character) and (ACharacter <= EndCharacter);
end;

{ TAtlasLinkedEditingActions }

class procedure TAtlasLinkedEditingActions.Run(const AAction: TProc);
begin
  if Assigned(AAction) then
  begin
    AAction();
  end;
end;

class procedure TAtlasLinkedEditingActions.RunView(const AEvent: TAtlasLinkedEditingViewEvent; const AView: IInterface);
begin
  if Assigned(AEvent) then
  begin
    AEvent(AView);
  end;
end;

end.
