/// <summary>Marken im Editor (#3093): Code Lens „Test ausführen“ (#69, #585), „getestet von“ (#1778) und „n von m
/// Methoden getestet“ (#1783).</summary>
/// <remarks>
/// Die Modelle liefert das Feature Testing, solange der Testläufer läuft; die Shell legt je Modell eine Ansicht
/// (Hosting) an und reicht ihr die gezeichneten Elemente von Base (IAtlasEditorElements).</remarks>
unit Atlas.IDE.Tests.Shell.Lenses;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Host;

/// <summary>Ansichten für die drei Modelle AModels anlegen.</summary>
procedure ShowLenses(const AModels: TAtlasTestsLensModels);
/// <summary>Ansichten freigeben und die Modelle loslassen.</summary>
procedure HideLenses;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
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

procedure ShowLenses(const AModels: TAtlasTestsLensModels);
var
  mElements: IAtlasEditorElements;
begin
  mElements := EditorElements;
  GLens := TAtlasIdeTestsLens.Create(AModels.Tests, mElements, TAtlasDrawnElement.CodeLensTests);
  // „getestet von“ (#1778) und „n von m“ (#1783) aus derselben Antwort.
  GCoveredBy := TAtlasIdeTestsLens.Create(AModels.CoveredBy, mElements, TAtlasDrawnElement.CodeLensCoveredBy);
  GUntested := TAtlasIdeTestsLens.Create(AModels.Untested, mElements, TAtlasDrawnElement.CodeLensUntested);
end;

procedure HideLenses;
begin
  FreeAndNil(GUntested);
  FreeAndNil(GCoveredBy);
  FreeAndNil(GLens);
end;

end.
