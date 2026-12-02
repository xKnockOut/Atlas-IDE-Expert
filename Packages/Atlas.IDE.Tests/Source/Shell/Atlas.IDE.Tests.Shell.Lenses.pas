unit Atlas.IDE.Tests.Shell.Lenses;

// Marken im Editor (#3093): Code Lens „Test ausführen“ (#69, #585), „getestet von“ (#1778) und „n von m Methoden
// getestet“ (#1783). Die Shell legt je Art den Ablauf (Root) und seine Ansicht (Hosting) an und reicht der Ansicht
// die gezeichneten Elemente von Base (IAtlasEditorElements) und den Neuzeichner des Editors.

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Flaky,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.LensMarks,
  Atlas.IDE.Tests.Testing.CoveredByMarks;

/// <summary>Marken anlegen: ATests und ADebugger leben länger; AQueries, ACompare und AOnTable für die Test-Lens,
/// AScopeOf und AStaleKeys für „getestet von“.</summary>
procedure StartLenses(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AQueries: TAtlasTestStateQueries;
  const ACompare: TAtlasTestCompareHooks; const AOnTable: TAtlasTestsLensTableProc;
  const AScopeOf: TAtlasCoveredByScopeFunc; const AStaleKeys: TAtlasTestStaleKeys);
procedure StopLenses;

implementation

uses
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Hosting.Lens;

var
  GLens: TAtlasIdeTestsLens;
  GCoveredBy: TAtlasIdeTestsLens;
  GUntested: TAtlasIdeTestsLens;

/// <summary>Gezeichnete Elemente von Base; nil ohne.</summary>
function EditorElements: IAtlasEditorElements;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorElements, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Den oberen Editor neu zeichnen lassen.</summary>
function Repainter: TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeEditorRefresh.RepaintTop;
    end;
end;

procedure StartLenses(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AQueries: TAtlasTestStateQueries;
  const ACompare: TAtlasTestCompareHooks; const AOnTable: TAtlasTestsLensTableProc;
  const AScopeOf: TAtlasCoveredByScopeFunc; const AStaleKeys: TAtlasTestStaleKeys);
var
  mElements: IAtlasEditorElements;
  mLens: IAtlasTestsLensModel;
  mCoveredBy: TAtlasTestsCoveredByMarks;
  mCoveredByModel, mUntested: IAtlasTestsLensModel;
begin
  mElements := EditorElements;
  mLens := TAtlasTestsLensMarks.Create(ATests, ADebugger, AQueries, ACompare, AOnTable, Repainter);
  GLens := TAtlasIdeTestsLens.Create(mLens, mElements, TAtlasDrawnElement.CodeLensTests);
  // „getestet von“ (#1778) und „n von m“ (#1783) aus derselben Antwort.
  mCoveredBy := TAtlasTestsCoveredByMarks.Create(ATests, AScopeOf, AStaleKeys, Repainter);
  mCoveredByModel := mCoveredBy;
  mUntested := mCoveredBy.UntestedModel;
  GCoveredBy := TAtlasIdeTestsLens.Create(mCoveredByModel, mElements, TAtlasDrawnElement.CodeLensCoveredBy);
  GUntested := TAtlasIdeTestsLens.Create(mUntested, mElements, TAtlasDrawnElement.CodeLensUntested);
end;

procedure StopLenses;
begin
  FreeAndNil(GUntested);
  FreeAndNil(GCoveredBy);
  FreeAndNil(GLens);
end;

end.
