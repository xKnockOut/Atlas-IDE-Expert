/// <summary>Tests der Meldungen zu einem Befehl auf mehrere Issues (#3804): Gründe je Issue und je Prüfung.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BulkTexts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Welcher Grund neben einem Issue bzw. unter dem Befehl steht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkMessagesTests = class
  public
    /// <summary>Geändert und nicht begonnen haben keinen Grund.</summary>
    [Test]
    procedure NoReasonWithoutProblem;
    /// <summary>Bei einer Ablehnung steht, was der Tracker sagt, sonst Fehlerart und Status.</summary>
    [Test]
    procedure RejectionQuotesTheTracker;
    /// <summary>Ein unklares Issue verweist auf den Tracker; eine Meldung eines gestörten Servers hilft nicht.
    /// </summary>
    [Test]
    procedure UnclearPointsToTheIssue;
    /// <summary>Eine gescheiterte Prüfung nennt, was der Benutzer tun kann.</summary>
    [Test]
    procedure FailedCheckNamesTheWayOut;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>HTTP-Status 500.</summary>
  cServerError = 500;

/// <summary>Grund zu ATL-1 nach einem Schreibzugriff mit AError, AStatus und AMessage.</summary>
function ReasonOf(AError: TAtlasCiFetchError; AStatus: Integer; const AMessage: string): string;
begin
  Result := TAtlasBulkMessages.Reason(TAtlasBulkItem.Sent('ATL-1',
    TAtlasTrackerWriteResult.Failed(AError, AStatus, AMessage)));
end;

{ TAtlasBulkMessagesTests }

procedure TAtlasBulkMessagesTests.NoReasonWithoutProblem;
begin
  Assert.AreEqual('', TAtlasBulkMessages.Reason(TAtlasBulkItem.Create('ATL-1')), 'nicht begonnen');
  Assert.AreEqual('', TAtlasBulkMessages.Reason(TAtlasBulkItem.Sent('ATL-1', TAtlasTrackerWriteResult.Ok)),
    'geändert');
end;

procedure TAtlasBulkMessagesTests.RejectionQuotesTheTracker;
begin
  Assert.AreEqual('Unbekannter Sprint',
    ReasonOf(TAtlasCiFetchError.Invalid, TAtlasHttpStatus.cBadRequest, 'Unbekannter Sprint'));
  Assert.AreEqual(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerWriteForbidden,
    ['ATL-1', TAtlasHttpStatus.cForbidden]), ReasonOf(TAtlasCiFetchError.Unauthorized, TAtlasHttpStatus.cForbidden, ''));
end;

procedure TAtlasBulkMessagesTests.UnclearPointsToTheIssue;
var
  mUnclear: string;
  mItem: TAtlasBulkItem;
begin
  mUnclear := TAtlasBulkMessages.Text(TAtlasBulkMessageId.NoAnswer);
  Assert.AreEqual(mUnclear, ReasonOf(TAtlasCiFetchError.Timeout, 0, ''));
  Assert.AreEqual(mUnclear, ReasonOf(TAtlasCiFetchError.Server, cServerError, 'NullPointerException'));
  // GitHub: nur ein Teil steht am Issue, der Anbieter sagt es selbst.
  mItem := TAtlasBulkItem.Sent('#1', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid,
    TAtlasHttpStatus.cOk, 'nur ein Teil'));
  mItem.Outcome := TAtlasBulkOutcome.Unclear;
  Assert.AreEqual('nur ein Teil', TAtlasBulkMessages.Reason(mItem));
end;

procedure TAtlasBulkMessagesTests.FailedCheckNamesTheWayOut;
begin
  Assert.AreEqual(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.NotConfigured));
  Assert.AreEqual(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.NoCredentials));
  Assert.AreEqual(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteUnsupported),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.UnknownProvider));
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckDenied),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.Unauthorized));
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckFailed),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.Timeout));
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckFailed),
    TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.Invalid));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkMessagesTests);

end.
