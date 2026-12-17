/// <summary>Texte von „Bezeichner mitziehen“ im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Bezeichner mitziehen“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasLinkedEditingUiTextId = (
    LinkedEditingCount, LinkedEditingReserved, LinkedEditingVisible, LinkedEditingRestoreHint);

  TAtlasLinkedEditingUiTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasLinkedEditingUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasLinkedEditingUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasLinkedEditingUiTextId] of string = (
    ('%d Vorkommen',
     '„%s“ ist ein reserviertes Wort',
     'Konflikt mit %s',
     'Esc stellt den alten Namen wieder her'),
    ('%d occurrences',
     '“%s” is a reserved word',
     'Conflicts with %s',
     'Esc restores the old name'));

{ TAtlasLinkedEditingUiTexts }

class function TAtlasLinkedEditingUiTexts.Text(AId: TAtlasLinkedEditingUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasLinkedEditingUiTexts.Fmt(AId: TAtlasLinkedEditingUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
