/// <summary>Marken im Editor (#3093): Code Lens „Test ausführen“ (#69, #585), „getestet von“ (#1778) und „n von m
/// Methoden getestet“ (#1783).</summary>
/// <remarks>
/// Die Modelle liefert das Feature Testing, solange der Testläufer läuft; die Shell legt je Modell eine Ansicht
/// (Hosting) an und reicht ihr die gezeichneten Elemente von Base (IAtlasEditorElements). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Shell.Lenses;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Hosting.Lens;

type
  /// <summary>Ansichten der Marken; gehören den Diensten, die die Shell dem Feature beim Anmelden gibt.</summary>
  IAtlasTestsLensViews = interface
    ['{5E0C1F0B-6D0B-4E39-9C57-1B7A3D2F8E64}']
    /// <summary>Ansichten für die drei Modelle AModels anlegen; bisherige entfallen.</summary>
    procedure Show(const AModels: TAtlasTestsLensModels);
    /// <summary>Ansichten freigeben und die Modelle loslassen.</summary>
    procedure Hide;
  end;

  TAtlasTestsLensViews = class(TInterfacedObject, IAtlasTestsLensViews)
  private
    FLens: TAtlasIdeTestsLens;
    FCoveredBy: TAtlasIdeTestsLens;
    FUntested: TAtlasIdeTestsLens;
  public
    /// <summary>Gibt Ansichten frei, die noch stehen.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Show(const AModels: TAtlasTestsLensModels);
    /// <inheritdoc/>
    procedure Hide;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

/// <summary>Gezeichnete Elemente von Base; nil ohne.</summary>
function EditorElements: IAtlasEditorElements;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorElements, Result) then
  begin
    Result := nil;
  end;
end;

{ TAtlasTestsLensViews }

destructor TAtlasTestsLensViews.Destroy;
begin
  Hide;
  inherited Destroy;
end;

procedure TAtlasTestsLensViews.Show(const AModels: TAtlasTestsLensModels);
var
  mElements: IAtlasEditorElements;
begin
  Hide;
  mElements := EditorElements;
  FLens := TAtlasIdeTestsLens.Create(AModels.Tests, mElements, TAtlasDrawnElement.CodeLensTests);
  // „getestet von“ (#1778) und „n von m“ (#1783) aus derselben Antwort.
  FCoveredBy := TAtlasIdeTestsLens.Create(AModels.CoveredBy, mElements, TAtlasDrawnElement.CodeLensCoveredBy);
  FUntested := TAtlasIdeTestsLens.Create(AModels.Untested, mElements, TAtlasDrawnElement.CodeLensUntested);
end;

procedure TAtlasTestsLensViews.Hide;
begin
  FreeAndNil(FUntested);
  FreeAndNil(FCoveredBy);
  FreeAndNil(FLens);
end;

end.
