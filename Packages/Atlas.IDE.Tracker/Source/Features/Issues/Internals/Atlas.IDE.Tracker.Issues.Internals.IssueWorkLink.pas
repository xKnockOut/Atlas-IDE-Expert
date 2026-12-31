/// <summary>Arbeitsstand je Issue: Meldungen an die Willkommensseite bei „Beginnen“, „Beenden“ und „Prüfen“.</summary>
/// <remarks>
/// Arbeitsstand je Issue (#2052), Meldungen an die Willkommensseite über den
/// Vertrag Atlas.IDE.Base.Foundation.IssueWork: „Beginnen“, „Beenden“ und „Prüfen“
/// (#2126) melden das bisherige Issue (Arbeitsstand sichern); nach „Beginnen“
/// bietet sie das Wiederherstellen an, nach „Weiterarbeiten“ (#2127) und dem
/// Rückweg von „Prüfen“ stellt sie ihn ohne Rückfrage her; nach dem Beenden
/// als „nicht geplant“ oder „Duplikat“ (#2135) verwirft sie ihn. Ohne
/// Willkommensseite wirkungslos. Eigene Unit, damit die Dienste von „Meine
/// Issues“ sie ohne Zyklus nutzen (aus Atlas.IDE.Tracker.Issues.Internals.IssueWorkStatus gelöst).
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasTrackerIssueWorkLink = record
  private
    /// <summary>Fenster und Dienste mit der Registry von Base.</summary>
    FViews: IAtlasTrackerViews;
  public
    /// <summary>Verbindung über die Registry von AViews.</summary>
    constructor Create(const AViews: IAtlasTrackerViews);
    /// <summary>Arbeitsstand je Issue der Willkommensseite; False ohne sie.</summary>
    function Work(out AWork: IAtlasIssueWork): Boolean;
    /// <summary>Aktives Issue von AProject im Format des Vertrags; False ohne.</summary>
    class function ActiveOf(AContext: TAtlasIdeIssuesContext; const AProject: string;
      out AIssue: TAtlasIssueWorkIssue): Boolean; static;
    /// <summary>Vor „Beginnen“ von ANewKey: Arbeitsstand des bisher aktiven Issues sichern (nicht, wenn es dasselbe
    /// ist).</summary>
    procedure BeforeStart(AContext: TAtlasIdeIssuesContext; const AProject, ANewKey: string);
    /// <summary>Vor „Beenden“: Arbeitsstand von AActive (auf ABranch) sichern.</summary>
    procedure BeforeEnd(const AProject, ABranch: string; const AActive: TAtlasActiveIssue);
    /// <summary>Nach dem Beenden als „nicht geplant“ oder „Duplikat“ (#2135): Arbeitsstand von AKey verwerfen.
    /// </summary>
    procedure Forget(const AProject, AKey: string);
    /// <summary>Nach „Beginnen“: „Arbeitsstand wiederherstellen?“, wenn es einen gibt.</summary>
    procedure AfterStart(const AProject, AKey: string);
    /// <summary>Nach „Weiterarbeiten“ an einem wieder geöffneten Issue (#2127): ohne Rückfrage wiederherstellen.
    /// </summary>
    procedure AfterResume(const AProject, AKey: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues;

function IssueOf(const AActive: TAtlasActiveIssue; const ABranch: string): TAtlasIssueWorkIssue;
begin
  Result := Default(TAtlasIssueWorkIssue);
  Result.Key := AActive.Key;
  Result.Title := AActive.Title;
  Result.Branch := AActive.Branch;
  // Aus dem Branch erkannt bzw. ohne gemerkten Branch: der ausgecheckte.
  if Result.Branch = '' then
  begin
    Result.Branch := ABranch;
  end;
end;

{ TAtlasTrackerIssueWorkLink }

constructor TAtlasTrackerIssueWorkLink.Create(const AViews: IAtlasTrackerViews);
begin
  FViews := AViews;
end;

function TAtlasTrackerIssueWorkLink.Work(out AWork: IAtlasIssueWork): Boolean;
var
  mItems: TArray<IInterface>;
begin
  AWork := nil;
  mItems := FViews.Registered(IAtlasIssueWork);
  Result := (Length(mItems) > 0) and Supports(mItems[0], IAtlasIssueWork, AWork) and AWork.Enabled;
end;

class function TAtlasTrackerIssueWorkLink.ActiveOf(AContext: TAtlasIdeIssuesContext; const AProject: string;
  out AIssue: TAtlasIssueWorkIssue): Boolean;
var
  mTarget: TAtlasTrackerTarget;
  mBranch: string;
  mActive: TAtlasActiveIssue;
begin
  AIssue := Default(TAtlasIssueWorkIssue);
  Result := False;
  if (AContext = nil) or (AProject = '') then
  begin
    Exit;
  end;
  mTarget := AContext.TargetOf(AProject);
  mBranch := AContext.BranchOf(AProject);
  mActive := TAtlasMyIssues.Effective(AContext.StateOf(AProject), mTarget.Provider, mTarget.Project, mBranch);
  Result := mActive.Active;
  if Result then
  begin
    AIssue := IssueOf(mActive, mBranch);
  end;
end;

procedure TAtlasTrackerIssueWorkLink.BeforeStart(AContext: TAtlasIdeIssuesContext;
  const AProject, ANewKey: string);
var
  mWork: IAtlasIssueWork;
  mIssue: TAtlasIssueWorkIssue;
begin
  if Work(mWork) and ActiveOf(AContext, AProject, mIssue) and not SameText(mIssue.Key, ANewKey) then
  begin
    mWork.SaveIssue(AProject, mIssue);
  end;
end;

procedure TAtlasTrackerIssueWorkLink.BeforeEnd(const AProject, ABranch: string;
  const AActive: TAtlasActiveIssue);
var
  mWork: IAtlasIssueWork;
begin
  if AActive.Active and Work(mWork) then
  begin
    mWork.SaveIssue(AProject, IssueOf(AActive, ABranch));
  end;
end;

procedure TAtlasTrackerIssueWorkLink.Forget(const AProject, AKey: string);
var
  mWork: IAtlasIssueWork;
begin
  if Work(mWork) then
  begin
    mWork.Forget(AProject, AKey);
  end;
end;

procedure TAtlasTrackerIssueWorkLink.AfterStart(const AProject, AKey: string);
var
  mWork: IAtlasIssueWork;
begin
  if Work(mWork) and mWork.HasState(AProject, AKey) then
  begin
    mWork.OfferRestore(AProject, AKey);
  end;
end;

procedure TAtlasTrackerIssueWorkLink.AfterResume(const AProject, AKey: string);
var
  mWork: IAtlasIssueWork;
begin
  if Work(mWork) and mWork.HasState(AProject, AKey) then
  begin
    mWork.Restore(AProject, AKey);
  end;
end;

end.
