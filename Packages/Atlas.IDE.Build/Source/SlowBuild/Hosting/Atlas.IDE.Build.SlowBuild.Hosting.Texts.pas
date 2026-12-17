/// <summary>Oberflächentexte von „Build-Dauer im Blick behalten“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte von „Build-Dauer im Blick behalten“ (#570), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.SlowBuild.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSlowBuildTextId = (
    Slow, SinceUnits, SinceNoChange, SinceUnknown, RebuildByAtlas, Added, Removed, More, SinceCaption);

  TAtlasSlowBuildTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasSlowBuildTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSlowBuildTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSlowBuildTextId] of string = (
    ('Atlas: Der Build von %s dauerte %s, der Median der letzten %d vergleichbaren Builds liegt bei %s (%d %%).%s',
     '%d Unit(s) geändert',
     'keine Quelltextänderung; Optionen, Packages, Suchpfade oder die Umgebung prüfen',
     'kein früherer Stand gespeichert',
     'Neubau durch Atlas (#569)',
     '%d neu',
     '%d entfernt',
     '… und %d weitere',
     ' Seit dem letzten Build: %s.'),
    ('Atlas: The build of %s took %s, the median of the last %d comparable builds is %s (%d %%).%s',
     '%d unit(s) changed',
     'no source change; check options, packages, search paths or the environment',
     'no earlier state stored',
     'rebuild by Atlas (#569)',
     '%d new',
     '%d removed',
     '… and %d more',
     ' Since the last build: %s.'));

{ TAtlasSlowBuildTexts }

class function TAtlasSlowBuildTexts.Text(AId: TAtlasSlowBuildTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSlowBuildTexts.Fmt(AId: TAtlasSlowBuildTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
