/// <summary>Titel zu den Issues, die eine Unit erwähnen: Filter in „Meine Issues“ und Ergebnisfenster.</summary>
/// <remarks>
/// Für den Klick auf den Hinweis aus issues.counts.editor (#2440). Eigene kleine
/// Unit; Atlas.IDE.Tracker.Issues.Internals.Texts ist voll.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.UnitIssueTexts;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Titel; „%s“ ist die Unit, „%d“ die Anzahl.</summary>
  TAtlasUnitIssueTextId = (Filter, FilterFirst, ListFound, ListFirst, ListNone, ListFailed);
{$SCOPEDENUMS OFF}

  /// <summary>Titel in der Sprache der Oberfläche.</summary>
  TAtlasUnitIssueTexts = class
  public
    /// <summary>Text AId mit seinen Platzhaltern.</summary>
    class function Text(AId: TAtlasUnitIssueTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitIssueTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Titel je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasUnitIssueTextId] of string = (
    ('Issues zu %s',
     'Issues zu %s (die ersten %d)',
     'Offene Issues, die %s erwähnen: %d',
     'Offene Issues, die %s erwähnen: die ersten %d',
     'Kein offenes Issue erwähnt %s',
     'Issues zu %s nicht abrufbar: %s'),
    ('Issues for %s',
     'Issues for %s (the first %d)',
     'Open issues that mention %s: %d',
     'Open issues that mention %s: the first %d',
     'No open issue mentions %s',
     'Issues for %s not available: %s'));

{ TAtlasUnitIssueTexts }

class function TAtlasUnitIssueTexts.Text(AId: TAtlasUnitIssueTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitIssueTexts.Fmt(AId: TAtlasUnitIssueTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
