/// <summary>Gründe, die die Steuerung des Debuggers einem KI-Assistenten nennt, auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Verwendet von
/// Atlas.IDE.Debugger.Debug.Adapters.AssistantControl (#1874).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.AssistantTexts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Gründe der Steuerung.</summary>
  TAtlasAssistantTextId = (Running, NoProject, StartFailed, NotStopped, NoCode, RunToOff, NoBreakpoint, NoValue);

  /// <summary>Texte zu den Gründen.</summary>
  TAtlasAssistantStrings = class
  public
    /// <summary>Text zu AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasAssistantTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAssistantTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAssistantTextId] of string = (
    ('Es läuft schon ein Programm im Debugger.',
     'Kein Projekt zum Starten: %s ist nicht in der geöffneten Projektgruppe.',
     'Start im Debugger nicht möglich: %s',
     'Das Programm hält gerade nicht an.',
     'In Zeile %d steht kein ausführbarer Code.',
     '„Bis hier ausführen“ ist aus (Einstellung debug.runToClick).',
     'Haltepunkt in %s, Zeile %d ließ sich nicht setzen (kein Code oder dort steht schon einer).',
     'Der Ausdruck ließ sich nicht auswerten: %s'),
    ('A program is already running in the debugger.',
     'No project to start: %s is not in the open project group.',
     'Cannot start in the debugger: %s',
     'The program is not stopped.',
     'Line %d has no executable code.',
     '“Run to here” is off (setting debug.runToClick).',
     'Could not set a breakpoint in %s, line %d (no code, or one is already there).',
     'The expression could not be evaluated: %s'));

{ TAtlasAssistantStrings }

class function TAtlasAssistantStrings.Text(AId: TAtlasAssistantTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAssistantStrings.Fmt(AId: TAtlasAssistantTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
