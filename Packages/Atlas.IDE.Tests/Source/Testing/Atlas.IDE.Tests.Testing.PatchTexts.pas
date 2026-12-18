/// <summary>Texte der Abdeckung des geänderten Codes auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Abdeckung des geänderten Codes (#2405) auf Deutsch und Englisch: Befehl, Zeilen der Meldungsansicht,
/// Hinweise und Beschriftungen der Einstellungen. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu.</remarks>
unit Atlas.IDE.Tests.Testing.PatchTexts;

interface

uses
  Atlas.IDE.Tests.Testing.PatchCoverage;

{$SCOPEDENUMS ON}

type
  TAtlasPatchTextId = (
    // Befehl „Geänderter Code ohne Test“ und sein Hinweis in der Palette.
    CommandCaption, CommandHint,
    // Überschrift je Basis: Abzweig (Hauptzweig), nicht übertragen, letzte Tage.
    TitleBranch, TitleUncommitted, TitleDays,
    // Zeile je Unit: ganz abgedeckt bzw. mit nicht abgedeckten Zeilen; Datei, die der Bericht nicht kennt; „…“ bei
    // vielen Bereichen.
    UnitCovered, UnitMissing, UnitUnmeasured, RangesMore,
    // Nichts zu messen; Hinweis ohne Bericht, veralteter Bericht, SVN ohne Abzweig.
    Nothing, NoReport, Stale, SvnNoBranch,
    // Meldungen ohne Antwort: keine Datei, kein Server, läuft, keine Antwort.
    NoFile, NoServer, Running, Failed,
    // Beschriftungen der Einstellungen problems.newCode.base (Feld und Werte) und problems.newCode.days.
    SettingsBase, SettingsBaseBranch, SettingsBaseUncommitted, SettingsBaseDays, SettingsDays);

  TAtlasPatchStrings = class
  public const
    /// <summary>So viele Bereiche nennt eine Zeile höchstens; der Rest als „…“.</summary>
    cMaxRanges = 6;
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasPatchTextId): string; static;
    /// <summary>Text AId in der aktuellen Sprache, mit AArgs formatiert.</summary>
    class function Fmt(AId: TAtlasPatchTextId; const AArgs: array of const): string; static;
    /// <summary>Bereiche als Zeilennummern ab 1: „88–91, 95“; ab cMaxRanges mit „…“.</summary>
    class function RangesText(const AMissing: TArray<TAtlasPatchSpan>): string; static;
    /// <summary>Überschrift: Zahl der Zeilen, Units und abgedeckten, dazu die Basis der Antwort.</summary>
    class function Title(const AChanges: TAtlasPatchChanges; const AResult: TAtlasPatchResult): string; static;
    /// <summary>Zeile der Unit: Dateiname, abgedeckt/Zeilen, bei Lücken die Bereiche.</summary>
    class function UnitLine(const AUnit: TAtlasPatchUnit): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasPatchTextId] of string = (
    ('Geänderter Code ohne Test',
     'Zeigt, ob Tests die Zeilen ausgeführt haben, die du geändert hast (Abdeckung nur des geänderten Codes).',
     'Geänderter Code gegenüber %s: %d Zeilen in %d Units, %d abgedeckt (%d %%)',
     'Geänderter Code (nicht übertragen): %d Zeilen in %d Units, %d abgedeckt (%d %%)',
     'Geänderter Code der letzten %d Tage: %d Zeilen in %d Units, %d abgedeckt (%d %%)',
     '  %s   %d/%d',
     '  %s   %d/%d   nicht abgedeckt: %s',
     '  %s   nicht im Abdeckungsbericht, nicht gemessen',
     ', …',
     'Keine geänderten Zeilen mit Code gegenüber der Basis.',
     'Keine Testabdeckung geladen. Tests mit Abdeckung laufen lassen und den Bericht mit „Testabdeckung laden …“ ' +
       'laden.',
     'Abdeckung veraltet: Mindestens eine geänderte Datei ist nach dem Bericht gespeichert worden, die Zeilen ' +
       'können verschoben sein. Tests mit Abdeckung neu laufen lassen und den Bericht mit „Testabdeckung laden …“ ' +
       'neu laden.',
     'SVN kennt keinen Abzweig vom Hauptzweig: verglichen mit den nicht übertragenen Änderungen.',
     'Keine Datei des Projekts im oberen Editor.',
     'Der Atlas-Server läuft nicht.',
     'Geänderter Code wird ermittelt …',
     'Der geänderte Code konnte nicht ermittelt werden (keine Antwort des Servers, Versionsverwaltung ' +
       'eingerichtet?).',
     'Neuer Code gegenüber',
     'Abzweig vom Hauptzweig',
     'Nicht übertragen',
     'Letzte Tage',
     'Tage für „Letzte Tage“'),
    ('Changed code without a test',
     'Shows whether tests ran the lines you changed (coverage of the changed code only).',
     'Changed code against %s: %d lines in %d units, %d covered (%d %%)',
     'Changed code (uncommitted): %d lines in %d units, %d covered (%d %%)',
     'Changed code of the last %d days: %d lines in %d units, %d covered (%d %%)',
     '  %s   %d/%d',
     '  %s   %d/%d   not covered: %s',
     '  %s   not in the coverage report, not measured',
     ', …',
     'No changed lines with code against the base.',
     'No test coverage loaded. Run the tests with coverage and load the report with "Load test coverage …".',
     'Coverage out of date: at least one changed file was saved after the report, so its lines may have moved. ' +
       'Run the tests with coverage again and reload the report with "Load test coverage …".',
     'SVN has no branch point from the main branch: compared with the uncommitted changes.',
     'No file of the project in the top editor.',
     'The Atlas server is not running.',
     'Working out the changed code …',
     'The changed code could not be determined (no answer from the server, version control set up?).',
     'New code compared with',
     'Branch point from the main branch',
     'Uncommitted',
     'Last days',
     'Days for "Last days"'));

{ TAtlasPatchStrings }

class function TAtlasPatchStrings.Text(AId: TAtlasPatchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasPatchStrings.Fmt(AId: TAtlasPatchTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

/// <summary>Ein Bereich als „88“ bzw. „88–91“ (Zeilennummern ab 1).</summary>
function RangeText(const ASpan: TAtlasPatchSpan): string;
begin
  Result := IntToStr(ASpan.First + 1);
  if ASpan.Last > ASpan.First then
  begin
    Result := Result + '–' + IntToStr(ASpan.Last + 1);
  end;
end;

class function TAtlasPatchStrings.RangesText(const AMissing: TArray<TAtlasPatchSpan>): string;
var
  mIndex: Integer;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mIndex := 0 to High(AMissing) do
  begin
    if mIndex < cMaxRanges then
    begin
      mParts := mParts + [RangeText(AMissing[mIndex])];
    end;
  end;
  Result := string.Join(', ', mParts);
  if Length(AMissing) > cMaxRanges then
  begin
    Result := Result + Text(TAtlasPatchTextId.RangesMore);
  end;
end;

class function TAtlasPatchStrings.Title(const AChanges: TAtlasPatchChanges; const AResult: TAtlasPatchResult): string;
begin
  if SameText(AChanges.Base, 'days') then
  begin
    Result := Fmt(TAtlasPatchTextId.TitleDays, [AChanges.Days, AResult.Total, Length(AResult.Units),
      AResult.Covered, AResult.Percent]);
  end
  else if SameText(AChanges.Base, 'uncommitted') then
  begin
    Result := Fmt(TAtlasPatchTextId.TitleUncommitted, [AResult.Total, Length(AResult.Units), AResult.Covered,
      AResult.Percent]);
  end
  else
  begin
    Result := Fmt(TAtlasPatchTextId.TitleBranch, [AChanges.Ref, AResult.Total, Length(AResult.Units),
      AResult.Covered, AResult.Percent]);
  end;
end;

class function TAtlasPatchStrings.UnitLine(const AUnit: TAtlasPatchUnit): string;
begin
  if Length(AUnit.Missing) = 0 then
  begin
    Result := Fmt(TAtlasPatchTextId.UnitCovered, [ExtractFileName(AUnit.FileName), AUnit.Covered, AUnit.Total]);
  end
  else
  begin
    Result := Fmt(TAtlasPatchTextId.UnitMissing, [ExtractFileName(AUnit.FileName), AUnit.Covered, AUnit.Total,
      RangesText(AUnit.Missing)]);
  end;
end;

end.
