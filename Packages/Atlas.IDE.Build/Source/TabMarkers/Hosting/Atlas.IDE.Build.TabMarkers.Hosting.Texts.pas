/// <summary>Oberflächentexte der Marken an den Editor-Reitern auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Marken an den Editor-Reitern (#563) auf Deutsch und Englisch: der Hinweis am Reiter.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.TabMarkers.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Plugin.Problems.Contract.TabMarks;

type
  TAtlasTabMarkTextId = (Errors, Warnings);

  TAtlasTabMarkStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTabMarkTextId): string; static;
    /// <summary>Hinweis am Reiter: „Fehler: 2, Warnungen: 3“; nur, was nicht null ist.</summary>
    class function Tip(const ACounts: TAtlasTabCounts): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTabMarkTextId] of string = (
    ('Fehler: %d',
     'Warnungen: %d'),
    ('Errors: %d',
     'Warnings: %d'));

{ TAtlasTabMarkStrings }

class function TAtlasTabMarkStrings.Text(AId: TAtlasTabMarkTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTabMarkStrings.Tip(const ACounts: TAtlasTabCounts): string;
begin
  Result := '';
  if ACounts.Errors > 0 then
  begin
    Result := Format(Text(TAtlasTabMarkTextId.Errors), [ACounts.Errors]);
  end;
  if ACounts.Warnings > 0 then
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Format(Text(TAtlasTabMarkTextId.Warnings), [ACounts.Warnings]);
  end;
end;

end.
