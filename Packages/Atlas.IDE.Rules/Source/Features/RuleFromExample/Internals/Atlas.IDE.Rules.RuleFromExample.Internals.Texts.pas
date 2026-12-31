/// <summary>Oberflächentexte der Meldungen von „Regel daraus …“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Meldungen von „Regel daraus …“ (#2609).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuleFromExampleTextId = (
    NoEditor, NotAvailable, NothingHere, Added, AddedGlobal, NotWritten, NoSettingsFile);

  TAtlasRuleFromExampleStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRuleFromExampleTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuleFromExampleTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuleFromExampleTextId] of string = (
    ('Regel daraus: Es ist kein Quelltext im Editor geöffnet.',
     'Regel daraus: Der Atlas-Server antwortet nicht.',
     'Regel daraus: An dieser Stelle steht kein Symbol und kein uses-Eintrag.',
     'Regel daraus: „%s“ in %s von %s eingetragen.',
     'Regel daraus: Kein Projekt geöffnet, „%s“ steht in der globalen Datei %s und gilt für alle Projekte.',
     'Regel daraus: %s nicht geschrieben.',
     'Regel daraus: Es gibt weder ein Projekt noch eine globale Einstellungsdatei.'),
    ('Rule from code: No source file is open in the editor.',
     'Rule from code: The Atlas server is not responding.',
     'Rule from code: There is no symbol and no uses entry at this position.',
     'Rule from code: "%s" added to %s of %s.',
     'Rule from code: No project is open, "%s" is in the global file %s and applies to all projects.',
     'Rule from code: %s not written.',
     'Rule from code: There is neither a project nor a global settings file.'));

{ TAtlasRuleFromExampleStrings }

class function TAtlasRuleFromExampleStrings.Text(AId: TAtlasRuleFromExampleTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuleFromExampleStrings.Fmt(AId: TAtlasRuleFromExampleTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
