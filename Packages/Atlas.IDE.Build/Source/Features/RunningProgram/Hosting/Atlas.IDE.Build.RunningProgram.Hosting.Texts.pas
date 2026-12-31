/// <summary>Oberflächentexte zum laufenden Programm vor dem Build auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Build-Werkzeuge: laufendes Programm vor dem Build beenden (#551),
/// auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.RunningProgram.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRunningProgramTextId = (
    Title, Text, Stop, Keep, Always, NotStopped, PackageLoaded, StepName, StepStopped, StepKept, StepPackage);

  TAtlasRunningProgramTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasRunningProgramTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRunningProgramTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRunningProgramTextId] of string = (
    ('%s läuft noch',
     'Solange das Programm läuft (Prozess %s), kann der Build die Datei nicht schreiben. Beenden und bauen?',
     'Beenden und bauen',
     'Nicht beenden',
     'Immer beenden, ohne zu fragen',
     '%s (Prozess %d) ließ sich nicht beenden',
     '%s ist noch in anderen Programmen geladen: %s. Der Build scheitert, bis sie die BPL freigeben.',
     'Laufendes Programm',
     '%s beendet',
     '%s läuft weiter',
     '%s geladen in %s'),
    ('%s is still running',
     'While the program is running (process %s), the build cannot write the file. Stop it and build?',
     'Stop and build',
     'Do not stop',
     'Always stop without asking',
     '%s (process %d) could not be stopped',
     '%s is still loaded in other programs: %s. The build fails until they release the BPL.',
     'Running program',
     '%s stopped',
     '%s keeps running',
     '%s loaded in %s'));

{ TAtlasRunningProgramTexts }

class function TAtlasRunningProgramTexts.Text(AId: TAtlasRunningProgramTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRunningProgramTexts.Fmt(AId: TAtlasRunningProgramTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
