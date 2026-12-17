/// <summary>Texte der Tipphilfen für Befehle und Palette, deutsch und englisch.</summary>
/// <remarks>
/// Texte der Tipphilfen, die Befehle und Palette selbst brauchen: der Menübefehl der gelernten Vorschläge (#1890),
/// deutsch und englisch. Die Texte der Liste stehen in Atlas.IDE.Editor.Typing.Hosting.LearnedList.</remarks>
unit Atlas.IDE.Editor.Typing.Texts;

interface

uses
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TAtlasTypingText = (LearnedCommand);
{$SCOPEDENUMS OFF}

  TAtlasTypingTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasTypingText): string; static;
  end;

implementation

const
  cTexts: array[TAtlasLanguage, TAtlasTypingText] of string = (
    ('Gelernte Vorschläge anzeigen …'),
    ('Show learned suggestions …'));

{ TAtlasTypingTexts }

class function TAtlasTypingTexts.Text(AId: TAtlasTypingText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Typing.Texts', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
