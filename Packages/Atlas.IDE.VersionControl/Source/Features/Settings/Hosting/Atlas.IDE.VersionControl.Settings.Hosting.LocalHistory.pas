/// <summary>Teil „Lokaler Verlauf“ des Abschnitts Versionsverwaltung im Optionsdialog.</summary>
/// <remarks>
/// Gruppe „Lokaler Verlauf“ (#4005): Hauptschalter vcs.localHistory, Aufbewahrung in Tagen (vcs.localHistory.days),
/// Platz je Ordner (vcs.localHistory.maxMB) und ausgelassene Dateien (vcs.localHistory.exclude). Alle Felder sind an
/// ihren Schlüssel gebunden, die Seite lädt und speichert sie und sperrt die drei Felder bei ausgeschaltetem
/// Verlauf.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.LocalHistory;

interface

uses
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Gruppe „Lokaler Verlauf“ der Einstellungsseite.</summary>
  TAtlasSettingsVcsLocalHistoryPart = class(TAtlasVcsSettingsPart)
  public
    /// <inheritdoc/>
    procedure Build; override;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Settings.Hosting.Texts;

{ TAtlasSettingsVcsLocalHistoryPart }

procedure TAtlasSettingsVcsLocalHistoryPart.Build;
begin
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsLocalHistoryTitle);
  Host.AddSwitch('vcs.localHistory', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsLocalHistory));
  Host.AddNumber('vcs.localHistory.days',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsLocalHistoryDays));
  Host.AddNumber('vcs.localHistory.maxMB',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsLocalHistoryMaxMB));
  Host.AddText('vcs.localHistory.exclude',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsLocalHistoryExclude));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsLocalHistoryHint));
end;

end.
