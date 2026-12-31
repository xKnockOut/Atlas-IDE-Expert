/// <summary>Texte des Dialogs der Einstellungsdateien auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des
/// Dialogs (Atlas.Vcl.Options.FileDialog) nicht `Atlas.Plugin.Localization.Strings` ändert.</remarks>
unit Atlas.Vcl.Options.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Text des Dialogs.</summary>
  TAtlasFileDialogTextId = (
    ActiveProject, BadNumber, CheckErrors, CheckWarnings, DefaultValue, DefaultNone, Experimental, FileFilter,
    FileName, FromGlobal, FromProject, GlobalTitle, InheritedValue, JsonHint, JsonInvalid, Ok, OpenGlobalFile,
    OpenProjectFile, ResetDefault, Restart, SyntaxOnly);

  TAtlasFileDialogStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFileDialogTextId): string; static;
    /// <summary>Text AId mit eingesetzten Werten.</summary>
    class function Fmt(AId: TAtlasFileDialogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFileDialogTextId] of string = (
    ('Aktives Projekt: %s',
     '%s: "%s" ist keine ganze Zahl.',
     'Die Einstellungen enthalten Fehler und wurden nicht gespeichert:',
     'Hinweise zu den Einstellungen. Trotzdem speichern?',
     'Standard: %s',
     'Standard',
     'Experimentell',
     'Protokolldateien (*.log;*.txt)|*.log;*.txt|Alle Dateien (*.*)|*.*',
     'Datei: %s',
     'global gesetzt',
     'aus dem Projekt',
     'Atlas – globale Einstellungen',
     'global: %s',
     'Als JSON-Wert; leer = nicht gesetzt.',
     '%s: kein gültiger JSON-Wert.',
     'OK',
     'settings.json öffnen',
     'atlas.json öffnen',
     'Auf Standard zurücksetzen',
     'Wirkt nach einem Neustart des Servers.',
     'Der Server läuft nicht: Beim Speichern wird nur die JSON-Syntax geprüft.'),
    ('Active project: %s',
     '%s: "%s" is not a whole number.',
     'The settings contain errors and were not saved:',
     'Notes on the settings. Save anyway?',
     'Default: %s',
     'Default',
     'Experimental',
     'Log files (*.log;*.txt)|*.log;*.txt|All files (*.*)|*.*',
     'File: %s',
     'set globally',
     'from the project',
     'Atlas – global settings',
     'global: %s',
     'As a JSON value; empty = not set.',
     '%s: not a valid JSON value.',
     'OK',
     'Open settings.json',
     'Open atlas.json',
     'Reset to default',
     'Takes effect after restarting the server.',
     'The server is not running: only the JSON syntax is checked when saving.'));

{ TAtlasFileDialogStrings }

class function TAtlasFileDialogStrings.Text(AId: TAtlasFileDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFileDialogStrings.Fmt(AId: TAtlasFileDialogTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
