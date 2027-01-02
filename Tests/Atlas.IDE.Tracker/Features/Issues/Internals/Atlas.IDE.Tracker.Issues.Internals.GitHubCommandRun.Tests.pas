/// <summary>Tests zum Anwenden eines Befehls auf ein GitHub-Issue (#3804) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandRun.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Rumpf des PATCH, Meilenstein, eigener Login, übergangene Änderungen und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubCommandRunTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Netz mit festen Antworten.</summary>
    FFake: TFakeMethodTransport;
    /// <summary>Hält FFake.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Antwort auf das Lesen und das Schreiben des Issues.</summary>
    procedure AnswerIssue(const ABefore, AAfter: string);
    /// <summary>Führt ACommand an #12 aus.</summary>
    function Run(const ACommand: string): TAtlasBulkItem;
    /// <summary>Führt ACommand an #12 aus; ohne Änderung des Issues mit dem Fehler AError.</summary>
    procedure AssertRejected(const ACommand: string; AError: TAtlasCiFetchError);
  public
    /// <summary>Texte auf Deutsch, Netz ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen, Netz freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Labels: vorhandene bleiben, geschrieben wird nur dieses Feld.</summary>
    [Test]
    procedure WritesOnlyChangedLabels;
    /// <summary>Zuständige hinzufügen und entfernen; @me ist der eigene Login.</summary>
    [Test]
    procedure WritesAssigneesWithOwnLogin;
    /// <summary>Der Meilenstein geht als Nummer hinaus.</summary>
    [Test]
    procedure WritesMilestoneNumber;
    /// <summary>Meilenstein entfernen: jeden, oder nur den genannten.</summary>
    [Test]
    procedure RemovesMilestone;
    /// <summary>Steht schon alles so da, wird nichts geschrieben, und das Issue zählt als unverändert.</summary>
    [Test]
    procedure NothingToChangeWritesNothing;
    /// <summary>Übergeht GitHub die Änderung trotz Antwort 200, gilt sie als abgelehnt.</summary>
    [Test]
    procedure IgnoredChangeIsRejected;
    /// <summary>Übernimmt GitHub nur einen Teil, ist das Issue geändert, aber nicht wie verlangt: unklar.</summary>
    [Test]
    procedure PartlyAppliedIsUnclear;
    /// <summary>Eine unlesbare Antwort auf das Schreiben ist kein Erfolg, ein fremdes Objekt kein leeres Issue.
    /// </summary>
    [Test]
    procedure UnreadableIssueIsNoSuccess;
    /// <summary>Zuerst der Meilenstein, dann das Issue: Zwischen Lesen und Schreiben des Issues liegt keine weitere
    /// Anfrage.</summary>
    [Test]
    procedure ReadsIssueRightBeforeWriting;
    /// <summary>Widerspricht der eigene Login einem anderen Teil, wird nichts geschrieben.</summary>
    [Test]
    procedure OwnLoginCanContradict;
    /// <summary>Scheitert das Lesen, ist nichts geändert; scheitert das Schreiben am Server, ist es offen.</summary>
    [Test]
    procedure OnlySentChangesAreUnclear;
    /// <summary>Ein unbekannter Meilenstein und ein ungültiger Befehl schreiben nichts.</summary>
    [Test]
    procedure BadCommandWritesNothing;
    /// <summary>Fehler beim Lesen und beim Schreiben mit Status und Text.</summary>
    [Test]
    procedure ErrorsAreReported;
    /// <summary>Kennungen, die keine sind, gehen nicht ins Netz.</summary>
    [Test]
    procedure BadKeyNeverReachesTheServer;
    /// <summary>Ist nach dem Lesen keine Zeit mehr übrig, geht kein PATCH mehr hinaus.</summary>
    [Test]
    procedure NoTimeLeftWritesNothing;
    /// <summary>Der Anbieter bietet Prüfen und Schreiben an.</summary>
    [Test]
    procedure ProviderOffersCommands;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.BulkRun,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandRun,
  Atlas.IDE.Tracker.Issues.Providers.GitHub;

const
  /// <summary>Anfang aller Adressen des Repositorys.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Issue der Tests: ein Label, eine Zuständige, ohne Meilenstein.</summary>
  cIssue = '{"number":12,"labels":[{"name":"bug"}],"assignees":[{"login":"kim"}],"milestone":null}';

type
  /// <summary>Netz, dessen Antworten auf GET länger brauchen als die Zeitgrenze des Aufrufs.</summary>
  TSlowReadTransport = class(TFakeMethodTransport, IAtlasCiTransport)
  public
    /// <summary>Wie beim Vorfahren, aber erst nach der doppelten Zeitgrenze.</summary>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

{ TSlowReadTransport }

function TSlowReadTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Sleep(2 * ATimeoutMs);
  Result := inherited Get(AUrl, ATimeoutMs, AStatus, AText, AError);
end;

{ TAtlasGitHubCommandRunTests }

procedure TAtlasGitHubCommandRunTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeMethodTransport.Create;
  FTransport := FFake;
end;

procedure TAtlasGitHubCommandRunTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FFake := nil;
  FTransport := nil;
end;

procedure TAtlasGitHubCommandRunTests.AnswerIssue(const ABefore, AAfter: string);
begin
  FFake.Answer('GET', cRepo + '/issues/12', 200, ABefore);
  FFake.Answer('PATCH', cRepo + '/issues/12', 200, AAfter);
end;

function TAtlasGitHubCommandRunTests.Run(const ACommand: string): TAtlasBulkItem;
begin
  Result := TAtlasGitHubCommandRun.Run(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 5000), '#12', ACommand);
end;

procedure TAtlasGitHubCommandRunTests.AssertRejected(const ACommand: string; AError: TAtlasCiFetchError);
var
  mItem: TAtlasBulkItem;
begin
  mItem := Run(ACommand);
  Assert.AreEqual(Ord(AError), Ord(mItem.Result.Error), ACommand);
  Assert.AreEqual(Ord(TAtlasBulkOutcome.Rejected), Ord(mItem.Outcome), ACommand);
end;

procedure TAtlasGitHubCommandRunTests.WritesOnlyChangedLabels;
begin
  AnswerIssue('{"number":12,"labels":[{"name":"bug"},{"name":"wip"}],"assignees":[]}',
    '{"number":12,"labels":[{"name":"bug"},{"name":"doku"}],"assignees":[]}');
  Assert.IsTrue(Run('label:doku -label:WIP label:Bug').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"labels":["bug","doku"]}', FFake.Bodies[0]);
end;

procedure TAtlasGitHubCommandRunTests.WritesAssigneesWithOwnLogin;
begin
  AnswerIssue(cIssue, '{"number":12,"labels":[{"name":"bug"}],"assignees":[{"login":"alex"}]}');
  FFake.Answer('GET', 'https://api.github.com/user', 200, '{"login":"alex"}');
  Assert.IsTrue(Run('assignee:@me -assignee:kim').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"assignees":["alex"]}', FFake.Bodies[0]);
end;

procedure TAtlasGitHubCommandRunTests.WritesMilestoneNumber;
begin
  AnswerIssue(cIssue, '{"number":12,"labels":[],"assignees":[],"milestone":{"number":7,"title":"v2.6.0"}}');
  FFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":3,"title":"v2.5.0"},{"number":7,"title":"v2.6.0"}]');
  Assert.IsTrue(Run('milestone:"v2.6.0"').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"milestone":7}', FFake.Bodies[0]);
end;

procedure TAtlasGitHubCommandRunTests.RemovesMilestone;
begin
  AnswerIssue('{"number":12,"labels":[],"assignees":[],"milestone":{"number":7,"title":"v2.6.0"}}', cIssue);
  Assert.IsTrue(Run('-milestone:').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"milestone":null}', FFake.Bodies[0]);
  Assert.IsTrue(Run('-milestone:v2.6.0').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"milestone":null}', FFake.Bodies[1]);
  Assert.IsTrue(Run('-milestone:v2.5.0').Outcome = TAtlasBulkOutcome.Unchanged);
  Assert.AreEqual(2, Integer(Length(FFake.Bodies)), 'anderer Meilenstein bleibt');
end;

procedure TAtlasGitHubCommandRunTests.NothingToChangeWritesNothing;
begin
  AnswerIssue('{"number":12,"labels":[{"name":"bug"}],"assignees":[{"login":"kim"}],' +
    '"milestone":{"number":7,"title":"v2.6.0"}}', '{}');
  FFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.IsTrue(Run('label:bug assignee:kim milestone:v2.6.0 -label:doku').Outcome = TAtlasBulkOutcome.Unchanged);
  Assert.AreEqual(0, Integer(Length(FFake.Bodies)));
end;

procedure TAtlasGitHubCommandRunTests.IgnoredChangeIsRejected;
begin
  AnswerIssue(cIssue, cIssue);
  FFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.AreEqual('GitHub hat die Änderung nicht übernommen. Vermutlich fehlt das Recht dazu.',
    Run('label:doku').Result.Message);
  AssertRejected('label:doku', TAtlasCiFetchError.Unauthorized);
  AssertRejected('-assignee:kim', TAtlasCiFetchError.Unauthorized);
  AssertRejected('assignee:alex', TAtlasCiFetchError.Unauthorized);
  AssertRejected('milestone:v2.6.0', TAtlasCiFetchError.Unauthorized);
end;

procedure TAtlasGitHubCommandRunTests.PartlyAppliedIsUnclear;
var
  mItem: TAtlasBulkItem;
begin
  AnswerIssue(cIssue, '{"number":12,"labels":[{"name":"bug"},{"name":"doku"}],"assignees":[{"login":"kim"}]}');
  mItem := Run('label:doku assignee:alex');
  Assert.AreEqual(Ord(TAtlasBulkOutcome.Unclear), Ord(mItem.Outcome));
  Assert.AreEqual('GitHub hat nur einen Teil der Änderung übernommen.', mItem.Result.Message);
  Assert.IsFalse(TAtlasBulkRun.EndsRun(mItem.Result), 'trifft nur dieses Issue');
end;

procedure TAtlasGitHubCommandRunTests.UnreadableIssueIsNoSuccess;
begin
  FFake.AnswerOnce('GET', cRepo + '/issues/12', 200, cIssue);
  FFake.AnswerOnce('GET', cRepo + '/issues/12', 200, '{}');
  AnswerIssue('{"number":13,"labels":[]}', '<html></html>');
  Assert.AreEqual(Ord(TAtlasBulkOutcome.Unclear), Ord(Run('label:doku').Outcome));
  AssertRejected('label:doku', TAtlasCiFetchError.Invalid);
  AssertRejected('label:doku', TAtlasCiFetchError.Invalid);
  Assert.AreEqual(1, Integer(Length(FFake.Bodies)), 'nur der erste Lauf schreibt');
end;

procedure TAtlasGitHubCommandRunTests.ReadsIssueRightBeforeWriting;
begin
  AnswerIssue(cIssue, '{"number":12,"labels":[],"assignees":[{"login":"alex"}],"milestone":{"number":7}}');
  FFake.Answer('GET', 'https://api.github.com/user', 200, '{"login":"alex"}');
  FFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.IsTrue(Run('assignee:@me milestone:v2.6.0').Result.Succeeded);
  Assert.AreEqual(4, Integer(Length(FFake.Calls)), string.Join('|', FFake.Calls));
  Assert.AreEqual('GET ' + cRepo + '/issues/12', FFake.Calls[2]);
  Assert.AreEqual('PATCH ' + cRepo + '/issues/12', FFake.Calls[3]);
end;

procedure TAtlasGitHubCommandRunTests.OwnLoginCanContradict;
begin
  AnswerIssue(cIssue, cIssue);
  FFake.Answer('GET', 'https://api.github.com/user', 200, '{"login":"Kim"}');
  AssertRejected('assignee:@me -assignee:kim', TAtlasCiFetchError.Invalid);
  Assert.AreEqual('„kim“ wird zugleich hinzugefügt und entfernt.', Run('assignee:@me -assignee:kim').Result.Message);
  Assert.AreEqual(0, Integer(Length(FFake.Bodies)));
end;

procedure TAtlasGitHubCommandRunTests.OnlySentChangesAreUnclear;
begin
  FFake.AnswerOnce('GET', cRepo + '/issues/12', 502, '');
  AssertRejected('label:doku', TAtlasCiFetchError.Server);
  FFake.Answer('GET', cRepo + '/issues/12', 200, cIssue);
  FFake.Answer('PATCH', cRepo + '/issues/12', 502, '');
  Assert.AreEqual(Ord(TAtlasBulkOutcome.Unclear), Ord(Run('label:doku').Outcome));
end;

procedure TAtlasGitHubCommandRunTests.BadCommandWritesNothing;
begin
  AnswerIssue(cIssue, cIssue);
  FFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.AreEqual('Einen offenen Meilenstein „v9“ gibt es hier nicht.', Run('milestone:v9').Result.Message);
  AssertRejected('milestone:v9', TAtlasCiFetchError.Invalid);
  AssertRejected('label:doku closed', TAtlasCiFetchError.Invalid);
  AssertRejected('', TAtlasCiFetchError.Invalid);
  Assert.AreEqual(0, Integer(Length(FFake.Bodies)));
end;

procedure TAtlasGitHubCommandRunTests.ErrorsAreReported;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FFake.AnswerOnce('GET', cRepo + '/issues/12', 401, '{"message":"Bad credentials"}');
  mResult := Run('label:doku').Result;
  Assert.AreEqual(401, mResult.Status);
  Assert.AreEqual('Bad credentials', mResult.Message);
  FFake.AnswerOnce('GET', cRepo + '/issues/12', 200, '[]');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(Run('label:doku').Result.Error));
  FFake.Answer('GET', cRepo + '/issues/12', 200, cIssue);
  FFake.Answer('PATCH', cRepo + '/issues/12', 422, '{"message":"Validation Failed"}');
  mResult := Run('label:doku').Result;
  Assert.AreEqual(422, mResult.Status);
  Assert.AreEqual('Validation Failed', mResult.Message);
end;

procedure TAtlasGitHubCommandRunTests.BadKeyNeverReachesTheServer;
begin
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasGitHubCommandRun.Run(
    TAtlasTrackerCall.Create(GitHubTarget, FTransport, 5000), 'ATL-1', 'label:doku').Result.Error));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasGitHubCommandRun.Run(
    TAtlasTrackerCall.Create(GitHubTarget, nil, 5000), '#12', 'label:doku').Result.Error));
  Assert.AreEqual(0, Integer(Length(FFake.Calls)));
end;

procedure TAtlasGitHubCommandRunTests.NoTimeLeftWritesNothing;
var
  mSlow: TSlowReadTransport;
  mItem: TAtlasBulkItem;
begin
  // Aus einer Variablen des Nachfahren zuweisen: Sonst gilt das Get des Vorfahren.
  mSlow := TSlowReadTransport.Create;
  FTransport := mSlow;
  FFake := mSlow;
  AnswerIssue(cIssue, '{"number":12,"labels":[{"name":"bug"},{"name":"doku"}]}');
  mItem := TAtlasGitHubCommandRun.Run(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 20), '#12', 'label:doku');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mItem.Result.Error));
  Assert.AreEqual(Ord(TAtlasBulkOutcome.Rejected), Ord(mItem.Outcome));
  Assert.AreEqual(0, Integer(Length(FFake.Bodies)));
end;

procedure TAtlasGitHubCommandRunTests.ProviderOffersCommands;
var
  mProvider: IAtlasTrackerProvider;
  mCommands: IAtlasTrackerBulkCommands;
  mCall: TAtlasTrackerCall;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  AnswerIssue(cIssue, '{"number":12,"labels":[],"assignees":[]}');
  FFake.Answer('GET', cRepo + '/labels', 200, '[{"name":"bug"}]');
  mCall := TAtlasTrackerCall.Create(GitHubTarget, FTransport, 5000);
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerBulkCommands, mCommands));
  Assert.IsTrue(mCommands.CheckCommand(mCall, TArray<string>.Create('#12'), '-label:bug', 0, mCheck, mError));
  Assert.IsTrue(mCheck.Valid);
  Assert.IsTrue(mCommands.RunCommand(mCall, '#12', '-label:bug').Outcome = TAtlasBulkOutcome.Changed);
  Assert.AreEqual('{"labels":[]}', FFake.Bodies[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubCommandRunTests);

end.
