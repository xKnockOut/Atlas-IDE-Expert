/// <summary>Prüfung beim Beenden in der IDE: Einstellungen, Quellen, Dialog und Befehle zum Ablauf.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053) in der IDE. Der Ablauf (Atlas.IDE.Tracker.Issues.Internals.IssueFinish)
/// kennt weder IDE noch Tracker; von hier bekommt er
/// - die Einstellungen issues.finishCheck*,
/// - die Quellen: Beschreibung über die Vorschau, Testliste aus dem Kontext (TAtlasIdeIssuesHooks), Anfragen an den
///   Server (FContext.Environment.Views.Services) und den Takt der IDE,
/// - den Dialog (FContext.Environment.Views.Finish) und den Sprung zur Stelle,
/// - für die Einschätzung den KI-Anbieter (Vertrag IAtlasAiText), nur mit assistants.finishCheck und wenn einer bereit
///   ist; die geänderten Dateien liest ein Auftrag im Hintergrund.
/// Geprüft wird die Haupt-Arbeitskopie des Issues; liegt das aktive Projekt woanders, bleiben Tests und Befunde
/// ungeprüft. „Beginnen“ legt den Branch auch in den weiteren Arbeitskopien an; das Fenster nennt sie als nicht
/// geprüft.
/// Hauptthread, bis auf das Lesen. Protokoll ohne Kennung, Pfad, Punkte oder Antworten.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeFinish;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishRun,
  Atlas.IDE.Tracker.Issues.Internals.IssueFinish,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Beschreibung von AKey bei ATarget holen; ADone im Hauptthread mit „gibt es“ und Text.</summary>
  TAtlasFinishDescribe = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string;
    const ADone: TProc<Boolean, string>);

  /// <summary>Prüfung beim Beenden für „Meine Issues“.</summary>
  TAtlasIdeIssueFinish = class
  private
    FContext: TAtlasIdeIssuesContext;
    FDescribe: TAtlasFinishDescribe;
    FFinish: IAtlasIssueFinish;
    /// <summary>Liest die geänderten Dateien für die Einschätzung.</summary>
    FJobs: TAtlasBackgroundJobs;
    /// <summary>Einstellungen issues.finishCheck*.</summary>
    class function Options: TAtlasFinishOptions; static;
    /// <summary>Issue AKey in der Arbeitskopie von AProject.</summary>
    function SubjectOf(const AProject, AKey: string): TAtlasFinishSubject;
    /// <summary>Beschreibung von AKey im Tracker von AProject.</summary>
    function Describer(const AProject, AKey: string): TProc<TProc<Boolean, string>>;
    /// <summary>KI-Anbieter und Dateien für die Einschätzung; leer, wenn sie abgeschaltet ist oder kein Anbieter
    /// bereit. AProjectFile: Projekt in der Arbeitskopie.</summary>
    function GuessSources(const AProjectFile: string): TAtlasFinishGuessSources;
    /// <summary>Quellen, Dialog und Befehle für ASubject in AProject.</summary>
    function Hooks(const AProject: string; const ASubject: TAtlasFinishSubject): TAtlasIssueFinishHooks;
    /// <summary>Zweige, von denen der Branch des Issues in AProject abgezweigt sein kann.</summary>
    function BasesOf(const AProject: string): TArray<string>;
  public
    /// <summary>AContext lebt bis Stop; ADescribe holt die Beschreibung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; const ADescribe: TAtlasFinishDescribe);
    /// <summary>Hält an.</summary>
    destructor Destroy; override;
    /// <summary>Prüfung von AKey in AProject mit Dialog beginnen; AEnding beendet das Issue, wenn der Benutzer es will.
    /// False = keine Prüfung: Der Aufrufer beendet wie bisher.</summary>
    function Check(const AProject, AKey: string; const AEnding: TAtlasFinishEnding): Boolean;
    /// <summary>Ein Testlauf ist zu Ende.</summary>
    procedure TestsFinished;
    /// <summary>Dialog schließen; danach wirkungslos.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Text.Files,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tracker.Issues.Internals.IssueSummary,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

const
  /// <summary>vcs.branch.git.base: Neue Branches zweigen vom Stand auf dem Server ab.</summary>
  cBaseRemote = 'remote';
  cLogCheck = 'Meine Issues: Prüfung beim Beenden begonnen'; // german-ok: Diagnoseprotokoll

{ TAtlasIdeIssueFinish }

constructor TAtlasIdeIssueFinish.Create(AContext: TAtlasIdeIssuesContext; const ADescribe: TAtlasFinishDescribe);
begin
  inherited Create;
  FContext := AContext;
  FDescribe := ADescribe;
  FFinish := TAtlasIssueFinish.Create;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
end;

destructor TAtlasIdeIssueFinish.Destroy;
begin
  Stop;
  FJobs.Free;
  inherited;
end;

class function TAtlasIdeIssueFinish.Options: TAtlasFinishOptions;
begin
  Result.Enabled := TAtlasTrackerIssuesSettings.Current.IssuesFinishCheck;
  Result.Tests := TAtlasTrackerIssuesSettings.Current.IssuesFinishCheckTests;
  Result.Findings := TAtlasTrackerIssuesSettings.Current.IssuesFinishCheckFindings;
  Result.TimeoutSeconds := TAtlasTrackerIssuesSettings.Current.IssuesFinishCheckTimeoutSeconds;
end;

function TAtlasIdeIssueFinish.BasesOf(const AProject: string): TArray<string>;
begin
  Result := TAtlasFinishSubject.BasesOf(TAtlasSettings.Current.IssuesBranchBase,
    TAtlasTrackerVcs.Create(FContext.Environment.Views).MainBranchOf(AProject, TAtlasIdeFiles.GroupOfProject(AProject)),
    TAtlasSettings.Current.VcsBranchGitBase = cBaseRemote);
end;

function TAtlasIdeIssueFinish.SubjectOf(const AProject, AKey: string): TAtlasFinishSubject;
var
  mBuilt: string;
begin
  mBuilt := TAtlasTrackerReview.BuildProject(AProject, TAtlasIdeFiles.ActiveProjectFile);
  Result := TAtlasFinishSubject.Create(AKey, TAtlasFinishSubject.ProjectIn(mBuilt,
    TAtlasIdeTrackerWorkingCopies.FolderOf(AProject)), BasesOf(AProject));
  Result.OtherCopies := TAtlasFinishInput.OtherCopiesOf(TAtlasIdeTrackerWorkingCopies.FoldersOf(AProject));
end;

function TAtlasIdeIssueFinish.Describer(const AProject, AKey: string): TProc<TProc<Boolean, string>>;
var
  mDescribe: TAtlasFinishDescribe;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
begin
  mDescribe := FDescribe;
  mTarget := FContext.TargetOf(AProject);
  mKey := AKey;
  Result :=
    procedure(ADone: TProc<Boolean, string>)
    begin
      mDescribe(mTarget, mKey, ADone);
    end;
end;

/// <summary>Letzte Änderung der Datei AFileName (UTC); 0, wenn es sie nicht gibt.</summary>
function SavedUtc(AFileName: string): TDateTime;
begin
  if not TTextFiles.LastWriteUtc(AFileName, Result) then
  begin
    Result := 0;
  end;
end;

/// <summary>Text der Datei AFileName; '' wenn sie fehlt oder nicht lesbar ist.</summary>
function TextOf(AFileName: string): string;
var
  mBytes: TBytes;
begin
  Result := '';
  if not TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) then
  begin
    Exit;
  end;
  try
    Result := TAtlasTextFile.Decode(mBytes).Text;
  except
    on EEncodingError do
    begin
      // Als UTF-8 gekennzeichnet, aber mit ungültigen Bytes: Eine Datei weniger statt keiner Einschätzung.
      Result := '';
    end;
  end;
end;

/// <summary>Fragt AViews nach dem bereiten KI-Anbieter von jetzt; nil ohne.</summary>
function ReadyAi(const AViews: IAtlasTrackerViews): TFunc<IAtlasAiText>;
begin
  Result :=
    function: IAtlasAiText
    begin
      Result := TAtlasIdeIssueSummary.AiText(AViews);
    end;
end;

function TAtlasIdeIssueFinish.GuessSources(const AProjectFile: string): TAtlasFinishGuessSources;
var
  mJobs: TAtlasBackgroundJobs;
begin
  Result := Default(TAtlasFinishGuessSources);
  if not TAtlasTrackerIssuesSettings.Current.AssistantsFinishCheck or
    (TAtlasIdeIssueSummary.AiText(FContext.Environment.Views) = nil) then
  begin
    Exit;
  end;
  Result.Ai := ReadyAi(FContext.Environment.Views);
  Result.Load := TextOf;
  Result.Project := AProjectFile;
  mJobs := FJobs;
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mJobs.Run(AWork, ADone);
    end;
end;

function TAtlasIdeIssueFinish.Hooks(const AProject: string;
  const ASubject: TAtlasFinishSubject): TAtlasIssueFinishHooks;
begin
  Result := Default(TAtlasIssueFinishHooks);
  Result.Sources.Request := FContext.Environment.Views.Services.ServerRequest;
  Result.Sources.Tests.Catalog := FContext.Hooks.TestCatalog;
  Result.Sources.Tests.SavedUtc := SavedUtc;
  Result.Sources.Guess := GuessSources(ASubject.ProjectFile);
  Result.Sources.Describe := Describer(AProject, ASubject.Key);
  Result.Sources.Unsaved := FContext.Environment.Views.Services.UnsavedFiles;
  Result.Sources.StartTicker :=
    function(AIntervalMs: Integer; ATick: TProc): IInterface
    begin
      Result := FContext.Environment.Views.Host.StartTicker(AIntervalMs, ATick);
    end;
  Result.Dialogs := FContext.Environment.Views.Finish;
  Result.Notice :=
    procedure(AText: string)
    begin
      FContext.Messages.Say(AText);
    end;
  Result.OpenPlace :=
    procedure(AFileName: string; ALine: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, 0);
    end;
end;

function TAtlasIdeIssueFinish.Check(const AProject, AKey: string; const AEnding: TAtlasFinishEnding): Boolean;
var
  mSubject: TAtlasFinishSubject;
begin
  mSubject := SubjectOf(AProject, AKey);
  Result := FFinish.Check(mSubject, Options, Hooks(AProject, mSubject), AEnding);
  if Result then
  begin
    TAtlasGuard.Log(cLogCheck);
  end;
end;

procedure TAtlasIdeIssueFinish.TestsFinished;
begin
  FFinish.TestsFinished;
end;

procedure TAtlasIdeIssueFinish.Stop;
begin
  FFinish.Stop;
end;

end.
