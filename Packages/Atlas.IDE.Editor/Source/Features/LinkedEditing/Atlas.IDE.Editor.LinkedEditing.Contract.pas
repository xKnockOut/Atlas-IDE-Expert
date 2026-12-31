/// <summary>Vertrag von „Bezeichner live mitziehen“: Vorkommen, Konflikte, Tasten, Sitzung und Rechnungen.</summary>
/// <remarks>
/// Der Editorteil (Atlas.IDE.Editor.LinkedEditing.Hosting.Editor, #658) bekommt Rechnungen und Sitzung
/// (IAtlasLinkedEditingRules, Atlas.IDE.Editor.LinkedEditing.Providers.Rules) und die Anfrage an den Server
/// (IAtlasLinkedEditingQuery, Atlas.IDE.Editor.LinkedEditing.Providers.Query) von der Composition.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Contract;

interface

uses
  System.SysUtils,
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
    /// <summary>Vorkommen in Zeile ALine ab Zeichen ACharacter mit Länge ALength.</summary>
    class function Create(ALine, ACharacter, ALength: Integer): TAtlasLinkedRange; static;
    /// <summary>Zeichen hinter dem Vorkommen (exklusiv).</summary>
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

  /// <summary>Letzte Antwort des Servers und der Text, für den sie gilt.</summary>
  TAtlasLinkedCandidate = record
    /// <summary>Gibt es Vorkommen, und gilt die Antwort noch?</summary>
    Valid: Boolean;
    /// <summary>Datei, für die gefragt wurde.</summary>
    FileName: string;
    /// <summary>Text der Datei bei der Anfrage.</summary>
    Text: string;
    /// <summary>Vorkommen des Bezeichners.</summary>
    Ranges: TAtlasLinkedRanges;
    /// <summary>Sichtbare Namen, mit denen ein neuer Name zusammenstieße.</summary>
    Conflicts: TAtlasLinkedConflicts;
  end;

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
    /// <summary>Datei der Sitzung; '' ohne.</summary>
    function FileName: string;
    /// <summary>Bereich des bearbeiteten Vorkommens.</summary>
    function PrimaryRange: TAtlasLinkedRange;
    /// <summary>Name im bearbeiteten Vorkommen.</summary>
    function PrimaryName: string;
    /// <summary>Zeilen des bekannten Stands.</summary>
    function Lines: TArray<string>;
    /// <summary>Vorkommen im bekannten Stand.</summary>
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
    /// <summary>Beendet die Sitzung und meldet das Ende.</summary>
    procedure Finish;
    /// <summary>Konflikt des neuen Namens; None ohne.</summary>
    function Problem: TAtlasLinkedProblem;
    /// <summary>Beschreibung des Namens, mit dem der neue zusammenstößt; '' ohne.</summary>
    function Detail: string;
    /// <summary>Schreibt die Sitzung gerade selbst?</summary>
    function Writing: Boolean;
  end;

  /// <summary>Rechnungen des Features für den Editorteil.</summary>
  IAtlasLinkedEditingRules = interface
    ['{B4231D71-9C44-4A5E-BB12-0E515F2F9FB3}']
    /// <summary>Was eine Taste auslöst.</summary>
    function KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
    /// <summary>Was ein Zeichen auslöst.</summary>
    function CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
    /// <summary>Neue Sitzung; AOnRefresh nach jeder Änderung, AOnFinish an ihrem Ende.</summary>
    function NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
  end;

  /// <summary>Anfrage an den Server nach den Vorkommen am ruhenden Cursor. Nur im Hauptthread.</summary>
  IAtlasLinkedEditingQuery = interface
    ['{783AE4D8-51B6-4E17-858D-A0B0131C4FD0}']
    /// <summary>Takt ohne Sitzung über ASurface (nil: keine Ansicht): Ruht der Cursor auf einem Bezeichner, den
    /// Server fragen.</summary>
    procedure Watch(const ASurface: IAtlasEditSurface);
    /// <summary>Letzte Antwort; ungültig ohne.</summary>
    function Candidate: TAtlasLinkedCandidate;
    /// <summary>Beendete Arbeiter freigeben (je Takt, auch ohne neue Anfrage).</summary>
    procedure Prune;
    /// <summary>Letzte Antwort verwerfen.</summary>
    procedure Drop;
    /// <summary>Text geändert: Antwort verwerfen, beim nächsten Ruhen neu fragen.</summary>
    procedure Forget;
    /// <summary>Laufende Anfragen abwarten; ihre Antworten verfallen. Danach nicht mehr verwenden.</summary>
    procedure Shutdown;
  end;

  /// <summary>Ereignis einer Editoransicht (IOTAEditView als IInterface; der Vertrag kennt die Open Tools API
  /// nicht).</summary>
  TAtlasLinkedEditingViewEvent = TProc<IInterface>;

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasLinkedEditingActions = record
    /// <summary>Mitziehen beim Wechsel der Ansicht beenden.</summary>
    Dismiss: TProc;
    /// <summary>Änderungen der IDE am Namen nachziehen.</summary>
    Modified: TAtlasLinkedEditingViewEvent;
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

end.
