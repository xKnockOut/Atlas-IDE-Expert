/// <summary>Oberflächentexte des Moduls Selbsttest auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Selbsttest (#3638) auf Deutsch und Englisch (#1455). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.SelfTest.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSelfTestTextId = (
    ModuleName, CommandShow, CommandShowHint, AutoSetMissing, AutoSetEmpty, AutoTimeout, AutoNotReady,
    AutoAborted, AutoSummary, AutoReportFailed);

  TAtlasSelfTestStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasSelfTestTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSelfTestTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSelfTestTextId] of string = (
    ('Selbsttest',
     'Selbsttest',
     'Zeigt das Fenster Atlas-Selbsttest: Szenarien, die die IDE bedienen und prüfen, was Atlas anzeigt.',
     'Der Szenariensatz "%s" fehlt (gesucht in "%s").',
     'Der Szenariensatz "%s" enthält keine Szenarien.',
     'Die Zeitgrenze des Laufs (%d min) ist erreicht.',
     'Die IDE war nach %d min nicht bereit.',
     'Der Lauf ist abgebrochen: %s',
     '%d bestanden, %d fehlgeschlagen, %d ungültig, %d von Hand, %d nicht gelaufen',
     'Der Bericht konnte nicht geschrieben werden: %s'),
    ('Self-test',
     'Self-test',
     'Shows the Atlas Self-test window: scenarios that drive the IDE and check what Atlas shows.',
     'The scenario set "%s" is missing (searched in "%s").',
     'The scenario set "%s" has no scenarios.',
     'The time limit of the run (%d min) is reached.',
     'The IDE was not ready after %d min.',
     'The run was aborted: %s',
     '%d passed, %d failed, %d invalid, %d manual, %d not run',
     'The report could not be written: %s'));

{ TAtlasSelfTestStrings }

class function TAtlasSelfTestStrings.Text(AId: TAtlasSelfTestTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSelfTestStrings.Fmt(AId: TAtlasSelfTestTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
