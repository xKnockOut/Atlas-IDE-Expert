/// <summary>Texte des Features Instructions (Anweisungsdateien) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Features Instructions (Anweisungsdateien) auf Deutsch und Englisch (#1888, #3093).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Instructions.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasInstructionsTextId = (
    InstructionsCommand, InstructionsWritten, InstructionsCurrent, InstructionsFailed, InstructionsNoAnswer,
    InstructionsNoFiles, InstructionsStale);

  TAtlasInstructionsStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasInstructionsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasInstructionsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasInstructionsTextId] of string = (
    ('Anweisungen für KI-Assistenten aktualisieren',
     'Atlas: Anweisungen für KI-Assistenten in %s geschrieben:',
     'Atlas: Anweisungen für KI-Assistenten in %s sind aktuell.',
     'Atlas: Anweisungen für KI-Assistenten in %s nicht geschrieben (%s).',
     'Atlas: Anweisungen für KI-Assistenten: Der Server hat nicht geantwortet.',
     'Atlas: Keine Anweisungsdatei in assistants.instructions.file.',
     'Atlas: Anweisungen für KI-Assistenten in %s veraltet; aktualisieren über Atlas › Anweisungen für ' +
     'KI-Assistenten aktualisieren.'),
    ('Update instructions for AI assistants',
     'Atlas: instructions for AI assistants written to %s:',
     'Atlas: instructions for AI assistants in %s are up to date.',
     'Atlas: instructions for AI assistants in %s not written (%s).',
     'Atlas: instructions for AI assistants: the server did not answer.',
     'Atlas: no instruction file in assistants.instructions.file.',
     'Atlas: instructions for AI assistants in %s are out of date; update with Atlas › Update instructions ' +
     'for AI assistants.'));

{ TAtlasInstructionsStrings }

class function TAtlasInstructionsStrings.Text(AId: TAtlasInstructionsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasInstructionsStrings.Fmt(AId: TAtlasInstructionsTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
