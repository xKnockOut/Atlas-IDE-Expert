/// <summary>Logik von „Warum hier?“ für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.WhyHere;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.WhyHere;

type
  /// <summary>Setzt IAtlasDebugWhyHereLogic um.</summary>
  TAtlasDebugWhyHereLogic = class(TInterfacedObject, IAtlasDebugWhyHereLogic)
  public
    /// <inheritdoc/>
    function NewWhyHere: IAtlasWhyHere;
    /// <inheritdoc/>
    function NewForecast: IAtlasForecast;
    /// <inheritdoc/>
    function WhyHereArguments(const AUri: string; ALine, ADepth: Integer): string;
    /// <inheritdoc/>
    function WhyHereReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean;
    /// <inheritdoc/>
    function ForecastArguments(const AUri: string; ALine, ALines: Integer): string;
    /// <inheritdoc/>
    function ForecastReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks;
      out ABranches: TArray<TAtlasForecastBranches>): Boolean;
    /// <inheritdoc/>
    function WhyHereNextOf(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast; out ARef: TAtlasWhyHereRef;
      out AIsForecast: Boolean): Boolean;
    /// <inheritdoc/>
    function WhyHereLineText(const AWhyText, AForecastText: string): string;
    /// <inheritdoc/>
    function WhyHereClick(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick;
    /// <inheritdoc/>
    function WhyHereForecastText(const AText: string; const ACovered: TAtlasWhyHereCovered; const AFileName: string;
      ALine: Integer): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Forecast,
  Atlas.IDE.Debugger.Debug.Internals.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.WhyHereFlow;

{ TAtlasDebugWhyHereLogic }

function TAtlasDebugWhyHereLogic.NewWhyHere: IAtlasWhyHere;
begin
  Result := TAtlasWhyHere.Create;
end;

function TAtlasDebugWhyHereLogic.NewForecast: IAtlasForecast;
begin
  Result := TAtlasForecast.Create;
end;

function TAtlasDebugWhyHereLogic.WhyHereArguments(const AUri: string; ALine, ADepth: Integer): string;
begin
  Result := TAtlasWhyHere.Arguments(AUri, ALine, ADepth);
end;

function TAtlasDebugWhyHereLogic.WhyHereReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean;
begin
  Result := TAtlasWhyHere.ReadAnswerText(AText, ABlocks);
end;

function TAtlasDebugWhyHereLogic.ForecastArguments(const AUri: string; ALine, ALines: Integer): string;
begin
  Result := TAtlasForecast.Arguments(AUri, ALine, ALines);
end;

function TAtlasDebugWhyHereLogic.ForecastReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks;
  out ABranches: TArray<TAtlasForecastBranches>): Boolean;
begin
  Result := TAtlasForecast.ReadAnswerText(AText, ABlocks, ABranches);
end;

function TAtlasDebugWhyHereLogic.WhyHereNextOf(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast;
  out ARef: TAtlasWhyHereRef; out AIsForecast: Boolean): Boolean;
begin
  Result := TAtlasWhyHereFlow.NextOf(AWhy, AForecast, ARef, AIsForecast);
end;

function TAtlasDebugWhyHereLogic.WhyHereLineText(const AWhyText, AForecastText: string): string;
begin
  Result := TAtlasWhyHereFlow.LineText(AWhyText, AForecastText);
end;

function TAtlasDebugWhyHereLogic.WhyHereClick(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick;
begin
  Result := TAtlasWhyHereFlow.Click(ACallCount, AForecastText);
end;

function TAtlasDebugWhyHereLogic.WhyHereForecastText(const AText: string; const ACovered: TAtlasWhyHereCovered;
  const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasWhyHereFlow.ForecastText(AText, ACovered, AFileName, ALine);
end;

end.
