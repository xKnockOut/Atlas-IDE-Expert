/// <summary>Teil „Offene Issues im Code“ des Moduls Tracker: Dienst, Leiste, Liste und ihre Hooks.</summary>
/// <remarks>
/// Teil IssueMentions (#2139) des Moduls Tracker, Rolle Shell: baut den Dienst
/// (Atlas.IDE.Tracker.Issues.IdeMentions) über „Meine Issues“ (Tracker, Anbieter, Zustand
/// je Projekt), den laufenden Server und die Versionsverwaltung, dazu die Leiste und den
/// Befehl. Die Marken im Editor zeichnet der Teil IssueLinks mit Current. Die Einstellung
/// issues.mentions prüft der Dienst je Takt, ein Umschalten wirkt ohne Neustart. Stop
/// wartet auf laufende Arbeit; danach erreicht nichts mehr das Modul (Regel 3).
/// Hauptthread; nur Abfrage, Auswertung und alte Dateistände laufen im Hintergrund.
/// </remarks>
unit Atlas.IDE.Tracker.Shell.Mentions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.IdeMyIssues;

type
  /// <summary>Startet und beendet den Teil und gibt Zugang zu ihm.</summary>
  TAtlasTrackerShellMentions = class
  public
    /// <summary>Zugang zum Tracker von Install bis Uninstall (nil löst); der Transport liest ihn im Hintergrund.
    /// </summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Startet Dienst, Leiste und Befehl; ASession liefert „Meine Issues“, solange es läuft (sonst nil).
    /// </summary>
    class procedure Start(const AScope: IAtlasModuleScope; const ASession: TFunc<TAtlasIdeIssues>); static;
    /// <summary>Beendet den Teil und wartet auf laufende Arbeit.</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Teil?</summary>
    class function Started: Boolean; static;
    /// <summary>Nennungen des aktiven Projekts; nil, solange der Teil nicht läuft oder issues.mentions aus ist.
    /// </summary>
    class function Current: IAtlasIssueMentions; static;
    /// <summary>Befehl Atlas.IssueMentions: Liste zur Unit im vordersten Editor.</summary>
    class procedure ShowList; static;
    /// <summary>Ist der Befehl sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Geänderte Einstellungen an die Leiste (Farben).</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Results.Model,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.Results.Window,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.IDE.Tracker.Issues.TrackerAccess,
  Atlas.IDE.Tracker.Issues.Vcs,
  Atlas.IDE.Tracker.Issues.MentionLines,
  Atlas.IDE.Tracker.Issues.IdeMentions,
  Atlas.IDE.Tracker.Issues.IdeMentionList,
  Atlas.IDE.Tracker.Issues.Hosting.MentionBar,
  Atlas.IDE.Tracker.Shell.IssueLists;

const
  /// <summary>Ordner der gemerkten Issues unter %LOCALAPPDATA%\Atlas.</summary>
  cFolder = 'issue-mentions';
  /// <summary>So lange wartet Stop höchstens auf laufende Arbeit.</summary>
  cStopWaitMs = 1000;

var
  GScope: IAtlasModuleScope;
  /// <summary>Zugang zum Tracker; der Transport liest ihn im Hintergrund.</summary>
  GAccess: IAtlasTrackerAccess;
  /// <summary>„Meine Issues“; liefert nil ohne.</summary>
  GSession: TFunc<TAtlasIdeIssues>;
  GJobs: TAtlasBackgroundJobs;
  GMentions: TAtlasIdeIssueMentions;
  /// <summary>Hält GMentions.</summary>
  GMentionsRef: IAtlasIssueMentions;
  GList: TAtlasIdeMentionList;
  GBar: TAtlasIdeMentionBar;

{ Hooks des Dienstes }

/// <summary>„Meine Issues“; nil, solange der Teil nicht läuft.</summary>
function ActiveSession: TAtlasIdeIssues;
begin
  Result := nil;
  if Assigned(GSession) then
  begin
    Result := GSession();
  end;
end;

/// <summary>Tracker des aktiven Projekts; False ohne.</summary>
function TargetNow(out ATarget: TAtlasTrackerTarget): Boolean;
var
  mSession: TAtlasIdeIssues;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  mSession := ActiveSession;
  Result := (mSession <> nil) and mSession.Commands.CodeTarget(ATarget);
end;

/// <summary>Anbieter AName; nil, wenn es ihn nicht gibt.</summary>
function ProviderOf(AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if GAccess <> nil then
  begin
    Result := GAccess.Provider(AName);
  end;
end;

/// <summary>Im Hintergrund: Token aus dem Anmeldespeicher, ohne Dialog; ohne Token kein Transport (kein Netz).
/// </summary>
function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := TAtlasTrackerAccess.TransportOver(GAccess, AProvider, ATarget);
end;

/// <summary>Gemerkter Stand (Verbergen) zu AProject; leer ohne „Meine Issues“.</summary>
function StateOf(AProject: string): TAtlasIssuesState;
begin
  Result := TAtlasIssuesState.Empty;
  if ActiveSession <> nil then
  begin
    Result := ActiveSession.Context.StateOf(AProject);
  end;
end;

/// <summary>Merkt AState zu AProject.</summary>
procedure SaveState(AProject: string; AState: TAtlasIssuesState);
begin
  if ActiveSession <> nil then
  begin
    ActiveSession.Context.SaveState(AProject, AState);
  end;
end;

/// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False nach dem Stopp.</summary>
function RunJob(const AWork, ADone: TProc): Boolean;
begin
  Result := (GJobs <> nil) and GJobs.Run(AWork, ADone);
end;

/// <summary>Serverbefehl im Bereich des Moduls; nach dem Abmelden kommt keine Antwort mehr an.</summary>
function AskServer(const ACommand, AArguments: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.IssueMentions, ACommand, AArguments, ATimeoutMs,
    ADone);
end;

/// <summary>Leser für den Stand ACommit einer Datei in der Arbeitskopie von AProject.</summary>
function FilesOf(AProject: string): TAtlasMentionFileAt;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasTrackerVcs.ForFolder(ExtractFileDir(AProject));
  Result :=
    function(const AFileName, ACommit: string; out AText: string): Boolean
    var
      mBytes: TBytes;
    begin
      AText := '';
      Result := mVcs.FileAt(AFileName, ACommit, mBytes) = TAtlasVcsOutcome.Ok;
      if Result then
      begin
        AText := TAtlasTextFile.Decode(mBytes).Text;
      end;
    end;
end;

/// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
function ProjectNow: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

/// <summary>Jetzt in UTC.</summary>
function UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Stand geändert: Eine Liste, die noch auf Issues wartet, kommt jetzt.</summary>
procedure MentionsChanged;
begin
  if GList <> nil then
  begin
    GList.Refresh;
  end;
end;

/// <summary>Was der Dienst von der IDE braucht.</summary>
function ServiceHooks: TAtlasMentionHooks;
begin
  Result.Target := TargetNow;
  Result.Provider := ProviderOf;
  Result.Transport := TransportOf;
  Result.Project := ProjectNow;
  Result.StateOf := StateOf;
  Result.SaveState := SaveState;
  Result.Run := RunJob;
  Result.Ask := AskServer;
  Result.FilesOf := FilesOf;
  Result.NowUtc := UtcNow;
  Result.Changed := MentionsChanged;
end;

{ Hooks der Liste }

/// <summary>Zeigt AIssues als Liste AList im Ergebnisfenster.</summary>
procedure ShowRows(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>);
begin
  TAtlasIdeResultsWindow.ShowIssues(ATitle, AList, AIssues);
end;

/// <summary>Zeigt das Issue AKey wie aus „Meine Issues“.</summary>
procedure ShowIssue(ATarget: TAtlasTrackerTarget; AKey: string);
begin
  if ActiveSession <> nil then
  begin
    ActiveSession.Commands.ShowIssue(ATarget, AKey);
  end;
end;

/// <summary>Text von AFileName, aus dem Editor oder von der Platte; '' ohne.</summary>
function TextOf(AFileName: string): string;
begin
  // Lässt sich die Datei nicht lesen, ist der Text leer.
  TAtlasIdeFiles.SourceText(AFileName, Result);
end;

/// <summary>Öffnet AFileName an der Zeile ALine (ab 1).</summary>
procedure GoToLine(AFileName: string; ALine: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, 0);
end;

/// <summary>Der laufende Dienst; nil ohne.</summary>
function CurrentMentions: IAtlasIssueMentions;
begin
  Result := TAtlasTrackerShellMentions.Current;
end;

/// <summary>Was die Liste von der IDE braucht.</summary>
function ListHooks: TAtlasMentionListHooks;
begin
  Result.Mentions := CurrentMentions;
  Result.ShowList := ShowRows;
  Result.ShowIssue := ShowIssue;
  Result.TextOf := TextOf;
  Result.GoToLine := GoToLine;
end;

/// <summary>Doppelklick im Ergebnisfenster auf das Issue AId der Liste AList.</summary>
procedure IssueOpen(AList, AId: Integer);
begin
  TAtlasGuard.Run(TAtlasFeature.IssueMentions,
    procedure
    begin
      if GList <> nil then
      begin
        GList.IssueOpen(AList, AId);
      end;
    end);
end;

/// <summary>Doppelklick im Ergebnisfenster auf die Stelle AId der Liste AList.</summary>
procedure PlaceOpen(AList, AId: Integer);
begin
  TAtlasGuard.Run(TAtlasFeature.IssueMentions,
    procedure
    begin
      if GList <> nil then
      begin
        GList.PlaceOpen(AList, AId);
      end;
    end);
end;

/// <summary>Liste zu AFileName, wenn der Befehl läuft.</summary>
procedure ShowListOf(AFileName: string);
begin
  if GList <> nil then
  begin
    GList.Show(AFileName);
  end;
end;

{ TAtlasTrackerShellMentions }

class procedure TAtlasTrackerShellMentions.UseAccess(const AAccess: IAtlasTrackerAccess);
begin
  GAccess := AAccess;
end;

class procedure TAtlasTrackerShellMentions.Start(const AScope: IAtlasModuleScope;
  const ASession: TFunc<TAtlasIdeIssues>);
begin
  GScope := AScope;
  GSession := ASession;
  GJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.IssueMentions);
  GMentions := TAtlasIdeIssueMentions.Create(ServiceHooks,
    TPath.Combine(TPath.Combine(TPath.GetCachePath, 'Atlas'), cFolder));
  GMentionsRef := GMentions;
  GList := TAtlasIdeMentionList.Create(ListHooks);
  TAtlasTrackerIssueLists.Use(TAtlasIssueListOwner.Mentions, IssueOpen, PlaceOpen);
  GBar := TAtlasIdeMentionBar.Create(CurrentMentions, ShowListOf);
  GMentions.Start;
end;

class procedure TAtlasTrackerShellMentions.Stop;
begin
  if GMentions <> nil then
  begin
    GMentions.Stop;
  end;
  if GJobs <> nil then
  begin
    GJobs.Stop(cStopWaitMs);
  end;
  FreeAndNil(GBar);
  TAtlasTrackerIssueLists.Use(TAtlasIssueListOwner.Mentions, nil, nil);
  FreeAndNil(GList);
  GMentions := nil;
  GMentionsRef := nil;
  FreeAndNil(GJobs);
  GSession := nil;
  GScope := nil;
end;

class function TAtlasTrackerShellMentions.Started: Boolean;
begin
  Result := GMentions <> nil;
end;

class function TAtlasTrackerShellMentions.Current: IAtlasIssueMentions;
begin
  Result := nil;
  if (GMentions <> nil) and TAtlasIdeIssueMentions.Enabled then
  begin
    Result := GMentionsRef;
  end;
end;

class procedure TAtlasTrackerShellMentions.ShowList;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    ShowListOf('');
  end
  else
  begin
    ShowListOf(mView.Buffer.FileName);
  end;
end;

class function TAtlasTrackerShellMentions.Visible: Boolean;
begin
  Result := Current <> nil;
end;

class procedure TAtlasTrackerShellMentions.ApplySettings;
begin
  if GBar <> nil then
  begin
    GBar.ApplyTheme;
  end;
end;

end.
