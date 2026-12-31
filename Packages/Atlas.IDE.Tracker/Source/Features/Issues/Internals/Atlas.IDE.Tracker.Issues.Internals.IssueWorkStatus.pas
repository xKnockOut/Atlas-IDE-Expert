/// <summary>Arbeitsstand je Issue, Teil des Trackers: aktives Issue und Zustände für die Willkommensseite.</summary>
/// <remarks>
/// Arbeitsstand je Issue (#2052), Teil des Trackers, über den Vertrag
/// Atlas.IDE.Base.Foundation.IssueWork (Willkommensseite und Tracker kennen sich
/// nicht):
/// - TAtlasTrackerIssueWork beantwortet IAtlasTrackerIssueWork (für Base über
///   Atlas.IDE.Tracker.Adapters.IssueWork als IAtlasIssueWorkSource), solange
///   „Meine Issues“ läuft: aktives Issue eines Projekts (gemerkt oder aus dem
///   Branch erkannt; bei einer Projektgruppe ersatzweise das des aktiven
///   Projekts) und Zustand der Issues aus Liste und Zwischenspeicher der
///   Vorschau (Atlas.IDE.Tracker.Issues.Internals.IssueWork). Ohne frischen Stand fragt es im
///   Hintergrund ohne Kommentare nach (TAtlasIdeIssueLookups) und meldet
///   danach IAtlasIssueWork.StatusesChanged. Dasselbe je Branch (Kennung im
///   Namen, Atlas.IDE.Tracker.Issues.Internals.BranchIssues) für die Branch-Übersicht
///   (#2586, IAtlasBranchIssues), dazu das Issue für die Commit-Nachricht
///   (CommitIssue, für Base als IAtlasCommitIssue, #2587).
/// Die Meldungen von „Beginnen“, „Beenden“ und „Prüfen“ an die
/// Willkommensseite stehen in Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink.
/// Hauptthread. Protokoll ohne Kennung oder Titel.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueWorkStatus;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices;

type
  TAtlasTrackerIssueWork = class(TInterfacedObject, IAtlasTrackerIssueWork)
  public const
    /// <summary>Höchstens so viele Kennungen fragt ein Aufruf von Statuses im Hintergrund nach.</summary>
    cMaxLookups = 10;
  private
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Zugriffe auf Fenster und Dienste der IDE; bleiben auch nach Detach.</summary>
    FViews: IAtlasTrackerViews;
    FServices: TAtlasIdeIssuesServices;
    /// <summary>Issue AKey im Hintergrund kurz abfragen, damit der Zustand bekannt wird.</summary>
    procedure LookUp(const ATarget: TAtlasTrackerTarget; const AKey: string);
  public
    /// <summary>AContext und AServices gehören „Meine Issues“ und leben bis Detach.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
    /// <summary>Vor dem Stoppen von „Meine Issues“: danach antwortet das Objekt leer.</summary>
    procedure Detach;
    /// <inheritdoc/>
    function ActiveIssue(const AProject: string; out AIssue: TAtlasIssueWorkIssue): Boolean;
    /// <inheritdoc/>
    function Statuses(const AProject: string; const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;
    /// <inheritdoc/>
    function IssuesOf(const AProject: string; const ABranches: TArray<string>): TArray<TAtlasIssueWorkInfo>;
    /// <inheritdoc/>
    function CommitIssue(const AProject: string; out AIssue: TAtlasCommitIssue): Boolean;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.BranchIssues,
  Atlas.IDE.Tracker.Issues.Internals.CommitIssue,
  Atlas.IDE.Tracker.Issues.Internals.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tracker.Issues.Internals.IssueLookups,
  Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow;

function StatusOf(AResolution: TAtlasTrackerResolution): TAtlasIssueWorkStatus;
begin
  case AResolution of
    TAtlasTrackerResolution.Open:
      Result := TAtlasIssueWorkStatus.Open;
    TAtlasTrackerResolution.Resolved:
      Result := TAtlasIssueWorkStatus.Resolved;
  else
    Result := TAtlasIssueWorkStatus.Unknown;
  end;
end;

{ TAtlasTrackerIssueWork }

constructor TAtlasTrackerIssueWork.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
begin
  inherited Create;
  FContext := AContext;
  FViews := AContext.Environment.Views;
  FServices := AServices;
end;

procedure TAtlasTrackerIssueWork.LookUp(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mLink: TAtlasTrackerIssueWorkLink;
begin
  // Eigene Variable: Die Antwort kann nach Detach kommen und darf das Objekt nicht brauchen.
  mLink := TAtlasTrackerIssueWorkLink.Create(FViews);
  FServices.Preview.Parts.Lookups.Lookup(ATarget, AKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    var
      mWork: IAtlasIssueWork;
    begin
      // Nur ein neuer Stand zeichnet neu; ein Fehlschlag fragt erst nach TAtlasIdeIssueLookups.cMissingMs wieder.
      if ASucceeded and mLink.Work(mWork) then
      begin
        mWork.StatusesChanged;
      end;
    end);
end;

procedure TAtlasTrackerIssueWork.Detach;
begin
  FContext := nil;
  FServices := nil;
end;

function TAtlasTrackerIssueWork.ActiveIssue(const AProject: string; out AIssue: TAtlasIssueWorkIssue): Boolean;
var
  mActiveProject: string;
begin
  Result := TAtlasTrackerIssueWorkLink.ActiveOf(FContext, AProject, AIssue);
  // Projektgruppe: Das Issue hängt am Projekt, das „Beginnen“ hatte; ersatzweise das aktive Projekt der IDE.
  if not Result and (FContext <> nil) and SameText(ExtractFileExt(AProject), '.groupproj') then
  begin
    mActiveProject := TAtlasIdeFiles.ActiveProjectFile;
    Result := (mActiveProject <> '') and TAtlasTrackerIssueWorkLink.ActiveOf(FContext, mActiveProject, AIssue);
  end;
end;

function TAtlasTrackerIssueWork.Statuses(const AProject: string;
  const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;
var
  mTarget: TAtlasTrackerTarget;
  mState: TAtlasIssuesState;
  mFacts: TAtlasTrackerIssueFacts;
  mIssue: TAtlasTrackerIssue;
  mDetails: TAtlasTrackerDetails;
  mEndStates: TArray<string>;
  mIndex, mAsked: Integer;
begin
  SetLength(Result, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    Result[mIndex] := Default(TAtlasIssueWorkInfo);
    Result[mIndex].Key := AKeys[mIndex];
  end;
  if (FContext = nil) or (FServices = nil) or (FServices.Preview = nil) or (AProject = '') then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(AProject);
  mState := FContext.StateOf(AProject);
  // Zielzustände wie im Dialog „Beenden“, je Verbindung überschreibbar.
  mEndStates := TAtlasIdeTrackerSync.Options(mTarget).EndStates;
  mAsked := 0;
  for mIndex := 0 to High(AKeys) do
  begin
    mFacts := TAtlasTrackerIssueFacts.Empty;
    mFacts.Provider := mTarget.Provider;
    mFacts.EndStates := mEndStates;
    mFacts.InList := mState.Matches(mTarget) and mState.Find(AKeys[mIndex], mIssue);
    if mFacts.InList then
    begin
      Result[mIndex].Title := mIssue.Title;
    end;
    mFacts.Cached := FServices.Preview.Parts.Lookups.Peek(mTarget, AKeys[mIndex], mDetails);
    if mFacts.Cached then
    begin
      mFacts.Fresh := TAtlasIdeIssueLookups.Fresh(mDetails);
      mFacts.State := mDetails.State;
      Result[mIndex].Title := mDetails.Title;
    end;
    Result[mIndex].Status := StatusOf(TAtlasTrackerIssueStates.StatusOf(mFacts));
    if TAtlasTrackerIssueStates.NeedsLookup(mFacts) and (mAsked < cMaxLookups) and (mTarget.Provider <> '') then
    begin
      Inc(mAsked);
      LookUp(mTarget, AKeys[mIndex]);
    end;
  end;
end;

function TAtlasTrackerIssueWork.IssuesOf(const AProject: string;
  const ABranches: TArray<string>): TArray<TAtlasIssueWorkInfo>;
var
  mTarget: TAtlasTrackerTarget;
begin
  // Ohne Tracker zum Projekt bleibt jeder Eintrag leer.
  mTarget := Default(TAtlasTrackerTarget);
  if (FContext <> nil) and (AProject <> '') then
  begin
    mTarget := FContext.TargetOf(AProject);
  end;
  Result := TAtlasTrackerBranchIssues.Resolve(mTarget.Provider, mTarget.Project, ABranches,
    function(const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>
    begin
      Result := Statuses(AProject, AKeys);
    end);
end;

function TAtlasTrackerIssueWork.CommitIssue(const AProject: string; out AIssue: TAtlasCommitIssue): Boolean;
var
  mIssue: TAtlasIssueWorkIssue;
begin
  AIssue := Default(TAtlasCommitIssue);
  Result := (FServices <> nil) and ActiveIssue(AProject, mIssue);
  if Result then
  begin
    AIssue := TAtlasTrackerCommitIssue.Make(mIssue, FServices.Options.CommitPattern);
  end;
end;

end.
