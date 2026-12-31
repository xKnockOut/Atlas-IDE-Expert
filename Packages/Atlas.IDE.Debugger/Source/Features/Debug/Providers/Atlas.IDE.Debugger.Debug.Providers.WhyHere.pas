/// <summary>Logik von „Warum hier?“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs WhyHere für das Hosting (#3093): füllt TAtlasDebugWhyHereLogic aus Root und legt sie in
/// TAtlasDebugWhyHereSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.WhyHere;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.WhyHere;

/// <summary>Logik aus Root.</summary>
function WhyHereLogic: TAtlasDebugWhyHereLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseWhyHereLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseWhyHereLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Forecast,
  Atlas.IDE.Debugger.Debug.Internals.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.WhyHereFlow;

function WhyHereLogic: TAtlasDebugWhyHereLogic;
begin
  Result.NewWhyHere :=
    function: IAtlasWhyHere
    begin
      Result := TAtlasWhyHere.Create;
    end;
  Result.NewForecast :=
    function: IAtlasForecast
    begin
      Result := TAtlasForecast.Create;
    end;
  Result.WhyHereArguments :=
    function(const AUri: string; ALine, ADepth: Integer): string
    begin
      Result := TAtlasWhyHere.Arguments(AUri, ALine, ADepth);
    end;
  Result.WhyHereReadAnswerText :=
    function(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean
    begin
      Result := TAtlasWhyHere.ReadAnswerText(AText, ABlocks);
    end;
  Result.ForecastArguments :=
    function(const AUri: string; ALine, ALines: Integer): string
    begin
      Result := TAtlasForecast.Arguments(AUri, ALine, ALines);
    end;
  Result.ForecastReadAnswerText :=
    function(const AText: string; out ABlocks: TAtlasWhyHereBlocks;
      out ABranches: TArray<TAtlasForecastBranches>): Boolean
    begin
      Result := TAtlasForecast.ReadAnswerText(AText, ABlocks, ABranches);
    end;
  Result.WhyHereNextOf :=
    function(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast; out ARef: TAtlasWhyHereRef;
      out AIsForecast: Boolean): Boolean
    begin
      Result := TAtlasWhyHereFlow.NextOf(AWhy, AForecast, ARef, AIsForecast);
    end;
  Result.WhyHereLineText :=
    function(const AWhyText, AForecastText: string): string
    begin
      Result := TAtlasWhyHereFlow.LineText(AWhyText, AForecastText);
    end;
  Result.WhyHereClick :=
    function(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick
    begin
      Result := TAtlasWhyHereFlow.Click(ACallCount, AForecastText);
    end;
  Result.WhyHereForecastText :=
    function(const AText: string; const ACovered: TAtlasWhyHereCovered; const AFileName: string;
      ALine: Integer): string
    begin
      Result := TAtlasWhyHereFlow.ForecastText(AText, ACovered, AFileName, ALine);
    end;
end;

procedure UseWhyHereLogic;
begin
  TAtlasDebugWhyHereSlot.Use(WhyHereLogic);
end;

procedure ReleaseWhyHereLogic;
begin
  TAtlasDebugWhyHereSlot.Release;
end;

end.
