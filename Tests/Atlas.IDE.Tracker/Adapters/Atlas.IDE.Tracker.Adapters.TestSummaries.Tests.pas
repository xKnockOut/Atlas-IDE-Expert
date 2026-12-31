unit Atlas.IDE.Tracker.Adapters.TestSummaries.Tests;

// Geänderte Projekt-Zusammenfassung erreicht die Kachel „Testergebnisse“ mit ihrem Projekt (#763).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTestsSummaryListenerTests = class
  public
    [Test]
    procedure ReportsTheChangedProject;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.Tracker.Adapters.TestSummaries;

{ TAtlasTestsSummaryListenerTests }

procedure TAtlasTestsSummaryListenerTests.ReportsTheChangedProject;
var
  mListener: IAtlasProjectSummaryListener;
  mSeen: string;
begin
  mSeen := '';
  mListener := TAtlasTestsSummaryListener.Create(
    procedure(AProject: string)
    begin
      mSeen := mSeen + AProject + '|';
    end);
  mListener.SummaryChanged('A.dproj');
  mListener.SummaryChanged('B.dproj');
  Assert.AreEqual('A.dproj|B.dproj|', mSeen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsSummaryListenerTests);

end.
