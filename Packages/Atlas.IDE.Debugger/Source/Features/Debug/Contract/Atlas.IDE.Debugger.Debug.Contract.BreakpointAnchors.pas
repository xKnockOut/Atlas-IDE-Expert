/// <summary>Anker der Haltepunkte als Datentypen und Logik für das Hosting: Nachziehen, Verschiebungen und
/// Verwaiste.</summary>
/// <remarks>
/// Anker der Haltepunkte (#865) als Datentypen für Logik und Hosting (#3093): verankerte Haltepunkte, Ergebnis des
/// Nachziehens, Verschiebungen, Verwaiste und der Ablauf je Datei. Rechnen tun
/// Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors und Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;
/// das Hosting erreicht sie über IAtlasBreakpointAnchorsLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors;

interface

uses
  System.SysUtils,
  Atlas.Text.Anchors.Contract;

type
  /// <summary>Haltepunkt mit seinem Anker.</summary>
  TAtlasAnchoredBreakpoint = record
    FileName: string;
    /// <summary>Zeile des Haltepunkts in der IDE, ab 0.</summary>
    Line: Integer;
    Anchor: TAtlasMethodAnchor;
    /// <summary>Verankerter Haltepunkt in AFileName an ALine mit dem Anker aus dem Text der Zeile und ihrer
    /// Umgebung.</summary>
    class function Create(const AFileName: string; ALine: Integer;
      const AAnchor: TAtlasMethodAnchor): TAtlasAnchoredBreakpoint; static;
  end;

  TAtlasAnchoredBreakpoints = TArray<TAtlasAnchoredBreakpoint>;

  {$SCOPEDENUMS ON}
  TAtlasAnchorStep = (Keep, Move, Orphan);
  {$SCOPEDENUMS OFF}

  TAtlasAnchorResult = record
    Step: TAtlasAnchorStep;
    /// <summary>Keep: bisherige Zeile; Move: neue Zeile; Orphan: Vorschlag (ab 0).</summary>
    Line: Integer;
  end;

  /// <summary>Verschiebung eines Haltepunkts (Zeilen ab 0), für das Nachziehen und „Rückgängig“.</summary>
  TAtlasAnchorMove = record
    FileName: string;
    FromLine: Integer;
    ToLine: Integer;
    /// <summary>Verschiebung des Haltepunkts in AFileName von AFromLine nach AToLine.</summary>
    class function Create(const AFileName: string; AFromLine, AToLine: Integer): TAtlasAnchorMove; static;
  end;

  TAtlasAnchorMoves = TArray<TAtlasAnchorMove>;

  /// <summary>Verwaister Haltepunkt mit Vorschlag (Zeile ab 0).</summary>
  TAtlasAnchorOrphan = record
    Item: TAtlasAnchoredBreakpoint;
    Suggestion: Integer;
  end;

  TAtlasAnchorOrphans = TArray<TAtlasAnchorOrphan>;

  /// <summary>Zuletzt gesehener Stand einer Datei.</summary>
  TAtlasAnchorFileSeen = record
    Hash: Integer;
    Age: TDateTime;
    LineCount: Integer;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Haltepunkt einer Zeile: gespeicherter Anker einer früheren Sitzung (immer nachziehen), neuer
  /// Haltepunkt (Anker merken), Datei unverändert (Anker bleibt), Datei geändert (nachziehen).</summary>
  TAtlasAnchorCase = (Stored, Added, Unchanged, Follow);
  /// <summary>Nach dem Nachziehen: Anker an der Zeile neu nehmen, Haltepunkt verschieben, verwaist.</summary>
  TAtlasAnchorOutcome = (Recapture, Move, Orphan);
  {$SCOPEDENUMS OFF}

  /// <summary>Text einer Datei, einmal zerlegt für alle Anker darin.</summary>
  IAtlasAnchorText = interface
    ['{5E2B7C14-9A3D-4F61-B8E2-3C7D1A9F0B46}']
    /// <summary>Haltepunkt nachziehen: bleibt, wandert oder ist verwaist.</summary>
    function Follow(const AItem: TAtlasAnchoredBreakpoint): TAtlasAnchorResult;
    /// <summary>Anker der Zeile ALine (ab 0) für einen Haltepunkt in AFileName.</summary>
    function Capture(const AFileName: string; ALine: Integer): TAtlasAnchoredBreakpoint;
    /// <summary>Zeilenzahl des Texts.</summary>
    function LineCount: Integer;
  end;

  /// <summary>Logik der Anker für das Hosting.</summary>
  IAtlasBreakpointAnchorsLogic = interface
    ['{BC4B9884-373F-4878-B69A-4DBE7C628096}']
    /// <summary>Änderung von außen?</summary>
    function IsExternal(AKnown, ADiskChanged: Boolean; AOldLines, ANewLines: Integer): Boolean;
    /// <summary>Verschiebungen in einer Reihenfolge, die sich nicht gegenseitig überschreibt.</summary>
    function Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <summary>Verschiebungen zurück (für „Rückgängig“).</summary>
    function Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <summary>Text einer Datei zerlegen.</summary>
    function NewText(AValue: string): IAtlasAnchorText;
    /// <summary>Schlüssel für Datei und Zeile.</summary>
    function Key(const AFileName: string; ALine: Integer): string;
    /// <summary>Anker als JSON.</summary>
    function ToJson(AValue: TAtlasAnchoredBreakpoints): string;
    /// <summary>Anker aus JSON.</summary>
    function Parse(const AJson: string; out AItems: TAtlasAnchoredBreakpoints): Boolean;
    /// <summary>Datei geändert?</summary>
    function Changed(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen; ANowHash: Integer): Boolean;
    /// <summary>Fall einer Zeile.</summary>
    function CaseOf(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase;
    /// <summary>Folge des Nachziehens.</summary>
    function OutcomeOf(AStep: TAtlasAnchorStep; AExternal, AStored: Boolean): TAtlasAnchorOutcome;
    /// <summary>Speichern fällig?</summary>
    function SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
    /// <summary>Verwaisten behalten?</summary>
    function KeepsOrphan(const AOld: TAtlasAnchorOrphan; const ANew: TAtlasAnchorOrphans): Boolean;
  end;

implementation

{ TAtlasAnchoredBreakpoint }

class function TAtlasAnchoredBreakpoint.Create(const AFileName: string; ALine: Integer;
  const AAnchor: TAtlasMethodAnchor): TAtlasAnchoredBreakpoint;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Anchor := AAnchor;
end;

{ TAtlasAnchorMove }

class function TAtlasAnchorMove.Create(const AFileName: string; AFromLine, AToLine: Integer): TAtlasAnchorMove;
begin
  Result.FileName := AFileName;
  Result.FromLine := AFromLine;
  Result.ToLine := AToLine;
end;

end.
