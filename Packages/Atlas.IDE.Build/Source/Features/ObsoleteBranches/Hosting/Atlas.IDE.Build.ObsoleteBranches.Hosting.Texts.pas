/// <summary>Oberflächentexte von „Veraltete Versionszweige auflösen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Befehls „Veraltete Versionszweige auflösen“ (#574) auf Deutsch und Englisch. Die Sprache
/// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ObsoleteBranches.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasObsoleteTextId = (
    Title, Hint, Apply, Action, NoProject, NoServer, NoAnswer, NoCodeEdits, Nothing, Done, Failed);

  TAtlasObsoleteStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasObsoleteTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasObsoleteTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasObsoleteTextId] of string = (
    ('Veraltete Versionszweige auflösen (ab %s)',
     '%d veraltete Versionszweige in %d Dateien. Jede Datei bekommt einen eigenen Rückgängig-Schritt.',
     'Auflösen',
     'Veraltete Versionszweige auflösen',
     'Veraltete Versionszweige: Es ist kein Projekt geöffnet.',
     'Veraltete Versionszweige: Der Server läuft nicht.',
     'Veraltete Versionszweige: Keine Antwort vom Server.',
     'Veraltete Versionszweige: Die Änderungen am Code stehen nicht zur Verfügung.',
     'Keine veralteten Versionszweige im Projekt (ab %s).',
     '%d veraltete Versionszweige in %d Dateien aufgelöst (ab %s).',
     'Veraltete Versionszweige: %s'),
    ('Resolve obsolete version branches (from %s)',
     '%d obsolete version branches in %d files. Each file gets its own undo step.',
     'Resolve',
     'Resolve obsolete version branches',
     'Obsolete version branches: no project is open.',
     'Obsolete version branches: the server is not running.',
     'Obsolete version branches: no answer from the server.',
     'Obsolete version branches: the code edits are not available.',
     'No obsolete version branches in the project (from %s).',
     '%d obsolete version branches in %d files resolved (from %s).',
     'Obsolete version branches: %s'));

class function TAtlasObsoleteStrings.Text(AId: TAtlasObsoleteTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasObsoleteStrings.Fmt(AId: TAtlasObsoleteTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
