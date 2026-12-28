unit Atlas.Plugin.Notifications.RenameReport.Tests;

// Ausgang eines Umbenennens → Meldungsansicht, Benachrichtigung, Protokollkennung (#3433).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Notifications.RenameReport;

type
  [TestFixture]
  TAtlasRenameReportTests = class
  public
    /// <summary>Fehler: Zeile und Warnung.</summary>
    [Test]
    procedure FailuresWarn;
    /// <summary>„Nichts geändert“: Zeile und Hinweis.</summary>
    [Test]
    procedure NothingChangedInforms;
    /// <summary>Erfolg: nur die Zeile.</summary>
    [Test]
    procedure DoneOnlyListed;
    /// <summary>Abbrechen: nichts.</summary>
    [Test]
    procedure CancelledStaysSilent;
    /// <summary>Jeder Ausgang hat eine eigene Kennung.</summary>
    [Test]
    procedure LogIdsAreDistinct;
    /// <summary>Report schreibt die Zeile, bei Abbrechen nicht.</summary>
    [Test]
    procedure ReportWritesTheLine;
  end;

implementation

{ TAtlasRenameReportTests }

procedure TAtlasRenameReportTests.FailuresWarn;
var
  mOutcome: TAtlasRenameOutcome;
begin
  for mOutcome in [TAtlasRenameOutcome.NoServer, TAtlasRenameOutcome.ServerFailed,
    TAtlasRenameOutcome.ApplyFailed] do
  begin
    Assert.IsTrue(TAtlasRenameReport.Listed(mOutcome), TAtlasRenameReport.LogId(mOutcome));
    Assert.AreEqual<TAtlasRenameNotice>(TAtlasRenameNotice.Warning, TAtlasRenameReport.Notice(mOutcome),
      TAtlasRenameReport.LogId(mOutcome));
  end;
end;

procedure TAtlasRenameReportTests.NothingChangedInforms;
var
  mOutcome: TAtlasRenameOutcome;
begin
  for mOutcome in [TAtlasRenameOutcome.Nothing, TAtlasRenameOutcome.Unchanged] do
  begin
    Assert.IsTrue(TAtlasRenameReport.Listed(mOutcome), TAtlasRenameReport.LogId(mOutcome));
    Assert.AreEqual<TAtlasRenameNotice>(TAtlasRenameNotice.Info, TAtlasRenameReport.Notice(mOutcome),
      TAtlasRenameReport.LogId(mOutcome));
  end;
end;

procedure TAtlasRenameReportTests.DoneOnlyListed;
begin
  Assert.IsTrue(TAtlasRenameReport.Listed(TAtlasRenameOutcome.Done));
  Assert.AreEqual<TAtlasRenameNotice>(TAtlasRenameNotice.None, TAtlasRenameReport.Notice(TAtlasRenameOutcome.Done));
end;

procedure TAtlasRenameReportTests.CancelledStaysSilent;
begin
  Assert.IsFalse(TAtlasRenameReport.Listed(TAtlasRenameOutcome.Cancelled));
  Assert.AreEqual<TAtlasRenameNotice>(TAtlasRenameNotice.None,
    TAtlasRenameReport.Notice(TAtlasRenameOutcome.Cancelled));
end;

procedure TAtlasRenameReportTests.LogIdsAreDistinct;
var
  mIndex, mOther: Integer;
begin
  Assert.AreEqual('rename: no-server', TAtlasRenameReport.LogId(TAtlasRenameOutcome.NoServer));
  Assert.AreEqual('rename: empty-edit', TAtlasRenameReport.LogId(TAtlasRenameOutcome.Nothing));
  for mIndex := Ord(Low(TAtlasRenameOutcome)) to Ord(High(TAtlasRenameOutcome)) do
  begin
    for mOther := mIndex + 1 to Ord(High(TAtlasRenameOutcome)) do
    begin
      Assert.AreNotEqual(TAtlasRenameReport.LogId(TAtlasRenameOutcome(mIndex)),
        TAtlasRenameReport.LogId(TAtlasRenameOutcome(mOther)));
    end;
  end;
end;

procedure TAtlasRenameReportTests.ReportWritesTheLine;
var
  mLines: string;
  mSink: TProc<string>;
begin
  mLines := '';
  mSink :=
    procedure(AText: string)
    begin
      mLines := mLines + AText + ';';
    end;
  TAtlasRenameReport.Report(TAtlasRenameOutcome.Done, 'Titel', 'fertig', mSink, nil);
  TAtlasRenameReport.Report(TAtlasRenameOutcome.Cancelled, 'Titel', 'abgebrochen', mSink, nil);
  Assert.AreEqual('fertig;', mLines);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRenameReportTests);

end.
