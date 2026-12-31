/// <summary>Baseline aktualisieren als Beitrag des Moduls Prüfregeln (IAtlasBaselineSource).</summary>
/// <remarks>Die Einrichtung eines Projekts (#759) stößt darüber das Aktualisieren an; den Ablauf hält
/// Atlas.IDE.Rules.Baseline.Providers.Update.</remarks>
unit Atlas.IDE.Rules.Baseline.Adapters.Source;

interface

uses
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.Baseline.Contract;

type
  TAtlasRulesBaselineSource = class(TInterfacedObject, IAtlasBaselineSource)
  private
    FCommands: IAtlasBaselineCommands;
  public
    /// <summary>Reicht an die Baseline-Befehle ACommands weiter.</summary>
    constructor Create(const ACommands: IAtlasBaselineCommands);
    /// <inheritdoc/>
    function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
  end;

implementation

{ TAtlasRulesBaselineSource }

constructor TAtlasRulesBaselineSource.Create(const ACommands: IAtlasBaselineCommands);
begin
  inherited Create;
  FCommands := ACommands;
end;

function TAtlasRulesBaselineSource.StartUpdate(const AProject: string;
  const ADone: TAtlasBaselineUpdateDone): string;
begin
  Result := FCommands.StartUpdate(AProject, ADone);
end;

end.
