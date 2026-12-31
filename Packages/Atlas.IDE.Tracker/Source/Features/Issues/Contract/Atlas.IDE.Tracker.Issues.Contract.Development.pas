/// <summary>Vertrag des Reiters „Entwicklung“: Branches, Units, Projekte, Anfrage, Ergebnis und Diff einer
/// Datei.</summary>
/// <remarks>
/// Reiter „Entwicklung“ (#1269): Branches, Units, Projekte, Anfrage und Ergebnis der Suche, Diff einer Datei.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Development;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Branch zum Issue; lokal und entfernt gleichen Namens zusammen.</summary>
  TAtlasIssueBranch = record
    /// <summary>Name ohne Remote, zum Wechseln ("feature/753-x"; SVN: Name unter ^/branches).</summary>
    Name: string;
    /// <summary>Entfernter Name ("origin/feature/753-x"); '' ohne. SVN: wie Name.</summary>
    RemoteName: string;
    Local: Boolean;
    Remote: Boolean;
    /// <summary>Die Arbeitskopie steht auf diesem Branch.</summary>
    Current: Boolean;
    /// <summary>Basis des Vergleichs ("main", "origin/main"); '' ohne.</summary>
    Base: string;
    /// <summary>Commits vor bzw. hinter der Basis; -1 unbekannt (SVN, keine Basis).</summary>
    Ahead: Integer;
    Behind: Integer;
    /// <summary>Letzter Commit (UTC); 0 unbekannt.</summary>
    TipDate: TDateTime;
    /// <summary>Beim Tracker mit dem Issue verknüpft (#2138).</summary>
    Linked: Boolean;
  end;

  /// <summary>Geänderte Datei in der Vereinigung aller Commits.</summary>
  TAtlasIssueUnit = record
    /// <summary>Vollständiger Pfad in der Arbeitskopie.</summary>
    Path: string;
    /// <summary>Der jüngste Commit hat die Datei gelöscht.</summary>
    Deleted: Boolean;
    /// <summary>In so vielen Commits geändert.</summary>
    Commits: Integer;
  end;

  /// <summary>Dateien eines Projekts.</summary>
  TAtlasIssueUnitGroup = record
    /// <summary>Anzeigename des Projekts; '' = keinem Projekt zugeordnet.</summary>
    Project: string;
    /// <summary>Projektdatei (.dproj); '' ohne.</summary>
    ProjectFile: string;
    /// <summary>Nach Pfad sortiert.</summary>
    Units: TArray<TAtlasIssueUnit>;
  end;

  /// <summary>Projekt der Projektgruppe für die Zuordnung der Dateien.</summary>
  TAtlasIssueProject = record
    Name: string;
    FileName: string;
    /// <summary>Ordner der Projektdatei ohne Trenner am Ende.</summary>
    Folder: string;
    /// <summary>Dateien des Projekts (Module), vollständige Pfade.</summary>
    Files: TArray<string>;
    /// <summary>Projekt AFileName mit seinen Dateien; Name ist der Dateiname ohne Endung.</summary>
    class function Create(const AFileName: string; const AFiles: TArray<string>): TAtlasIssueProject; static;
  end;

  /// <summary>Was gesucht wird.</summary>
  TAtlasIssueDevelopmentRequest = record
  public const
    /// <summary>Höchstens so viele Commits bzw. Branches.</summary>
    cDefaultMaxCommits = 200;
    cMaxBranches = 10;
  public
    /// <summary>Anbieter des Trackers ("github", "youtrack").</summary>
    Provider: string;
    /// <summary>Projekt im Tracker (YouTrack-Kürzel, GitHub "owner/repo"); für die Kennung im Branch-Namen.</summary>
    Project: string;
    /// <summary>Kennung wie im Tracker ("#753", "ATL-123").</summary>
    Key: string;
    /// <summary>Basis-Branches in der Reihenfolge des Versuchs; leer = ohne Vergleich.</summary>
    Bases: TArray<string>;
    Projects: TArray<TAtlasIssueProject>;
    MaxCommits: Integer;
    /// <summary>Beim Tracker mit dem Issue verknüpfte Branches (#2138), Namen ohne Remote; leer ohne.</summary>
    Linked: TArray<string>;
    /// <summary>SVN: Hauptbranch, mit dem Branches verglichen werden; '' = ohne Vergleich.</summary>
    SvnBase: string;
    /// <summary>SVN: Ort der Branches (vcs.branch.svn.*); Create setzt die Vorgaben.</summary>
    Svn: TAtlasVcsSvnBranchOptions;
    /// <summary>Anfrage für das Issue AKey beim Anbieter AProvider im Projekt AProject.</summary>
    class function Create(const AProvider, AProject, AKey: string; const ABases: TArray<string>;
      const AProjects: TArray<TAtlasIssueProject>): TAtlasIssueDevelopmentRequest; static;
  end;

  /// <summary>Alles für den Reiter „Entwicklung“.</summary>
  TAtlasIssueDevelopment = record
    Key: string;
    VcsKind: TAtlasVcsKind;
    /// <summary>Ergebnis der Suche in der Versionsverwaltung (Ok, NoWorkingCopy, Disabled, ToolMissing …).</summary>
    VcsOutcome: TAtlasVcsOutcome;
    Branches: TArray<TAtlasIssueBranch>;
    /// <summary>Commits mit der Kennung, neueste zuerst.</summary>
    Commits: TArray<TAtlasVcsLogEntry>;
    /// <summary>Die Suche stieß an MaxCommits: Es kann ältere geben.</summary>
    Truncated: Boolean;
    Units: TArray<TAtlasIssueUnitGroup>;
    /// <summary>Teil des Trackers; TrackerLoaded False, wenn nicht abgefragt bzw. gescheitert (TrackerError).</summary>
    Tracker: TAtlasTrackerDevelopment;
    TrackerLoaded: Boolean;
    TrackerError: TAtlasCiFetchError;
    /// <summary>Zeitpunkt der Abfrage (UTC).</summary>
    Fetched: TDateTime;
    /// <summary>Leeres Ergebnis ohne Branches, Commits und Units.</summary>
    class function Empty: TAtlasIssueDevelopment; static;
    /// <summary>Anzahl der Dateien über alle Gruppen.</summary>
    function UnitCount: Integer;
  end;

  /// <summary>Datei mit Inhalt vor und nach einem Commit, für den Diff.</summary>
  TAtlasIssueFileDiff = record
    /// <summary>Anzeigename (relativer Pfad).</summary>
    Caption: string;
    Before: string;
    After: string;
  end;

  /// <summary>Wünsche der Ansicht an die IDE-Schicht.</summary>
  TAtlasIssueDevelopmentEvents = record
    /// <summary>Klick auf einen Commit: Diff zeigen.</summary>
    ShowDiff: TProc<TAtlasVcsLogEntry>;
    /// <summary>Doppelklick bzw. Eingabe auf einen Commit: erste geänderte Unit an der Stelle öffnen.</summary>
    OpenCommit: TProc<TAtlasVcsLogEntry>;
    SwitchBranch: TProc<TAtlasIssueBranch>;
    OpenUnit: TProc<TAtlasIssueUnit>;
    OpenPull: TProc<TAtlasTrackerPull>;
  end;

  /// <summary>Inhalt des Reiters „Entwicklung“ (#1269) im Fenster „Atlas-Issue“.</summary>
  IAtlasIssueDevelopmentView = interface
    /// <summary>Ladeanzeige statt Ergebnis zeigen.</summary>
    ['{76F81087-5F7A-4129-9293-1F082EDE2E1E}']
    procedure ShowLoading;
    /// <summary>Hinweis AText statt Ergebnis zeigen.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Ergebnis zeigen; ATrackerNote bzw. AVcsNote: Hinweis statt Pull Requests bzw. Branches ('' ohne).
    /// </summary>
    procedure ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote, AVcsNote: string);
    /// <summary>Diff eines Commits im Diff-Fenster zeigen.</summary>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
    /// <summary>Lesezugriff für Development.</summary>
    function GetDevelopment: TAtlasIssueDevelopment;
    /// <summary>Lesezugriff für HasDevelopment.</summary>
    function GetHasDevelopment: Boolean;
    /// <summary>Lesezugriff für Events.</summary>
    function GetEvents: TAtlasIssueDevelopmentEvents;
    /// <summary>Schreibzugriff für Events.</summary>
    procedure SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
    /// <summary>Zuletzt gezeigtes Ergebnis.</summary>
    property Development: TAtlasIssueDevelopment read GetDevelopment;
    /// <summary>Wurde schon ein Ergebnis gezeigt?</summary>
    property HasDevelopment: Boolean read GetHasDevelopment;
    /// <summary>Ereignisse der Ansicht (Diff, Commit öffnen, Branch wechseln, Unit, Pull Request).</summary>
    property Events: TAtlasIssueDevelopmentEvents read GetEvents write SetEvents;
  end;

implementation

class function TAtlasIssueProject.Create(const AFileName: string;
  const AFiles: TArray<string>): TAtlasIssueProject;
begin
  Result.FileName := AFileName;
  Result.Files := AFiles;
  Result.Name := ChangeFileExt(ExtractFileName(AFileName), '');
  Result.Folder := ExcludeTrailingPathDelimiter(ExtractFilePath(AFileName));
end;

class function TAtlasIssueDevelopmentRequest.Create(const AProvider, AProject, AKey: string;
  const ABases: TArray<string>; const AProjects: TArray<TAtlasIssueProject>): TAtlasIssueDevelopmentRequest;
begin
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Project := Trim(AProject);
  Result.Key := Trim(AKey);
  Result.Bases := ABases;
  Result.Projects := AProjects;
  Result.MaxCommits := cDefaultMaxCommits;
  Result.Linked := nil;
  Result.SvnBase := '';
  Result.Svn := TAtlasVcsSvnBranchOptions.Default;
end;

class function TAtlasIssueDevelopment.Empty: TAtlasIssueDevelopment;
begin
  Result := Default(TAtlasIssueDevelopment);
  Result.Branches := nil;
  Result.Commits := nil;
  Result.Units := nil;
  Result.Tracker := TAtlasTrackerDevelopment.Empty;
  Result.VcsOutcome := TAtlasVcsOutcome.NoWorkingCopy;
end;

function TAtlasIssueDevelopment.UnitCount: Integer;
var
  mGroup: TAtlasIssueUnitGroup;
begin
  Result := 0;
  for mGroup in Units do
  begin
    Inc(Result, Length(mGroup.Units));
  end;
end;

end.
