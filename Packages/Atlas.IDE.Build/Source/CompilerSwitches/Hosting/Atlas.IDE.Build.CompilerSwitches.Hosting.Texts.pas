/// <summary>Oberflächentexte der wirksamen Compiler-Schalter auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Build-Werkzeuge: wirksame Compiler-Schalter (#558), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.CompilerSwitches.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasCompilerSwitchesTextId = (
    Caption, ColumnName, ColumnValue, ColumnProject, ColumnOrigin, SectionSwitches, SectionMessages,
    SectionDefines, SectionTarget, Platform, Configuration, OriginDefault, OriginProject, OriginProjectNamed,
    OriginLine, OriginInclude, Empty, NoServer, Waiting, NoProject, At, Deviations, NoDeviations, JumpTo, Options,
    Copy, StatusHint);

  TAtlasCompilerSwitchesTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasCompilerSwitchesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasCompilerSwitchesTextId; const AArgs: array of const): string; static;
    /// <summary>Wert zum Anzeigen: "-" als typografisches Minus (U+2212), sonst unverändert.</summary>
    class function DisplayValue(const AValue: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCompilerSwitchesTextId] of string = (
    ('Atlas: Compiler-Schalter',
     'Schalter',
     'Wert',
     'Projekt',
     'Herkunft',
     'Schalter',
     'Hinweise und Warnungen',
     'Bedingte Symbole',
     'Ziel',
     'Plattform',
     'Konfiguration',
     'Compiler-Vorgabe',
     'Projektoption',
     'Projektoption %s',
     'gesetzt in Zeile %d',
     'gesetzt in %s, Zeile %d',
     'Keine Pascal-Datei im Editor.',
     'Der Atlas-Server läuft nicht.',
     'Wird berechnet …',
     'Ohne Projekt: Werte nur aus der Datei und den Compiler-Vorgaben.',
     '%s, Zeile %d',
     'Abweichend von der .dproj: %s',
     'Keine Abweichung von der .dproj.',
     'Zur Direktive springen',
     'Projektoptionen öffnen',
     'Kopieren',
     'Compiler-Schalter abweichend von der .dproj (Klick: Fenster „Compiler-Schalter“)'),
    ('Atlas: Compiler switches',
     'Switch',
     'Value',
     'Project',
     'Origin',
     'Switches',
     'Hints and warnings',
     'Conditional symbols',
     'Target',
     'Platform',
     'Configuration',
     'Compiler default',
     'Project option',
     'Project option %s',
     'set in line %d',
     'set in %s, line %d',
     'No Pascal file in the editor.',
     'The Atlas server is not running.',
     'Calculating …',
     'Without a project: values only from the file and the compiler defaults.',
     '%s, line %d',
     'Deviating from the .dproj: %s',
     'No deviation from the .dproj.',
     'Go to directive',
     'Open project options',
     'Copy',
     'Compiler switches deviating from the .dproj (click: Compiler switches window)'));

{ TAtlasCompilerSwitchesTexts }

class function TAtlasCompilerSwitchesTexts.Text(AId: TAtlasCompilerSwitchesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasCompilerSwitchesTexts.Fmt(AId: TAtlasCompilerSwitchesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasCompilerSwitchesTexts.DisplayValue(const AValue: string): string;
begin
  if AValue = '-' then
  begin
    Result := #$2212;
  end
  else
  begin
    Result := AValue;
  end;
end;

end.
