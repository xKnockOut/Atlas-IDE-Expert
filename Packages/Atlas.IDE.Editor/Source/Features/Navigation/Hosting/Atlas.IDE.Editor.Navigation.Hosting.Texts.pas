/// <summary>Meldungen der Sprünge und des qualifizierten Namens im Editor auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Navigation.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasNavigationTextId = (MethodToggleNone, ProblemNoneInFile, QualifiedNameCopied);

  TAtlasNavigationTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasNavigationTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasNavigationTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasNavigationTextId] of string = (
    ('Atlas: Am Cursor steht keine Methode mit Deklaration und Implementierung.',
     'Atlas: Keine Befunde in dieser Datei.',
     'Atlas: In die Zwischenablage kopiert: %s'),
    ('Atlas: There is no method with declaration and implementation at the cursor.',
     'Atlas: No findings in this file.',
     'Atlas: Copied to the clipboard: %s'));

{ TAtlasNavigationTexts }

class function TAtlasNavigationTexts.Text(AId: TAtlasNavigationTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasNavigationTexts.Fmt(AId: TAtlasNavigationTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
