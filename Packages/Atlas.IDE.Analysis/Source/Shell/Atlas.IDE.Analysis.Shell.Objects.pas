/// <summary>Laufende Dienste des Moduls Analyse an einer Stelle; gehört der Komposition.</summary>
/// <remarks>
/// Jeder Dienst ist nil, solange sein Teil nicht läuft: Die Komposition setzt ihn beim Start des Teils und nimmt ihn
/// beim Stoppen mit nil zurück; dieses Objekt gibt den alten dabei frei. Befehle, Menüeinträge und Einstellungen
/// erreichen die Dienste nur über dieses Objekt.</remarks>
unit Atlas.IDE.Analysis.Shell.Objects;

interface

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Service,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service,
  Atlas.IDE.Analysis.MetricsLens.Hosting.Lens,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Command,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Service,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Service;

type
  /// <summary>Besitzt die Dienste des Moduls: Setzen gibt den alten frei, das Freigeben alle, die noch laufen.
  /// </summary>
  TAtlasAnalysisObjects = class
  private
    FArchitecture: TAtlasIdeArchitecture;
    FHotspots: TAtlasIdeHotspots;
    FUnitRelations: TAtlasIdeUnitRelations;
    FSymbolPath: TAtlasIdeSymbolPath;
    FUnitSplit: TAtlasIdeUnitSplit;
    FMetricsLens: TAtlasAnalysisMetricsLens;
    FRoleUnit: TAtlasIdeRoleUnit;
    /// <summary>Dienst „Atlas-Architektur“ setzen; der bisherige wird freigegeben.</summary>
    procedure SetArchitecture(AValue: TAtlasIdeArchitecture);
    /// <summary>Dienst „Atlas-Hotspots“ setzen; der bisherige wird freigegeben.</summary>
    procedure SetHotspots(AValue: TAtlasIdeHotspots);
    /// <summary>Dienst „Unit-Beziehungen“ setzen; der bisherige wird freigegeben.</summary>
    procedure SetUnitRelations(AValue: TAtlasIdeUnitRelations);
    /// <summary>Dienst des Pfads zum Symbol setzen; der bisherige wird freigegeben.</summary>
    procedure SetSymbolPath(AValue: TAtlasIdeSymbolPath);
    /// <summary>Dienst „Unit aufteilen“ setzen; der bisherige wird freigegeben.</summary>
    procedure SetUnitSplit(AValue: TAtlasIdeUnitSplit);
    /// <summary>Dienst der Metriken im Editor setzen; der bisherige wird freigegeben.</summary>
    procedure SetMetricsLens(AValue: TAtlasAnalysisMetricsLens);
    /// <summary>Dienst für neue Units nach Rolle setzen; der bisherige wird freigegeben.</summary>
    procedure SetRoleUnit(AValue: TAtlasIdeRoleUnit);
  public
    /// <summary>Gibt die Dienste in umgekehrter Reihenfolge des Starts frei.</summary>
    destructor Destroy; override;
    /// <summary>Unit-Beziehungen der Unit im Editor zeigen; nichts, solange der Teil nicht läuft.</summary>
    procedure ShowCurrentUnit;
    /// <summary>Fenster „Atlas-Architektur“ (#1118).</summary>
    property Architecture: TAtlasIdeArchitecture read FArchitecture write SetArchitecture;
    /// <summary>Fenster „Atlas-Hotspots“ (#1354).</summary>
    property Hotspots: TAtlasIdeHotspots read FHotspots write SetHotspots;
    /// <summary>Fenster „Unit-Beziehungen“ (#593) und Kosten einer interface-Änderung (#554).</summary>
    property UnitRelations: TAtlasIdeUnitRelations read FUnitRelations write SetUnitRelations;
    /// <summary>Weg zwischen Symbolen (#1117).</summary>
    property SymbolPath: TAtlasIdeSymbolPath read FSymbolPath write SetSymbolPath;
    /// <summary>Unit aufteilen (#2154).</summary>
    property UnitSplit: TAtlasIdeUnitSplit read FUnitSplit write SetUnitSplit;
    /// <summary>Code Lens mit Code-Metriken (#66, #1756).</summary>
    property MetricsLens: TAtlasAnalysisMetricsLens read FMetricsLens write SetMetricsLens;
    /// <summary>Assistent „Unit nach Architekturrolle“ (#1821); läuft ab der Anmeldung, auch ohne Teile.</summary>
    property RoleUnit: TAtlasIdeRoleUnit read FRoleUnit write SetRoleUnit;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasAnalysisObjects }

destructor TAtlasAnalysisObjects.Destroy;
begin
  FreeAndNil(FMetricsLens);
  FreeAndNil(FUnitSplit);
  FreeAndNil(FSymbolPath);
  FreeAndNil(FHotspots);
  FreeAndNil(FUnitRelations);
  FreeAndNil(FArchitecture);
  FreeAndNil(FRoleUnit);
  inherited Destroy;
end;

procedure TAtlasAnalysisObjects.SetArchitecture(AValue: TAtlasIdeArchitecture);
begin
  FreeAndNil(FArchitecture);
  FArchitecture := AValue;
end;

procedure TAtlasAnalysisObjects.SetHotspots(AValue: TAtlasIdeHotspots);
begin
  FreeAndNil(FHotspots);
  FHotspots := AValue;
end;

procedure TAtlasAnalysisObjects.SetUnitRelations(AValue: TAtlasIdeUnitRelations);
begin
  FreeAndNil(FUnitRelations);
  FUnitRelations := AValue;
end;

procedure TAtlasAnalysisObjects.SetSymbolPath(AValue: TAtlasIdeSymbolPath);
begin
  FreeAndNil(FSymbolPath);
  FSymbolPath := AValue;
end;

procedure TAtlasAnalysisObjects.SetUnitSplit(AValue: TAtlasIdeUnitSplit);
begin
  FreeAndNil(FUnitSplit);
  FUnitSplit := AValue;
end;

procedure TAtlasAnalysisObjects.SetMetricsLens(AValue: TAtlasAnalysisMetricsLens);
begin
  FreeAndNil(FMetricsLens);
  FMetricsLens := AValue;
end;

procedure TAtlasAnalysisObjects.SetRoleUnit(AValue: TAtlasIdeRoleUnit);
begin
  FreeAndNil(FRoleUnit);
  FRoleUnit := AValue;
end;

procedure TAtlasAnalysisObjects.ShowCurrentUnit;
begin
  if FUnitRelations <> nil then
  begin
    FUnitRelations.ShowCurrent;
  end;
end;

end.
