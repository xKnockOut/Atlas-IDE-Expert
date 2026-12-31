/// <summary>Setzt das Feature Übersichtsleiste und Minimap zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt das Feature Übersichtsleiste und Minimap zusammen: Die Lesezeichen der Module (#1455) reicht die Shell
/// des Moduls als Methodenreferenz herein (sie fragt die Modul-Registry von Base); sie gehen an das Einsammeln der
/// Marken. Die Minimap bekommt ihre Rechnung aus Providers. Leiste und Minimap starten danach und stoppen in
/// umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Editor.Overview.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Overview.Contract;

type
  TAtlasOverviewComposition = record
  public
    /// <summary>Quellen der Modul-Lesezeichen, Befunde und Änderungen setzen, dann Übersichtsleiste (#519) und
    /// Minimap (#873) anlegen.</summary>
    class procedure Install(const AModuleBookmarks: TAtlasOverviewModuleBookmarks; const AProblems: IAtlasProblemStore;
      const ALineChanges: IAtlasLineChangesLookup); static;
    /// <summary>Meldet Minimap, Übersichtsleiste und das Einsammeln der Marken ab.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.overviewRuler*, editor.minimap* neu lesen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Übersichtsleiste und Minimap neu einfärben.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.Ruler,
  Atlas.IDE.Editor.Overview.Hosting.Minimap,
  Atlas.IDE.Editor.Overview.Providers.MinimapPlan;

{ TAtlasOverviewComposition }

class procedure TAtlasOverviewComposition.Install(const AModuleBookmarks: TAtlasOverviewModuleBookmarks;
  const AProblems: IAtlasProblemStore; const ALineChanges: IAtlasLineChangesLookup);
var
  mPlan: IAtlasMinimapPlan;
begin
  mPlan := TAtlasMinimapPlanProvider.Create;
  TAtlasIdeOverviewMarks.Install(AModuleBookmarks, AProblems, ALineChanges);
  TAtlasIdeOverviewRuler.Install;
  TAtlasIdeMinimap.Install(mPlan);
end;

class procedure TAtlasOverviewComposition.Uninstall;
begin
  TAtlasIdeMinimap.Uninstall;
  TAtlasIdeOverviewRuler.Uninstall;
  TAtlasIdeOverviewMarks.Uninstall;
end;

class procedure TAtlasOverviewComposition.ApplySettings;
var
  mPlan: IAtlasMinimapPlan;
begin
  mPlan := TAtlasMinimapPlanProvider.Create;
  TAtlasIdeOverviewRuler.ApplySettings;
  TAtlasIdeMinimap.ApplySettings(mPlan);
end;

class procedure TAtlasOverviewComposition.ThemeChanged;
begin
  TAtlasIdeOverviewRuler.ThemeChanged;
  TAtlasIdeMinimap.ThemeChanged;
end;

end.
