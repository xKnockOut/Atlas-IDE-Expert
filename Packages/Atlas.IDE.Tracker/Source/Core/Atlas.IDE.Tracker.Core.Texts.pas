/// <summary>Meldungen, die die Adapter des Moduls Tracker zeigen, auf Deutsch und Englisch.</summary>
/// <remarks>
/// Meldungen der Aktionen der Kachel „Testergebnisse“ (#763) auf Deutsch und Englisch (#1455). Die Sprache bestimmt
/// Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tracker.Core.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Textes.</summary>
  TAtlasTrackerCoreTextId = (ProjectMissing, TestNotFound, ReadingTests);

  /// <summary>Text in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
  TAtlasTrackerCoreTexts = class
  public
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTrackerCoreTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTrackerCoreTextId] of string = (
    ('Projekt nicht gefunden: %s',
     'Testergebnisse: Test nicht gefunden: %s',
     'Testergebnisse: Die Testunits werden noch gelesen, danach geht es weiter mit: %s'),
    ('Project not found: %s',
     'Test results: test not found: %s',
     'Test results: still reading the test units, then continuing with: %s'));

{ TAtlasTrackerCoreTexts }

class function TAtlasTrackerCoreTexts.Fmt(AId: TAtlasTrackerCoreTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
