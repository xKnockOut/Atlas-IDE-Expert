/// <summary>Anker der Haltepunkte als Datentypen und Logik für das Hosting: Nachziehen, Verschiebungen und
/// Verwaiste.</summary>
/// <remarks>
/// Anker der Haltepunkte (#841) als Datentypen für Logik und Hosting (#3093): verankerte Haltepunkte, Verschiebungen
/// und Verwaiste. Bestand und Durchlauf führt Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore, gestützt auf
/// Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors und Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;
/// das Hosting erreicht sie über IAtlasBreakpointAnchorsLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors;

interface

uses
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
  /// <summary>Besteht der Haltepunkt des Verwaisten AOrphan noch?</summary>
  TAtlasAnchorOrphanTest = reference to function(const AOrphan: TAtlasAnchorOrphan): Boolean;

  /// <summary>Anker aller Haltepunkte mit ihrer Ablage. Ein Durchlauf beginnt mit BeginPass, nennt jede Datei mit
  /// Haltepunkten (FollowFile, ohne lesbaren Text KeepFile) und endet mit FinishPass.</summary>
  IAtlasBreakpointAnchorStore = interface
    ['{51A42FA1-2608-4C79-B517-FBF53DB72AE2}']
    /// <summary>Liest die gespeicherten Anker noch vorhandener Dateien; ohne lesbare Ablage keine.</summary>
    procedure Load;
    /// <summary>Schreibt alle Anker und setzt Dirty zurück; False mit dem Grund in AError.</summary>
    function Save(out AError: string): Boolean;
    /// <summary>Gibt es Änderungen seit dem letzten Save?</summary>
    function Dirty: Boolean;
    /// <summary>Neuer Durchlauf; Reste eines abgebrochenen entfallen.</summary>
    procedure BeginPass;
    /// <summary>Übernimmt die bisherigen Anker der Zeilen ALines, etwa wenn der Text der Datei fehlt.</summary>
    procedure KeepFile(const AFileName: string; const ALines: TArray<Integer>);
    /// <summary>Zieht die Haltepunkte ALines der Datei mit dem Text ASource nach. AChangedOn: Zeitpunkt der Datei auf
    /// der Platte; ist er neu, gilt die Änderung als von außen.</summary>
    procedure FollowFile(const AFileName: string; const ALines: TArray<Integer>; const ASource: string;
      AChangedOn: TDateTime);
    /// <summary>Übernimmt die Anker des Durchlaufs und nennt, was zu verschieben ist und was verwaist ist. Anker nicht
    /// genannter Haltepunkte entfallen.</summary>
    procedure FinishPass(out AMoves: TAtlasAnchorMoves; out AOrphans: TAtlasAnchorOrphans);
    /// <summary>Haltepunkte, die die IDE beim Bearbeiten selbst mitgenommen hat, im zuletzt beendeten Durchlauf
    /// erkannt. Zu verschieben ist nichts, aber was an der Zeile hängt (Regeln, Etiketten), zieht mit.</summary>
    function Carried: TAtlasAnchorMoves;
    /// <summary>Haltepunkt gelöscht oder verschoben: Anker an ALine vergessen.</summary>
    procedure Forget(const AFileName: string; ALine: Integer);
    /// <summary>Anker der Zeile ALine aus dem Text ASource neu nehmen.</summary>
    procedure Anchor(const AFileName: string; ALine: Integer; const ASource: string);
  end;

  /// <summary>Logik der Anker für das Hosting.</summary>
  IAtlasBreakpointAnchorsLogic = interface
    ['{BC4B9884-373F-4878-B69A-4DBE7C628096}']
    /// <summary>Anker mit der Ablage im Ordner AFolder, noch nicht geladen.</summary>
    function NewStore(const AFolder: string): IAtlasBreakpointAnchorStore;
    /// <summary>Verschiebungen in einer Reihenfolge, die sich nicht gegenseitig überschreibt.</summary>
    function Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <summary>Verschiebungen zurück (für „Rückgängig“).</summary>
    function Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <summary>Speichern fällig?</summary>
    function SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
    /// <summary>Neue Liste der Verwaisten: alte aus AOld, die nicht auch in ANew stehen und deren Haltepunkt noch
    /// besteht (AExists), dann die neuen.</summary>
    function MergeOrphans(const AOld, ANew: TAtlasAnchorOrphans;
      const AExists: TAtlasAnchorOrphanTest): TAtlasAnchorOrphans;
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
