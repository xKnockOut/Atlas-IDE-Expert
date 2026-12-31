unit Atlas.IDE.BuildPipeline.Adapters.GateSummaries.Tests;

// Geänderte Projekt-Zusammenfassung führt das Statusfeld der Prüfung nach (#2634); ein Fehler dabei bleibt bei ihr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateSummaryListenerTests = class
  public
    [Test]
    procedure EveryChangeIsReported;
    [Test]
    procedure ErrorDoesNotReachTheSender;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.BuildPipeline.Adapters.GateSummaries;

{ TAtlasGateSummaryListenerTests }

procedure TAtlasGateSummaryListenerTests.EveryChangeIsReported;
var
  mListener: IAtlasProjectSummaryListener;
  mCount: Integer;
begin
  mCount := 0;
  mListener := TAtlasGateSummaryListener.Create(
    procedure
    begin
      Inc(mCount);
    end);
  mListener.SummaryChanged('C:\Quellen\App.dproj');
  mListener.SummaryChanged('');
  Assert.AreEqual(2, mCount);
end;

procedure TAtlasGateSummaryListenerTests.ErrorDoesNotReachTheSender;
var
  mListener: IAtlasProjectSummaryListener;
  mCount: Integer;
begin
  mCount := 0;
  mListener := TAtlasGateSummaryListener.Create(
    procedure
    begin
      Inc(mCount);
      raise EInvalidOpException.Create('Statusfeld fehlt');
    end);
  mListener.SummaryChanged('C:\Quellen\App.dproj');
  Assert.AreEqual(1, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateSummaryListenerTests);

end.
