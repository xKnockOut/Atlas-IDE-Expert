/// <summary>Setzt das Feature Übersichtsleiste und Minimap zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt das Feature Übersichtsleiste und Minimap zusammen: Die Lesezeichen der Module (#1455) reicht die Shell
/// des Moduls als Methodenreferenz herein (sie fragt die Modul-Registry von Base); sie gehen an das Einsammeln der
/// Marken. Die Minimap bekommt ihre Rechnung aus Providers. Leiste und Minimap starten danach und stoppen in
/// umgekehrter Reihenfolge. Beide gibt es nur, solange sie eingeschaltet sind: ApplySettings legt sie an bzw. gibt sie
/// frei, auch ohne Install (minimaler abgesicherter Start, dann ohne Quellen). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Overview.Contract,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.Ruler,
  Atlas.IDE.Editor.Overview.Hosting.Minimap;

type
  TAtlasOverviewComposition = record
  private class var
    FMarks: TAtlasIdeOverviewMarks;
    FRuler: TAtlasIdeOverviewRuler;
    FMinimap: TAtlasIdeMinimap;
  private
    /// <summary>Übersichtsleiste nach den Einstellungen anlegen, anpassen oder freigeben.</summary>
    class procedure ApplyRuler; static;
    /// <summary>Minimap nach den Einstellungen anlegen, anpassen oder freigeben.</summary>
    class procedure ApplyMinimap; static;
    /// <summary>Späte Aufrufe der Minimap; sie wirken nur, solange eine läuft.</summary>
    class function MinimapHooks: TAtlasMinimapHooks; static;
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
  System.SysUtils,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Providers.MinimapPlan;

{ TAtlasOverviewComposition }

class procedure TAtlasOverviewComposition.Install(const AModuleBookmarks: TAtlasOverviewModuleBookmarks;
  const AProblems: IAtlasProblemStore; const ALineChanges: IAtlasLineChangesLookup);
begin
  Uninstall;
  FMarks := TAtlasIdeOverviewMarks.Create(AModuleBookmarks, AProblems, ALineChanges);
  ApplyRuler;
  ApplyMinimap;
end;

class procedure TAtlasOverviewComposition.Uninstall;
begin
  FreeAndNil(FMinimap);
  FreeAndNil(FRuler);
  FreeAndNil(FMarks);
end;

class procedure TAtlasOverviewComposition.ApplyRuler;
begin
  if not TAtlasIdeOverviewRuler.Active then
  begin
    FreeAndNil(FRuler);
  end
  else if FRuler = nil then
  begin
    FRuler := TAtlasIdeOverviewRuler.Create(FMarks);
  end
  else
  begin
    FRuler.Reset;
  end;
end;

class procedure TAtlasOverviewComposition.ApplyMinimap;
var
  mPlan: IAtlasMinimapPlan;
begin
  if not TAtlasIdeMinimap.Active then
  begin
    FreeAndNil(FMinimap);
  end
  else if FMinimap = nil then
  begin
    mPlan := TAtlasMinimapPlanProvider.Create;
    FMinimap := TAtlasIdeMinimap.Create(mPlan, FMarks, MinimapHooks);
  end
  else
  begin
    FMinimap.ApplySettings;
  end;
end;

class function TAtlasOverviewComposition.MinimapHooks: TAtlasMinimapHooks;
begin
  Result.Refresh :=
    procedure
    begin
      // Nach Uninstall nichts mehr anlegen.
      if FMinimap <> nil then
      begin
        ApplyMinimap;
      end;
    end;
  Result.HideIde :=
    procedure
    begin
      if FMinimap <> nil then
      begin
        FMinimap.HideIdeMinimap;
      end;
    end;
  Result.TurnOff :=
    procedure
    begin
      if FMinimap <> nil then
      begin
        FMinimap.TurnOff;
      end;
    end;
end;

class procedure TAtlasOverviewComposition.ApplySettings;
begin
  if FMarks = nil then
  begin
    FMarks := TAtlasIdeOverviewMarks.Create(nil, nil, nil);
  end;
  ApplyRuler;
  ApplyMinimap;
end;

class procedure TAtlasOverviewComposition.ThemeChanged;
begin
  if FRuler <> nil then
  begin
    FRuler.ApplyTheme;
  end;
  if FMinimap <> nil then
  begin
    FMinimap.ApplyTheme;
  end;
end;

end.
