/// <summary>Meldungen des Neuladens geänderter Dateien auf Deutsch und Englisch.</summary>
/// <remarks>
/// Meldungen des Neuladens geänderter Dateien (Atlas.IDE.Base.Platform.Files.Reloader) auf Deutsch und Englisch. Die
/// Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Base.Platform.Files.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasFilesTextId = (ReloadDone, ReloadKeptModified, ReloadDeleted, ReloadDiffTitle);

  TAtlasFilesStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasFilesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFilesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFilesTextId] of string = (
    ('Atlas: %d Dateien neu geladen',
     'Atlas: %s wurde außerhalb geändert und hat ungespeicherte Änderungen; die IDE fragt nach.',
     'Atlas: %s existiert nicht mehr.',
     'Atlas: Unterschied in %s (- Editor, + Platte):'),
    ('Atlas: %d files reloaded',
     'Atlas: %s was changed outside and has unsaved changes; the IDE will ask.',
     'Atlas: %s no longer exists.',
     'Atlas: difference in %s (- editor, + disk):'));

{ TAtlasFilesStrings }

class function TAtlasFilesStrings.Text(AId: TAtlasFilesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFilesStrings.Fmt(AId: TAtlasFilesTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
