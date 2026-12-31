/// <summary>Was die Dienste zu Issue-Nennungen von der IDE brauchen: Haken und die Schnittstellen der Listen.</summary>
/// <remarks>
/// - TAtlasMentionHooks: Dienst „offene Issues nennen diese Unit“ (#2139).
/// - IAtlasMentionListing: Liste zur Datei im Editor; ihre Haken stehen in
///   Atlas.IDE.Tracker.Issues.Providers.MentionList.
/// - TAtlasUnitCountHooks: Zahl der Issues über der Unit (#2440).
/// - IAtlasUnitIssues: Klick auf diese Zahl; seine Haken stehen in Atlas.IDE.Tracker.Issues.Providers.UnitIssues.
/// Die Shell füllt die Haken; die Dienste liegen in den Providers des Features.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.MentionHooks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Tracker des aktiven Projekts; False ohne.</summary>
  TAtlasMentionTargetHook = reference to function(out ATarget: TAtlasTrackerTarget): Boolean;

  /// <summary>Transport zu ATarget mit dem Token aus dem Anmeldespeicher; nil ohne. Läuft im Hintergrund.</summary>
  TAtlasMentionTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;

  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False = nicht gestartet.</summary>
  TAtlasMentionRunHook = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Befehl ACommand an den laufenden Server, die Antwort im Hauptthread an ADone; False = keiner läuft.
  /// </summary>
  TAtlasMentionAskHook = reference to function(const ACommand, AArguments: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Leiste für AUnitName im Projekt AProject aus- (AHidden) oder einblenden und merken; False, wenn sich
  /// nichts ändert.</summary>
  TAtlasMentionHideHook = reference to function(const AProject, AUnitName: string; AHidden: Boolean): Boolean;

  /// <summary>Text von AFileName im Stand ACommit; False, wenn es ihn nicht gibt.</summary>
  TAtlasMentionFileAt = reference to function(const AFileName, ACommit: string; out AText: string): Boolean;

  /// <summary>Was der Dienst von „Meine Issues“, Server und Versionsverwaltung braucht; die Shell setzt alles.
  /// </summary>
  TAtlasMentionHooks = record
    /// <summary>Tracker des aktiven Projekts.</summary>
    Target: TAtlasMentionTargetHook;
    /// <summary>Anbieter zum Namen.</summary>
    Provider: TFunc<string, IAtlasTrackerProvider>;
    /// <summary>Transport mit Token (im Hintergrund).</summary>
    Transport: TAtlasMentionTransportHook;
    /// <summary>Datei des aktiven Projekts; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Ist die Leiste für die Unit dieses Projekts ausgeblendet?</summary>
    Hidden: TFunc<string, string, Boolean>;
    /// <summary>Leiste für eine Unit aus- oder einblenden und merken.</summary>
    Hide: TAtlasMentionHideHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasMentionRunHook;
    /// <summary>Befehl an den laufenden Server.</summary>
    Ask: TAtlasMentionAskHook;
    /// <summary>Leser für alte Stände der Dateien des Projekts (läuft im Hintergrund); liefert nil ohne.</summary>
    FilesOf: TFunc<string, TAtlasMentionFileAt>;
    /// <summary>Jetzt (UTC).</summary>
    NowUtc: TFunc<TDateTime>;
    /// <summary>Stand geändert (auch nach einer gescheiterten Abfrage); nil ohne Zuhörer.</summary>
    Changed: TProc;
  end;

  /// <summary>Liste der Issues zur Datei im Editor und ihre Klicks.</summary>
  IAtlasMentionListing = interface
    ['{8D2F6B14-3C7A-4E95-A0B8-51F9C3E27D64}']
    /// <summary>Liste zu AFileName zeigen ('' = keine Datei im Editor) und ihre Leiste wieder einblenden.</summary>
    procedure Show(const AFileName: string);
    /// <summary>Stand geändert: eine wartende Liste nachtragen, solange das Fenster sie noch zeigt.</summary>
    procedure Refresh;
    /// <summary>Klick auf das Issue AId der Liste AList: in der Vorschau zeigen.</summary>
    procedure IssueOpen(AList, AId: Integer);
    /// <summary>Doppelklick auf die Stelle AId der Liste AList: im Editor zeigen.</summary>
    procedure PlaceOpen(AList, AId: Integer);
  end;

  /// <summary>Was „Meine Issues“ gerade zeigt.</summary>
  TAtlasUnitIssuesPlace = record
    /// <summary>Willkommensseite und Bereich „Meine Issues“ sind eingeschaltet.</summary>
    Shown: Boolean;
    /// <summary>„Alle“ bzw. „Alle zusammen“: Ein Filter gilt dort nicht.</summary>
    Combined: Boolean;
    /// <summary>Tracker des gewählten Projekts, auch mit Abfrage.</summary>
    Target: TAtlasTrackerTarget;
  end;

  /// <summary>„Meine Issues“ auf AIssues beschränken und zeigen; ACaption steht in der Filterzeile.</summary>
  TAtlasUnitIssuesFilter = reference to procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);

  /// <summary>Klick auf „n Issues“: Issues zur Unit holen und zeigen.</summary>
  IAtlasUnitIssues = interface
    ['{C61E9A35-72D8-4F0B-9B4C-E8A7053D1F92}']
    /// <summary>Sucht bei ATarget die offenen Issues, die AUnit erwähnen, und zeigt sie.</summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AUnit: string);
    /// <summary>Klick auf das Issue AId der Liste AList: in der Vorschau zeigen.</summary>
    procedure IssueOpen(AList, AId: Integer);
  end;

  /// <summary>Was der Dienst von „Meine Issues“ und dem Editor braucht; die Shell setzt alles.</summary>
  TAtlasUnitCountHooks = record
    /// <summary>Datei im vordersten Editor; '' ohne oder wenn kein Quelltext vorn ist.</summary>
    FileInFront: TFunc<string>;
    /// <summary>Kein Hinweis für diese Datei: Die Leiste aus issues.mentions zeigt etwas, oder er ist dort
    /// ausgeblendet.</summary>
    Covered: TFunc<string, Boolean>;
    /// <summary>Tracker des aktiven Projekts.</summary>
    Target: TAtlasMentionTargetHook;
    /// <summary>Anbieter zum Namen.</summary>
    Provider: TFunc<string, IAtlasTrackerProvider>;
    /// <summary>Transport mit Token (im Hintergrund).</summary>
    Transport: TAtlasMentionTransportHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasMentionRunHook;
    /// <summary>Der Hinweis im vordersten Editor hat sich geändert: neu zeichnen.</summary>
    Changed: TProc;
    /// <summary>Klick: Issues zeigen, die beim Tracker die Unit erwähnen.</summary>
    Open: TProc<TAtlasTrackerTarget, string>;
  end;

implementation

end.
