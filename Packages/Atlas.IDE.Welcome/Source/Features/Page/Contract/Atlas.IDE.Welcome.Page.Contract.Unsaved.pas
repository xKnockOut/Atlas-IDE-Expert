/// <summary>Vertrag des Bereichs „Nicht gesichert“ zwischen Shell und Feature.</summary>
/// <remarks>
/// „Nicht gesichert“ (#762): Was die Shell vom Feature braucht, ohne dessen Logik selbst einzubinden. Umgesetzt
/// in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Unsaved;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract;

const
  /// <summary>Obergrenze der Stunden-Einstellungen (ein Jahr).</summary>
  cAtlasUnsavedMaxHours = 8760;
  /// <summary>Zeitlimit je Aufruf der Versionsverwaltung.</summary>
  cAtlasUnsavedCallTimeoutMs = 1000;
  /// <summary>Zeitlimit für git push.</summary>
  cAtlasUnsavedPushTimeoutMs = 120000;

type
  /// <summary>Arten nicht gesicherter Arbeit.</summary>
  TAtlasUnsavedKinds = set of TAtlasUnsavedKind;

  TAtlasUnsavedIgnore = record
    Kind: TAtlasUnsavedKind;
    /// <summary>Bis dahin ausgeblendet (UTC).</summary>
    UntilUtc: TDateTime;
  end;

  /// <summary>Stand eines Projekts (Abschnitt "unsaved" der Zusammenfassung).</summary>
  TAtlasUnsavedState = record
    Known: Boolean;
    /// <summary>Zeitpunkt der Abfrage (UTC).</summary>
    At: TDateTime;
    /// <summary>"git", "svn" oder "none".</summary>
    Kind: string;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Aktueller Branch bzw. SVN-Pfad.</summary>
    Branch: string;
    Items: TArray<TAtlasUnsavedItem>;
    Ignored: TArray<TAtlasUnsavedIgnore>;
    /// <summary>Arten, die die Abfrage vollständig geliefert hat (wird nicht gespeichert).</summary>
    Queried: TAtlasUnsavedKinds;
    /// <summary>Leerer, unbekannter Stand.</summary>
    class function Empty: TAtlasUnsavedState; static;
    /// <summary>Bekannter Stand einer Git- oder SVN-Arbeitskopie?</summary>
    function InWorkingCopy: Boolean;
    /// <summary>Eintrag der Art AKind; False und ein leerer Eintrag, wenn es keinen gibt.</summary>
    function Find(AKind: TAtlasUnsavedKind; out AItem: TAtlasUnsavedItem): Boolean;
    /// <summary>Ausgeblendet bis (UTC); 0 = nicht ausgeblendet.</summary>
    function IgnoredUntil(AKind: TAtlasUnsavedKind): TDateTime;
  end;

  /// <summary>Ein Projekt der Liste mit seinem Stand.</summary>
  TAtlasUnsavedProject = record
    Project: string;
    State: TAtlasUnsavedState;
    /// <summary>In dieser Sitzung abgefragt; sonst gilt der gespeicherte Stand.</summary>
    Fresh: Boolean;
    /// <summary>Abfrage läuft gerade.</summary>
    Querying: Boolean;
  end;

  TAtlasUnsavedOptions = record
    MinAgeHours: Integer;
    WarnHours: Integer;
    AlertHours: Integer;
    /// <summary>Schwellen: Mindestalter, Warnung und Alarm in Stunden.</summary>
    class function Create(AMinAgeHours, AWarnHours, AAlertHours: Integer): TAtlasUnsavedOptions; static;
  end;

  /// <summary>Änderungszeit einer Datei in UTC; False, wenn es sie nicht gibt.</summary>
  TAtlasUnsavedFileTime = reference to function(const AFileName: string; out AUtc: TDateTime): Boolean;

  /// <summary>True, sobald das Zeitlimit der Abfrage erreicht ist.</summary>
  TAtlasUnsavedExpired = reference to function: Boolean;

  /// <summary>Anfrage für IAtlasUnsavedRules.Probe: Projektordner, Zeitpunkt (UTC), Änderungszeiten und
  /// Zeitlimit (beide dürfen nil sein) sowie vcs.externals.show (#1292).</summary>
  TAtlasUnsavedQuery = record
    Folder: string;
    NowUtc: TDateTime;
    FileTime: TAtlasUnsavedFileTime;
    Expired: TAtlasUnsavedExpired;
    /// <summary>Änderungen und Konflikte je Arbeitskopie aufteilen (Places), mit einer weiteren lokalen Abfrage
    /// (svn status bzw. git submodule status).</summary>
    WorkingCopies: Boolean;
    /// <summary>Abfrage für den Ordner AFolder zur Zeit ANowUtc mit Dateizeit und Ablaufprüfung; ohne
    /// Arbeitskopien.</summary>
    class function Create(const AFolder: string; ANowUtc: TDateTime; const AFileTime: TAtlasUnsavedFileTime;
      const AExpired: TAtlasUnsavedExpired): TAtlasUnsavedQuery; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Text einer Änderung unter „Ansehen“: neu, unversioniert, gelöscht, umbenannt, Konflikt, geändert.
  /// </summary>
  TAtlasUnsavedChangeText = (Added, Untracked, Deleted, Renamed, Conflicted, Modified);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Branch zum Pushen mit Ziel und Commits („Push …“).</summary>
  TAtlasUnsavedPush = record
    Branch: string;
    Remote: string;
    /// <summary>Ziel auf dem Remote, z. B. "refs/heads/main".</summary>
    RemoteRef: string;
    /// <summary>Als verfolgten Branch eintragen (Branch ohne Upstream).</summary>
    SetUpstream: Boolean;
    /// <summary>Neueste zuerst, höchstens TAtlasWelcomeUnsaved.cPushListMax.</summary>
    Commits: TArray<TAtlasVcsCommit>;
    /// <summary>Es gibt mehr Commits als aufgeführt.</summary>
    More: Boolean;
    /// <summary>Ziel als Text, z. B. "origin/main".</summary>
    function Target: string;
  end;

  /// <summary>Bereich „Nicht gesichert“: Stand abfragen, zusammenführen, speichern und anzeigen.</summary>
  IAtlasUnsavedRules = interface
    ['{335EDB4D-764F-553E-87F9-87689A0ECCA3}']
    /// <summary>Änderungen und Konflikte unterhalb von AFolder ('' = alle).</summary>
    function ChangesBelow(const AChanges: TArray<TAtlasVcsChange>; const AFolder: string): TArray<TAtlasVcsChange>;
    /// <summary>Stand der Arbeitskopie nach AQuery abfragen (startet Prozesse: nur im Hintergrund); False bei
    /// Fehler.</summary>
    function Probe(const AVcs: IAtlasVersionControl; const AQuery: TAtlasUnsavedQuery;
      out AState: TAtlasUnsavedState): Boolean;
    /// <summary>Neues Ergebnis mit dem gespeicherten Stand zusammenführen: nicht abgefragte Arten und
    /// unbekanntes Alter aus AOld (sonst ANowUtc), Ignorieren aus AOld ohne abgelaufene.</summary>
    function Merge(const AOld, ANew: TAtlasUnsavedState; ANowUtc: TDateTime): TAtlasUnsavedState;
    /// <summary>Zeilen aller Projekte: ohne Projekte ohne Versionsverwaltung, ohne zu junge und ignorierte,
    /// repositoryweite Arten einmal je Arbeitskopie, älteste zuerst.</summary>
    function View(const AProjects: TArray<TAtlasUnsavedProject>; ANowUtc: TDateTime;
      const AOptions: TAtlasUnsavedOptions): TAtlasUnsavedView;
    /// <summary>„Ignorieren bis morgen“: Beginn des nächsten Tages zu ANowLocal (Ortszeit).</summary>
    function Tomorrow(ANowLocal: TDateTime): TDateTime;
    /// <summary>AKind bis AUntilUtc ausblenden.</summary>
    procedure Ignore(var AState: TAtlasUnsavedState; AKind: TAtlasUnsavedKind; AUntilUtc: TDateTime);
    /// <summary>Abschnitt "unsaved" aus der Zusammenfassung; False ohne.</summary>
    function Read(const ASummary: TAtlasProjectSummary; out AState: TAtlasUnsavedState): Boolean;
    /// <summary>Abschnitt "unsaved" in die Zusammenfassung (über Raw; TAtlasProjectSummaries.ToJson behält
    /// ihn).</summary>
    procedure Write(var ASummary: TAtlasProjectSummary; const AState: TAtlasUnsavedState);
    /// <summary>Was „Push …“ für AItem pushen würde (startet Prozesse: nur im Hintergrund). Commits: Branches
    /// mit Upstream und Vorsprung auf ihren Upstream. NoUpstream: auf das Remote des Branchs, sonst das
    /// einzige Remote oder "origin", mit --set-upstream; ohne solches Remote entfällt der Branch.</summary>
    function PushPlans(const ALocal: IAtlasVcsLocalWork; const AItem: TAtlasUnsavedItem;
      out APlans: TArray<TAtlasUnsavedPush>): TAtlasVcsOutcome;
    /// <summary>Mit hideWhenClean erscheint oder verschwindet der Bereich: AWasVisible (zuletzt gezeigt) gleich
    /// AClean (jetzt nichts offen) heißt neu einrichten statt nur neu zeichnen.</summary>
    function Reorder(AOn, AHideWhenClean, AWasVisible, AClean: Boolean): Boolean;
    /// <summary>Projekt neu abfragen: AForce, nie abgefragt (AKnown False) oder letzte Abfrage ALast zu lange
    /// her.</summary>
    function Due(AForce, AKnown: Boolean; ALast, ANow: UInt64): Boolean;
    /// <summary>Abfrage seit AStarted läuft noch (längstens bis zur Obergrenze).</summary>
    function Running(AKnown: Boolean; AStarted, ANow: UInt64): Boolean;
    /// <summary>Zeitlimit einer Abfrage seit AStarted um.</summary>
    function TimedOut(AStarted, ANow: UInt64): Boolean;
    /// <summary>Ergebnis von Push AIndex; fehlt es, gilt er als misslungen.</summary>
    function OutcomeAt(const AOutcomes: TArray<TAtlasVcsOutcome>; AIndex: Integer): TAtlasVcsOutcome;
    /// <summary>Text zur Art der Änderung AKind (neu, unversioniert, gelöscht, geändert …).</summary>
    function ChangeText(AKind: TAtlasVcsChangeKind): TAtlasUnsavedChangeText;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Präfix eines Zweigs im Ziel eines Push.</summary>
  cHeadsPrefix = 'refs/heads/';

{ TAtlasUnsavedState }

class function TAtlasUnsavedState.Empty: TAtlasUnsavedState;
begin
  Result := Default(TAtlasUnsavedState);
end;

function TAtlasUnsavedState.InWorkingCopy: Boolean;
begin
  Result := Known and (SameText(Kind, 'git') or SameText(Kind, 'svn'));
end;

function TAtlasUnsavedState.Find(AKind: TAtlasUnsavedKind; out AItem: TAtlasUnsavedItem): Boolean;
var
  mItem: TAtlasUnsavedItem;
begin
  AItem := TAtlasUnsavedItem.Create(AKind, 0);
  Result := False;
  for mItem in Items do
  begin
    if mItem.Kind = AKind then
    begin
      AItem := mItem;
      Exit(True);
    end;
  end;
end;

function TAtlasUnsavedState.IgnoredUntil(AKind: TAtlasUnsavedKind): TDateTime;
var
  mEntry: TAtlasUnsavedIgnore;
begin
  Result := 0;
  for mEntry in Ignored do
  begin
    if (mEntry.Kind = AKind) and (mEntry.UntilUtc > Result) then
    begin
      Result := mEntry.UntilUtc;
    end;
  end;
end;

{ TAtlasUnsavedOptions }

class function TAtlasUnsavedOptions.Create(AMinAgeHours, AWarnHours, AAlertHours: Integer): TAtlasUnsavedOptions;
begin
  Result.MinAgeHours := AMinAgeHours;
  Result.WarnHours := AWarnHours;
  Result.AlertHours := AAlertHours;
end;

{ TAtlasUnsavedQuery }

class function TAtlasUnsavedQuery.Create(const AFolder: string; ANowUtc: TDateTime;
  const AFileTime: TAtlasUnsavedFileTime; const AExpired: TAtlasUnsavedExpired): TAtlasUnsavedQuery;
begin
  Result.Folder := AFolder;
  Result.NowUtc := ANowUtc;
  Result.FileTime := AFileTime;
  Result.Expired := AExpired;
  Result.WorkingCopies := False;
end;

{ TAtlasUnsavedPush }

function TAtlasUnsavedPush.Target: string;
var
  mName: string;
begin
  mName := RemoteRef;
  if Copy(mName, 1, Length(cHeadsPrefix)) = cHeadsPrefix then
  begin
    mName := Copy(mName, Length(cHeadsPrefix) + 1, MaxInt);
  end;
  Result := Remote + '/' + mName;
end;

end.
