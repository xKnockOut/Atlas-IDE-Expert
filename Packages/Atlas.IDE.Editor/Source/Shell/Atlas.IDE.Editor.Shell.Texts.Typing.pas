/// <summary>Texte der Tipphilfen für Befehle und Palette, deutsch und englisch.</summary>
/// <remarks>
/// Texte der Tipphilfen, die Befehle und Palette selbst brauchen: der Menübefehl der gelernten Vorschläge (#1890),
/// deutsch und englisch. Die Texte der Liste stehen in Atlas.IDE.Editor.Typing.Hosting.LearnedList.</remarks>
unit Atlas.IDE.Editor.Shell.Texts.Typing;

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
  cTexts: array[TAtlasTypingText] of TAtlasUiText = (
    (De: 'Gelernte Vorschläge anzeigen …'; En: 'Show learned suggestions …'));

{ TAtlasTypingTexts }

class function TAtlasTypingTexts.Text(AId: TAtlasTypingText): string;
begin
  Result := cTexts[AId].Text;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Shell.Texts.Typing', cTexts);

end.
