/// <summary>Testfälle bearbeiten und anlegen: TestCase-Tabelle, Grenzfälle, Eigenschaftsfälle und „Test aus dem
/// Debug-Halt“.</summary>
/// <remarks>
/// Testfälle bearbeiten und anlegen, aus Atlas.IDE.Tests.Shell.Composition gelöst; die Composition startet und stoppt
/// sie mit dem Läufer:
/// - TestCase-Tabelle (#1879): Befehl „TestCase-Tabelle bearbeiten …“ und Marke „Tabelle“ der Testlinse;
/// - Grenzfälle als Testfälle (#2173): Befehl „Grenzfälle vorschlagen …“; sein Haken Remember steht vorn in
///   OnReported des Läufers und reicht jeden Lauf an den bisherigen Haken weiter;
/// - Test für eine überlebende Mutante vorschlagen (#2406): nutzt dasselbe Fenster und Anlegen wie die Grenzfälle;
/// - Ungetestete Methoden des Projekts (#1783), Test aus dem Debug-Halt (#1873) und Steckbrief eines Tests (#2627);
/// - Testunits zu Units der Projektgruppe: anlegen (#1821) und aus der Projektverwaltung ausführen (#1817).</remarks>
unit Atlas.IDE.Tests.Shell.Cases;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.CoveredByMarks;

/// <summary>Tabelle, Grenzfälle und ungetestete Methoden anlegen; nach dem Setzen der übrigen Haken von
/// OnReported rufen. AOutput lebt länger.</summary>
procedure StartCases(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  AOutput: TAtlasIdeTestsOutput; const AScopeOf: TAtlasCoveredByScopeFunc);
/// <summary>Freigeben; nimmt den Haken OnReported von ATests (nil erlaubt) zurück.</summary>
procedure StopCases(ATests: TAtlasIdeTests);
/// <summary>TestCase-Tabelle der Testmethode an ALine der Datei AFileName (Marke der Testlinse).</summary>
procedure OpenCaseTable(const AFileName: string; ALine: Integer);
/// <summary>Befehl „TestCase-Tabelle bearbeiten …“ sichtbar (ohne tests.run-Prüfung des Läufers).</summary>
function CaseTableWanted: Boolean;
/// <summary>Befehl „TestCase-Tabelle bearbeiten …“: Tabelle der Testmethode an der Schreibmarke öffnen.</summary>
procedure EditCaseTable;
/// <summary>Befehl „Grenzfälle vorschlagen …“ sichtbar.</summary>
function BoundaryCasesWanted: Boolean;
/// <summary>Befehl „Grenzfälle vorschlagen …“: Vorschlag für die Methode an der Schreibmarke öffnen.</summary>
procedure SuggestBoundaryCases;
/// <summary>Befehl „Ungetestete Methoden des Projekts“ (#1783).</summary>
procedure ListUntested;
/// <summary>Befehl „Was läuft durch diesen Test?“ (#2627): Steckbrief der Testmethode an der Schreibmarke.</summary>
function TestProfileCommand: TAtlasModuleCommand;
/// <summary>Befehl „Geänderter Code ohne Test“ (#2405): Abdeckung nur der geänderten Zeilen.</summary>
function PatchCommand: TAtlasModuleCommand;
/// <summary>Befehl „Test für überlebende Mutante vorschlagen …“ (#2406).</summary>
function MutantSuggestCommand: TAtlasModuleCommand;
/// <summary>Kennung, Sichtbarkeit und Aktion von „Test aus dem Debug-Halt anlegen …“ (#1873).</summary>
function TestFromDebugCommand: string;
/// <summary>Ist „Test aus dem Debug-Halt anlegen …“ sichtbar (Debugger hält an einer Stelle)?</summary>
function TestFromDebugVisible: Boolean;
/// <summary>„Test aus dem Debug-Halt anlegen …“ mit dem Scope AScope des Moduls ausführen.</summary>
procedure RunTestFromDebug(const AScope: IAtlasModuleScope);
/// <summary>Sind in der Projektverwaltung Units gewählt, zu denen „Tests dieser Unit ausführen“ passt (#1817)?
/// </summary>
function ProjectUnitsSelected: Boolean;
/// <summary>Tests der in der Projektverwaltung gewählten Units mit ATests ausführen (#1817).</summary>
procedure RunSelectedUnitTests(ATests: TAtlasIdeTests);
/// <summary>Assistent „DUnitX-Testunit zu Unit …“ (#1821).</summary>
procedure NewTestUnitFor;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Contributions,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.PatchCommand,
  Atlas.IDE.Tests.Testing.Internals.PatchTexts,
  Atlas.IDE.Tests.Shell.Coverage,
  Atlas.IDE.Tests.Testing.Internals.TestProfileCommand,
  Atlas.IDE.Tests.Testing.Internals.TestProfileTexts,
  Atlas.IDE.Tests.Testing.Internals.CaseTableCommand,
  Atlas.IDE.Tests.Testing.Internals.BoundaryCasesCommand,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestCommand,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts,
  Atlas.IDE.Tests.Testing.Internals.UntestedProject,
  Atlas.IDE.Tests.Testing.Internals.FromDebugStopCommand,
  Atlas.IDE.Tests.Testing.Internals.UnitCommands;

var
  GCaseTable: TAtlasIdeTestCaseTable;
  GBoundary: TAtlasIdeBoundaryCases;
  GUntested: TAtlasIdeUntestedProject;
  GProfile: TAtlasIdeTestProfile;
  GPatch: TAtlasIdePatchCoverage;
  GMutantSuggest: TAtlasIdeMutantSuggest;

procedure StartCases(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  AOutput: TAtlasIdeTestsOutput; const AScopeOf: TAtlasCoveredByScopeFunc);
begin
  GUntested := TAtlasIdeUntestedProject.Create(AOutput, AScopeOf);
  GProfile := TAtlasIdeTestProfile.Create(AOutput, AScopeOf);
  GPatch := TAtlasIdePatchCoverage.Create(AOutput, AScopeOf);
  GCaseTable := TAtlasIdeTestCaseTable.Create(AScope, ATests, ADebugger);
  GBoundary := TAtlasIdeBoundaryCases.Create(AScope, ATests, ATests.Report.OnReported);
  ATests.Report.OnReported := GBoundary.Remember;
  GMutantSuggest := TAtlasIdeMutantSuggest.Create(GBoundary);
end;

procedure StopCases(ATests: TAtlasIdeTests);
begin
  if ATests <> nil then
  begin
    ATests.Report.OnReported := nil;
  end;
  FreeAndNil(GMutantSuggest);
  FreeAndNil(GBoundary);
  FreeAndNil(GCaseTable);
  FreeAndNil(GPatch);
  FreeAndNil(GProfile);
  FreeAndNil(GUntested);
end;

procedure OpenCaseTable(const AFileName: string; ALine: Integer);
begin
  if GCaseTable <> nil then
  begin
    GCaseTable.OpenAt(AFileName, ALine);
  end;
end;

function CaseTableWanted: Boolean;
begin
  Result := TAtlasIdeTestCaseTable.Wanted and (GCaseTable <> nil);
end;

procedure EditCaseTable;
begin
  if GCaseTable <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GCaseTable.OpenAtCursor);
  end;
end;

function BoundaryCasesWanted: Boolean;
begin
  Result := TAtlasIdeBoundaryCases.Wanted and (GBoundary <> nil);
end;

procedure SuggestBoundaryCases;
begin
  if GBoundary <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GBoundary.OpenAtCursor);
  end;
end;


procedure ListUntested;
begin
  if GUntested <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GUntested.Run);
  end;
end;

procedure ShowTestProfile;
begin
  if GProfile <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GProfile.Run);
  end;
end;

function TestProfileWanted: Boolean;
begin
  Result := (GProfile <> nil) and TAtlasIdeTestProfile.Wanted(TAtlasSettings.Current);
end;

function TestProfileCommand: TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand('Atlas.ShowTestProfile',
    TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.CommandCaption), ShowTestProfile, TestProfileWanted);
  Result.Description := TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.CommandHint);
end;

procedure ShowPatchCoverage;
begin
  if GPatch <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GPatch.Run);
  end;
end;

function PatchWanted: Boolean;
begin
  Result := (GPatch <> nil) and TAtlasIdePatchCoverage.Wanted(TAtlasSettings.Current) and CoverageVisible;
end;

function PatchCommand: TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand('Atlas.ShowPatchCoverage',
    TAtlasPatchStrings.Text(TAtlasPatchTextId.CommandCaption), ShowPatchCoverage, PatchWanted);
  Result.Description := TAtlasPatchStrings.Text(TAtlasPatchTextId.CommandHint);
end;

procedure SuggestMutantTest;
begin
  if GMutantSuggest <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GMutantSuggest.Run);
  end;
end;

function MutantSuggestWanted: Boolean;
begin
  Result := (GMutantSuggest <> nil) and TAtlasIdeMutantSuggest.Wanted(TAtlasSettings.Current);
end;

function MutantSuggestCommand: TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand('Atlas.SuggestMutantTest',
    TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.CommandCaption), SuggestMutantTest,
    MutantSuggestWanted);
  Result.Description := TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.CommandHint);
end;

function TestFromDebugCommand: string;
begin
  Result := TAtlasIdeTestFromDebug.cCommand;
end;

function TestFromDebugVisible: Boolean;
begin
  Result := TAtlasIdeTestFromDebug.Visible;
end;

procedure RunTestFromDebug(const AScope: IAtlasModuleScope);
begin
  TAtlasIdeTestFromDebug.Run(AScope);
end;

function ProjectUnitsSelected: Boolean;
begin
  Result := TAtlasIdeTestUnitCommands.HasProjectUnits;
end;

procedure RunSelectedUnitTests(ATests: TAtlasIdeTests);
begin
  TAtlasIdeTestUnitCommands.RunProjectUnits(ATests);
end;

procedure NewTestUnitFor;
begin
  TAtlasIdeTestUnitCommands.NewTestUnitFor;
end;

end.
