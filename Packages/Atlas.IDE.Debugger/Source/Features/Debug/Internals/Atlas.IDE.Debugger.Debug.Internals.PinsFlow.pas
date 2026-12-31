/// <summary>Entscheidungen der angehefteten Werte (#526) außerhalb der Ablage, ohne IDE prüfbar (#1967).</summary>
/// <remarks>
/// Ob der Halt noch gilt, wann die Grenze gemeldet wird, welche Felder in einer Zeile stehen, ob ein Klick zählt und
/// welches Kreuz er trifft. Atlas.IDE.Debugger.Debug.Hosting.Pins fragt Debugger und Editor und zeichnet.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.PinsFlow;

interface

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Contract.Pins;

type
  TAtlasPinsFlow = class
  public
    /// <summary>Gilt der Halt AStop noch: Felder sichtbar, kein neuer Halt (AStopCount), Thread steht?</summary>
    class function StillStopped(AVisible: Boolean; AStop, AStopCount: Integer; AHasThread: Boolean): Boolean;
      static;
    /// <summary>Nicht angeheftet, weil das Projekt schon ACount Einträge hat: Grenze melden?</summary>
    class function ReportLimit(AAdded: Boolean; ACount: Integer): Boolean; static;
    /// <summary>„Anheften“ anbieten: Teil läuft und der Wert hat einen Ausdruck.</summary>
    class function CanOffer(AStarted: Boolean; const AExpression: string): Boolean; static;
    /// <summary>Einträge an Zeile ALine (1-basiert) aus APins, in ihrer Reihenfolge.</summary>
    class function OnLine(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList; static;
    /// <summary>Kann ein Mausklick ein Feld lösen: linke Taste ohne Umschalt, Strg, Alt, Felder sichtbar?</summary>
    class function WantsClick(ALeft, AModifier, AVisible: Boolean): Boolean; static;
    /// <summary>Kreuz unter APoint, wenn der Editor noch APlace zeigt; bei Überlappung gewinnt das zuletzt
    /// gezeichnete.</summary>
    class function HitAt(const AHits: TAtlasPinHits; const APlace: TAtlasPinPlace; const APoint: TPoint;
      out APin: TAtlasDebugPin): Boolean; static;
    /// <summary>Zeichnet AEditor mit der Zeile ALine über AHit? Dann steht das Feld nicht mehr dort.</summary>
    class function Overpainted(const AHit: TAtlasPinHit; AEditor: Pointer; const ALine: TRect): Boolean; static;
  end;

implementation

uses
  Atlas.Text.PathKeys;

/// <summary>Zeigt der Editor bei AShown noch, was er bei ADrawn gezeichnet hat?</summary>
function SamePlace(const ADrawn, AShown: TAtlasPinPlace): Boolean;
begin
  Result := (ADrawn.Editor = AShown.Editor) and (ADrawn.TopRow = AShown.TopRow) and
    (ADrawn.LeftColumn = AShown.LeftColumn) and TPathKeys.Same(ADrawn.FileName, AShown.FileName);
end;

{ TAtlasPinsFlow }

class function TAtlasPinsFlow.StillStopped(AVisible: Boolean; AStop, AStopCount: Integer;
  AHasThread: Boolean): Boolean;
begin
  Result := AVisible and (AStopCount = AStop) and AHasThread;
end;

class function TAtlasPinsFlow.ReportLimit(AAdded: Boolean; ACount: Integer): Boolean;
begin
  Result := not AAdded and (ACount >= cAtlasDebugPinLimit);
end;

class function TAtlasPinsFlow.CanOffer(AStarted: Boolean; const AExpression: string): Boolean;
begin
  Result := AStarted and (AExpression <> '');
end;

class function TAtlasPinsFlow.OnLine(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList;
var
  mPin: TAtlasDebugPin;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(APins));
  mCount := 0;
  for mPin in APins do
  begin
    if mPin.Line = ALine then
    begin
      Result[mCount] := mPin;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasPinsFlow.WantsClick(ALeft, AModifier, AVisible: Boolean): Boolean;
begin
  Result := ALeft and not AModifier and AVisible;
end;

class function TAtlasPinsFlow.HitAt(const AHits: TAtlasPinHits; const APlace: TAtlasPinPlace; const APoint: TPoint;
  out APin: TAtlasDebugPin): Boolean;
var
  mHit: TAtlasPinHit;
begin
  Result := False;
  APin := Default(TAtlasDebugPin);
  for mHit in AHits do
  begin
    if mHit.Rect.Contains(APoint) and SamePlace(mHit.Place, APlace) then
    begin
      APin := mHit.Pin;
      Result := True;
    end;
  end;
end;

class function TAtlasPinsFlow.Overpainted(const AHit: TAtlasPinHit; AEditor: Pointer; const ALine: TRect): Boolean;
var
  mMiddle: Integer;
begin
  mMiddle := (AHit.Rect.Top + AHit.Rect.Bottom) div 2;
  Result := (AHit.Place.Editor = AEditor) and (mMiddle >= ALine.Top) and (mMiddle < ALine.Bottom);
end;

end.
