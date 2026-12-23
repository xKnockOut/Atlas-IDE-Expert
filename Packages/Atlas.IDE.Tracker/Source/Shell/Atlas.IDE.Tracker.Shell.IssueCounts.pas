/// <summary>Teil „Issue-Hinweis an der unit-Zeile“ des Moduls Tracker: Dienst, Zeichner, Klick und Hooks.</summary>
/// <remarks>
/// Teil IssueCounts (#2440) des Moduls Tracker, Rolle Shell: baut den Dienst
/// (Atlas.IDE.Tracker.Issues.IdeUnitCounts) über „Meine Issues“ (Tracker und
/// Anbieter) und den vordersten Editor, dazu den Zeichner und den Klick
/// (Atlas.IDE.Tracker.Issues.IdeUnitIssues). Die Einstellung issues.counts.editor
/// prüft der Dienst je Takt, ein Umschalten wirkt ohne Neustart. Zeigt die Leiste
/// des Teils IssueMentions (#2139) etwas zur Datei oder ist der Hinweis dort
/// ausgeblendet (#628), bleibt er weg. Stop wartet auf laufende Arbeit; danach
/// erreicht nichts mehr das Modul (Regel 3). Hauptthread; nur die Abfragen laufen
/// im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueCounts;

interface

type
  /// <summary>Startet und beendet den Teil.</summary>
  TAtlasTrackerShellIssueCounts = class
  public
    /// <summary>Startet Dienst und Zeichner.</summary>
    class procedure Start; static;
    /// <summary>Beendet den Teil und wartet auf laufende Arbeit.</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Teil?</summary>
    class function Started: Boolean; static;
    /// <summary>„Jetzt abfragen“: Zahlen neu holen; ohne laufenden Teil nichts.</summary>
    class procedure Expire; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.CodeView,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Platform.Results.Window,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Contract.UnitCounts,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IdeUnitCounts,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.IdeUnitIssues,
  Atlas.IDE.Tracker.Issues.Hosting.UnitCountLens,
  Atlas.IDE.Tracker.Shell.IssueLists,
  Atlas.IDE.Tracker.Shell.IssuesLink,
  Atlas.IDE.Tracker.Shell.Mentions;

const
  /// <summary>Befehl der Willkommensseite: Atlas-Startseite zeigen.</summary>
  cWelcomeStart = 'Atlas.WelcomeStart';
  /// <summary>So lange wartet Stop höchstens auf laufende Arbeit.</summary>
  cStopWaitMs = 1000;

var
  /// <summary>Gezeichnete Elemente von Base (#628); nil ohne.</summary>
  GElements: IAtlasEditorElements;
  /// <summary>Hintergrundarbeit des Teils.</summary>
  GJobs: TAtlasBackgroundJobs;
  /// <summary>Dienst; nil, solange der Teil nicht läuft.</summary>
  GCounts: TAtlasIdeUnitCounts;
  /// <summary>Hält GCounts.</summary>
  GCountsRef: IAtlasUnitCounts;
  /// <summary>Klick auf den Hinweis.</summary>
  GIssues: TAtlasIdeUnitIssues;
  /// <summary>Zeichner.</summary>
  GLens: TAtlasUnitCountLens;

/// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False nach dem Stopp.</summary>
function RunJob(const AWork, ADone: TProc): Boolean;
begin
  Result := (GJobs <> nil) and GJobs.Run(AWork, ADone);
end;

{ Hooks des Dienstes }

/// <summary>Datei im vordersten Editor; '' ohne und wenn Designer oder Willkommensseite ihn verdecken.</summary>
function FileInFront: string;
begin
  Result := '';
  if TAtlasIdeCodeView.InFront then
  begin
    Result := TAtlasEditorBuffer.ActiveFileName;
  end;
end;

/// <summary>Zeigt die Leiste „Offene Issues“ (#2139) etwas zu AFileName, oder ist der Hinweis dort ausgeblendet?
/// </summary>
function Covered(AFileName: string): Boolean;
var
  mMentions: IAtlasIssueMentions;
  mBar: TAtlasMentionBar;
begin
  mMentions := TAtlasTrackerShellMentions.Current;
  Result := (mMentions <> nil) and mMentions.BarOf(AFileName, mBar) or
    (GElements <> nil) and GElements.FileHidden(TAtlasDrawnElement.IssueCounts, AFileName);
end;

/// <summary>Klick auf den Hinweis: Issues zu AUnit zeigen.</summary>
procedure OpenIssues(ATarget: TAtlasTrackerTarget; AUnit: string);
begin
  if GIssues <> nil then
  begin
    GIssues.Show(ATarget, AUnit);
  end;
end;

/// <summary>Was der Dienst von „Meine Issues“ und dem Editor braucht.</summary>
function ServiceHooks: TAtlasUnitCountHooks;
begin
  Result.FileInFront := FileInFront;
  Result.Covered := Covered;
  Result.Target := TAtlasTrackerShellLink.Target;
  Result.Provider := TAtlasTrackerShellLink.Provider;
  Result.Transport := TAtlasTrackerShellLink.Transport;
  Result.Run := RunJob;
  Result.Changed :=
    procedure
    begin
      TAtlasUnitCountLens.Invalidate;
    end;
  Result.Open := OpenIssues;
end;

{ Hooks des Klicks }

/// <summary>Läuft die Willkommensseite, und ist sie eingeschaltet?</summary>
function WelcomeShown: Boolean;
var
  mBoard: IAtlasWelcomeBoard;
begin
  Result := TAtlasSettings.Current.WelcomePage and
    TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasWelcomeBoard, mBoard);
end;

/// <summary>Was „Meine Issues“ gerade zeigt.</summary>
function PlaceNow: TAtlasUnitIssuesPlace;
var
  mSession: TAtlasIdeIssues;
begin
  Result.Combined := False;
  Result.Target := TAtlasTrackerTarget.Create('', '', '', '');
  mSession := TAtlasTrackerShellLink.Session;
  Result.Shown := (mSession <> nil) and WelcomeShown and TAtlasIdeIssuesTargets.Active;
  if Result.Shown then
  begin
    Result.Combined := mSession.Context.Selection.AllMode;
    Result.Target := mSession.Context.TargetOf(mSession.Context.Selection.CurrentProject);
  end;
end;

/// <summary>„Meine Issues“ auf AIssues beschränken und die Startseite zeigen.</summary>
procedure ShowFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  if TAtlasTrackerShellLink.Session <> nil then
  begin
    TAtlasTrackerShellLink.Session.Commands.SetFilter(ACaption, AIssues);
    TAtlasIdeHost.ExecuteCommand(cWelcomeStart);
  end;
end;

/// <summary>Zeigt AIssues als Liste AList im Ergebnisfenster.</summary>
procedure ShowRows(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>);
begin
  TAtlasIdeResultsWindow.ShowIssues(ATitle, AList, AIssues);
end;

/// <summary>Was der Klick von „Meine Issues“ und dem Ergebnisfenster braucht.</summary>
function IssueHooks: TAtlasUnitIssuesHooks;
begin
  Result.Provider := TAtlasTrackerShellLink.Provider;
  Result.Transport := TAtlasTrackerShellLink.Transport;
  Result.Run := RunJob;
  Result.Place := PlaceNow;
  Result.ShowFilter := ShowFilter;
  Result.ShowList := ShowRows;
  Result.ShowIssue := TAtlasTrackerShellLink.ShowIssue;
end;

/// <summary>Klick im Ergebnisfenster auf das Issue AId der Liste AList.</summary>
procedure IssueOpen(AList, AId: Integer);
begin
  TAtlasGuard.Run(TAtlasFeature.IssueCounts,
    procedure
    begin
      if GIssues <> nil then
      begin
        GIssues.IssueOpen(AList, AId);
      end;
    end);
end;

{ TAtlasTrackerShellIssueCounts }

class procedure TAtlasTrackerShellIssueCounts.Start;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorElements, GElements) then
  begin
    GElements := nil;
  end;
  GJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.IssueCounts);
  GCounts := TAtlasIdeUnitCounts.Create(ServiceHooks);
  GCountsRef := GCounts;
  GIssues := TAtlasIdeUnitIssues.Create(IssueHooks, cAtlasUnitCountLists);
  TAtlasTrackerIssueLists.Use(TAtlasIssueListOwner.UnitCounts, IssueOpen, nil);
  GLens := TAtlasUnitCountLens.Create(GCountsRef, GElements);
  GCounts.Start;
end;

class procedure TAtlasTrackerShellIssueCounts.Stop;
begin
  if GCounts = nil then
  begin
    Exit;
  end;
  GCounts.Stop;
  if GJobs <> nil then
  begin
    GJobs.Stop(cStopWaitMs);
  end;
  FreeAndNil(GLens);
  TAtlasTrackerIssueLists.Use(TAtlasIssueListOwner.UnitCounts, nil, nil);
  FreeAndNil(GIssues);
  GCounts := nil;
  GCountsRef := nil;
  FreeAndNil(GJobs);
  GElements := nil;
  // Der Editor zeigte den Hinweis sonst bis zum nächsten Bildlauf.
  TAtlasUnitCountLens.Invalidate;
end;

class function TAtlasTrackerShellIssueCounts.Started: Boolean;
begin
  Result := GCounts <> nil;
end;

class procedure TAtlasTrackerShellIssueCounts.Expire;
begin
  if GCounts <> nil then
  begin
    GCounts.Expire;
  end;
end;

end.
