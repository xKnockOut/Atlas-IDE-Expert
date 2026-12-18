/// <summary>Texte des Parameter-Hints im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Parameter-Hints im Editor (#2584) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSignatureUiTextId = (ValuesPrefix, ValuesAccess);

  TAtlasSignatureUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasSignatureUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSignatureUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSignatureUiTextId] of string = (
    ('Werte:',
     'Werte: %s'),
    ('Values:',
     'Values: %s'));

{ TAtlasSignatureUiTexts }

class function TAtlasSignatureUiTexts.Text(AId: TAtlasSignatureUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSignatureUiTexts.Fmt(AId: TAtlasSignatureUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
