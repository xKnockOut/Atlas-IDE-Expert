/// <summary>Texte der Code-Vorlagen mit Atlas-Platzhaltern auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Code-Vorlagen mit Atlas-Platzhaltern im Editor (#2656) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Templates.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTemplateUiTextId = (InsertTitle, InsertPrompt, InsertNone, InsertNoEditor, InsertFailed);

  TAtlasTemplateUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasTemplateUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTemplateUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTemplateUiTextId] of string = (
    ('Atlas-Vorlage einfügen',
     'Code-Vorlage mit Atlas-Platzhaltern:',
     'Atlas: Keine Code-Vorlage mit Skript „atlas“ gefunden (Ansicht › Vorlagen).',
     'Atlas: Kein Editor offen, in den sich eine Vorlage einfügen ließe.',
     'Atlas: Die Vorlage „%s“ ließ sich nicht einfügen.'),
    ('Insert Atlas template',
     'Code template with Atlas placeholders:',
     'Atlas: No code template with an “atlas” script found (View › Templates).',
     'Atlas: No editor open to insert a template into.',
     'Atlas: Could not insert the template “%s”.'));

{ TAtlasTemplateUiTexts }

class function TAtlasTemplateUiTexts.Text(AId: TAtlasTemplateUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTemplateUiTexts.Fmt(AId: TAtlasTemplateUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
