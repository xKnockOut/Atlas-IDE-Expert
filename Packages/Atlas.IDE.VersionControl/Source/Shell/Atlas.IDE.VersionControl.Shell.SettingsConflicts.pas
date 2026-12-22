/// <summary>Teil „Merge-Konflikte“ des Abschnitts Versionsverwaltung im Optionsdialog.</summary>
/// <remarks>
/// Unterpunkt „Merge-Konflikte“ (#1892, x-node vcs.conflicts): Anzeige im Editor (vcs.conflicts.enabled), Prüfung vor
/// dem Kompilieren (vcs.conflicts.blockBuild) und was nach dem letzten Konflikt einer Datei geschieht
/// (vcs.conflicts.markResolved). Alle Felder sind an ihren Schlüssel gebunden, die Seite lädt und speichert
/// sie.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsConflicts;

interface

uses
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  /// <summary>Gruppe „Merge-Konflikte“ der Einstellungsseite.</summary>
  TAtlasSettingsVcsConflictsPart = class(TAtlasVcsSettingsPart)
  private
    /// <summary>Auswahl zu vcs.conflicts.markResolved.</summary>
    FMarkResolved: TAtlasChoiceBox;
  public
    /// <inheritdoc/>
    procedure Build; override;
    /// <inheritdoc/>
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Auswahl „Als gelöst markieren“ (vcs.conflicts.markResolved).</summary>
    property MarkResolved: TAtlasChoiceBox read FMarkResolved;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Shell.Texts;

const
  /// <summary>Breite der Auswahl „Als gelöst markieren“ (Pixel bei 96 dpi).</summary>
  cChoiceWidth = 160;

{ TAtlasSettingsVcsConflictsPart }

procedure TAtlasSettingsVcsConflictsPart.Build;
begin
  AddTitle(TAtlasVcsShellTextId.SettingsVcsConflictsTitle);
  Host.AddSwitch('vcs.conflicts.enabled', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsConflictsEnabled));
  Host.AddSwitch('vcs.conflicts.blockBuild',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsConflictsBlockBuild));
  FMarkResolved := AddChoice('vcs.conflicts.markResolved', TAtlasVcsShellTextId.SettingsVcsConflictsMarkResolved,
    [TAtlasVcsShellTextId.SettingsVcsConflictsAsk, TAtlasVcsShellTextId.SettingsVcsConflictsNever,
    TAtlasVcsShellTextId.SettingsVcsConflictsAlways], TArray<string>.Create('ask', 'never', 'always'));
  FMarkResolved.Width := FMarkResolved.ScaleValue(cChoiceWidth);
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsConflictsHint));
end;

procedure TAtlasSettingsVcsConflictsPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FMarkResolved := nil;
  end;
end;

end.
