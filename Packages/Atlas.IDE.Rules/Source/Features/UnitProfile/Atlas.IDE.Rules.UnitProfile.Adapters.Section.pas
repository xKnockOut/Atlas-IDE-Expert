/// <summary>Abschnitt „Befunde“ des Reiters „Atlas“: Befunde der Unit aus dem Problemspeicher von Base.</summary>
/// <remarks>
/// Abschnitt „Befunde“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection: liest die Befunde der Unit aus dem
/// Problemspeicher von Base (IAtlasProblemStore) und antwortet sofort; der Knopf zeigt das Fenster „Atlas-Prüfung“.
/// Speicher und Befehle reicht die Composition als Methodenreferenzen herein (aus der Registry, nil ohne).</remarks>
unit Atlas.IDE.Rules.UnitProfile.Adapters.Section;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  TAtlasRulesFindingsSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  private
    FStore: TFunc<IAtlasProblemStore>;
    FCommands: TFunc<IAtlasProblemsCommands>;
  public
    /// <summary>Abschnitt mit dem Zugang AStore zum Problemspeicher und ACommands zu den Befehlen von
    /// „Atlas-Prüfung“.</summary>
    constructor Create(const AStore: TFunc<IAtlasProblemStore>; const ACommands: TFunc<IAtlasProblemsCommands>);
    /// <inheritdoc/>
    function Info: TAtlasUnitProfileSectionInfo;
    /// <inheritdoc/>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <inheritdoc/>
    procedure Act(const AFileName: string);
  end;

implementation

uses
  Atlas.IDE.Rules.UnitProfile.Internals.Findings;

{ TAtlasRulesFindingsSection }

constructor TAtlasRulesFindingsSection.Create(const AStore: TFunc<IAtlasProblemStore>;
  const ACommands: TFunc<IAtlasProblemsCommands>);
begin
  inherited Create;
  FStore := AStore;
  FCommands := ACommands;
end;

function TAtlasRulesFindingsSection.Info: TAtlasUnitProfileSectionInfo;
begin
  Result := TAtlasUnitProfileSectionInfo.Create(TAtlasRulesUnitFindings.cSectionId, TAtlasRulesUnitFindings.cOrder);
end;

procedure TAtlasRulesFindingsSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
var
  mStore: IAtlasProblemStore;
begin
  mStore := nil;
  if Assigned(FStore) then
  begin
    mStore := FStore();
  end;
  if (mStore = nil) or not mStore.Available then
  begin
    ADone(TAtlasRulesUnitFindings.Block(nil, False));
    Exit;
  end;
  ADone(TAtlasRulesUnitFindings.Block(mStore.ForFile(AFileName), True));
end;

procedure TAtlasRulesFindingsSection.Act(const AFileName: string);
var
  mCommands: IAtlasProblemsCommands;
begin
  mCommands := nil;
  if Assigned(FCommands) then
  begin
    mCommands := FCommands();
  end;
  if mCommands <> nil then
  begin
    mCommands.ShowWindow;
  end;
end;

end.
