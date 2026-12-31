/// <summary>Texte der Rückfrage zum laufenden Programm vor dem Build auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Build-Werkzeuge: Rückfrage zum laufenden Programm vor dem Build (#551),
/// auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.RunningProgram.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRunningPromptTextId = (
    Title, Text, Stop, Keep, Always);

  TAtlasRunningPromptTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasRunningPromptTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRunningPromptTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRunningPromptTextId] of string = (
    ('%s läuft noch',
     'Solange das Programm läuft (Prozess %s), kann der Build die Datei nicht schreiben. Beenden und bauen?',
     'Beenden und bauen',
     'Nicht beenden',
     'Immer beenden, ohne zu fragen'),
    ('%s is still running',
     'While the program is running (process %s), the build cannot write the file. Stop it and build?',
     'Stop and build',
     'Do not stop',
     'Always stop without asking'));

{ TAtlasRunningPromptTexts }

class function TAtlasRunningPromptTexts.Text(AId: TAtlasRunningPromptTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRunningPromptTexts.Fmt(AId: TAtlasRunningPromptTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
