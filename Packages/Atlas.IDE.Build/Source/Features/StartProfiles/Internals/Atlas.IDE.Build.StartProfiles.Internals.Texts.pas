/// <summary>Oberflächentexte der Startprofile auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Build-Werkzeuge: Startprofile (#575), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.StartProfiles.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasStartProfilesTextId = (
    Status, StatusNone, StatusMissing, HintClick, HintNone, HintMissing, Team, Personal, ActiveMark, None,
    SaveCurrent, EditPersonal, EditTeam, Actions, NameTitle, NamePrompt, NoProject, Unknown, Applied, Restored,
    Saved, Parameters, WorkingDir, Host, Environment, NoOptions, InvalidName, TeamOff, BeforeMissing, AfterMissing,
    BeforeNotStarted, AfterNotStarted, StillWaiting, BeforeFailed, AfterFailed, OutcomeExit, OutcomeTimeout,
    OutcomeCancelled, OutcomeNotRun, TriggerBefore, TriggerAfter, EditDialog, EditSaved);

  TAtlasStartProfilesTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasStartProfilesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasStartProfilesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasStartProfilesTextId] of string = (
    ('Startprofil: %s',
     'Startprofil: –',
     'Startprofil: %s (fehlt)',
     'Klick: Startprofil wählen',
     'Es gelten die Startoptionen der IDE (Start › Parameter).',
     'Das Profil „%s“ gibt es nicht mehr; es gelten die zuletzt gesetzten Startoptionen.',
     'Team (.atlas)',
     'Persönlich',
     'aktiv',
     'Kein Startprofil (Startoptionen von vorher)',
     'Aktuelle Startoptionen als persönliches Profil speichern …',
     'Persönliche Startprofile bearbeiten',
     'Gemeinsame Startprofile in .atlas bearbeiten',
     'Startprofile',
     'Startprofil speichern',
     'Name des Profils:',
     'Atlas: Kein aktives Projekt für Startprofile.',
     'Atlas: Das Startprofil „%s“ gibt es für %s nicht.',
     'Atlas: Startprofil „%s“ gesetzt (%s).',
     'Atlas: Kein Startprofil; die Startoptionen von vorher gelten wieder.',
     'Atlas: Persönliches Startprofil „%s“ gespeichert.',
     'Parameter: %s',
     'Arbeitsordner: %s',
     'Host-Anwendung: %s',
     'Umgebungsvariablen: %s',
     'ohne Parameter',
     'Atlas: Der Name des Profils darf nicht leer sein.',
     'Atlas: Die Projektdatei .atlas ist ausgeschaltet (Tools › Optionen › Atlas › Projektdatei).',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (before) gibt es nicht; das Programm startet nicht.',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (after) gibt es nicht; das Programm startet ohne sie.',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (before) lässt sich nicht starten (%s); das Programm startet nicht.',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (after) lässt sich nicht starten (%s).',
     'Atlas: Startprofil „%s“: Der Start wartet noch auf die Aufgabe „%s“.',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (before) war nicht erfolgreich (%s); das Programm startet nicht.',
     'Atlas: Startprofil „%s“: Die Aufgabe „%s“ (after) war nicht erfolgreich (%s).',
     'Exit-Code %d',
     'Zeitlimit überschritten',
     'abgebrochen',
     'lief nicht: %s',
     'vor „%s“',
     'nach Ende von %s',
     'Startprofile bearbeiten …',
     'Atlas: Persönliche Startprofile gespeichert.'),
    ('Start profile: %s',
     'Start profile: –',
     'Start profile: %s (missing)',
     'Click: choose start profile',
     'The IDE''s run options apply (Run › Parameters).',
     'The profile “%s” no longer exists; the run options set last apply.',
     'Team (.atlas)',
     'Personal',
     'active',
     'No start profile (previous run options)',
     'Save current run options as personal profile …',
     'Edit personal start profiles',
     'Edit shared start profiles in .atlas',
     'Start profiles',
     'Save start profile',
     'Profile name:',
     'Atlas: No active project for start profiles.',
     'Atlas: There is no start profile “%s” for %s.',
     'Atlas: Start profile “%s” set (%s).',
     'Atlas: No start profile; the previous run options apply again.',
     'Atlas: Personal start profile “%s” saved.',
     'Parameters: %s',
     'Working directory: %s',
     'Host application: %s',
     'Environment variables: %s',
     'without parameters',
     'Atlas: The profile name must not be empty.',
     'Atlas: The project file .atlas is switched off (Tools › Options › Atlas › Project file).',
     'Atlas: Start profile “%s”: The task “%s” (before) does not exist; the program does not start.',
     'Atlas: Start profile “%s”: The task “%s” (after) does not exist; the program starts without it.',
     'Atlas: Start profile “%s”: The task “%s” (before) cannot be started (%s); the program does not start.',
     'Atlas: Start profile “%s”: The task “%s” (after) cannot be started (%s).',
     'Atlas: Start profile “%s”: The start is still waiting for the task “%s”.',
     'Atlas: Start profile “%s”: The task “%s” (before) was not successful (%s); the program does not start.',
     'Atlas: Start profile “%s”: The task “%s” (after) was not successful (%s).',
     'exit code %d',
     'time limit exceeded',
     'cancelled',
     'did not run: %s',
     'before “%s”',
     'after %s ended',
     'Edit start profiles …',
     'Atlas: Personal start profiles saved.'));

{ TAtlasStartProfilesTexts }

class function TAtlasStartProfilesTexts.Text(AId: TAtlasStartProfilesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasStartProfilesTexts.Fmt(AId: TAtlasStartProfilesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
