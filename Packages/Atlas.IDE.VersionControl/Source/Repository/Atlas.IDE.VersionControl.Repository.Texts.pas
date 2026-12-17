/// <summary>Meldungen der Versionsverwaltung in der IDE auf Deutsch und Englisch: fehlendes git bzw. svn.</summary>
/// <remarks>
/// Meldungen der Versionsverwaltung in der IDE (#1285, #1905) auf Deutsch und Englisch: fehlendes git bzw. svn.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.Repository.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasVcsRepositoryTextId = (
    VcsToolMissing, VcsToolConfiguredMissing);

  TAtlasVcsRepositoryTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVcsRepositoryTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVcsRepositoryTextId] of string = (
    ('Atlas: %s nicht gefunden (nicht installiert?); Atlas arbeitet ohne %s-Angaben weiter (vcs.provider).',
     'Atlas: %s nicht gefunden unter dem eingestellten Pfad %s; Atlas arbeitet ohne diese Versionsangaben weiter (Tools › Optionen › Atlas › Versionsverwaltung).'),
    ('Atlas: %s not found (not installed?); Atlas continues without %s information (vcs.provider).',
     'Atlas: %s not found at the configured path %s; Atlas continues without this version information (Tools › Options › Atlas › Version control).'));

{ TAtlasVcsRepositoryTexts }

class function TAtlasVcsRepositoryTexts.Text(AId: TAtlasVcsRepositoryTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
