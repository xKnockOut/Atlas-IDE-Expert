/// <summary>Oberflächentexte der Prüfung auf veraltete und fremde .dcu-Dateien auf Deutsch und Englisch (#552,
/// #1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Build.DcuCheck.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasDcuTextId = (
    Clean, CleanNoHeader, NoProject, Unreadable, Duplicate, Stale, Foreign, Hint, AskRemove, AskMore, Removed,
    NotRemoved, Rebuilding, RebuildFailed, NoServer);

  TAtlasDcuTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasDcuTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasDcuTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasDcuTextId] of string = (
    ('Keine veralteten oder doppelten .dcu im Suchpfad von %s gefunden (%d .dcu in %d Ordnern)',
     'Keine veralteten oder doppelten .dcu im Suchpfad von %s gefunden (%d .dcu in %d Ordnern); Herkunft der .dcu ' +
       'nicht geprüft, weil der Kopf der .dcu im Installationsordner nicht eindeutig ist',
     'Kein Projekt mit gespeicherter Projektdatei geöffnet',
     'Die Antwort des Servers zur Prüfung der .dcu von %s ließ sich nicht lesen',
     '%s: als .dcu in %d Ordnern: %s',
     '%s: %s (%s) ist älter als %s (%s)',
     '%s: %s (%s) stammt aus einer anderen Delphi-Version (Kopf %s statt %s)',
     'Atlas: „DCUs prüfen“ verschiebt die genannten .dcu in den Papierkorb und baut neu',
     '%d .dcu verschieben und das Projekt neu bauen? Sie landen im Papierkorb. Betroffen:' + #13#10 + '%s',
     '… und %d weitere',
     '%d .dcu in den Papierkorb verschoben',
     '%s ließ sich nicht in den Papierkorb verschieben',
     'Baue %s neu',
     'Der Neubau von %s startete nicht: %s',
     'Die .dcu von %s ließen sich nicht prüfen: Der Atlas-Server läuft nicht'),
    ('No outdated or duplicate .dcu found in the search path of %s (%d .dcu in %d folders)',
     'No outdated or duplicate .dcu found in the search path of %s (%d .dcu in %d folders); origin of the .dcu not ' +
       'checked because the header of the .dcu in the installation folder is not consistent',
     'No project with a saved project file is open',
     'The server answer for the .dcu check of %s could not be read',
     '%s: found as .dcu in %d folders: %s',
     '%s: %s (%s) is older than %s (%s)',
     '%s: %s (%s) comes from another Delphi version (header %s instead of %s)',
     'Atlas: “Check DCUs” moves the named .dcu to the recycle bin and rebuilds',
     'Move %d .dcu and rebuild the project? They go to the recycle bin. Affected:' + #13#10 + '%s',
     '… and %d more',
     '%d .dcu moved to the recycle bin',
     '%s could not be moved to the recycle bin',
     'Rebuilding %s',
     'The rebuild of %s did not start: %s',
     'The .dcu of %s could not be checked: the Atlas server is not running'));

{ TAtlasDcuTexts }

class function TAtlasDcuTexts.Text(AId: TAtlasDcuTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasDcuTexts.Fmt(AId: TAtlasDcuTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
