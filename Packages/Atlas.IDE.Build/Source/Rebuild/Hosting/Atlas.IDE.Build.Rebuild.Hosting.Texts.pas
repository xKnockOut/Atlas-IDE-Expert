/// <summary>Oberflächentexte des sauberen Neubaus auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des sauberen Neubaus (#569), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung.</remarks>
unit Atlas.IDE.Build.Rebuild.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRebuildTextId = (
    ReasonCompiler, ReasonDefineAdded, ReasonDefineRemoved, ReasonSearchPaths, ReasonSetting, ReasonFileChanged,
    ReasonFileAdded, ReasonFileRemoved, ReasonMore, Cancelled, Question, WhatAll, WhatUnits, Done, Declined,
    StartFailed, NoDcus, NoSourceList);

  TAtlasRebuildTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasRebuildTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRebuildTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRebuildTextId] of string = (
    ('Compilerversion geändert (%s → %s)',
     'Symbol %s neu',
     'Symbol %s entfernt',
     'Suchpfade geändert',
     'Option %s geändert (%s → %s)',
     '%s geändert',
     '%s neu',
     '%s entfernt',
     'und %d weitere',
     'Atlas: Seit dem letzten erfolgreichen Build hat sich einiges geändert (%s); der Make der IDE würde zu wenig neu ' +
       'übersetzen',
     'Seit dem letzten erfolgreichen Build hat sich einiges geändert: %s. Der Make der IDE erkennt das nicht sicher. ' +
       '%s jetzt neu bauen? Dazu löscht Atlas %d .dcu in %s.',
     'Das ganze Projekt',
     '%d Units und alle, die von ihnen abhängen,',
     'Atlas: %d .dcu gelöscht (%s); der Build übersetzt sie neu',
     'Atlas: Kein Neubau; der Make der IDE baut nur, was er für geändert hält',
     'Atlas: Der Neubau startete nicht (%s)',
     'Atlas: Keine .dcu-Dateien gefunden, die zu löschen wären (%s)',
     'Atlas: Das ganze Projekt wäre neu zu übersetzen (%s), aber der Server nennt nicht, welche Units Quelltext ' +
       'haben; Atlas löscht keine .dcu. Bitte den Atlas-Server aktualisieren.'),
    ('Compiler version changed (%s → %s)',
     'Symbol %s is new',
     'Symbol %s removed',
     'Search paths changed',
     'Option %s changed (%s → %s)',
     '%s changed',
     '%s is new',
     '%s removed',
     'and %d more',
     'Atlas: Quite a lot has changed since the last successful build (%s); the IDE''s Make would recompile too ' +
       'little',
     'Quite a lot has changed since the last successful build: %s. The IDE''s Make does not reliably notice that. ' +
       'Rebuild %s now? Atlas will delete %d .dcu in %s.',
     'The whole project',
     '%d units and all that depend on them',
     'Atlas: Deleted %d .dcu (%s); the build recompiles them',
     'Atlas: No rebuild; the IDE''s Make only builds what it considers changed',
     'Atlas: The rebuild did not start (%s)',
     'Atlas: No .dcu files found to delete (%s)',
     'Atlas: The whole project should be recompiled (%s), but the server does not say which units have source ' +
       'code; Atlas deletes no .dcu. Please update the Atlas server.'));

{ TAtlasRebuildTexts }

class function TAtlasRebuildTexts.Text(AId: TAtlasRebuildTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRebuildTexts.Fmt(AId: TAtlasRebuildTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
