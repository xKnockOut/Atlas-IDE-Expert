/// <summary>Einstellungen der Branch-Übersicht, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Branch-Übersicht.</summary>
  TAtlasBranchOverviewValues = record
    /// <summary>Zustand: Das Fenster „Atlas-Branches“ (#2586) wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.branchesWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    BranchesWindowPlaced: Boolean;
    /// <summary>Fenster „Atlas-Branches“ anbieten (#2586, vcs.branches.show): Stand je Branch, Umschalten und
    /// Aufräumen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    VcsBranchesShow: Boolean;
  end;

  /// <summary>Zugang zu TAtlasBranchOverviewValues.</summary>
  TAtlasBranchOverviewSettings = class(TAtlasModuleSettings<TAtlasBranchOverviewValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBranchOverviewValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasBranchOverviewSettings }

class procedure TAtlasBranchOverviewSettings.Exchange(
  var AValues: TAtlasBranchOverviewValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BranchesWindowPlaced', AValues.BranchesWindowPlaced);
  AIo.Flag('VcsBranchesShow', AValues.VcsBranchesShow);
end;

end.
