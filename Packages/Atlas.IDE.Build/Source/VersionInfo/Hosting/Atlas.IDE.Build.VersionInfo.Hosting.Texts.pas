/// <summary>Oberflächentexte des Fensters „Versionsinfo“ und seiner Einstellungen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Versionsinfo“ (#790) und seiner Einstellungen auf Deutsch und Englisch. Die Sprache
/// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.VersionInfo.Hosting.Texts;

interface

uses
  Atlas.IDE.Build.VersionInfo.Contract;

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
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVersionInfoTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVersionInfoTextId; const AArgs: array of const): string; static;
    /// <summary>Beschriftung der Zeile: Name der Versionsoption in Worten, ein Schlüssel von VerInfo_Keys wie er ist.
    /// </summary>
    class function RowLabel(const AName: string): string; static;
    /// <summary>Beschriftung der Spalte: „Basis“ oder die Konfiguration, mit „ / Plattform“.</summary>
    class function ColumnCaption(const ASite: TAtlasVersionSite): string; static;
    /// <summary>Text über einer Zelle: Zeile und Spalte, eigener oder geerbter Wert, Abweichung von der Basis.
    /// </summary>
    class function CellHint(const ARowLabel, AColumnCaption: string; const ACell: TAtlasVersionCell): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cRowOptions: array[0..6] of string = (cVerInfoMajor, cVerInfoMinor, cVerInfoRelease, cVerInfoBuild,
    cVerInfoInclude, cVerInfoAutoGen, cVerInfoLocale);
  cRowTexts: array[0..6] of TAtlasVersionInfoTextId = (TAtlasVersionInfoTextId.RowMajor,
    TAtlasVersionInfoTextId.RowMinor, TAtlasVersionInfoTextId.RowRelease, TAtlasVersionInfoTextId.RowBuild,
    TAtlasVersionInfoTextId.RowInclude, TAtlasVersionInfoTextId.RowAutoGen, TAtlasVersionInfoTextId.RowLocale);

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

class function TAtlasVersionInfoStrings.RowLabel(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := AName;
  for mIndex := Low(cRowOptions) to High(cRowOptions) do
  begin
    if SameText(cRowOptions[mIndex], AName) then
    begin
      Result := Text(cRowTexts[mIndex]);
    end;
  end;
end;

class function TAtlasVersionInfoStrings.ColumnCaption(const ASite: TAtlasVersionSite): string;
begin
  Result := ASite.Config;
  if ASite.IsBase then
  begin
    Result := Text(TAtlasVersionInfoTextId.ColumnBase);
  end;
  if ASite.Platform <> '' then
  begin
    Result := Result + ' / ' + ASite.Platform;
  end;
end;

class function TAtlasVersionInfoStrings.CellHint(const ARowLabel, AColumnCaption: string;
  const ACell: TAtlasVersionCell): string;
begin
  Result := Fmt(TAtlasVersionInfoTextId.HoverCell, [ARowLabel, AColumnCaption]);
  if not ACell.Present then
  begin
    Result := Result + sLineBreak + Text(TAtlasVersionInfoTextId.HoverNotSet);
    Exit;
  end;
  if ACell.Own then
  begin
    Result := Result + sLineBreak + Fmt(TAtlasVersionInfoTextId.HoverOwn, [ACell.Value]);
  end
  else
  begin
    Result := Result + sLineBreak + Fmt(TAtlasVersionInfoTextId.HoverInherited, [ACell.Value]);
  end;
  if ACell.Differs then
  begin
    Result := Result + sLineBreak + Text(TAtlasVersionInfoTextId.HoverDiffers);
  end;
end;

end.
