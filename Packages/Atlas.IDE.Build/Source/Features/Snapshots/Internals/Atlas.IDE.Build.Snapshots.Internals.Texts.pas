/// <summary>Meldungen des Ablaufs von „Was hat den Build kaputt gemacht?“ auf Deutsch und Englisch (#555,
/// #1455).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Snapshots.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSnapshotMessageId = (
    NoProject, ServerUnavailable, AnswerInvalid, NothingStored, NoChange, Summary, Pending, ErrorMark, NoOldContent,
    More);

  TAtlasSnapshotMessages = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasSnapshotMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSnapshotMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSnapshotMessageId] of string = (
    ('Atlas: Es ist kein Projekt aktiv',
     'Atlas: Der Atlas-Server ist nicht erreichbar',
     'Atlas: Die Antwort des Servers ist nicht lesbar',
     'Atlas: Für dieses Projekt ist noch kein erfolgreicher Build gespeichert (Einstellung build.snapshots)',
     'Atlas: Seit dem letzten erfolgreichen Build hat sich keine Datei des Projekts geändert; die Ursache liegt in ' +
       'den Optionen, in einer Bibliothek oder in der Umgebung',
     'Atlas: Seit dem letzten erfolgreichen Build geändert (%d): %s; Befehl „Was hat den Build kaputt gemacht?“',
     'Atlas: Der Index ist noch nicht fertig; bitte gleich noch einmal versuchen',
     'Fehler',
     'Die Datei gehörte beim letzten erfolgreichen Build noch nicht zum Projekt.',
     '… und %d weitere'),
    ('Atlas: No project is active',
     'Atlas: The Atlas server cannot be reached',
     'Atlas: The answer of the server cannot be read',
     'Atlas: No successful build of this project is stored yet (setting build.snapshots)',
     'Atlas: No file of the project has changed since the last successful build; the cause lies in the options, ' +
       'in a library or in the environment',
     'Atlas: Changed since the last successful build (%d): %s; command "What broke the build?"',
     'Atlas: The index is not ready yet; please try again in a moment',
     'error',
     'The file was not part of the project at the last successful build.',
     '… and %d more'));

{ TAtlasSnapshotMessages }

class function TAtlasSnapshotMessages.Text(AId: TAtlasSnapshotMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSnapshotMessages.Fmt(AId: TAtlasSnapshotMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
