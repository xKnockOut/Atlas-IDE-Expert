/// <summary>Teil „Unit-Beziehungen“ des Moduls Analyse: Dienste von Base hereinreichen, starten und stoppen.</summary>
/// <remarks>
/// Fenster „Unit-Beziehungen“ (#593) und die Kosten einer interface-Änderung im Atlas-Statusfeld (#554): Anfragen an
/// den Server, Änderungen am Code, Ergebnisfenster und Takt (#4009, Atlas.IDE.Analysis.Shell.Throttles). Die
/// Komposition meldet den Teil an und gibt ihn beim Abmelden frei (Regel 3).</remarks>
unit Atlas.IDE.Analysis.Shell.UnitRelations;

interface

uses
  System.SysUtils,
  System.Types,
  System.JSON,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Analysis.Shell.Objects;

type
  /// <summary>Teil „Unit-Beziehungen“: reicht die Dienste von Base herein.</summary>
  TAtlasUnitRelationsShell = class
  private
    FObjects: TAtlasAnalysisObjects;
    FScope: IAtlasModuleScope;
    /// <summary>Takt der Unit-Beziehungen (#4009).</summary>
    FThrottle: IAtlasThrottle;
    /// <summary>Fragt regelmäßig nach, daher nebenläufig zum einen Hintergrundbefehl (der bliebe sonst für Architektur
    /// und Co. belegt); startet keinen Server.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<TJSONValue>): Boolean;
    /// <summary>Klick auf das Feld der Statusleiste.</summary>
    procedure ShowCostClicked(APoint: TPoint);
    /// <summary>Kosten einer interface-Änderung (#554) im Atlas-Statusfeld; Klick zeigt die Abhängigkeiten.</summary>
    procedure ShowInterfaceCost(const AText, AHint: string);
  public
    /// <summary>Vor dem ersten Start anlegen: nimmt den Takt von AScope. AObjects gehört der Komposition.</summary>
    constructor Create(AObjects: TAtlasAnalysisObjects; const AScope: IAtlasModuleScope);
    /// <summary>Fenster und Kostenfeld starten.</summary>
    procedure Start;
    /// <summary>Fenster und Kostenfeld stoppen.</summary>
    procedure Stop;
    /// <summary>Läuft der Teil?</summary>
    function Started: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Window,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service,
  Atlas.IDE.Analysis.UnitRelations.Providers.Rules,
  Atlas.IDE.Analysis.Shell.EditorServices,
  Atlas.IDE.Analysis.Shell.Throttles;

const
  /// <summary>Feld im Atlas-Statusfeld für die Kosten einer interface-Änderung (#554).</summary>
  cInterfaceCostField = 'interfaceCost';

/// <summary>Antwort als JSON-Wert an ADone (nil ohne Antwort); der Wert wird danach freigegeben. Eigene Routine,
/// damit die anonyme Methode nur ADone einfängt.</summary>
function JsonAnswer(const ADone: TProc<TJSONValue>): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    var
      mValue: TJSONValue;
    begin
      mValue := nil;
      if AText <> '' then
      begin
        mValue := TJSONValue.ParseJSONValue(AText);
      end;
      try
        ADone(mValue);
      finally
        mValue.Free;
      end;
    end;
end;

procedure ShowResultEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
begin
  TAtlasIdeResultsWindow.ShowEntries(ATitle, AEntries);
end;

{ TAtlasUnitRelationsShell }

constructor TAtlasUnitRelationsShell.Create(AObjects: TAtlasAnalysisObjects; const AScope: IAtlasModuleScope);
begin
  inherited Create;
  FObjects := AObjects;
  FScope := AScope;
  FThrottle := ProvideUnitRelationsThrottle(AScope);
end;

function TAtlasUnitRelationsShell.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<TJSONValue>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(FScope, TAtlasFeature.UnitRelations, ACommand, AArgumentsJson,
    ATimeoutMs, JsonAnswer(ADone));
end;

procedure TAtlasUnitRelationsShell.ShowCostClicked(APoint: TPoint);
begin
  TAtlasGuard.Run(TAtlasFeature.UnitRelations, FObjects.ShowCurrentUnit);
end;

procedure TAtlasUnitRelationsShell.ShowInterfaceCost(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusField(cInterfaceCostField, '', '', nil);
  end
  else
  begin
    TAtlasIdeHost.SetStatusField(cInterfaceCostField, AText, AHint, ShowCostClicked);
  end;
end;

procedure TAtlasUnitRelationsShell.Start;
var
  mServices: TAtlasUnitRelationsServices;
begin
  mServices := Default(TAtlasUnitRelationsServices);
  mServices.Run := Run;
  mServices.Rules := TAtlasUnitRelationsRules.Create;
  mServices.CodeEdits := CodeEdits;
  mServices.ShowEntries := ShowResultEntries;
  mServices.Throttle := FThrottle;
  FObjects.UnitRelations := TAtlasIdeUnitRelations.Create(mServices);
  FObjects.UnitRelations.SetCostHandler(ShowInterfaceCost);
end;

procedure TAtlasUnitRelationsShell.Stop;
begin
  // Base hält danach keinen Klick des Moduls mehr (Regel 3).
  TAtlasIdeHost.SetStatusField(cInterfaceCostField, '', '', nil);
  FObjects.UnitRelations := nil;
end;

function TAtlasUnitRelationsShell.Started: Boolean;
begin
  Result := FObjects.UnitRelations <> nil;
end;

end.
