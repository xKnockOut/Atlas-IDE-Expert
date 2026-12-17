/// <summary>Oberflächentexte der Code Lens zur Testunit auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Code Lens zur Testunit (#189) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Gemeinsame Texte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestUnitLensTextId = (
    TestUnitLensTest, TestUnitLensUnit);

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
     '→ Unit %s'),
    ('→ Test unit %s',
     '→ Unit %s'));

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
