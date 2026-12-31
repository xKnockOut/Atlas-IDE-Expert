/// <summary>Logik der Logpunkte für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Logpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

type
  /// <summary>Setzt IAtlasLogpointLogic um.</summary>
  TAtlasLogpointLogic = class(TInterfacedObject, IAtlasLogpointLogic)
  public
    /// <inheritdoc/>
    function Parse(AValue: string): TAtlasLogpointTemplate;
    /// <inheritdoc/>
    function Build(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace, ACondition: string;
      APassCount: Integer): TAtlasLogpointPlan;
    /// <inheritdoc/>
    function PlaceOf(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function TemplateOf(const AMessage, AExpression, APrefix: string): string;
    /// <inheritdoc/>
    function NewInputs: IAtlasLogpointInputs;
    /// <inheritdoc/>
    function NewMerger(AValue: string): IAtlasLogpointMerger;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.LogpointInputs;

{ TAtlasLogpointLogic }

function TAtlasLogpointLogic.Parse(AValue: string): TAtlasLogpointTemplate;
begin
  Result := TAtlasLogpoints.Parse(AValue);
end;

function TAtlasLogpointLogic.Build(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace, ACondition: string;
  APassCount: Integer): TAtlasLogpointPlan;
begin
  Result := TAtlasLogpoints.Build(ATemplate, APrefix, APlace, ACondition, APassCount);
end;

function TAtlasLogpointLogic.PlaceOf(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasLogpoints.PlaceOf(AFileName, ALine);
end;

function TAtlasLogpointLogic.TemplateOf(const AMessage, AExpression, APrefix: string): string;
begin
  Result := TAtlasLogpoints.TemplateOf(AMessage, AExpression, APrefix);
end;

function TAtlasLogpointLogic.NewInputs: IAtlasLogpointInputs;
begin
  Result := TAtlasLogpointInputs.Create;
end;

function TAtlasLogpointLogic.NewMerger(AValue: string): IAtlasLogpointMerger;
begin
  Result := TAtlasLogpointMerger.Create(AValue);
end;

end.
