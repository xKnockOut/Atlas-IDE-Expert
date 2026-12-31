/// <summary>Logik der angehefteten Debug-Werte für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Pins;

interface

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Contract.Pins;

type
  /// <summary>Setzt IAtlasDebugPinsLogic um.</summary>
  TAtlasDebugPinsLogic = class(TInterfacedObject, IAtlasDebugPinsLogic)
  public
    /// <inheritdoc/>
    function NewPins: IAtlasDebugPins;
    /// <inheritdoc/>
    function StillStopped(AVisible: Boolean; AStop, AStopCount: Integer; AHasThread: Boolean): Boolean;
    /// <inheritdoc/>
    function ReportLimit(AAdded: Boolean; ACount: Integer): Boolean;
    /// <inheritdoc/>
    function CanOffer(AStarted: Boolean; const AExpression: string): Boolean;
    /// <inheritdoc/>
    function OnLine(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList;
    /// <inheritdoc/>
    function Same(const A, B: TAtlasDebugPin): Boolean;
    /// <inheritdoc/>
    function WantsClick(ALeft, AModifier, AVisible: Boolean): Boolean;
    /// <inheritdoc/>
    function HitAt(const AHits: TAtlasPinHits; const APlace: TAtlasPinPlace; const APoint: TPoint;
      out APin: TAtlasDebugPin): Boolean;
    /// <inheritdoc/>
    function Overpainted(const AHit: TAtlasPinHit; AEditor: Pointer; const ALine: TRect): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Pins,
  Atlas.IDE.Debugger.Debug.Internals.PinsFlow;

{ TAtlasDebugPinsLogic }

function TAtlasDebugPinsLogic.NewPins: IAtlasDebugPins;
begin
  Result := TAtlasDebugPins.Create;
end;

function TAtlasDebugPinsLogic.StillStopped(AVisible: Boolean; AStop, AStopCount: Integer; AHasThread: Boolean): Boolean;
begin
  Result := TAtlasPinsFlow.StillStopped(AVisible, AStop, AStopCount, AHasThread);
end;

function TAtlasDebugPinsLogic.ReportLimit(AAdded: Boolean; ACount: Integer): Boolean;
begin
  Result := TAtlasPinsFlow.ReportLimit(AAdded, ACount);
end;

function TAtlasDebugPinsLogic.CanOffer(AStarted: Boolean; const AExpression: string): Boolean;
begin
  Result := TAtlasPinsFlow.CanOffer(AStarted, AExpression);
end;

function TAtlasDebugPinsLogic.OnLine(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList;
begin
  Result := TAtlasPinsFlow.OnLine(APins, ALine);
end;

function TAtlasDebugPinsLogic.Same(const A, B: TAtlasDebugPin): Boolean;
begin
  Result := TAtlasDebugPins.KeyOf(A) = TAtlasDebugPins.KeyOf(B);
end;

function TAtlasDebugPinsLogic.WantsClick(ALeft, AModifier, AVisible: Boolean): Boolean;
begin
  Result := TAtlasPinsFlow.WantsClick(ALeft, AModifier, AVisible);
end;

function TAtlasDebugPinsLogic.HitAt(const AHits: TAtlasPinHits; const APlace: TAtlasPinPlace; const APoint: TPoint;
  out APin: TAtlasDebugPin): Boolean;
begin
  Result := TAtlasPinsFlow.HitAt(AHits, APlace, APoint, APin);
end;

function TAtlasDebugPinsLogic.Overpainted(const AHit: TAtlasPinHit; AEditor: Pointer; const ALine: TRect): Boolean;
begin
  Result := TAtlasPinsFlow.Overpainted(AHit, AEditor, ALine);
end;

end.
