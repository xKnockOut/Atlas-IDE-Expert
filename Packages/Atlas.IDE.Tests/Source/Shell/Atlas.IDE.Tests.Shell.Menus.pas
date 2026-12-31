/// <summary>Einträge des Moduls Tests im Atlas-Menü, im Kontextmenü des Editors, der Projektverwaltung und in Datei ›
/// Neu.</summary>
/// <remarks>
/// Einträge des Moduls Tests im Atlas-Menü (Untermenü „Tests“), im Kontextmenü des Editors (Testunits, normale Units,
/// Debug-Halt #1873), der Projektverwaltung (#1817, #1880) und in Datei › Neu › Weitere (#1821) für die Modulklasse
/// (Atlas.IDE.Tests.Adapters.Module, IAtlasMenuSource).</remarks>
unit Atlas.IDE.Tests.Shell.Menus;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Alle Menüeinträge des Moduls.</summary>
function TestsMenuEntries: TArray<TAtlasMenuEntry>;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.FromDebugStopCommand,
  Atlas.IDE.Tests.Shell.Texts;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im Untermenü „Tests“ des Atlas-Menüs („-“ = Trennlinie).</summary>
function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.TestsEditorMenuGroup);
end;

/// <summary>Ist die Datei eine DUnitX-Testunit?</summary>
function InTestUnit(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.TestUnit;
end;

/// <summary>Läuft eine Debug-Sitzung?</summary>
function WhileDebugging(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.Debugging;
end;

/// <summary>Eintrag im Untermenü „Tests“ von Atlas im Kontextmenü des Editors; nur in einer Testunit.</summary>
function ContextEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.EditorContext);
  Result.Section := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.TestsEditorMenuGroup);
  Result.Group := 'tests';
  Result.When := InTestUnit;
end;

/// <summary>Eintrag im Untermenü „Tests“ des Kontextmenüs, nur beim Debuggen (#1873).</summary>
function DebugContextEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := ContextEntry(ACommandId);
  Result.When := WhileDebugging;
end;

/// <summary>Ist die Datei eine Unit (.pas), aber keine Testunit?</summary>
function InCodeUnit(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := not AContext.TestUnit and SameText(ExtractFileExt(AContext.FileName), '.pas');
end;

/// <summary>Wie ContextEntry, aber nur außerhalb von Testunits.</summary>
function CodeContextEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := ContextEntry(ACommandId);
  Result.When := InCodeUnit;
end;

function TestsMenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [
    // Fenster „Atlas-Tests“ (#1776) unter Ansicht › Atlas und im Atlas-Menü.
    MenuEntry('Atlas.TestExplorer', TAtlasMenuPlace.ViewMenu),
    // Untermenü Tests im Atlas-Menü: Fenster; ausführen; Auswertungen; Mutationen; vergleichen; aufräumen.
    AtlasEntry('Atlas.TestExplorer'),
    AtlasEntry('-'),
    AtlasEntry('Atlas.RunAffectedTests'),
    AtlasEntry('Atlas.RunStaleTests'),
    AtlasEntry('-'),
    AtlasEntry('Atlas.ShowSlowestTests'),
    AtlasEntry('Atlas.ShowFlakyTests'),
    AtlasEntry('Atlas.LoadTestCoverage'),
    AtlasEntry('Atlas.ClearTestCoverage'),
    AtlasEntry('Atlas.ListUntestedMethods'),
    AtlasEntry('-'),
    AtlasEntry('Atlas.MutateUnit'),
    AtlasEntry('Atlas.MutateChanged'),
    AtlasEntry('Atlas.CancelMutation'),
    AtlasEntry('-'),
    AtlasEntry('Atlas.CompareTestValues'),
    AtlasEntry('-'),
    AtlasEntry('Atlas.CleanApprovalFiles'),
    // Test am Cursor (#585) im Untermenü „Atlas“ des Editors.
    ContextEntry('Atlas.RunTest'),
    ContextEntry('Atlas.DebugTest'),
    ContextEntry('Atlas.RepeatTest'),
    ContextEntry('Atlas.ShuffleTests'),
    ContextEntry('Atlas.ShuffleTestsAgain'),
    ContextEntry('Atlas.MeasureBenchmark'),
    ContextEntry('Atlas.TraceTests'),
    ContextEntry('Atlas.CancelTestSeries'),
    // Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400).
    ContextEntry('Atlas.FindTestCulprit'),
    // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen.
    ContextEntry('Atlas.FindBreakingCommit'),
    ContextEntry('Atlas.FindBreakingChange'),
    DebugContextEntry(TAtlasIdeTestFromDebug.cCommand),
    ContextEntry('Atlas.CompareTestValues'),
    ContextEntry('Atlas.EditTestCases'),
    // Grenzfälle (#2173) an Routinen normaler Units.
    CodeContextEntry('Atlas.SuggestBoundaryCases'),
    // Mutationslauf (#1460) an Methoden normaler Units.
    CodeContextEntry('Atlas.MutateMethod'),
    CodeContextEntry('Atlas.SuggestMutantTest'),
    CodeContextEntry('Atlas.MutateUnit'),
    CodeContextEntry('Atlas.CancelMutation'),
    MenuEntry('-', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.ProjectRunUnitTests', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.LeakSetup', TAtlasMenuPlace.ProjectContext),
    MenuEntry('Atlas.NewTestUnitFor', TAtlasMenuPlace.Gallery)];
end;

end.
