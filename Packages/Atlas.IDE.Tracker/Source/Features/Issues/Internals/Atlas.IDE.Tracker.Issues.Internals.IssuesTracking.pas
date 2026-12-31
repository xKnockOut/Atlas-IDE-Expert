/// <summary>Arbeit am aktuellen Issue: Tracker nachführen, Zeiterfassung, Zustand im Statusfeld und „Prüfen“.</summary>
/// <remarks>
/// Arbeit am aktuellen Issue für „Meine Issues“ (aus
/// Atlas.IDE.Tracker.Issues.Internals.IssuesServices gelöst): Tracker nachführen (#1266),
/// Zeiterfassung (#1267), Zustand im Statusfeld (#2124) und „Prüfen“ (#2126).
/// Legt sie an, verbindet die Zeit mit Statusfeld und Beenden-Dialog (#2123),
/// stellt Uhr und Statusfeld auf das aktuelle Issue und hält sie in der
/// richtigen Reihenfolge an.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesTracking;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.TimeTracking,
  Atlas.IDE.Tracker.Issues.Internals.IssueState,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.IDE.Tracker.Issues.Internals.IdeReview,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Time;

type
  TAtlasIdeIssuesTracking = class
  private
    FContext: TAtlasIdeIssuesContext;
    FSync: TAtlasIdeTrackerSync;
    FIssueState: TAtlasIdeIssueState;
    FTime: TAtlasIdeTrackerTime;
    FTimeRef: IInterface;
    FReview: TAtlasIdeIssueReview;
    FReviewRef: IInterface;
    /// <summary>Sperren ohne Recht im Dialog „Prüfen“ (#2437).</summary>
    FReviewRights: TAtlasTrackerWriteRights;
    /// <summary>Zeiterfassung und Zustand im Statusfeld mit den Haken AHooks anlegen.</summary>
    procedure CreateTime(const AHooks: TAtlasIdeIssueStateHooks);
    /// <summary>Tracker des Projekts AProject; leer ohne Projekt.</summary>
    function TargetOf(const AProject: string): TAtlasTrackerTarget;
  public
    /// <summary>Über den Kontext AContext.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext);
    /// <summary>Stop und Release, falls noch nicht geschehen.</summary>
    destructor Destroy; override;
    /// <summary>Alles anlegen und die Zeiterfassung starten; AHooks wie für das Statusfeld.</summary>
    procedure Start(const AHooks: TAtlasIdeIssueStateHooks);
    /// <summary>„Prüfen“, Statusfeld, Zeiterfassung und Tracker nachführen anhalten (die Zeit vor Sync: schreibt die
    /// letzte Zeit darüber).</summary>
    procedure Stop;
    /// <summary>Tracker nachführen freigeben; erst nach den Ansichten, die ihn nutzen.</summary>
    procedure Release;
    /// <summary>Rechte neu gelesen bzw. issues.rights umgeschaltet (#2437): offene Dialoge „… beenden“ und „… prüfen“
    /// sperren bzw. freigeben.</summary>
    procedure UpdateRights;
    /// <summary>Issue der Zeiterfassung zu AKey im Projekt AProject.</summary>
    function TimeIssueOf(const AProject, AKey: string): TAtlasTimeIssue;
    /// <summary>Uhr der Zeiterfassung und Statusfeld auf das aktuelle Issue AIssue von AProject stellen
    /// (TAtlasTrackerIssue.Empty = keins); Zustand und Melder aus „Meine Issues“ ('' unbekannt).</summary>
    procedure SyncTime(const AProject: string; const AIssue: TAtlasTrackerIssue);
    /// <summary>Befehl Atlas.IssueTimeOpen (#1267): offene Zeitbuchungen zeigen; „Diese Woche“ kommt vom Tracker des
    /// aktuellen Projekts.</summary>
    procedure ShowTimeOpen;
    /// <summary>Tracker nachführen (#1266; nil vor Start bzw. nach Release).</summary>
    property Sync: TAtlasIdeTrackerSync read FSync;
    /// <summary>Zeiterfassung (#1267; nil vor Start bzw. nach Stop).</summary>
    property Time: TAtlasIdeTrackerTime read FTime;
    /// <summary>Zustand im Statusfeld (#2124; nil vor Start bzw. nach Stop).</summary>
    property IssueState: TAtlasIdeIssueState read FIssueState;
    /// <summary>„Prüfen“ (#2126; nil vor Start bzw. nach Stop).</summary>
    property Review: TAtlasIdeIssueReview read FReview;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.TimePlan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.TimeLog;

{ TAtlasIdeIssuesTracking }

constructor TAtlasIdeIssuesTracking.Create(AContext: TAtlasIdeIssuesContext);
begin
  inherited Create;
  FContext := AContext;
end;

destructor TAtlasIdeIssuesTracking.Destroy;
begin
  Stop;
  Release;
  inherited;
end;

procedure TAtlasIdeIssuesTracking.CreateTime(const AHooks: TAtlasIdeIssueStateHooks);
var
  mOwner: TAtlasIdeIssuesTracking;
  mHooks: TAtlasIdeTrackerTimeHooks;
begin
  mOwner := Self;
  FreeAndNil(FTime);
  FTime := TAtlasIdeTrackerTime.Create(FSync, AHooks.Provider, AHooks.Rights, AHooks.Report,
    TAtlasTimeFile.DefaultPath, FContext.Environment);
  FTimeRef := FTime;
  // Die Zeit zeigt das Feld des Zustands (#2124) mit an.
  FTime.OnStatus :=
    procedure(const AField: TAtlasIdeTimeField)
    begin
      if mOwner.FIssueState <> nil then
      begin
        mOwner.FIssueState.TimeChanged(AField);
      end;
    end;
  mHooks.Text :=
    function(const AKey: string): string
    begin
      Result := '';
      if mOwner.FTime <> nil then
      begin
        Result := mOwner.FTime.TimeText(AKey);
      end;
    end;
  // Zeit im Beenden-Dialog (#2123).
  mHooks.Seconds :=
    function(const AKey: string): Int64
    begin
      Result := 0;
      if mOwner.FTime <> nil then
      begin
        Result := mOwner.FTime.Seconds(AKey);
      end;
    end;
  mHooks.Booked :=
    procedure(const AKey: string; ASeconds: Int64)
    begin
      if mOwner.FTime <> nil then
      begin
        mOwner.FTime.Booked(AKey, ASeconds);
      end;
    end;
  FSync.Time := mHooks;
end;

procedure TAtlasIdeIssuesTracking.Start(const AHooks: TAtlasIdeIssueStateHooks);
var
  mComments: TAtlasIdeTrackerComments;
begin
  FreeAndNil(FSync);
  FSync := TAtlasIdeTrackerSync.Create(AHooks.Transport, AHooks.Report, FContext.Environment);
  mComments.Assist := AHooks.Assist;
  mComments.Audience := AHooks.Audience;
  FSync.Comments := mComments;
  FSync.EndHints := AHooks.EndHints;
  FSync.WriteRights.Rights := AHooks.Rights;
  FreeAndNil(FIssueState);
  FIssueState := TAtlasIdeIssueState.Create(FSync, AHooks, FContext.Environment);
  CreateTime(AHooks);
  FreeAndNil(FReview);
  FreeAndNil(FReviewRights);
  FReviewRights := TAtlasTrackerWriteRights.Create;
  FReviewRights.Rights := AHooks.Rights;
  FReview := TAtlasIdeIssueReview.Create(FContext, FSync, FReviewRights);
  FReviewRef := FReview;
  FTime.Start;
end;

procedure TAtlasIdeIssuesTracking.Stop;
begin
  // „Prüfen“ vor Sync: Sein Dialog schreibt über Sync.
  if FReview <> nil then
  begin
    FReview.Stop;
  end;
  FReview := nil;
  FReviewRef := nil;
  FreeAndNil(FReviewRights);
  if FIssueState <> nil then
  begin
    FIssueState.Stop;
  end;
  if FTime <> nil then
  begin
    FTime.Stop;
  end;
  FTime := nil;
  FTimeRef := nil;
  if FSync <> nil then
  begin
    FSync.Stop;
  end;
  // Nach Sync.Stop kommt keine Antwort eines Übergangs mehr an.
  FreeAndNil(FIssueState);
end;

procedure TAtlasIdeIssuesTracking.Release;
begin
  FreeAndNil(FSync);
end;

procedure TAtlasIdeIssuesTracking.UpdateRights;
begin
  if FSync <> nil then
  begin
    FSync.WriteRights.Update;
  end;
  if FReviewRights <> nil then
  begin
    FReviewRights.Update;
  end;
end;

function TAtlasIdeIssuesTracking.TargetOf(const AProject: string): TAtlasTrackerTarget;
begin
  Result := Default(TAtlasTrackerTarget);
  if AProject <> '' then
  begin
    Result := FContext.TargetOf(AProject);
  end;
end;

function TAtlasIdeIssuesTracking.TimeIssueOf(const AProject, AKey: string): TAtlasTimeIssue;
begin
  Result := TAtlasTimePlan.IssueOf(AProject <> '', TargetOf(AProject), AKey);
end;

procedure TAtlasIdeIssuesTracking.SyncTime(const AProject: string; const AIssue: TAtlasTrackerIssue);
begin
  // Zuerst das Feld: Die Uhr meldet ihre Zeit gleich dorthin.
  if FIssueState <> nil then
  begin
    FIssueState.SetIssue(TimeIssueOf(AProject, AIssue.Key), AIssue.State, AIssue.Author);
  end;
  if FTime <> nil then
  begin
    FTime.SetIssue(TimeIssueOf(AProject, AIssue.Key));
  end;
end;

procedure TAtlasIdeIssuesTracking.ShowTimeOpen;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      if FContext.Started and (FTime <> nil) and TAtlasIdeTrackerTime.Active then
      begin
        FTime.ShowOpen(TargetOf(FContext.Selection.CurrentProject));
      end;
    end);
end;

end.
