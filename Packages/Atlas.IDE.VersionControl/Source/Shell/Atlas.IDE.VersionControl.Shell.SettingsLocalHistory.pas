/// <summary>Teil „Lokaler Verlauf“ des Abschnitts Versionsverwaltung im Optionsdialog.</summary>
/// <remarks>
/// Gruppe „Lokaler Verlauf“ (#4005): Hauptschalter vcs.localHistory, Aufbewahrung in Tagen (vcs.localHistory.days),
/// Platz je Ordner (vcs.localHistory.maxMB) und ausgelassene Dateien (vcs.localHistory.exclude). Alle Felder sind an
/// ihren Schlüssel gebunden, die Seite lädt und speichert sie und sperrt die drei Felder bei ausgeschaltetem
/// Verlauf.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsLocalHistory;

interface

uses
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  /// <summary>Gruppe „Lokaler Verlauf“ der Einstellungsseite.</summary>
  TAtlasSettingsVcsLocalHistoryPart = class(TAtlasVcsSettingsPart)
  public
    /// <inheritdoc/>
    procedure Build; override;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Shell.Texts;

{ TAtlasSettingsVcsLocalHistoryPart }

procedure TAtlasSettingsVcsLocalHistoryPart.Build;
begin
  AddTitle(TAtlasVcsShellTextId.SettingsVcsLocalHistoryTitle);
  Host.AddSwitch('vcs.localHistory', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLocalHistory));
  Host.AddNumber('vcs.localHistory.days', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLocalHistoryDays));
  Host.AddNumber('vcs.localHistory.maxMB',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLocalHistoryMaxMB));
  Host.AddText('vcs.localHistory.exclude',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLocalHistoryExclude));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLocalHistoryHint));
end;

end.
