unit Atlas.IDE.Tracker.Issues.Internals.CiReports.Tests;

// Tests der Bausteine aller CI-Anbieter (#1435): Kodierung von Adressteilen,
// erste Zeile einer Fehlermeldung, Fehlerart zum HTTP-Status, Sammeln der
// Fehlschläge mit Obergrenze, Dauer zweier Zeitpunkte und die erste Anfrage
// einer Abfrage über einen Transport mit festen Antworten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiReportsTests = class
  public
    [Test]
    procedure EncodeKeepsOnlyUnreserved;
    [Test]
    procedure FirstLineSkipsEmptyAndShortens;
    [Test]
    procedure ErrorOfStatus;
    [Test]
    procedure AddFailureStopsAtMaximum;
    [Test]
    procedure DurationOnlyForOrderedTimes;
    /// <summary>Nur 200 mit Inhalt zählt; sonst die Fehlerart des Status bzw. des Transports.</summary>
    [Test]
    procedure GetJsonMapsStatusAndTransportErrors;
    [Test]
    procedure RestMsNeverNegative;
    /// <summary>Abfragelimit: 429 oder 403 mit dem Text von GitHub; 401 ist immer die Anmeldung.</summary>
    [Test]
    procedure RateLimitHasTwoForms;
    [Test]
    procedure OutcomeOfIgnoresCase;
    /// <summary>Kein Array: Invalid; leer: NoBuild; erstes Element kein Objekt: Invalid.</summary>
    [Test]
    procedure FirstItemOfList;
    [Test]
    procedure CanFetchNeedsJobAndTransport;
    /// <summary>Zweiter Aufruf nur mit Restzeit und nur 200 zählt.</summary>
    [Test]
    procedure GetInRestUsesRemainingTime;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Diagnostics,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

{ TAtlasCiReportsTests }

procedure TAtlasCiReportsTests.EncodeKeepsOnlyUnreserved;
begin
  Assert.AreEqual('a-Z_0.~', TAtlasCiReports.Encode('a-Z_0.~'));
  Assert.AreEqual('gruppe%2Fprojekt', TAtlasCiReports.Encode('gruppe/projekt'));
  Assert.AreEqual('%C3%BC%20%3A', TAtlasCiReports.Encode(#$00FC' :'));
  Assert.AreEqual('', TAtlasCiReports.Encode(''));
end;

procedure TAtlasCiReportsTests.FirstLineSkipsEmptyAndShortens;
var
  mLine: string;
begin
  Assert.AreEqual('Erwartet 3', TAtlasCiReports.FirstLine(#13#10'  '#10'  Erwartet 3  '#10'Expected'));
  Assert.AreEqual('', TAtlasCiReports.FirstLine(''));
  mLine := TAtlasCiReports.FirstLine(StringOfChar('x', TAtlasCiReports.cMaxMessage + 20));
  Assert.AreEqual(TAtlasCiReports.cMaxMessage, Integer(Length(mLine)));
  Assert.IsTrue(mLine.EndsWith(#$2026));
end;

procedure TAtlasCiReportsTests.ErrorOfStatus;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, TAtlasCiReports.ErrorOfStatus(401));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, TAtlasCiReports.ErrorOfStatus(403));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, TAtlasCiReports.ErrorOfStatus(404));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.RateLimited, TAtlasCiReports.ErrorOfStatus(429));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, TAtlasCiReports.ErrorOfStatus(500));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, TAtlasCiReports.ErrorOfStatus(302));
end;

procedure TAtlasCiReportsTests.AddFailureStopsAtMaximum;
var
  mBuild: TAtlasCiBuild;
  mIndex: Integer;
begin
  mBuild := TAtlasCiBuild.Empty;
  TAtlasCiReports.AddFailure(mBuild, '', 'ohne Namen');
  Assert.AreEqual(0, Integer(Length(mBuild.Failures)));
  TAtlasCiReports.AddFailure(mBuild, ' A.B ', 'Meldung'#10'zweite Zeile');
  Assert.AreEqual('A.B', mBuild.Failures[0].Test);
  Assert.AreEqual('Meldung', mBuild.Failures[0].Message);
  for mIndex := 1 to TAtlasCiBuild.cMaxFailures + 5 do
  begin
    TAtlasCiReports.AddFailure(mBuild, 'T' + IntToStr(mIndex), '');
  end;
  Assert.AreEqual(TAtlasCiBuild.cMaxFailures, Integer(Length(mBuild.Failures)));
end;

procedure TAtlasCiReportsTests.DurationOnlyForOrderedTimes;
var
  mStart: TDateTime;
begin
  mStart := EncodeDateTime(2026, 12, 15, 9, 15, 0, 0);
  Assert.AreEqual(Int64(400000), TAtlasCiReports.DurationMs(mStart, IncSecond(mStart, 400)));
  Assert.AreEqual(Int64(0), TAtlasCiReports.DurationMs(0, mStart));
  Assert.AreEqual(Int64(0), TAtlasCiReports.DurationMs(mStart, 0));
  Assert.AreEqual(Int64(0), TAtlasCiReports.DurationMs(mStart, IncSecond(mStart, -1)));
end;

procedure TAtlasCiReportsTests.GetJsonMapsStatusAndTransportErrors;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci/ok', 200, '{}');
  mTransport.Answer('https://ci/missing', 404, 'Not Found');
  Assert.IsTrue(TAtlasCiReports.GetJson(mKeep, 'https://ci/ok', 1000, mText, mError));
  Assert.AreEqual('{}', mText);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.IsFalse(TAtlasCiReports.GetJson(mKeep, 'https://ci/missing', 1000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  Assert.AreEqual('', mText);
  // GitHub meldet ein erschöpftes Limit auch mit 403: Die Anmeldung ist nicht abgelehnt.
  mTransport.Answer('https://ci/limit', 403, '{"message": "API rate limit exceeded"}');
  mTransport.Answer('https://ci/forbidden', 403, '{"message": "Forbidden"}');
  Assert.IsFalse(TAtlasCiReports.GetJson(mKeep, 'https://ci/limit', 1000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.RateLimited, mError);
  Assert.AreEqual('', mText);
  Assert.IsFalse(TAtlasCiReports.GetJson(mKeep, 'https://ci/forbidden', 1000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(TAtlasCiReports.GetJson(mKeep, 'https://ci/ok', 1000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
end;

procedure TAtlasCiReportsTests.RateLimitHasTwoForms;
begin
  Assert.IsTrue(TAtlasCiReports.IsRateLimited(429, ''));
  Assert.IsTrue(TAtlasCiReports.IsRateLimited(403, '{"message": "API rate limit exceeded"}'));
  Assert.IsTrue(TAtlasCiReports.IsRateLimited(403, 'You have exceeded a secondary Rate Limit.'));
  Assert.IsFalse(TAtlasCiReports.IsRateLimited(403, '{"message": "Forbidden"}'));
  Assert.IsFalse(TAtlasCiReports.IsRateLimited(401, 'rate limit'));
end;

procedure TAtlasCiReportsTests.RestMsNeverNegative;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Assert.IsTrue(TAtlasCiReports.RestMs(60000, mWatch) > 0);
  Assert.IsTrue(TAtlasCiReports.RestMs(60000, mWatch) <= 60000);
  Assert.AreEqual(0, TAtlasCiReports.RestMs(-5, mWatch));
end;

procedure TAtlasCiReportsTests.OutcomeOfIgnoresCase;
const
  cKeys: array[0..1] of string = ('success', 'failed');
  cOutcomes: array[0..1] of TAtlasCiOutcome = (TAtlasCiOutcome.Success, TAtlasCiOutcome.Failure);
begin
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, TAtlasCiReports.OutcomeOf('FAILED', cKeys, cOutcomes));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, TAtlasCiReports.OutcomeOf('running', cKeys, cOutcomes));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, TAtlasCiReports.OutcomeOf('', cKeys, cOutcomes));
end;

procedure TAtlasCiReportsTests.FirstItemOfList;
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasCiReports.FirstItem(nil, mItem, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mList := TJsonRead.ParseArray('[]');
  try
    Assert.IsFalse(TAtlasCiReports.FirstItem(mList, mItem, mError));
    Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
  finally
    mList.Free;
  end;
  mList := TJsonRead.ParseArray('[1, {"id": 2}]');
  try
    Assert.IsFalse(TAtlasCiReports.FirstItem(mList, mItem, mError));
    Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  finally
    mList.Free;
  end;
  mList := TJsonRead.ParseArray('[{"id": 2}, {"id": 3}]');
  try
    Assert.IsTrue(TAtlasCiReports.FirstItem(mList, mItem, mError));
    Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
    Assert.AreEqual(2, TJsonRead.Int(mItem, 'id'));
  finally
    mList.Free;
  end;
end;

procedure TAtlasCiReportsTests.CanFetchNeedsJobAndTransport;
var
  mKeep: IAtlasCiTransport;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
  mJob: TAtlasCiJob;
begin
  mKeep := TFakeTransport.Create;
  mJob := TAtlasCiJob.Create('gitlab', 'https://gitlab.com', 'a/b', False, '');
  Assert.IsTrue(TAtlasCiReports.CanFetch(mJob, mKeep, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(0, mBuild.Number);
  Assert.IsFalse(TAtlasCiReports.CanFetch(mJob, nil, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.IsFalse(TAtlasCiReports.CanFetch(TAtlasCiJob.Create('gitlab', '', 'a/b', False, ''), mKeep, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
end;

procedure TAtlasCiReportsTests.GetInRestUsesRemainingTime;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mWatch: TStopwatch;
  mText: string;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci/report', 200, '{"a": 1}');
  mTransport.Answer('https://ci/fehlt', 404, '');
  mWatch := TStopwatch.StartNew;
  Assert.IsTrue(TAtlasCiReports.GetInRest(mKeep, 'https://ci/report', 60000, mWatch, mText));
  Assert.AreEqual('{"a": 1}', mText);
  Assert.IsFalse(TAtlasCiReports.GetInRest(mKeep, 'https://ci/fehlt', 60000, mWatch, mText));
  Assert.IsFalse(TAtlasCiReports.GetInRest(mKeep, 'https://ci/report', 0, mWatch, mText), 'keine Zeit mehr');
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)), 'ohne Restzeit kein Aufruf');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiReportsTests);

end.
