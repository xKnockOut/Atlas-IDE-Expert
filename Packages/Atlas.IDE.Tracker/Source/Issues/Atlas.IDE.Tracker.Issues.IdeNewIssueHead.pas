/// <summary>Stand der Arbeitskopie für „Issue anlegen“: Wurzel, Branch und Commit, im Hintergrund gelesen.</summary>
/// <remarks>
/// Stand der Arbeitskopie für einen Entwurf (#1268, #2643), gelesen über TAtlasTrackerVcs.Run mit der Zeitgrenze
/// cVcsTimeoutMs. Der Dialog öffnet erst danach, deshalb kommt die Antwort immer, notfalls leer. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.IdeNewIssueHead;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.BugDraft;

type
  /// <summary>Liest den Stand der Arbeitskopie zu einem Ordner.</summary>
  TAtlasIdeNewIssueHead = class
  public
    /// <summary>Stand der Arbeitskopie von AFolder im Hintergrund lesen, danach AThen im Hauptthread; ohne Arbeitskopie
    /// leer.</summary>
    class procedure Read(const AFolder: string; const AThen: TProc<TAtlasBugDraftHead>); static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Vcs;

const
  cVcsTimeoutMs = 2000;

{ TAtlasIdeNewIssueHead }

class procedure TAtlasIdeNewIssueHead.Read(const AFolder: string; const AThen: TProc<TAtlasBugDraftHead>);
var
  mFound: TAtlasBugDraftHead;
  mThen: TProc<TAtlasBugDraftHead>;
begin
  mFound := Default(TAtlasBugDraftHead);
  mThen := AThen;
  if (AFolder = '') or not TAtlasTrackerVcs.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mHead: TAtlasVcsHead;
    begin
      mVcs := TAtlasTrackerVcs.ForFolder(AFolder, cVcsTimeoutMs);
      if (mVcs <> nil) and (mVcs.Head(mHead) = TAtlasVcsOutcome.Ok) then
      begin
        mFound.Root := mVcs.WorkingCopy.Root;
        mFound.Branch := mHead.Branch;
        mFound.Commit := mHead.Revision;
        // -1 = kein verfolgter Branch: Der Commit liegt vielleicht nur hier.
        mFound.Pushed := mHead.Ahead = 0;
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
