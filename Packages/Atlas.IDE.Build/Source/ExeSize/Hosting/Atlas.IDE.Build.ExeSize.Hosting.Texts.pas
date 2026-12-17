/// <summary>Oberflächentexte des Fensters „Größe der exe“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Größe der exe“ (#559) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ExeSize.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasExeSizeTextId = (
    Title, ColumnUnit, ColumnSize, ColumnOrigin, ColumnMark, ColumnChange, CopyList, Close, Summary, Groups,
    OriginProject, OriginLibrary, OriginInstallation, OriginUnknown, MarkSmall, MarkInitOnly, Hint, NoMap,
    NotDetailed, Unreadable, Stale, NoProject, NoServer, NoAnswer, AfterBuild, AfterBuildFirst, AfterBuildNoChange,
    AfterBuildNoMap);

  TAtlasExeSizeStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasExeSizeTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasExeSizeTextId; const AArgs: array of const): string; static;
    /// <summary>Herkunft ('project', 'library', 'installation', sonst unbekannt) als Text.</summary>
    class function Origin(const AOrigin: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasExeSizeTextId] of string = (
    ('Größe der exe: %s',
     'Unit',
     'Größe',
     'Herkunft',
     'Hinweis',
     'Änderung',
     'Liste kopieren',
     'Schließen',
     '%s in %d Units für %s (%s, %s).',
     'Summen: %s',
     'Projekt',
     'Bibliothek',
     'Installation',
     'unbekannt',
     'klein',
     'klein, wohl nur wegen initialization',
     'Kleine Units hängen oft nur über ein uses im Programm. „Wohl nur wegen initialization“: Die Unit läuft beim ' +
       'Start, auch wenn nichts sie aufruft.',
     'Keine Map-Datei gefunden. Unter Projektoptionen › Linker › Map-Datei „detailliert“ einstellen und ' +
       'neu bauen.',
     'Die Map-Datei enthält keine Segmente. Unter Projektoptionen › Linker › Map-Datei „detailliert“ einstellen und ' +
       'neu bauen.',
     'Die Map-Datei ist nicht lesbar: %s',
     'Die Map-Datei ist älter als der Quelltext: Für aktuelle Größen neu bauen.',
     'Größe der exe: Es ist kein Projekt geöffnet.',
     'Größe der exe: Der Server läuft nicht.',
     'Größe der exe: Keine Antwort vom Server (Projektdatei nicht lesbar?).',
     'Größe der exe: %s, größte Zunahme: %s %s (Befehl „Größe der exe“).',
     'Größe der exe: %s in %d Units, die größte: %s (Befehl „Größe der exe“).',
     'Größe der exe: %s, keine Zunahme gegenüber dem letzten Build.',
     'Größe der exe: keine detaillierte Map-Datei (Projektoptionen › Linker › Map-Datei: detailliert).'),
    ('Exe size: %s',
     'Unit',
     'Size',
     'Origin',
     'Note',
     'Change',
     'Copy list',
     'Close',
     '%s in %d units for %s (%s, %s).',
     'Totals: %s',
     'Project',
     'Library',
     'Installation',
     'unknown',
     'small',
     'small, probably only for its initialization',
     'Small units are often pulled in by a single uses entry. "Probably only for its initialization": the unit runs ' +
       'at startup even if nothing calls it.',
     'No map file found. Set Project Options > Linker > Map file to "Detailed" and rebuild.',
     'The map file has no segments. Set Project Options > Linker > Map file to "Detailed" and rebuild.',
     'The map file is not readable: %s',
     'The map file is older than the source: rebuild for current sizes.',
     'Exe size: no project is open.',
     'Exe size: the server is not running.',
     'Exe size: no answer from the server (project file not readable?).',
     'Exe size: %s, biggest growth: %s %s (command "Exe size").',
     'Exe size: %s in %d units, the biggest: %s (command "Exe size").',
     'Exe size: %s, no growth since the last build.',
     'Exe size: no detailed map file (Project Options > Linker > Map file: Detailed).'));

class function TAtlasExeSizeStrings.Text(AId: TAtlasExeSizeTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasExeSizeStrings.Fmt(AId: TAtlasExeSizeTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasExeSizeStrings.Origin(const AOrigin: string): string;
begin
  if AOrigin = 'project' then
  begin
    Result := Text(TAtlasExeSizeTextId.OriginProject);
  end
  else if AOrigin = 'library' then
  begin
    Result := Text(TAtlasExeSizeTextId.OriginLibrary);
  end
  else if AOrigin = 'installation' then
  begin
    Result := Text(TAtlasExeSizeTextId.OriginInstallation);
  end
  else
  begin
    Result := Text(TAtlasExeSizeTextId.OriginUnknown);
  end;
end;

end.
