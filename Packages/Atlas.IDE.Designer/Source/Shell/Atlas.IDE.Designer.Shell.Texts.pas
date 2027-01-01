/// <summary>Texte der Shell des Moduls Designer auf Deutsch und Englisch (#3093).</summary>
/// <remarks>Namen der Befehle. Die Texte der Optionsseite, Fenster und Werkzeuge stehen im Hosting
/// (Atlas.IDE.Designer.Forms.Hosting.SettingsTexts, Texts, ViewTexts, ToolTexts). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Designer.Shell.Texts;

interface

uses
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TAtlasDesignerShellTextId = (
    DesignerShowCommand, PropertySearchCommand, UsagesCommand, DesktopSaveCommand,
    // Einträge der Aktivitätsleisten (#3055).
    ActivityStructure, ActivityEventMap);

{$SCOPEDENUMS OFF}

  TAtlasDesignerShellTexts = class
  public
    /// <summary>Text in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasDesignerShellTextId): string; static;
    /// <summary>Text in ALanguage, unabhängig von der Sprache der Oberfläche.</summary>
    class function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasDesignerShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasDesignerShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasDesignerShellTextId] of string = (
    ('Im Designer zeigen',
     'Eigenschaften suchen …',
     'Verwendungen im Code',
     'Aktuelles Layout als Designer-Layout speichern …',
     'Atlas-Struktur',
     'Ereignis-Karte'),
    ('Show in designer',
     'Search properties …',
     'Usages in code',
     'Save current layout as designer layout …',
     'Atlas Structure',
     'Event Map'));

{ TAtlasDesignerShellTexts }

class function TAtlasDesignerShellTexts.Text(AId: TAtlasDesignerShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasDesignerShellTexts.TextIn(ALanguage: TAtlasLanguage; AId: TAtlasDesignerShellTextId): string;
begin
  Result := cTexts[ALanguage, AId];
end;

class function TAtlasDesignerShellTexts.Fmt(AId: TAtlasDesignerShellTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
