/// <summary>Texte der Code Lens zur Testunit und des Wechsels dorthin (#189) auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Gemeinsame Texte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestUnitLensTextId = (
    TestUnitLensTest, TestUnitLensUnit, TestUnitNone);

  TAtlasTestUnitLensTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasTestUnitLensTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestUnitLensTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTestUnitLensTextId] of string = (
    ('→ Testunit %s',
     '→ Unit %s',
     'Keine Testunit: %s'),
    ('→ Test unit %s',
     '→ Unit %s',
     'No test unit: %s'));

{ TAtlasTestUnitLensTexts }

class function TAtlasTestUnitLensTexts.Text(AId: TAtlasTestUnitLensTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTestUnitLensTexts.Fmt(AId: TAtlasTestUnitLensTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
