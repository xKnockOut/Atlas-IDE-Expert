/// <summary>Texte der Übersichtsleiste und der Minimap auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Übersichtsleiste (#519) und der Minimap (#873) Die Sprache bestimmt `TAtlasStrings.Language`; jeder
/// Aufruf liest sie neu. Gemeinsame Texte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasOverviewTextId = (
    OverviewLine, OverviewBreakpoint, OverviewBookmark, OverviewSearch, OverviewModified, OverviewDeleted,
    OverviewCursor, MinimapNoticeText, MinimapHideIde, MinimapTurnOff);

  TAtlasOverviewTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasOverviewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOverviewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOverviewTextId] of string = (
    ('Zeile %d',
     'Haltepunkt',
     'Lesezeichen %d',
     'Treffer: %s',
     'Geändert seit dem letzten Commit',
     'Gelöscht seit dem letzten Commit',
     'Cursor',
     'Die IDE zeigt ihre eigene Minimap neben der von Atlas.',
     'IDE-Minimap ausblenden',
     'Atlas-Minimap aus'),
    ('Line %d',
     'Breakpoint',
     'Bookmark %d',
     'Match: %s',
     'Changed since the last commit',
     'Deleted since the last commit',
     'Cursor',
     'The IDE shows its own minimap next to the Atlas one.',
     'Hide IDE minimap',
     'Turn Atlas minimap off'));

{ TAtlasOverviewTexts }

class function TAtlasOverviewTexts.Text(AId: TAtlasOverviewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOverviewTexts.Fmt(AId: TAtlasOverviewTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
