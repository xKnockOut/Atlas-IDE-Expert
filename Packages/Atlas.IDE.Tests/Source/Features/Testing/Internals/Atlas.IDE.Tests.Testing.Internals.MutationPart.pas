/// <summary>Testabdeckung und Mutationslauf: Befehle, Lebensdauer des Mutationslaufs und Marken der Rinne.</summary>
/// <remarks>
/// Testabdeckung (#275) und Mutationslauf (#1460):
/// - Befehle „Testabdeckung laden …“ und „Testabdeckung ausblenden“; sie liest nur einen Bericht, baut und startet
///   nichts und ist unabhängig von tests.run;
/// - Mutationslauf (tests.mutation): Testing.Internals.Session legt ihn mit dem Läufer an und gibt ihn vor ihm frei;
///   Befehle für Methode, Unit, geänderte Methoden und Abbruch;
/// - Marken der Testabdeckung, der Zweigabdeckung und des Mutationslaufs für die Rinne.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutationPart;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Contract.Service,
  Atlas.IDE.Tests.Testing.Internals.BranchMarks,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.Runner;

/// <summary>Neue Marken der Art AKind für die Rinne. Die Zweigmarken (#2617) fragen den Server mit dem Scope aus
/// AScopeOf (nil, solange das Modul nicht angemeldet ist).</summary>
function NewGutterMarks(AKind: TAtlasTestsMarkKind; const AScopeOf: TAtlasBranchScopeFunc): IAtlasTestsMarks;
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
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.RunHooks,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Contract,
  Atlas.IDE.Tests.Testing.Internals.MutationRun,
  Atlas.IDE.Tests.Testing.Internals.MutationMarks,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.ShadowProjectState,
  Atlas.IDE.Tests.Testing.Internals.ShadowProject;

var
  GMutation: TAtlasIdeMutationRun;

{ Testabdeckung (#275) }

function NewGutterMarks(AKind: TAtlasTestsMarkKind; const AScopeOf: TAtlasBranchScopeFunc): IAtlasTestsMarks;
var
  mBranches: IAtlasTestsBranchMarks;
begin
  case AKind of
    TAtlasTestsMarkKind.Coverage:
      Result := TAtlasTestsCoverageMarks.Create;
    TAtlasTestsMarkKind.Branches:
      begin
        // Die Klasse nennt nur das abgeleitete Interface: erst in dessen Variable.
        mBranches := TAtlasTestsBranchMarks.Create(AScopeOf);
        Result := mBranches;
      end;
  else
    Result := TAtlasTestsMutationMarks.Create;
  end;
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
