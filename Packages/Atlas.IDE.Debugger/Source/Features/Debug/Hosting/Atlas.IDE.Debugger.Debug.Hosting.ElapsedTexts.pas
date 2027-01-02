/// <summary>Deutsche und englische Texte zur Laufzeit zwischen Haltepunkten.</summary>
/// <remarks>
/// Texte zur Laufzeit zwischen Haltepunkten (#579), auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ElapsedTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasElapsedTextId = (ElapsedHint, ElapsedHistory, ElapsedNoSource);

  TAtlasElapsedStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasElapsedTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasElapsedTextId] of string = (
    ('Laufzeit seit dem letzten Halt; enthält den Aufwand des Debuggers (Debug-Build, Ereignisse), nur ein Richtwert',
     'Letzte Messungen (Start → Ziel):',
     'ohne Quelltext'),
    ('Run time since the last stop; includes debugger overhead (debug build, events), a rough guide only',
     'Recent measurements (start → target):',
     'without source'));

{ TAtlasElapsedStrings }

class function TAtlasElapsedStrings.Text(AId: TAtlasElapsedTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
