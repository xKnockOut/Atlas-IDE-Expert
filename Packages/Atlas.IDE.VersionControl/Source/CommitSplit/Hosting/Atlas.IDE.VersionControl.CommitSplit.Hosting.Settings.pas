/// <summary>Einstellungen zum Aufteilen von Commits, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Aufteilen von Commits.</summary>
  TAtlasCommitSplitValues = record
    /// <summary>Fenster „Atlas-Commits aufteilen“ (#2589, vcs.commitSplit, experimentell): nicht übertragene
    /// Änderungen auf mehrere Commits bzw. Änderungslisten verteilen. Persönlich (Registry).</summary>
    VcsCommitSplit: Boolean;
  end;

  /// <summary>Zugang zu TAtlasCommitSplitValues.</summary>
  TAtlasCommitSplitSettings = class(TAtlasModuleSettings<TAtlasCommitSplitValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasCommitSplitValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasCommitSplitSettings }

class procedure TAtlasCommitSplitSettings.Exchange(
  var AValues: TAtlasCommitSplitValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsCommitSplit', AValues.VcsCommitSplit);
end;

end.
