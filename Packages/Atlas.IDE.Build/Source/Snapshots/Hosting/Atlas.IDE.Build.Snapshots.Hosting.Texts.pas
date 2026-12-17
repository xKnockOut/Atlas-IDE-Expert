/// <summary>Oberflächentexte von „Was hat den Build kaputt gemacht?“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte von „Was hat den Build kaputt gemacht?“ (#555), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Snapshots.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSnapshotTextId = (
    NoProject, ServerUnavailable, AnswerInvalid, NothingStored, NoChange, Summary, Pending, KindChanged, KindAdded,
    KindRemoved, ErrorMark, NoOldContent, DiffTitle, DialogTitle, DialogText, DialogCompare, DialogClose, More);

  TAtlasSnapshotTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasSnapshotTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSnapshotTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSnapshotTextId] of string = (
    ('Atlas: Es ist kein Projekt aktiv',
     'Atlas: Der Atlas-Server ist nicht erreichbar',
     'Atlas: Die Antwort des Servers ist nicht lesbar',
     'Atlas: Für dieses Projekt ist noch kein erfolgreicher Build gespeichert (Einstellung build.snapshots)',
     'Atlas: Seit dem letzten erfolgreichen Build hat sich keine Datei des Projekts geändert; die Ursache liegt in ' +
       'den Optionen, in einer Bibliothek oder in der Umgebung',
     'Atlas: Seit dem letzten erfolgreichen Build geändert (%d): %s; Befehl „Was hat den Build kaputt gemacht?“',
     'Atlas: Der Index ist noch nicht fertig; bitte gleich noch einmal versuchen',
     'geändert',
     'neu',
     'entfernt',
     'Fehler',
     'Die Datei gehörte beim letzten erfolgreichen Build noch nicht zum Projekt.',
     'Atlas: %s seit dem letzten erfolgreichen Build',
     'Atlas: Was hat den Build kaputt gemacht?',
     'Geändert seit dem letzten erfolgreichen Build (%s); Dateien mit Fehlern stehen oben.',
     'Vergleichen',
     'Schließen',
     '… und %d weitere'),
    ('Atlas: No project is active',
     'Atlas: The Atlas server cannot be reached',
     'Atlas: The answer of the server cannot be read',
     'Atlas: No successful build of this project is stored yet (setting build.snapshots)',
     'Atlas: No file of the project has changed since the last successful build; the cause lies in the options, ' +
       'in a library or in the environment',
     'Atlas: Changed since the last successful build (%d): %s; command "What broke the build?"',
     'Atlas: The index is not ready yet; please try again in a moment',
     'changed',
     'new',
     'removed',
     'error',
     'The file was not part of the project at the last successful build.',
     'Atlas: %s since the last successful build',
     'Atlas: What broke the build?',
     'Changed since the last successful build (%s); files with errors are on top.',
     'Compare',
     'Close',
     '… and %d more'));

{ TAtlasSnapshotTexts }

class function TAtlasSnapshotTexts.Text(AId: TAtlasSnapshotTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSnapshotTexts.Fmt(AId: TAtlasSnapshotTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
