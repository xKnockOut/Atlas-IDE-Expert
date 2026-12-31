/// <summary>Stand der Arbeitskopie für „Issue anlegen“: Wurzel, Branch, Commit und geänderte Dateien, im Hintergrund
/// gelesen.</summary>
/// <remarks>
/// Stand der Arbeitskopie für einen Entwurf (#1268, #2643), gelesen über TAtlasTrackerVcs.Run mit der Zeitgrenze
/// cVcsTimeoutMs. Der Dialog öffnet erst danach, deshalb kommt die Antwort immer, notfalls leer. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueHead;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

type
  /// <summary>Liest den Stand der Arbeitskopie zu einem Ordner.</summary>
  TAtlasIdeNewIssueHead = class
  public
    /// <summary>Stand der Arbeitskopie von AFolder im Hintergrund lesen, danach AThen im Hauptthread; ohne Arbeitskopie
    /// leer.</summary>
    class procedure Read(const AVcs: TAtlasTrackerVcs; const AFolder: string; const AThen: TProc<TAtlasBugDraftHead>);
      static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract;

const
  cVcsTimeoutMs = 2000;

/// <summary>Alte und neue Pfade aus AChanges.</summary>
function PathsOf(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mChange: TAtlasVcsChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    Result := Result + [mChange.Path];
    if mChange.OldPath <> '' then
    begin
      Result := Result + [mChange.OldPath];
    end;
  end;
end;

{ TAtlasIdeNewIssueHead }

class procedure TAtlasIdeNewIssueHead.Read(const AVcs: TAtlasTrackerVcs; const AFolder: string;
  const AThen: TProc<TAtlasBugDraftHead>);
var
  mFound: TAtlasBugDraftHead;
  mThen: TProc<TAtlasBugDraftHead>;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := AVcs;
  mFound := Default(TAtlasBugDraftHead);
  mThen := AThen;
  if (AFolder = '') or not mAccess.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mHead: TAtlasVcsHead;
      mChanges: TArray<TAtlasVcsChange>;
    begin
      mVcs := mAccess.ForFolder(AFolder, cVcsTimeoutMs);
      if (mVcs <> nil) and (mVcs.Head(mHead) = TAtlasVcsOutcome.Ok) then
      begin
        mFound.Root := mVcs.WorkingCopy.Root;
        mFound.Branch := mHead.Branch;
        mFound.Commit := mHead.Revision;
        // -1 = kein verfolgter Branch: Der Commit liegt vielleicht nur hier.
        mFound.Pushed := mHead.Ahead = 0;
        if mVcs.Changes(mChanges) = TAtlasVcsOutcome.Ok then
        begin
          mFound.Changed := PathsOf(mChanges);
        end
        else
        begin
          // Ohne diese Liste könnte jeder Verweis auf eine andere Zeile zeigen: lieber keiner.
          mFound.Pushed := False;
        end;
      end;
    end,
    procedure
    begin
      mThen(mFound);
    end) then
  begin
    mThen(Default(TAtlasBugDraftHead));
  end;
end;

end.
