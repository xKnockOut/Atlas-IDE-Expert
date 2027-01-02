/// <summary>Oberflächentexte der Prüfung der Kompilierreihenfolge auf Deutsch und Englisch (#557, #1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Build.GroupOrder.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasGroupOrderTextId = (
    Clean, NoGroup, WrongOrder, Cycle, AskFix, Fixed, FixFailed, Unreadable, OutputDcu, OutputFile,
    DiffDefines, DiffPlatform, DiffSwitch, NoServer);

  TAtlasGroupOrderTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasGroupOrderTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasGroupOrderTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasGroupOrderTextId] of string = (
    ('Projektgruppe %s: Kompilierreihenfolge in Ordnung',
     'Keine Projektgruppe mit gespeicherter .groupproj geöffnet',
     '%s nutzt %s, das in der Gruppe erst danach gebaut wird: Abhängigkeit „%s“ eintragen (oder %s vor %s stellen)',
     'Zyklus zwischen Projekten: %s',
     '%s nutzt %s, das in %s erst danach steht. Soll %s als Abhängigkeit von %s eingetragen werden?',
     'In %s eingetragen: %s hängt von %s ab',
     'Die Datei %s ließ sich nicht schreiben',
     'Die Antwort des Servers zur Projektgruppe %s ließ sich nicht lesen',
     '%s (%s) und %s (%s) schreiben nach %s; %s. Vorschlag: getrennte Ordner mit $(MSBuildProjectName) im Pfad',
     '%s (%s) und %s (%s) schreiben dieselbe Datei %s',
     '%s definiert zusätzlich %s',
     'die Plattformen unterscheiden sich (%s und %s)',
     '%s ist verschieden (%s gegen %s)',
     'Die Projektgruppe %s ließ sich nicht prüfen: Der Atlas-Server läuft nicht'),
    ('Project group %s: compile order is fine',
     'No project group with a saved .groupproj is open',
     '%s uses %s, which the group only builds afterwards: add the dependency "%s" (or move %s before %s)',
     'Cycle between projects: %s',
     '%s uses %s, which comes later in %s. Add %s as a dependency of %s?',
     'Entered in %s: %s depends on %s',
     'The file %s could not be written',
     'The server answer for the project group %s could not be read',
     '%s (%s) and %s (%s) write to %s; %s. Suggestion: separate folders with $(MSBuildProjectName) in the path',
     '%s (%s) and %s (%s) write the same file %s',
     '%s additionally defines %s',
     'the platforms differ (%s and %s)',
     '%s differs (%s against %s)',
     'The project group %s could not be checked: the Atlas server is not running'));

{ TAtlasGroupOrderTexts }

class function TAtlasGroupOrderTexts.Text(AId: TAtlasGroupOrderTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasGroupOrderTexts.Fmt(AId: TAtlasGroupOrderTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
