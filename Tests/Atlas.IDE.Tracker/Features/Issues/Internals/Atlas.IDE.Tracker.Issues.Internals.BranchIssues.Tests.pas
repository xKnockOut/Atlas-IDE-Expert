/// <summary>Issues je Branch (#2586): Kennung aus dem Namen, jede nur einmal gefragt, Ergebnis in der Reihenfolge der
/// Branches.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BranchIssues.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Issue je Branch ohne Netz: Die Zustände kommen aus dem Test.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerBranchIssuesTests = class
  private
    /// <summary>Kennungen, nach denen gefragt wurde; je Aufruf mit „|“ getrennt.</summary>
    FAsked: string;
    /// <summary>Issues der Branches; jede Kennung gilt als behoben mit dem Titel „Titel zu“.</summary>
    function Issues(const AProvider, AProject: string; const ABranches: TArray<string>): string;
  public
    /// <summary>Noch keine Frage gemerkt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den gemerkten Text frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>GitHub: Nummer im Namen; ohne Nummer bleibt der Eintrag leer.</summary>
    [Test]
    procedure KeepsOrderOfBranches;
    /// <summary>Zwei Branches zum selben Issue fragen es einmal.</summary>
    [Test]
    procedure AsksEachIssueOnce;
    /// <summary>YouTrack nimmt das Kürzel des Projekts.</summary>
    [Test]
    procedure ReadsYouTrackKeys;
    /// <summary>Ohne Kennung und ohne Anbieter fragt niemand.</summary>
    [Test]
    procedure AsksNothingWithoutKeys;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.BranchIssues;

procedure TAtlasTrackerBranchIssuesTests.Setup;
begin
  FAsked := '';
end;

procedure TAtlasTrackerBranchIssuesTests.TearDown;
begin
  FAsked := '';
end;

function TAtlasTrackerBranchIssuesTests.Issues(const AProvider, AProject: string;
  const ABranches: TArray<string>): string;
var
  mStatuses: TAtlasTrackerStatusesOf;
  mInfo: TAtlasIssueWorkInfo;
begin
  mStatuses :=
    function(const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>
    var
      mIndex: Integer;
    begin
      FAsked := FAsked + string.Join(',', AKeys) + '|';
      SetLength(Result, Length(AKeys));
      for mIndex := 0 to High(AKeys) do
      begin
        Result[mIndex] := Default(TAtlasIssueWorkInfo);
        Result[mIndex].Key := AKeys[mIndex];
        Result[mIndex].Title := 'Titel zu ' + AKeys[mIndex];
        Result[mIndex].Status := TAtlasIssueWorkStatus.Resolved;
      end;
    end;
  Result := '';
  for mInfo in TAtlasTrackerBranchIssues.Resolve(AProvider, AProject, ABranches, mStatuses) do
  begin
    Result := Result + Format('%s:%s:%d|', [mInfo.Key, mInfo.Title, Ord(mInfo.Status)]);
  end;
end;

procedure TAtlasTrackerBranchIssuesTests.KeepsOrderOfBranches;
begin
  Assert.AreEqual('#12:Titel zu #12:2|::0|#7:Titel zu #7:2|',
    Issues('github', 'firma/kasse', ['feature/12-rabatt', 'versuch', '7-fix']));
  Assert.AreEqual('#12,#7|', FAsked);
end;

procedure TAtlasTrackerBranchIssuesTests.AsksEachIssueOnce;
begin
  Assert.AreEqual('#12:Titel zu #12:2|#12:Titel zu #12:2|',
    Issues('github', 'firma/kasse', ['feature/12-rabatt', 'fix/12-nachtrag']));
  Assert.AreEqual('#12|', FAsked);
end;

procedure TAtlasTrackerBranchIssuesTests.ReadsYouTrackKeys;
begin
  Assert.AreEqual('ATL-5:Titel zu ATL-5:2|::0|', Issues('youtrack', 'ATL', ['feature/atl-5-bon', 'feature/xyz-5']));
end;

procedure TAtlasTrackerBranchIssuesTests.AsksNothingWithoutKeys;
begin
  Assert.AreEqual('::0|', Issues('github', 'firma/kasse', ['versuch']));
  Assert.AreEqual('::0|', Issues('', '', ['feature/12-rabatt']));
  Assert.AreEqual('', Issues('github', 'firma/kasse', nil));
  Assert.AreEqual('', FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerBranchIssuesTests);

end.
