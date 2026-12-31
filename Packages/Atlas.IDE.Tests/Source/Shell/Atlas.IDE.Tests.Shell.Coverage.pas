/// <summary>Testabdeckung und Mutationslauf: Feature-Teil „TestCoverage“, Befehle und Lebensdauer des
/// Mutationslaufs.</summary>
/// <remarks>
/// Testabdeckung (#275) und Mutationslauf (#1460), aus Atlas.IDE.Tests.Shell.Composition gelöst:
/// - Teil „TestCoverage“ der Feature-Tabelle (liest nur einen Bericht, baut und startet nichts; unabhängig von
///   tests.run) mit den Befehlen „Testabdeckung laden …“ und „Testabdeckung ausblenden“;
/// - Mutationslauf (tests.mutation): Die Composition legt ihn mit dem Läufer an und gibt ihn vor ihm frei; Befehle
///   für Methode, Unit, geänderte Methoden und Abbruch;
/// - Balken der Testabdeckung und Ergebnisse des Mutationslaufs in der Rinne.</remarks>
unit Atlas.IDE.Tests.Shell.Coverage;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.BranchMarks,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.Runner;

/// <summary>Teil „TestCoverage“ der Feature-Tabelle: nur im normalen Start und mit tests.coverage.</summary>
function CoveragePart: IAtlasFeaturePart;
/// <summary>Balken der Testabdeckung, Zweigmarken (#2617) und Ergebnisse des Mutationslaufs in der Rinne von AScope;
/// AScopeOf liefert den Scope des Moduls für die Anfragen der Zweigmarken (nil, solange es nicht angemeldet ist).
/// </summary>
procedure ProvideGutterMarks(const AScope: IAtlasModuleScope; const AScopeOf: TAtlasBranchScopeFunc);
/// <summary>„Testabdeckung laden …“ sichtbar: tests.coverage und Teil gestartet.</summary>
function CoverageVisible: Boolean;
/// <summary>„Testabdeckung ausblenden“ sichtbar: zusätzlich ein geladener Bericht.</summary>
function CoverageClearVisible: Boolean;
/// <summary>Befehl „Testabdeckung laden …“: Bericht wählen und als Marken in der Rinne zeigen.</summary>
procedure LoadCoverage;
/// <summary>Befehl „Testabdeckung ausblenden“: Marken der Testabdeckung entfernen.</summary>
procedure ClearCoverage;
/// <summary>Mutationslauf anlegen: Projektwahl und Ausgabe von ATests und AOutput (leben länger), eigener
/// Prozessläufer aus ANewRunner, Build des Schattenprojekts über die Build-Pipeline.</summary>
procedure StartMutation(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  const ANewRunner: TAtlasTestsRunnerFactory);
/// <summary>Mutationslauf freigeben; schließt sein Schattenprojekt.</summary>
procedure StopMutation;
/// <summary>Läuft gerade ein Mutationslauf?</summary>
function MutationBusy: Boolean;
/// <summary>Befehle zum Starten sichtbar: tests.mutation, tests.run und kein Lauf.</summary>
function MutationIdle: Boolean;
/// <summary>„Mutationslauf abbrechen“ sichtbar: tests.mutation, tests.run und ein Lauf.</summary>
function MutationRunning: Boolean;
/// <summary>Mutationslauf für die Methode an der Schreibmarke starten.</summary>
procedure MutateMethod;
/// <summary>Mutationslauf für die ganze Unit starten.</summary>
procedure MutateUnit;
/// <summary>Mutationslauf nur für Routinen ohne gültiges Ergebnis (neu oder geändert) starten.</summary>
procedure MutateChanged;
/// <summary>Laufenden Mutationslauf abbrechen.</summary>
procedure CancelMutation;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Shell.Hooks,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Contract,
  Atlas.IDE.Tests.Testing.Internals.MutationRun,
  Atlas.IDE.Tests.Testing.Internals.MutationMarks,
  Atlas.IDE.Tests.Shell.GutterMarks,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.ShadowProjectState,
  Atlas.IDE.Tests.Testing.Internals.ShadowProject;

var
  GMutation: TAtlasIdeMutationRun;

{ Testabdeckung (#275) }

function CoveragePart: IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('TestCoverage',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.TestCoverage;
    end, TAtlasTestsCoverageMarks.Started, TAtlasTestsCoverageMarks.Start, TAtlasTestsCoverageMarks.Stop);
end;

procedure ProvideGutterMarks(const AScope: IAtlasModuleScope; const AScopeOf: TAtlasBranchScopeFunc);
var
  mCoverage, mBranches, mMutation: IAtlasTestsMarks;
  mBranchMarks: IAtlasTestsBranchMarks;
begin
  // Erst in Variablen: ein Objekt direkt am const-Parameter würde nie freigegeben.
  mCoverage := TAtlasTestsCoverageMarks.Create;
  mBranchMarks := TAtlasTestsBranchMarks.Create(AScopeOf);
  mBranches := mBranchMarks;
  mMutation := TAtlasTestsMutationMarks.Create;
  TAtlasTestsGutterLayer.ProvideIn(AScope, mCoverage, TAtlasDrawnElement.TestCoverage, TAtlasTestsMarkShape.Bar);
  // Die Zweigmarke teilt das Element der Testabdeckung: Ausblenden am Element gilt für beide.
  TAtlasTestsGutterLayer.ProvideIn(AScope, mBranches, TAtlasDrawnElement.TestCoverage, TAtlasTestsMarkShape.Branch);
  TAtlasTestsGutterLayer.ProvideIn(AScope, mMutation, TAtlasDrawnElement.MutationResults, TAtlasTestsMarkShape.Dot);
end;

function CoverageVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestCoverage and TAtlasTestsCoverageMarks.Started;
end;

function CoverageClearVisible: Boolean;
begin
  Result := CoverageVisible and TAtlasTestsCoverageMarks.Loaded;
end;

procedure LoadCoverage;
begin
  TAtlasTestsCoverageMarks.Choose;
end;

procedure ClearCoverage;
begin
  TAtlasTestsCoverageMarks.Clear;
end;

{ Mutationslauf (#1460) }

/// <summary>Schattenprojekt des Mutationslaufs in der IDE.</summary>
function NewMutationShadow(const ASetup: TAtlasIdeMutationShadowSetup): IAtlasMutationShadowProject;
begin
  Result := TAtlasIdeMutationShadowProject.Create(ASetup);
end;

procedure StartMutation(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  const ANewRunner: TAtlasTestsRunnerFactory);
begin
  GMutation := TAtlasIdeMutationRun.Create(AScope, ATests, AOutput, ANewRunner, BuildForMutation, NewMutationShadow);
end;

procedure StopMutation;
begin
  FreeAndNil(GMutation);
end;

function MutationBusy: Boolean;
begin
  Result := (GMutation <> nil) and GMutation.Running;
end;

/// <summary>Mutationslauf gewünscht: tests.mutation, tests.run und ein Lauf angelegt (mit dem Läufer).</summary>
function MutationVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasTestingSettings.Current.TestsMutation and (GMutation <> nil);
end;

function MutationIdle: Boolean;
begin
  Result := MutationVisible and not GMutation.Running;
end;

function MutationRunning: Boolean;
begin
  Result := MutationVisible and GMutation.Running;
end;

procedure MutateMethod;
begin
  if GMutation <> nil then
  begin
    GMutation.Start(TAtlasMutationScope.Routine);
  end;
end;

procedure MutateUnit;
begin
  if GMutation <> nil then
  begin
    GMutation.Start(TAtlasMutationScope.WholeUnit);
  end;
end;

procedure MutateChanged;
begin
  if GMutation <> nil then
  begin
    GMutation.Start(TAtlasMutationScope.Changed);
  end;
end;

procedure CancelMutation;
begin
  if GMutation <> nil then
  begin
    GMutation.Cancel;
  end;
end;

end.
