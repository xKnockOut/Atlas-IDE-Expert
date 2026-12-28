/// <summary>Einstellungen des Trackers, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Tracker.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Tracker.</summary>
  TAtlasTrackerShellValues = record
    /// <summary>Knopf „Vorschlagen …“ bei den Arbeitskopien eines Tracker-Projekts (#1929, issues.suggestPaths).
    /// </summary>
    IssuesSuggestPaths: Boolean;
    /// <summary>Pull Request zum Commit in der Zeilenhistorie (#2588, issues.blame.pullRequests): Titel, Zustand,
    /// Begründung und Issues im Hover; aus = keine Abfrage bei GitHub. Nur mit IssuesBlameLinks.</summary>
    IssuesBlamePullRequests: Boolean;
    /// <summary>Bilder der Personen (#2455, issues.avatars) in Vorschau, Board, „Meine Issues“, Personensuche und
    /// Meldungen, ohne Bild ein Kreis mit Initialen; aus = nur Namen, kein Bild wird geladen.</summary>
    IssuesAvatars: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTrackerShellValues.</summary>
  TAtlasTrackerShellSettings = class(TAtlasModuleSettings<TAtlasTrackerShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTrackerShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasTrackerShellSettings }

class procedure TAtlasTrackerShellSettings.Exchange(
  var AValues: TAtlasTrackerShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesSuggestPaths', AValues.IssuesSuggestPaths);
  AIo.Flag('IssuesBlamePullRequests', AValues.IssuesBlamePullRequests);
  AIo.Flag('IssuesAvatars', AValues.IssuesAvatars);
end;

end.
