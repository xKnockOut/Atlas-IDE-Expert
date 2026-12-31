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
    function NewMerger(AValue: string): IAtlasLogpointMerger;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint;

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

function TAtlasLogpointLogic.NewMerger(AValue: string): IAtlasLogpointMerger;
begin
  Result := TAtlasLogpointMerger.Create(AValue);
end;

end.
