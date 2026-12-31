/// <summary>Logik der angehefteten Debug-Werte für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik der angehefteten Debug-Werte für das Hosting (#3093): füllt TAtlasDebugPinsLogic mit TAtlasDebugPins und
/// TAtlasPinsFlow (Root) und legt sie in TAtlasDebugPinsSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Pins;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Pins;

/// <summary>Logik der angehefteten Werte aus Root.</summary>
function PinsLogic: TAtlasDebugPinsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UsePinsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleasePinsLogic;

implementation

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Pins,
  Atlas.IDE.Debugger.Debug.Internals.PinsFlow;

/// <summary>Ablage und Halt.</summary>
procedure FillStore(var ALogic: TAtlasDebugPinsLogic);
begin
  ALogic.NewPins :=
    function: IAtlasDebugPins
    begin
      Result := TAtlasDebugPins.Create;
    end;
  ALogic.StillStopped :=
    function(AVisible: Boolean; AStop, AStopCount: Integer; AHasThread: Boolean): Boolean
    begin
      Result := TAtlasPinsFlow.StillStopped(AVisible, AStop, AStopCount, AHasThread);
    end;
  ALogic.ReportLimit :=
    function(AAdded: Boolean; ACount: Integer): Boolean
    begin
      Result := TAtlasPinsFlow.ReportLimit(AAdded, ACount);
    end;
  ALogic.CanOffer :=
    function(AStarted: Boolean; const AExpression: string): Boolean
    begin
      Result := TAtlasPinsFlow.CanOffer(AStarted, AExpression);
    end;
end;

/// <summary>Zeilen und Klicks im Editor.</summary>
procedure FillEditor(var ALogic: TAtlasDebugPinsLogic);
begin
  ALogic.OnLine :=
    function(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList
    begin
      Result := TAtlasPinsFlow.OnLine(APins, ALine);
    end;
  ALogic.Same :=
    function(const A, B: TAtlasDebugPin): Boolean
    begin
      Result := TAtlasDebugPins.KeyOf(A) = TAtlasDebugPins.KeyOf(B);
    end;
  ALogic.WantsClick :=
    function(ALeft, AModifier, AVisible: Boolean): Boolean
    begin
      Result := TAtlasPinsFlow.WantsClick(ALeft, AModifier, AVisible);
    end;
  ALogic.HitAt :=
    function(const AHits: TAtlasPinHits; const APoint: TPoint; out APin: TAtlasDebugPin): Boolean
    begin
      Result := TAtlasPinsFlow.HitAt(AHits, APoint, APin);
    end;
end;

function PinsLogic: TAtlasDebugPinsLogic;
begin
  Result := Default(TAtlasDebugPinsLogic);
  FillStore(Result);
  FillEditor(Result);
end;

procedure UsePinsLogic;
begin
  TAtlasDebugPinsSlot.Use(PinsLogic);
end;

procedure ReleasePinsLogic;
begin
  TAtlasDebugPinsSlot.Release;
end;

end.
