unit Atlas.IDE.Tracker.Adapters.IssueLinks.Tests;

// Tests des Vertrags IAtlasIssueLinks (#1123) auf der Seite des Trackers: Die Kennung geht unverändert weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueLinksAdapterTests = class
  public
    [Test]
    procedure KeyReachesTheTracker;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueLinks,
  Atlas.IDE.Tracker.Adapters.IssueLinks;

type
  /// <summary>Tracker ohne IDE.</summary>
  TFakeTrackerLinks = class(TInterfacedObject, IAtlasTrackerIssueLinks)
  public
    /// <summary>Beispieladresse mit AKey.</summary>
    function Url(const AKey: string): string;
  end;

{ TFakeTrackerLinks }

function TFakeTrackerLinks.Url(const AKey: string): string;
begin
  Result := 'https://tracker.example/' + AKey;
end;

{ TAtlasIssueLinksAdapterTests }

procedure TAtlasIssueLinksAdapterTests.KeyReachesTheTracker;
var
  mTracker: IAtlasTrackerIssueLinks;
  mLinks: IAtlasIssueLinks;
begin
  mTracker := TFakeTrackerLinks.Create;
  mLinks := TAtlasIssueLinksAdapter.Create(mTracker);
  Assert.AreEqual('https://tracker.example/ATL-7', mLinks.Url('ATL-7'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueLinksAdapterTests);

end.
