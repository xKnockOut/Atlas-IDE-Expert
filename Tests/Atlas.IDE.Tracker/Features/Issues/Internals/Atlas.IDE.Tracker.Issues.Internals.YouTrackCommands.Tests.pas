/// <summary>Tests zum Prüfen und Schreiben eines Befehls bei YouTrack (#3804) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackCommands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Anfrage, Wirkung, abgelehnte Befehle, Vorschläge und Schreiben je Issue.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackCommandsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Texte auf Deutsch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Befehl, Einfügemarke und alle Kennungen gehen maskiert hinaus, ohne vorangestelltes Projekt.
    /// </summary>
    [Test]
    procedure CheckSendsCommandAndKeys;
    /// <summary>Die Wirkung steht je Teilbefehl da, ohne HTML und Zeilenumbrüche.</summary>
    [Test]
    procedure EffectsArePlainText;
    /// <summary>Der Grund eines Fehlers kommt von YouTrack; Wirkungen fehlen dann.</summary>
    [Test]
    procedure ErrorOfPartIsTheProblem;
    /// <summary>Ein Befehl, der Issues löscht, gilt nie.</summary>
    [Test]
    procedure DeletingIsRefused;
    /// <summary>Eine Fehlerstelle ohne Fehlertext nennt das Wort.</summary>
    [Test]
    procedure MarkedWordIsTheProblem;
    /// <summary>Ergänzt ein Vorschlag das Wort an der Einfügemarke, ist der Befehl nur unvollständig, auch wenn
    /// YouTrack selbst einen Fehler nennt.</summary>
    [Test]
    procedure WordBeingTypedIsIncomplete;
    /// <summary>Zu einem Tippfehler nennt die Meldung das gemeinte Wort; dafür fragt Atlas mit dem Wortanfang nach.
    /// </summary>
    [Test]
    procedure TypoNamesTheRightWord;
    /// <summary>Liegt kein Wert nahe genug oder scheitert die zweite Anfrage, bleibt es bei der Meldung.</summary>
    [Test]
    procedure TypoWithoutMatchHasNoHint;
    /// <summary>Ein Fehler ohne Text und eine Fehlerstelle nur aus Leerraum: „unvollständig“.</summary>
    [Test]
    procedure ErrorWithoutTextIsIncomplete;
    /// <summary>Ohne Teilbefehl ist der Text unvollständig; ein leerer Text hat keinen Grund.</summary>
    [Test]
    procedure WithoutPartsIsIncomplete;
    /// <summary>Vorschläge beziehen sich auf den getippten Text.</summary>
    [Test]
    procedure SuggestionsBelongToText;
    /// <summary>Ein leerer Befehl fragt trotzdem nach Vorschlägen und gilt nicht.</summary>
    [Test]
    procedure EmptyCommandAsksForSuggestions;
    /// <summary>Fehler des Servers und Antworten, die kein Objekt sind.</summary>
    [Test]
    procedure CheckReportsErrors;
    /// <summary>Nennt YouTrack zu einem Teil keine Wirkung, steht dafür der Befehl da, und zwar einmal.</summary>
    [Test]
    procedure PartWithoutDescriptionShowsCommand;
    /// <summary>Lehnt YouTrack die Prüfung ab, kommt sein Text mit; bei einem gestörten Server und bei fehlendem
    /// Zugang nicht, dafür hat Atlas eigene Texte.</summary>
    [Test]
    procedure RefusedCheckKeepsTrackerMessage;
    /// <summary>Kennungen, die keine sind, und ein Ziel ohne Server gehen nicht ins Netz.</summary>
    [Test]
    procedure BadKeysNeverReachTheServer;
    /// <summary>Der Befehl geht unverändert an genau ein Issue.</summary>
    [Test]
    procedure RunSendsTextUnchanged;
    /// <summary>Lehnt YouTrack ab, kommen Status und Text zurück.</summary>
    [Test]
    procedure RunReportsRefusal;
    /// <summary>Der Anbieter bietet Prüfen und Schreiben an.</summary>
    [Test]
    procedure ProviderOffersCommands;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackCommands,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Anfang der Adresse zum Prüfen.</summary>
  cAssistUrl = 'https://beispiel.youtrack.cloud/api/commands/assist?fields=';
  /// <summary>Adresse zum Schreiben.</summary>
  cCommandUrl = 'https://beispiel.youtrack.cloud/api/commands';
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf beim YouTrack-Ziel über ATransport.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, cTimeoutMs);
end;

/// <summary>Kennungen ATL-1 und ATL-2.</summary>
function TwoKeys: TArray<string>;
begin
  Result := TArray<string>.Create('ATL-1', 'ATL-2');
end;

/// <summary>Prüfung von ACommand mit Einfügemarke am Ende aus der Antwort AJson.</summary>
function Parsed(const AJson, ACommand: string): TAtlasCommandCheck;
begin
  Assert.IsTrue(TAtlasYouTrackCommands.Parse(AJson, ACommand, Length(ACommand), Result), 'lesbar');
end;

{ TAtlasYouTrackCommandsTests }

procedure TAtlasYouTrackCommandsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasYouTrackCommandsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasYouTrackCommandsTests.CheckSendsCommandAndKeys;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"commands":[{"description":"x","error":false,"delete":false}]}');
  Assert.IsTrue(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'tag "neu"', 3, mCheck, mError));
  Assert.AreEqual('{"query":"tag \"neu\"","caret":3,"issues":[{"idReadable":"ATL-1"},{"idReadable":"ATL-2"}]}',
    mFake.Bodies[0]);
  Assert.IsTrue(mCheck.Valid);
  Assert.AreEqual('tag "neu"', mCheck.Answer.Text);
  Assert.AreEqual(3, mCheck.Answer.Caret);
end;

procedure TAtlasYouTrackCommandsTests.EffectsArePlainText;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"Set <b>Sprint</b> to\n <span class=\"v\">A &amp; B &lt;1&gt;</span>",' +
    '"error":false,"delete":false},{"description":"Add tag<br/>neu&nbsp;","error":false}]}', 'Sprint 42 tag neu');
  Assert.IsTrue(mCheck.Valid);
  Assert.AreEqual('Set Sprint to A & B <1>|Add tag neu', string.Join('|', mCheck.Effects));
  Assert.AreEqual('', mCheck.Problem);
end;

procedure TAtlasYouTrackCommandsTests.ErrorOfPartIsTheProblem;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"Set Sprint","error":false},{"description":"Unknown <b>Offn</b>",' +
    '"error":true}],"styleRanges":[{"start":10,"length":4,"style":"error"}]}', 'Sprint 42 Offn');
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual('Unknown Offn', mCheck.Problem);
  Assert.AreEqual(0, Integer(Length(mCheck.Effects)));
  Assert.AreEqual(1, Integer(Length(mCheck.Answer.Errors)));
end;

procedure TAtlasYouTrackCommandsTests.DeletingIsRefused;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"Set Sprint","error":false},{"description":"Delete issue",' +
    '"error":false,"delete":true}]}', 'Sprint 42 delete');
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual(0, Integer(Length(mCheck.Effects)));
  Assert.AreEqual('Der Befehl löscht Issues. Das macht Atlas nicht.', mCheck.Problem);
end;

procedure TAtlasYouTrackCommandsTests.MarkedWordIsTheProblem;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"Set Sprint","error":false}],"styleRanges":[{"start":10,"length":4,' +
    '"style":"error"}]}', 'Sprint 42 Offn');
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual('„Offn“ kennt YouTrack nicht.', mCheck.Problem);
end;

procedure TAtlasYouTrackCommandsTests.WordBeingTypedIsIncomplete;
const
  cAnswer = '{"commands":[{"description":"Unknown Zur","error":true}],"suggestions":[{"option":"Zurückgestellt",' +
    '"completionStart":8,"completionEnd":11}],"styleRanges":[{"start":8,"length":3,"style":"error"}]}';
var
  mCheck: TAtlasCommandCheck;
begin
  Assert.AreEqual('Der Befehl ist noch unvollständig.', Parsed(cAnswer, 'Zustand Zur').Problem);
  Assert.IsTrue(TAtlasYouTrackCommands.Parse(cAnswer, 'Zustand Zur', 3, mCheck));
  Assert.AreEqual('Unknown Zur', mCheck.Problem, 'Einfügemarke woanders');
end;

/// <summary>Meldung zu „Zustand Zurükgestellt“, wenn die Nachfrage mit AStatus und dem Vorschlag AOption antwortet.
/// </summary>
function ProblemOfTypo(AStatus: Integer; const AOption: string; out ABodies: TArray<string>): string;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cAssistUrl, 200, '{"commands":[{"description":"x"}],"styleRanges":[{"start":8,' +
    '"length":13,"style":"error"}]}');
  mFake.Answer('POST', cAssistUrl, AStatus, '{"suggestions":[{"option":"Zugewiesen"},{"option":"' + AOption + '"}]}');
  Assert.IsTrue(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'Zustand Zurükgestellt', 21, mCheck,
    mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mError));
  Assert.IsFalse(mCheck.Valid);
  ABodies := mFake.Bodies;
  Result := mCheck.Problem;
end;

procedure TAtlasYouTrackCommandsTests.TypoNamesTheRightWord;
var
  mBodies: TArray<string>;
begin
  Assert.AreEqual('„Zurükgestellt“ kennt YouTrack nicht. Meintest du „Zurückgestellt“?',
    ProblemOfTypo(200, 'Zurückgestellt', mBodies));
  Assert.AreEqual(2, Integer(Length(mBodies)), 'Anfragen');
  Assert.AreEqual('{"query":"Zustand Zu","caret":10,"issues":[{"idReadable":"ATL-1"},{"idReadable":"ATL-2"}]}',
    mBodies[1]);
end;

procedure TAtlasYouTrackCommandsTests.TypoWithoutMatchHasNoHint;
var
  mBodies: TArray<string>;
begin
  Assert.AreEqual('„Zurükgestellt“ kennt YouTrack nicht.', ProblemOfTypo(200, 'Zurück', mBodies));
  Assert.AreEqual('„Zurükgestellt“ kennt YouTrack nicht.', ProblemOfTypo(500, 'Zurückgestellt', mBodies));
end;

procedure TAtlasYouTrackCommandsTests.ErrorWithoutTextIsIncomplete;
begin
  Assert.AreEqual('Der Befehl ist noch unvollständig.',
    Parsed('{"commands":[{"description":null,"error":true}]}', 'Sprint').Problem);
  Assert.AreEqual('Der Befehl ist noch unvollständig.',
    Parsed('{"commands":[{"description":"x"}],"styleRanges":[{"start":6,"length":1,"style":"error"}]}',
    'Sprint ').Problem);
end;

procedure TAtlasYouTrackCommandsTests.WithoutPartsIsIncomplete;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[]}', 'Spr');
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual('Der Befehl ist noch unvollständig.', mCheck.Problem);
  mCheck := Parsed('{"commands":[]}', ' ');
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual('', mCheck.Problem);
end;

procedure TAtlasYouTrackCommandsTests.SuggestionsBelongToText;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"x","error":true}],"suggestions":[{"option":"Sprint 42",' +
    '"prefix":"{","suffix":"}","completionStart":7,"completionEnd":9}]}', 'Sprint 42');
  Assert.AreEqual(1, Integer(Length(mCheck.Answer.Suggestions)));
  Assert.AreEqual('{Sprint 42}', mCheck.Answer.Suggestions[0].Inserted);
  Assert.AreEqual(7, mCheck.Answer.Suggestions[0].Completion.Start);
end;

procedure TAtlasYouTrackCommandsTests.EmptyCommandAsksForSuggestions;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"suggestions":[{"option":"Sprint"}],"commands":[]}');
  Assert.IsTrue(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, '', 0, mCheck, mError));
  Assert.IsFalse(mCheck.Valid);
  Assert.AreEqual('', mCheck.Problem);
  Assert.AreEqual(1, Integer(Length(mCheck.Answer.Suggestions)));
end;

procedure TAtlasYouTrackCommandsTests.CheckReportsErrors;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cAssistUrl, 404, '');
  mFake.Answer('POST', cAssistUrl, 200, '[]');
  Assert.IsFalse(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'x', 1, mCheck, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mError));
  Assert.IsFalse(mCheck.Valid);
  Assert.IsFalse(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'x', 1, mCheck, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  Assert.IsFalse(mCheck.Valid);
end;

procedure TAtlasYouTrackCommandsTests.PartWithoutDescriptionShowsCommand;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Parsed('{"commands":[{"description":"Set Sprint"},{"error":false},{"description":""}]}', 'Sprint 42 neu');
  Assert.IsTrue(mCheck.Valid);
  Assert.AreEqual('Set Sprint|ohne Angabe der Wirkung: „Sprint 42 neu“', string.Join('|', mCheck.Effects));
end;

procedure TAtlasYouTrackCommandsTests.RefusedCheckKeepsTrackerMessage;
const
  cAnswer = '{"error":"Not Found","error_description":"Entity with id ATL-2 not found"}';
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cAssistUrl, 404, cAnswer);
  mFake.AnswerOnce('POST', cAssistUrl, 403, cAnswer);
  mFake.Answer('POST', cAssistUrl, 500, cAnswer);
  Assert.IsFalse(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'x', 1, mCheck, mError));
  Assert.AreEqual('Entity with id ATL-2 not found', mCheck.Problem);
  Assert.IsFalse(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'x', 1, mCheck, mError));
  Assert.AreEqual('', mCheck.Problem, 'kein Zugang');
  Assert.IsFalse(TAtlasYouTrackCommands.Check(CallOf(mTransport), TwoKeys, 'x', 1, mCheck, mError));
  Assert.AreEqual('', mCheck.Problem, 'Server gestört');
end;

procedure TAtlasYouTrackCommandsTests.BadKeysNeverReachTheServer;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mCall := CallOf(mTransport);
  Assert.IsFalse(TAtlasYouTrackCommands.Check(mCall, TArray<string>.Create('ATL-1', '../x'), 'x', 1, mCheck, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackCommands.Check(mCall, nil, 'x', 1, mCheck, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasYouTrackCommands.Run(mCall, '../x', 'x').Result.Error));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasYouTrackCommands.Run(mCall, 'ATL-1', ' ').Result.Error));
  mCall.Target.Url := '';
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasYouTrackCommands.Run(mCall, 'ATL-1', 'x').Result.Error));
  Assert.AreEqual(0, Integer(Length(mFake.Calls)));
end;

procedure TAtlasYouTrackCommandsTests.RunSendsTextUnchanged;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cCommandUrl, 200, '');
  Assert.IsTrue(TAtlasYouTrackCommands.Run(CallOf(mTransport), 'ATL-7',
    'add {Fix versions} v2.2.1 remove {Fix versions} v2.2.0').Result.Succeeded);
  Assert.AreEqual('POST ' + cCommandUrl, mFake.Calls[0]);
  Assert.AreEqual('{"query":"add {Fix versions} v2.2.1 remove {Fix versions} v2.2.0",' +
    '"issues":[{"idReadable":"ATL-7"}]}', mFake.Bodies[0]);
end;

procedure TAtlasYouTrackCommandsTests.RunReportsRefusal;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mItem: TAtlasBulkItem;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cCommandUrl, 400, '{"error":"bad_request","error_description":"Unbekannter Sprint"}');
  mItem := TAtlasYouTrackCommands.Run(CallOf(mTransport), 'ATL-7', 'Sprint 99');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mItem.Result.Error));
  Assert.AreEqual(400, mItem.Result.Status);
  Assert.AreEqual('Unbekannter Sprint', mItem.Result.Message);
  Assert.AreEqual('ATL-7', mItem.Key);
  Assert.IsTrue(mItem.Outcome = TAtlasBulkOutcome.Rejected, 'abgelehnt');
  mFake.Answer('POST', cCommandUrl, 500, '');
  Assert.IsTrue(TAtlasYouTrackCommands.Run(CallOf(mTransport), 'ATL-7', 'Sprint 99').Outcome =
    TAtlasBulkOutcome.Unclear, 'Fehler des Servers nach dem Senden');
end;

procedure TAtlasYouTrackCommandsTests.ProviderOffersCommands;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mCommands: IAtlasTrackerBulkCommands;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cAssistUrl, 200, '{"commands":[{"description":"Set Sprint"}]}');
  mFake.Answer('POST', cCommandUrl, 200, '');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerBulkCommands, mCommands));
  Assert.IsTrue(mCommands.CheckCommand(CallOf(mTransport), TwoKeys, 'Sprint 42', 9, mCheck, mError));
  Assert.IsTrue(mCheck.Valid);
  Assert.IsTrue(mCommands.RunCommand(CallOf(mTransport), 'ATL-1', 'Sprint 42').Outcome = TAtlasBulkOutcome.Changed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackCommandsTests);

end.
