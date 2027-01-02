/// <summary>Zahl der Stimmen in „Meine Issues“ nachziehen (#2457).</summary>
/// <remarks>Abgestimmt wird im Fenster „Atlas-Issue“; die Listen von „Meine Issues“ stammen aus der letzten Abfrage und
/// zeigten sonst bis zur nächsten die alte Zahl. Nur im Hauptthread, ohne Netz.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesVotes;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Stimmen in den gemerkten Listen.</summary>
  TAtlasIssuesVotes = class
  public
    /// <summary>Issue AKey bei ATarget hat jetzt ACount Stimmen: in jeder gemerkten Liste dieses Trackers und im Filter
    /// der Kachel eintragen. Ändert sich etwas, zeichnet die Kachel einmal neu.</summary>
    class procedure Keep(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget; const AKey: string;
      ACount: Integer); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan;

{ TAtlasIssuesVotes }

class procedure TAtlasIssuesVotes.Keep(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget;
  const AKey: string; ACount: Integer);
var
  mProject: string;
  mState: TAtlasIssuesState;
  mFilter: TAtlasIssuesFilter;
  mChanged: Boolean;
begin
  mChanged := False;
  mFilter := AContext.Filter;
  for mProject in AContext.Selection.Known do
  begin
    mState := AContext.StateOf(mProject);
    if mState.SameTracker(ATarget) then
    begin
      if TAtlasMyIssues.KeepVotes(mState.Items, AKey, ACount) then
      begin
        AContext.SaveState(mProject, mState);
        mChanged := True;
      end;
      if SameText(mFilter.Project, mProject) and TAtlasMyIssues.KeepVotes(mFilter.Issues, AKey, ACount) then
      begin
        mChanged := True;
      end;
    end;
  end;
  if mChanged then
  begin
    AContext.Filter := mFilter;
    AContext.Changed;
  end;
end;

end.
