/// <summary>Marken im Editor: Code Lens „Test ausführen“, „getestet von“ und „n von m Methoden getestet“.</summary>
/// <remarks>
/// Marken im Editor (#3093): Code Lens „Test ausführen“ (#69, #585), „getestet von“ (#1778) und „n von m Methoden
/// getestet“ (#1783). Die Shell legt je Art den Ablauf (Root) und seine Ansicht (Hosting) an und reicht der Ansicht
/// die gezeichneten Elemente von Base (IAtlasEditorElements) und den Neuzeichner des Editors.</remarks>
unit Atlas.IDE.Tests.Shell.Lenses;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.LensMarks,
  Atlas.IDE.Tests.Testing.CoveredByMarks;

type
  /// <summary>Was die Marken aus der Composition brauchen: Queries, Compare und OnTable für die Test-Lens, ScopeOf
  /// und StaleKeys für „getestet von“.</summary>
  TAtlasTestsLensParts = record
    Queries: TAtlasTestStateQueries;
    Compare: TAtlasTestCompareHooks;
    OnTable: TAtlasTestsLensTableProc;
    ScopeOf: TAtlasCoveredByScopeFunc;
    StaleKeys: TAtlasTestStaleKeys;
  end;

/// <summary>Marken anlegen; ATests und ADebugger leben länger.</summary>
procedure StartLenses(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AParts: TAtlasTestsLensParts);
/// <summary>Abläufe und Ansichten der drei Marken freigeben.</summary>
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

procedure StartLenses(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AParts: TAtlasTestsLensParts);
var
  mElements: IAtlasEditorElements;
  mLens: IAtlasTestsLensModel;
  mCoveredBy: TAtlasTestsCoveredByMarks;
  mCoveredByModel, mUntested: IAtlasTestsLensModel;
begin
  mElements := EditorElements;
  mLens := TAtlasTestsLensMarks.Create(ATests, ADebugger, AParts.Queries, AParts.Compare, AParts.OnTable,
    Repainter());
  GLens := TAtlasIdeTestsLens.Create(mLens, mElements, TAtlasDrawnElement.CodeLensTests);
  // „getestet von“ (#1778) und „n von m“ (#1783) aus derselben Antwort.
  mCoveredBy := TAtlasTestsCoveredByMarks.Create(ATests, AParts.ScopeOf, AParts.StaleKeys, Repainter());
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
