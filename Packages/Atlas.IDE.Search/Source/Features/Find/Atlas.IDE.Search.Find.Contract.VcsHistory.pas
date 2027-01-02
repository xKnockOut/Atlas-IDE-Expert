/// <summary>Suche im Verlauf der Versionsverwaltung: Stand der Suche, Commits und Unterschied, die Fenster und Logik
/// teilen.</summary>
/// <remarks>
/// Suche im Verlauf der Versionsverwaltung (#2289, search.history.vcs) in der Suchleiste, Bereiche „Verlauf: Unit“ und
/// „Verlauf: Projekt“ (das ganze Repository): seit welchem Commit es den Suchtext gibt und wann er verschwand. Der
/// Server sucht in Zeitscheiben (atlas.server.searchHistory); der Stand wächst mit jeder Antwort und trägt, wo die
/// nächste fortsetzt. Nicht zu verwechseln mit dem Verlauf der Suchtexte im Suchfeld (TAtlasSearchHistory).</remarks>
unit Atlas.IDE.Search.Find.Contract.VcsHistory;

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wie weit die Suche ist: Open = es gibt noch ungeprüfte Commits, Finished = alle geprüft, NoVcs = keine
  /// Versionsverwaltung oder kein Git (Message), Failed = Server ohne Antwort oder git gescheitert.</summary>
  TAtlasVcsHistoryStatus = (Open, Finished, NoVcs, Failed);
  {$SCOPEDENUMS OFF}

  /// <summary>Datei eines Commits mit den Vorkommen, die er hinzugefügt bzw. entfernt hat.</summary>
  TAtlasVcsHistoryFile = record
    /// <summary>Relativ zur Wurzel der Arbeitskopie mit "/".</summary>
    Path: string;
    Added: Integer;
    Removed: Integer;
  end;

  /// <summary>Commit, der die Zahl der Vorkommen geändert hat.</summary>
  TAtlasVcsHistoryCommit = record
    Revision: string;
    /// <summary>„2026-10-03“.</summary>
    Date: string;
    Author: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    Added: Integer;
    Removed: Integer;
    /// <summary>Nur zwischen Dateien verschoben.</summary>
    Moved: Boolean;
    Files: TArray<TAtlasVcsHistoryFile>;
    /// <summary>Der Server hat nicht alle Vorkommen gezählt (Unterschied zu groß, Binärdatei); Added und Removed sind
    /// zu klein.</summary>
    Uncounted: Boolean;
    /// <summary>Nach diesem Commit gibt es den Suchtext seltener als davor.</summary>
    function Removes: Boolean;
    /// <summary>Index der Datei, in der sich die Zahl der Vorkommen am stärksten geändert hat; bei Gleichstand die
    /// erste, -1 ohne Dateien.</summary>
    function MainFile: Integer;
  end;

  /// <summary>Stand der Suche; Default() = noch nicht begonnen.</summary>
  TAtlasVcsHistoryState = record
    Status: TAtlasVcsHistoryStatus;
    /// <summary>Gefundene Commits, neueste zuerst.</summary>
    Commits: TArray<TAtlasVcsHistoryCommit>;
    /// <summary>Commit, ab dem die Suche rückwärts läuft; '' vor der ersten Antwort.</summary>
    Start: string;
    /// <summary>Geprüfte Commits und alle, die zur Suche gehören.</summary>
    Checked: Integer;
    Total: Integer;
    /// <summary>Commits im nächsten Stück laut Server; 0 vor der ersten Antwort.</summary>
    PartSize: Integer;
    /// <summary>Flacher Klon: Ältere Commits fehlen in der Arbeitskopie.</summary>
    Shallow: Boolean;
    /// <summary>Grund bei NoVcs und Failed in der Sprache des Servers; bei Failed '' ohne Antwort.</summary>
    Message: string;
    /// <summary>Hinweis des Servers zu dem, was die Suche nicht findet; '' ohne.</summary>
    Hint: string;
    /// <summary>In ANSI-Units können Treffer fehlen: Hint gilt auch, wenn es Commits gibt.</summary>
    AnsiMissed: Boolean;
    /// <summary>Index des jüngsten Commits, der den Suchtext entfernt hat; -1 ohne.</summary>
    function LastRemoved: Integer;
  end;

  /// <summary>Unterschied einer Datei in einem Commit.</summary>
  TAtlasVcsHistoryChange = record
    /// <summary>Der Server hat den Unterschied gelesen.</summary>
    Found: Boolean;
    /// <summary>Zeilen des vereinigten Diffs.</summary>
    Lines: TArray<string>;
    /// <summary>Zeile in Lines (0-basiert), an der der Suchtext dazukam oder verschwand.</summary>
    Line: Integer;
  end;

  /// <summary>Anfragen an den Server und seine Antworten; ohne eigenen Stand, threadsicher.</summary>
  IAtlasFindVcsHistory = interface
    ['{6E0B8C57-21D4-4A9B-8F0E-5C7A93D1B264}']
    /// <summary>Sucht der Bereich AScope im Verlauf der Versionsverwaltung?</summary>
    function IsHistory(AScope: TAtlasSearchScope): Boolean;
    /// <summary>Argumente für die nächste Zeitscheibe von ASliceMs Millisekunden der Suche AQuery ab AState. AUri:
    /// Datei im Editor, ihre Arbeitskopie wird durchsucht.</summary>
    function Arguments(const AQuery: TAtlasSearchQuery; const AUri: string; const AState: TAtlasVcsHistoryState;
      ASliceMs: Integer): string;
    /// <summary>Stand nach der Antwort AJson des Servers auf eine Zeitscheibe ('' = keine Antwort).</summary>
    function Take(const AState: TAtlasVcsHistoryState; const AJson: string): TAtlasVcsHistoryState;
    /// <summary>Ist die Suche mit AState zu Ende, sodass nur ein neuer Lauf noch etwas findet (fertig oder ohne
    /// Versionsverwaltung)? Eine angehaltene oder gescheiterte lässt sich fortsetzen.</summary>
    function IsOver(const AState: TAtlasVcsHistoryState): Boolean;
    /// <summary>Zeile der Trefferliste für einen Commit: Vorkommen, Kürzel, Datum, Autor, Nachricht. AMoved: Zusatz bei
    /// verschobenen Vorkommen; AWithFile: Pfad nennen, wenn es nur eine Datei ist.</summary>
    function CommitLine(const ACommit: TAtlasVcsHistoryCommit; const AMoved: string; AWithFile: Boolean): string;
    /// <summary>Zeile der Trefferliste für eine Datei unter ihrem Commit.</summary>
    function FileLine(const AFile: TAtlasVcsHistoryFile): string;
    /// <summary>Argumente für den Unterschied der Datei APath im Commit ARevision an der Stelle des Suchtexts.
    /// </summary>
    function ChangeArguments(const AQuery: TAtlasSearchQuery; const AUri, ARevision, APath: string): string;
    /// <summary>Unterschied aus der Antwort AJson.</summary>
    function ReadChange(const AJson: string): TAtlasVcsHistoryChange;
  end;

implementation

{ TAtlasVcsHistoryCommit }

function TAtlasVcsHistoryCommit.Removes: Boolean;
begin
  Result := Removed > Added;
end;

function TAtlasVcsHistoryCommit.MainFile: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Files) do
  begin
    if (Result < 0) or (Abs(Files[mIndex].Added - Files[mIndex].Removed) >
      Abs(Files[Result].Added - Files[Result].Removed)) then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasVcsHistoryState }

function TAtlasVcsHistoryState.LastRemoved: Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Commits) do
  begin
    if Commits[mIndex].Removes then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

end.
