/// <summary>Oberflächentexte von „Bauen beim Öffnen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Build-Werkzeuge: Bauen beim Öffnen (#764), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.OpenBuild.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasOpenBuildTextId = (
    Title, Failed, NotBuilt, Reason, Succeeded, Report, TargetMissing);

  TAtlasOpenBuildTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasOpenBuildTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOpenBuildTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOpenBuildTextId] of string = (
    ('Beim Öffnen gebaut: %d von %d erfolgreich',
     'Fehlgeschlagen: %s',
     'Nicht gebaut: %s',
     'Grund: %s',
     'Alle Projekte erfolgreich (%s).',
     'Bauen beim Öffnen (%s): %d Projekte, %d erfolgreich, %d fehlgeschlagen, %d nicht gebaut, %d ms',
     '%s kennt %s nicht; gebaut wie im Projekt eingestellt'),
    ('Built on opening: %d of %d succeeded',
     'Failed: %s',
     'Not built: %s',
     'Reason: %s',
     'All projects succeeded (%s).',
     'Build on opening (%s): %d projects, %d succeeded, %d failed, %d not built, %d ms',
     '%s does not know %s; built as set in the project'));

{ TAtlasOpenBuildTexts }

class function TAtlasOpenBuildTexts.Text(AId: TAtlasOpenBuildTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOpenBuildTexts.Fmt(AId: TAtlasOpenBuildTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
