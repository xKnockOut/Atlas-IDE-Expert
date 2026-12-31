/// <summary>Texte des Dialogs und des Vergleichs von „Was hat den Build kaputt gemacht?“ auf Deutsch und Englisch
/// (#555, #1455).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Snapshots.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSnapshotTextId = (
    KindChanged, KindAdded, KindRemoved, ErrorMark, DiffTitle, DialogTitle, DialogText, DialogCompare, DialogClose);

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
    ('geändert',
     'neu',
     'entfernt',
     'Fehler',
     'Atlas: %s seit dem letzten erfolgreichen Build',
     'Atlas: Was hat den Build kaputt gemacht?',
     'Geändert seit dem letzten erfolgreichen Build (%s); Dateien mit Fehlern stehen oben.',
     'Vergleichen',
     'Schließen'),
    ('changed',
     'new',
     'removed',
     'error',
     'Atlas: %s since the last successful build',
     'Atlas: What broke the build?',
     'Changed since the last successful build (%s); files with errors are on top.',
     'Compare',
     'Close'));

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
