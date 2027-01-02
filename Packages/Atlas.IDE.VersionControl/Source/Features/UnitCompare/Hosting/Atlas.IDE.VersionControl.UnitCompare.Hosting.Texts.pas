/// <summary>Texte des Fensters „Atlas-Vergleich“ (#2055) auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasUnitCompareTextId = (
    Caption, BaseHead, BaseSvn, BaseBranch, BaseBranchPlain, BaseCommit, BaseTexts, OnlyChanges, HideMoved, GoToCode,
    Refresh, BranchPoint, BeforeCommit, WorkingCopy, UnitOne, UnitMany, UsesPlain, UsesIn, Rest, StateSame,
    StateMoved, StateUp, StateDown, StateChanged, StatePlace, StateAdded, StateRemoved, StateRenamed, StateRenamedOne,
    StateRenamedMany, UnitNew, UnitRemoved, UnitWaiting, UnitLines, UnitUnreadable, UnitSame, UnitRenamed,
    CountChanged, CountMoved, CountAdded, CountRemoved, CountRenamed, CountNewUnitOne, CountNewUnits,
    CountRemovedUnitOne, CountRemovedUnits,
    CountWaitingOne, CountWaiting, LinesAddedOne, LinesAdded, LinesRemovedOne, LinesRemoved, EntryLines, EntryLine,
    OldBroken, NewBroken, NoServer, NoAnswer, NotPascal, TextsReading, TextsOutdated, TextsLost, EmptySame, EmptySpace,
    EmptyParts, EmptyMovedOne, EmptyMoved, EmptyBranch, Loading, Comparing, NothingYet, NoUnit, NoVcs, NoBranchPoint,
    ToolMissing, TimedOut, LoginNeeded, ReadFailed, ShallowClone, Copy, PrevChange, NextChange, Base, Keys);

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasUnitCompareTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasUnitCompareTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitCompareTextId; const AArgs: array of const): string; static;
    /// <summary>AOne bei genau einem Stück, sonst AMany mit der Zahl ACount.</summary>
    class function Counted(AOne, AMany: TAtlasUnitCompareTextId; ACount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitCompareTextId] of string = (
    ('Atlas-Vergleich',
     'Letzter Commit (HEAD)',
     'Letzter Stand (BASE)',
     'Abzweigpunkt von %s',
     'Abzweigpunkt des Branchs',
     'Commit %s',
     'Verlauf: %s',
     'Nur Änderungen',
     'Verschobene ausblenden',
     'Zur Stelle',
     'Aktualisieren',
     'Abzweigpunkt %s',
     'vor %s',
     'Arbeitskopie',
     '1 Unit',
     '%d Units',
     'uses',
     'uses (%s)',
     'Übriges',
     'gleich',
     'verschoben',
     'verschoben ↑',
     'verschoben ↓',
     'geändert',
     'geändert, %s → %s',
     'neu',
     'entfernt',
     'umbenannt?',
     'umbenannt? (1 Stelle)',
     'umbenannt? (%d Stellen)',
     'neue Unit',
     'entfernte Unit',
     'wird verglichen …',
     'nur nach Zeilen: +%d −%d',
     'nicht lesbar',
     'keine Änderung an Klassen und Methoden',
     'vorher %s',
     '%d geändert',
     '%d verschoben',
     '%d neu',
     '%d entfernt',
     '%d umbenannt?',
     '1 neue Unit',
     '%d neue Units',
     '1 entfernte Unit',
     '%d entfernte Units',
     '1 Unit wird noch verglichen',
     '%d Units werden noch verglichen',
     '1 Zeile neu',
     '%d Zeilen neu',
     '1 Zeile entfernt',
     '%d Zeilen entfernt',
     '%s (Z. %d ↔ %d)',
     '%s (Z. %d)',
     'Der frühere Stand lässt sich nicht zerlegen (Zeile %d). Atlas zeigt den Vergleich nach Zeilen.',
     'Der neue Stand lässt sich nicht zerlegen (Zeile %d). Atlas zeigt den Vergleich nach Zeilen.',
     'Der Atlas-Server läuft nicht. Atlas zeigt den Vergleich nach Zeilen.',
     'Der Atlas-Server hat nicht geantwortet. Atlas zeigt den Vergleich nach Zeilen.',
     'Die Datei ist kein Pascal-Quelltext. Atlas zeigt den Vergleich nach Zeilen.',
     '%s · wird gelesen …',
     'Die Unit ist seit dem Vergleich geändert. Atlas zeigt sie ganz nach Zeilen; „Aktualisieren“ vergleicht neu.',
     'Der Text der Unit ließ sich nicht noch einmal lesen. „Aktualisieren“ vergleicht neu.',
     'Die Unit ist unverändert.',
     'An der Unit hat sich nur Leerraum geändert.',
     'An Klassen und Methoden hat sich nichts geändert.',
     '1 Eintrag ist nur verschoben. Ohne „Verschobene ausblenden“ steht er hier.',
     '%d Einträge sind nur verschoben. Ohne „Verschobene ausblenden“ stehen sie hier.',
     'Gegenüber dem Abzweigpunkt ist keine Unit geändert.',
     'Beide Stände werden gelesen …',
     'Beide Stände werden verglichen …',
     'Eine Unit im Editor öffnen und „Aktualisieren“ wählen.',
     'Im Editor ist keine Unit offen, die Atlas vergleichen kann.',
     'Die Unit liegt in keiner Arbeitskopie von Git oder SVN.',
     'Zum aktuellen Branch gibt es keinen Abzweigpunkt.',
     '%s wurde nicht gefunden (Tools › Optionen › Atlas › Versionsverwaltung).',
     '%s hat nicht rechtzeitig geantwortet.',
     '%s braucht eine Anmeldung am Server.',
     'Die Stände ließen sich nicht lesen.',
     'Der Stand davor fehlt, weil der Klon flach ist. „git fetch --unshallow“ holt ihn.',
     'Kopieren',
     'Vorige Änderung',
     'Nächste Änderung',
     'Stand',
     'Enter: zur Stelle im Editor · F7/F8: vorige/nächste Änderung · F5: aktualisieren'),
    ('Atlas compare',
     'Last commit (HEAD)',
     'Last update (BASE)',
     'Branch point from %s',
     'Branch point',
     'Commit %s',
     'History: %s',
     'Changes only',
     'Hide moved',
     'Go to code',
     'Refresh',
     'branch point %s',
     'before %s',
     'working copy',
     '1 unit',
     '%d units',
     'uses clause',
     'uses clause (%s)',
     'Everything else',
     'same',
     'moved',
     'moved ↑',
     'moved ↓',
     'changed',
     'changed, %s → %s',
     'new',
     'removed',
     'renamed?',
     'renamed? (1 place)',
     'renamed? (%d places)',
     'new unit',
     'removed unit',
     'comparing …',
     'by lines only: +%d −%d',
     'not readable',
     'no change to classes and methods',
     'was %s',
     '%d changed',
     '%d moved',
     '%d new',
     '%d removed',
     '%d renamed?',
     '1 new unit',
     '%d new units',
     '1 removed unit',
     '%d removed units',
     '1 unit still to compare',
     '%d units still to compare',
     '1 line new',
     '%d lines new',
     '1 line removed',
     '%d lines removed',
     '%s (l. %d ↔ %d)',
     '%s (l. %d)',
     'The earlier version cannot be parsed (line %d). Atlas shows the comparison by lines.',
     'The new version cannot be parsed (line %d). Atlas shows the comparison by lines.',
     'The Atlas server is not running. Atlas shows the comparison by lines.',
     'The Atlas server did not answer. Atlas shows the comparison by lines.',
     'The file is not Pascal source code. Atlas shows the comparison by lines.',
     '%s · reading …',
     'The unit has changed since the comparison. Atlas shows all of it by lines; “Refresh” compares again.',
     'The text of the unit could not be read again. “Refresh” compares again.',
     'The unit is unchanged.',
     'Only whitespace has changed in the unit.',
     'Nothing has changed in classes and methods.',
     '1 entry has only moved. It appears here without “Hide moved”.',
     '%d entries have only moved. They appear here without “Hide moved”.',
     'No unit has changed since the branch point.',
     'Reading both versions …',
     'Comparing both versions …',
     'Open a unit in the editor and choose “Refresh”.',
     'No unit that Atlas can compare is open in the editor.',
     'The unit is not in a Git or SVN working copy.',
     'The current branch has no branch point.',
     '%s was not found (Tools › Options › Atlas › Version control).',
     '%s did not answer in time.',
     '%s needs a login on the server.',
     'The versions could not be read.',
     'The version before is missing because the clone is shallow. “git fetch --unshallow” gets it.',
     'Copy',
     'Previous change',
     'Next change',
     'Version',
     'Enter: go to the code · F7/F8: previous/next change · F5: refresh'));

{ TAtlasUnitCompareTexts }

class function TAtlasUnitCompareTexts.Text(AId: TAtlasUnitCompareTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitCompareTexts.Fmt(AId: TAtlasUnitCompareTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasUnitCompareTexts.Counted(AOne, AMany: TAtlasUnitCompareTextId; ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := Text(AOne);
  end
  else
  begin
    Result := Fmt(AMany, [ACount]);
  end;
end;

end.
