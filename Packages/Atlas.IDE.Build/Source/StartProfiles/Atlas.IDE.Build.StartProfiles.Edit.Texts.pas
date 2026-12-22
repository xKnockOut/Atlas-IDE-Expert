/// <summary>Oberflächentexte des Dialogs „Startprofile bearbeiten“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Dialogs „Startprofile bearbeiten“ (#2300), auf Deutsch und Englisch (#1455). Die Sprache
/// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. ForDialog legt alle Texte des Dialogs in einen
/// Record, weil Hosting nur Contract kennt (Atlas.IDE.Build.StartProfiles.Edit.Contract).</remarks>
unit Atlas.IDE.Build.StartProfiles.Edit.Texts;

interface

uses
  Atlas.IDE.Build.StartProfiles.Edit.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasStartEditTextId = (
    Title, Header, ColumnName, ColumnSource, ColumnBefore, ColumnAfter, SourceTeam, SourcePersonal, Empty,
    ButtonNew, ButtonCopy, ButtonDelete, ButtonOpenTeam, OpenTeamBlocked, LabelName, LabelParameters,
    LabelWorkingDir, LabelHost, LabelEnvironment, LabelBefore, LabelAfter, LabelLogFiles, HintLogFiles, NoTask,
    MissingEntry, NoteTeam,
    NoteBeforeMissing, NoteAfterMissing, ProblemEmptyName, ProblemDuplicateName, ProblemBadEnvironment, Keys, Save,
    Cancel, NewName, CopyFormat);

  TAtlasStartEditTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasStartEditTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasStartEditTextId; const AArgs: array of const): string; static;
    /// <summary>Alle Texte des Dialogs in der Sprache von Base.</summary>
    class function ForDialog: TAtlasStartEditDialogTexts; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasStartEditTextId] of string = (
    ('Atlas-Startprofile bearbeiten',
     '%s · Profile aus der .atlas (Team) und persönliche',
     'Name',
     'Quelle',
     'Vor dem Start',
     'Nach dem Ende',
     'Team',
     'Persönlich',
     '—',
     'Neu',
     'Kopieren',
     'Löschen',
     'Team-Datei öffnen …',
     'Erst speichern oder verwerfen, dann die Datei öffnen.',
     'Name',
     'Parameter',
     'Arbeitsordner',
     'Host-Anwendung',
     'Umgebung',
     'Vor dem Start',
     'Nach dem Ende',
     'Logdateien',
     'Pfade mit „;“ getrennt, etwa $(OUTPUTDIR)log\app.log. Das Ereignisprotokoll liest sie beim Debuggen mit.',
     '(keine)',
     '%s (nicht gefunden)',
     'Dieses Profil steht in der .atlas des Projekts und lässt sich hier nur lesen. Zum Ändern die Datei öffnen.',
     'Die Aufgabe „%s“ gibt es im Projekt nicht. Der Start fällt dann aus, bis eine andere Aufgabe gewählt ist.',
     'Die Aufgabe „%s“ gibt es im Projekt nicht. Das Programm startet trotzdem, ohne sie.',
     'Der Name des Profils darf nicht leer sein.',
     'Ein Profil „%s“ gibt es schon.',
     'Umgebung: Jeder Eintrag braucht die Form NAME=Wert, getrennt mit „;“.',
     'F2 Name ändern · Entf Löschen · Enter Speichern · Esc Abbrechen',
     'Speichern',
     'Abbrechen',
     'Neues Profil',
     '%s (Kopie)'),
    ('Atlas-Edit start profiles',
     '%s · Profiles from the .atlas (team) and personal',
     'Name',
     'Source',
     'Before start',
     'After end',
     'Team',
     'Personal',
     '—',
     'New',
     'Copy',
     'Delete',
     'Open team file …',
     'Save or discard first, then open the file.',
     'Name',
     'Parameters',
     'Working directory',
     'Host application',
     'Environment',
     'Before start',
     'After end',
     'Log files',
     'Paths separated by “;”, e.g. $(OUTPUTDIR)log\app.log. The event log reads them while debugging.',
     '(none)',
     '%s (not found)',
     'This profile is in the project''s .atlas and is read-only here. Open the file to change it.',
     'The task “%s” does not exist in the project. The start is then skipped until another task is chosen.',
     'The task “%s” does not exist in the project. The program starts anyway, without it.',
     'The profile name must not be empty.',
     'A profile “%s” already exists.',
     'Environment: each entry needs the form NAME=value, separated by “;”.',
     'F2 Rename · Del Delete · Enter Save · Esc Cancel',
     'Save',
     'Cancel',
     'New profile',
     '%s (copy)'));

{ TAtlasStartEditTexts }

class function TAtlasStartEditTexts.Text(AId: TAtlasStartEditTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasStartEditTexts.Fmt(AId: TAtlasStartEditTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasStartEditTexts.ForDialog: TAtlasStartEditDialogTexts;
begin
  Result := Default(TAtlasStartEditDialogTexts);
  Result.Title := Text(TAtlasStartEditTextId.Title);
  Result.Header := Text(TAtlasStartEditTextId.Header);
  Result.ColumnName := Text(TAtlasStartEditTextId.ColumnName);
  Result.ColumnSource := Text(TAtlasStartEditTextId.ColumnSource);
  Result.ColumnBefore := Text(TAtlasStartEditTextId.ColumnBefore);
  Result.ColumnAfter := Text(TAtlasStartEditTextId.ColumnAfter);
  Result.SourceTeam := Text(TAtlasStartEditTextId.SourceTeam);
  Result.SourcePersonal := Text(TAtlasStartEditTextId.SourcePersonal);
  Result.Empty := Text(TAtlasStartEditTextId.Empty);
  Result.ButtonNew := Text(TAtlasStartEditTextId.ButtonNew);
  Result.ButtonCopy := Text(TAtlasStartEditTextId.ButtonCopy);
  Result.ButtonDelete := Text(TAtlasStartEditTextId.ButtonDelete);
  Result.ButtonOpenTeam := Text(TAtlasStartEditTextId.ButtonOpenTeam);
  Result.OpenTeamBlocked := Text(TAtlasStartEditTextId.OpenTeamBlocked);
  Result.LabelName := Text(TAtlasStartEditTextId.LabelName);
  Result.LabelParameters := Text(TAtlasStartEditTextId.LabelParameters);
  Result.LabelWorkingDir := Text(TAtlasStartEditTextId.LabelWorkingDir);
  Result.LabelHost := Text(TAtlasStartEditTextId.LabelHost);
  Result.LabelEnvironment := Text(TAtlasStartEditTextId.LabelEnvironment);
  Result.LabelBefore := Text(TAtlasStartEditTextId.LabelBefore);
  Result.LabelAfter := Text(TAtlasStartEditTextId.LabelAfter);
  Result.LabelLogFiles := Text(TAtlasStartEditTextId.LabelLogFiles);
  Result.HintLogFiles := Text(TAtlasStartEditTextId.HintLogFiles);
  Result.NoTask := Text(TAtlasStartEditTextId.NoTask);
  Result.MissingEntry := Text(TAtlasStartEditTextId.MissingEntry);
  Result.NoteTeam := Text(TAtlasStartEditTextId.NoteTeam);
  Result.NoteBeforeMissing := Text(TAtlasStartEditTextId.NoteBeforeMissing);
  Result.NoteAfterMissing := Text(TAtlasStartEditTextId.NoteAfterMissing);
  Result.ProblemEmptyName := Text(TAtlasStartEditTextId.ProblemEmptyName);
  Result.ProblemDuplicateName := Text(TAtlasStartEditTextId.ProblemDuplicateName);
  Result.ProblemBadEnvironment := Text(TAtlasStartEditTextId.ProblemBadEnvironment);
  Result.Keys := Text(TAtlasStartEditTextId.Keys);
  Result.Save := Text(TAtlasStartEditTextId.Save);
  Result.Cancel := Text(TAtlasStartEditTextId.Cancel);
end;

end.
