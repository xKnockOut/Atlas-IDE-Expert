unit Atlas.IDE.Build.VersionInfo.Hosting.Texts;

// Oberflächentexte des Fensters „Versionsinfo“ (#790) und seiner Einstellungen auf Deutsch und Englisch. Die Sprache
// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasVersionInfoTextId = (
    Command, Title, ColumnEntry, ColumnBase, SetForAll, RemoveDeviation, Close, Summary, Hint, HoverCell,
    HoverInherited, HoverOwn, HoverNotSet, HoverDiffers, ProblemNumber, ProblemFlag, NoProject, NoSnapshot,
    WriteFailed, IdeCounts, Incremented, Applied, Removed, NothingToRemove, NothingChanged, RowMajor,
    RowMinor, RowRelease, RowBuild, RowInclude, RowAutoGen, RowLocale, SettingsWindow, SettingsAutoIncrement,
    AutoOff, AutoRelease, AutoAlways);

  TAtlasVersionInfoStrings = class
  public
    class function Text(AId: TAtlasVersionInfoTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVersionInfoTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVersionInfoTextId] of string = (
    ('Versionsinfo (Atlas) …',
     'Versionsinfo: %s',
     'Eintrag',
     'Basis',
     'Für alle setzen',
     'Abweichung entfernen',
     'Schließen',
     '%d Einträge, %d weichen ab.',
     'Doppelklick oder F2 ändert die Zelle, Enter übernimmt, Esc verwirft. Grau: geerbt, fett: weicht von der '
     + 'Basis ab.',
     '%s in %s',
     'Geerbt: %s',
     'Eigener Wert: %s',
     'Nicht gesetzt (Vorgabe der IDE).',
     'Weicht von der Basis ab.',
     'Bitte eine ganze Zahl eingeben.',
     'Bitte true oder false eingeben.',
     'Versionsinfo: Es ist kein Projekt geöffnet.',
     'Versionsinfo: Die Projektoptionen sind nicht lesbar.',
     'Versionsinfo: Die Projektoptionen ließen sich nicht schreiben.',
     'Versionsinfo: Die IDE zählt die Buildnummer selbst (Option „Build automatisch erhöhen“ der Projektoptionen); '
     + 'Atlas erhöht sie nicht zusätzlich.',
     'Versionsinfo: Buildnummer von %s auf %d erhöht.',
     'Wert gesetzt.',
     'Abweichung entfernt.',
     'Hier gibt es nichts zu entfernen.',
     'Keine Änderung.',
     'Hauptversion',
     'Nebenversion',
     'Release',
     'Build',
     'Versionsinfo einbinden',
     'Build automatisch erhöhen (IDE)',
     'Sprache',
     'Fenster „Versionsinfo“ (Atlas)',
     'Buildnummer durch Atlas erhöhen',
     'nie',
     'nur bei Release-Builds',
     'bei jedem Build'),
    ('Version info (Atlas)…',
     'Version info: %s',
     'Entry',
     'Base',
     'Set for all',
     'Remove deviation',
     'Close',
     '%d entries, %d differ.',
     'Double-click or F2 edits the cell, Enter applies, Esc cancels. Gray: inherited, bold: differs from the base.',
     '%s in %s',
     'Inherited: %s',
     'Own value: %s',
     'Not set (IDE default).',
     'Differs from the base.',
     'Please enter a whole number.',
     'Please enter true or false.',
     'Version info: no project is open.',
     'Version info: the project options are not readable.',
     'Version info: the project options could not be written.',
     'Version info: the IDE counts the build number itself (project option "Auto increment build number"); Atlas '
     + 'does not increase it in addition.',
     'Version info: build number of %s increased to %d.',
     'Value set.',
     'Deviation removed.',
     'Nothing to remove here.',
     'No change.',
     'Major version',
     'Minor version',
     'Release',
     'Build',
     'Include version info',
     'Auto increment build (IDE)',
     'Locale',
     'Version info window (Atlas)',
     'Increase build number by Atlas',
     'never',
     'on release builds only',
     'on every build'));

class function TAtlasVersionInfoStrings.Text(AId: TAtlasVersionInfoTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVersionInfoStrings.Fmt(AId: TAtlasVersionInfoTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
