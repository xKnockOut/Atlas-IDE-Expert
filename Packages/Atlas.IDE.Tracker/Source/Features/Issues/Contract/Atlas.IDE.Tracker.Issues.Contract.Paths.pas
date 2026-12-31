/// <summary>Vorschläge für die Ordner einer Projektzuordnung (#1926) als Daten zwischen Steuerung und Dialog, ohne
/// VCL.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Paths;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Warum ein Ordner vorgeschlagen wird.</summary>
  TAtlasTrackerPathReason = (Project, External, Submodule, Group, Remote, Worktree);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Fund für die Liste im Dialog.</summary>
  TAtlasTrackerPathSuggestion = record
    /// <summary>Wurzel der Arbeitskopie, ohne „\“ am Ende.</summary>
    Folder: string;
    /// <summary>"git" bzw. "svn".</summary>
    Kind: string;
    Reason: TAtlasTrackerPathReason;
    /// <summary>Was den Fund belegt: Name der .groupproj, Ordner mit svn:externals bzw. die origin-Adresse.
    /// </summary>
    Detail: string;
    /// <summary>Vorbelegung des Hakens: sicher zugehörig (Projekt, External, Submodul, origin) ja, sonst nein.
    /// </summary>
    Checked: Boolean;
  end;

  /// <summary>Regeln für „Vorschlagen …“: Funde sammeln, Gruppen und Repositorys lesen; ohne eigenen Zustand.
  /// </summary>
  IAtlasTrackerPathSuggestions = interface
    ['{E2E703CB-F1CE-45B6-B4C8-69FE519199E2}']
    /// <summary>Gilt AProject (Tracker-Projekt der Zeile) als GitHub "owner/repo"?</summary>
    function IsOwnerRepo(const AProject: string): Boolean;
    /// <summary>Pfad einer .dproj bzw. .groupproj aus einem Wert der Liste „Wieder öffnen“ der IDE; '' ohne.</summary>
    function RecentProjectOf(const AValue: string): string;
    /// <summary>Projekte aus dem Text AText der Gruppe AGroupFile, absolut zu deren Ordner.</summary>
    function GroupProjects(const AGroupFile, AText: string): TArray<string>;
    /// <summary>Ordner AFolder mit Art, Grund und Beleg anhängen, wenn er weder schon in AList noch in AKnown
    /// (schon hinterlegt) steht.</summary>
    procedure Add(var AList: TArray<TAtlasTrackerPathSuggestion>; const AFolder, AKind: string;
      AReason: TAtlasTrackerPathReason; const ADetail: string; const AKnown: TArray<string>);
    /// <summary>Git-Arbeitskopie des Projekts AProject anhängen, wenn deren origin auf AOwnerRepo zeigt.</summary>
    procedure AddOrigin(var AList: TArray<TAtlasTrackerPathSuggestion>; const AProject, AOwnerRepo, AKind: string;
      const AKnown: TArray<string>);
  end;

implementation

end.
