/// <summary>Einstellungen zu Merge-Konflikten (vcs.conflicts.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Merge-Konflikte.</summary>
  TAtlasConflictsValues = record
    /// <summary>Merge-Konflikte im Editor (#1892, vcs.conflicts.enabled): Farben je Fassung, Knöpfe über den
    /// Blöcken, Zahl der Konflikte in der Statusleiste, Formulare mit Konflikt als Text. Persönlich (Registry).
    /// </summary>
    VcsConflictsEnabled: Boolean;
    /// <summary>Build anhalten, solange im Projekt Merge-Konflikte stehen (#1892, vcs.conflicts.blockBuild); nur mit
    /// VcsConflictsEnabled. Persönlich (Registry).</summary>
    VcsConflictsBlockBuild: Boolean;
    /// <summary>Nach dem letzten Konflikt einer Datei (#1892, vcs.conflicts.markResolved): "ask" fragt, ob sie als
    /// gelöst markiert werden soll, "never" tut nichts, "always" markiert ohne Frage. Persönlich (Registry).
    /// </summary>
    VcsConflictsMarkResolved: string;
  end;

  /// <summary>Zugang zu TAtlasConflictsValues.</summary>
  TAtlasConflictsSettings = class(TAtlasModuleSettings<TAtlasConflictsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasConflictsValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasConflictsValues); override;
  end;

implementation

{ TAtlasConflictsSettings }

class procedure TAtlasConflictsSettings.Exchange(var AValues: TAtlasConflictsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsConflictsEnabled', AValues.VcsConflictsEnabled);
  AIo.Flag('VcsConflictsBlockBuild', AValues.VcsConflictsBlockBuild);
  AIo.Text('VcsConflictsMarkResolved', AValues.VcsConflictsMarkResolved);
end;

class procedure TAtlasConflictsSettings.Normalize(var AValues: TAtlasConflictsValues);
begin
  AValues.VcsConflictsMarkResolved := Choice(AValues.VcsConflictsMarkResolved, ['ask', 'never', 'always']);
end;

end.
