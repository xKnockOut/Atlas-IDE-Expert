/// <summary>Texte zu Tags: Zeile im Fenster „Atlas-Issue“, Karten des Boards und Dialog „Tag setzen“.</summary>
/// <remarks>Deutsch und Englisch in derselben Reihenfolge (#3803).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TagTexts;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Texte zu Tags.</summary>
  TAtlasTagTextId = (Add, AddHint, FilterHint, RemoveHint, CardHint, Busy, DialogTitle, DialogFilter, DialogLoading,
    DialogNone, DialogEmpty, DialogNote, DialogCut, DialogMine, DialogOk, DialogCancel);
{$SCOPEDENUMS OFF}

  /// <summary>Liest die Texte in der Sprache der Oberfläche.</summary>
  TAtlasTagStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasTagTextId): string; static;
    /// <summary>Text AId mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTagTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Alle Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasTagTextId] of string = (
    ('Tag',
     'Tag setzen',
     '%s'#13#10'Klick: nur Issues mit diesem Tag',
     'Tag „%s“ entfernen',
     'Tags: %s',
     'Tag wird gespeichert …',
     'Tag setzen: %s',
     'Tags filtern',
     'Tags werden geladen …',
     'Kein Tag passt zu „%s“.',
     'Es gibt kein weiteres Tag.',
     'Gesetzte Tags stehen nicht in der Liste.',
     'Nur die ersten %d Tags des Trackers.',
     'meins',
     'Setzen',
     'Abbrechen'),
    ('Tag',
     'Add a tag',
     '%s'#13#10'Click: only issues with this tag',
     'Remove tag “%s”',
     'Tags: %s',
     'Saving tag …',
     'Add tag: %s',
     'Filter tags',
     'Loading tags …',
     'No tag matches “%s”.',
     'There are no other tags.',
     'Tags that are already set are not listed.',
     'Only the first %d tags of the tracker.',
     'mine',
     'Add',
     'Cancel'));

{ TAtlasTagStrings }

class function TAtlasTagStrings.Text(AId: TAtlasTagTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTagStrings.Fmt(AId: TAtlasTagTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
