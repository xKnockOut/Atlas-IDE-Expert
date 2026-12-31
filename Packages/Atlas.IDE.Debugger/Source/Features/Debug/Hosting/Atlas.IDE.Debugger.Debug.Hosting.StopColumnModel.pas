/// <summary>Zeile und Entscheidungen der Spalte im Rand, solange das Programm angehalten ist; ohne IDE prüfbar
/// (#1967).</summary>
/// <remarks>
/// Gemeinsames Modell der Spalten „Bis hier ausführen“ (#851) und „Ausführungspfeil ziehen“ (#871):
/// - Atlas.IDE.Debugger.Debug.Hosting.StopColumn fragt, wann die Spalte neu angefordert wird (NeedsColumn), ob eine
///   gezeichnete Zeile noch dort steht (StillThere) und wo das ▶ liegt (Arrow).
/// - Atlas.IDE.Debugger.Debug.Hosting.RunToColumn fragt, wann der Text neu gelesen wird (ReadDue), ob die Maus noch auf
///   derselben Zeile steht (SameHover) und wann der Tooltip erscheint (TipDue).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel;

interface

uses
  System.Types;

type
  /// <summary>Gezeichnete Zeile der Spalte: Datei, Zeile (0-basiert), Zelle in Koordinaten des Editors und oberste
  /// sichtbare Zeile beim Zeichnen.</summary>
  TAtlasDebugStopRow = record
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    Rect: TRect;
    TopRow: Integer;
  end;

  /// <summary>Entscheidungen der Spalte; hält keinen Zustand.</summary>
  TAtlasDebugStopColumnFlow = class
  public
    /// <summary>Spalte neu anfordern: keine (AColumn &lt; 0) oder andere Breite.</summary>
    class function NeedsColumn(AColumn, AWidth, AWanted: Integer): Boolean; static;
    /// <summary>Text neu lesen: andere Datei oder AInterval ms seit dem letzten Lesen.</summary>
    class function ReadDue(ASameFile: Boolean; ANow, AReadAt, AInterval: UInt64): Boolean; static;
    /// <summary>Steht ARow noch dort, wo sie gezeichnet wurde: gleiche Datei, nicht gescrollt?</summary>
    class function StillThere(const ARow: TAtlasDebugStopRow; const AFileName: string; ATopRow: Integer): Boolean;
      static;
    /// <summary>Gleiche Zeile wie die, über der die Maus steht (AHovering, AHover)?</summary>
    class function SameHover(AHovering: Boolean; const AHover, ARow: TAtlasDebugStopRow): Boolean; static;
    /// <summary>Tooltip zeigen: noch nicht gezeigt und mindestens ADelay ms über der Zeile.</summary>
    class function TipDue(AShown: Boolean; ANow, ASince, ADelay: UInt64): Boolean; static;
    /// <summary>Ecken des ▶ in ARect: Kantenlänge mindestens AMin, sonst Zelle weniger APad, mittig.</summary>
    class function Arrow(const ARect: TRect; AMin, APad: Integer): TArray<TPoint>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasDebugStopColumnFlow }

class function TAtlasDebugStopColumnFlow.NeedsColumn(AColumn, AWidth, AWanted: Integer): Boolean;
begin
  Result := (AColumn < 0) or (AWidth <> AWanted);
end;

class function TAtlasDebugStopColumnFlow.ReadDue(ASameFile: Boolean; ANow, AReadAt, AInterval: UInt64): Boolean;
begin
  Result := not ASameFile or (ANow - AReadAt >= AInterval);
end;

class function TAtlasDebugStopColumnFlow.StillThere(const ARow: TAtlasDebugStopRow; const AFileName: string;
  ATopRow: Integer): Boolean;
begin
  Result := TPathKeys.Same(ARow.FileName, AFileName) and (ARow.TopRow = ATopRow);
end;

class function TAtlasDebugStopColumnFlow.SameHover(AHovering: Boolean; const AHover, ARow: TAtlasDebugStopRow): Boolean;
begin
  Result := AHovering and TPathKeys.Same(AHover.FileName, ARow.FileName) and (AHover.Line = ARow.Line);
end;

class function TAtlasDebugStopColumnFlow.TipDue(AShown: Boolean; ANow, ASince, ADelay: UInt64): Boolean;
begin
  Result := not AShown and (ANow - ASince >= ADelay);
end;

class function TAtlasDebugStopColumnFlow.Arrow(const ARect: TRect; AMin, APad: Integer): TArray<TPoint>;
var
  mSize, mLeft, mTop: Integer;
begin
  mSize := Max(AMin, Min(ARect.Width, ARect.Height) - APad);
  mLeft := ARect.Left + (ARect.Width - mSize) div 2;
  mTop := ARect.Top + (ARect.Height - mSize) div 2;
  Result := [Point(mLeft, mTop), Point(mLeft + mSize - 1, mTop + mSize div 2), Point(mLeft, mTop + mSize - 1)];
end;

end.
