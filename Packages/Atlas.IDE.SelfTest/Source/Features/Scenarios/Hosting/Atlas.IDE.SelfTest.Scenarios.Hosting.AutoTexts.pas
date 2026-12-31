/// <summary>Meldungen des Laufs ohne Bedienung auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.AutoTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAutoRunTextId = (
    SetMissing, SetEmpty, Timeout, NotReady, Aborted, Summary, ReportFailed);

  TAtlasAutoRunStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasAutoRunTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAutoRunTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAutoRunTextId] of string = (
    ('Der Szenariensatz "%s" fehlt (gesucht in "%s").',
     'Der Szenariensatz "%s" enthält keine Szenarien.',
     'Die Zeitgrenze des Laufs (%d min) ist erreicht.',
     'Die IDE war nach %d min nicht bereit.',
     'Der Lauf ist abgebrochen: %s',
     '%d bestanden, %d fehlgeschlagen, %d ungültig, %d von Hand, %d nicht gelaufen',
     'Der Bericht konnte nicht geschrieben werden: %s'),
    ('The scenario set "%s" is missing (searched in "%s").',
     'The scenario set "%s" has no scenarios.',
     'The time limit of the run (%d min) is reached.',
     'The IDE was not ready after %d min.',
     'The run was aborted: %s',
     '%d passed, %d failed, %d invalid, %d manual, %d not run',
     'The report could not be written: %s'));

{ TAtlasAutoRunStrings }

class function TAtlasAutoRunStrings.Text(AId: TAtlasAutoRunTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAutoRunStrings.Fmt(AId: TAtlasAutoRunTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
