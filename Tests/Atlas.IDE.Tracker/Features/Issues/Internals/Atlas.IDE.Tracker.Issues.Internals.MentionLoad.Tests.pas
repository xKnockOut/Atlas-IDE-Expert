/// <summary>Tests der Hintergrundarbeit für die Nennungen offener Issues (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionLoad.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Holen beim Tracker und Bilden der Nennungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionLoadTests = class
  private
    /// <summary>Antworten des Trackers.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Aufruf beim GitHub-Projekt beispiel/shop.</summary>
    function Call: TAtlasTrackerCall;
  public
    /// <summary>Legt den Transport an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Transport frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Holen: nur der Auszug bleibt, dazu die Namen für den Server.</summary>
    [Test]
    procedure FetchKeepsExtractOnly;
    /// <summary>Fehler des Trackers, Tracker ohne Liste und fehlendes Token.</summary>
    [Test]
    procedure FetchFailures;
    /// <summary>Antwort des Servers, Issues und Permalink ergeben das Buch.</summary>
    [Test]
    procedure BuildAnswersPerUnit;
    /// <summary>Nennt ein Issue nur die Klasse, gilt sie trotzdem nur für die Datei des Projekts.</summary>
    [Test]
    procedure ClassAloneBindsToProjectFile;
    /// <summary>Verschachtelte Klassen und ihre Methoden: Marke am Kopf und Sprung dorthin.</summary>
    [Test]
    procedure NestedClassesAreMarked;
    /// <summary>Unlesbare Antwort: kein Buch, nicht vollständig.</summary>
    [Test]
    procedure BuildWithoutAnswer;
    /// <summary>500 Issues mit je rund 3000 Zeichen: Auszug, Namen und Buch in weniger als 3 Sekunden.</summary>
    [Test]
    [Category('Benchmark')]
    procedure FiveHundredIssues;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Diagnostics,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionLoad,
  Atlas.IDE.Tracker.Issues.Internals.MentionList,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore,
  Atlas.IDE.Tracker.Issues.Providers.GitHub;

const
  /// <summary>Erste Seite der offenen Issues.</summary>
  cPage = 'https://api.github.com/repos/beispiel/shop/issues?state=open&per_page=100&page=1';

  /// <summary>Zeitpunkt des Abrufs in den Tests von Build: 22.12.2026 06:00 (UTC).</summary>
  cFetched = 46378.25;

/// <summary>Stand der Issues AIssues, geholt zu cFetched.</summary>
function Issues(const AIssues: TArray<TAtlasIssueText>): TAtlasOpenIssues;
begin
  Result := TAtlasOpenIssues.Empty;
  Result.Fetched := cFetched;
  Result.Issues := AIssues;
end;

/// <summary>Stand einer Datei bei jedem Commit: Zeile 2 liegt in TKasse.Buchen.</summary>
function OldText(const AFileName, ACommit: string; out AText: string): Boolean;
begin
  AText := 'procedure TKasse.Buchen;'#13#10'begin'#13#10'end;';
  Result := AFileName.EndsWith('.pas') and (ACommit <> '');
end;

{ TAtlasMentionLoadTests }

procedure TAtlasMentionLoadTests.Setup;
begin
  FPages := TTrackerPages.Create;
  FTransport := FPages;
end;

procedure TAtlasMentionLoadTests.TearDown;
begin
  FTransport := nil;
  FPages := nil;
end;

function TAtlasMentionLoadTests.Call: TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(FTransport, 'github', '', 'beispiel/shop');
end;

procedure TAtlasMentionLoadTests.FetchKeepsExtractOnly;
var
  mTracker: IAtlasTrackerProvider;
  mResult: TAtlasMentionFetch;
  mNow: TDateTime;
begin
  FPages.Answer(cPage, '[{"number":7,"title":"Buchen","body":"Geheimes zu TKasse.Buchen in Shop.Lager.pas:12."}]');
  mTracker := TAtlasGitHubTracker.Create;
  mNow := EncodeDate(2026, 12, 22);
  mResult := TAtlasMentionLoad.Fetch(mTracker, Call, False, mNow);
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mResult.Error));
  Assert.IsTrue(SameDateTime(mNow, mResult.Issues.Fetched));
  Assert.IsFalse(mResult.Issues.Comments);
  Assert.AreEqual(1, Integer(Length(mResult.Issues.Issues)));
  Assert.AreEqual('#7 Buchen', mResult.Issues.Issues[0].Key + ' ' + mResult.Issues.Issues[0].Title);
  Assert.AreEqual('TKasse.Buchen'#10'Shop.Lager.pas#L12-L12', mResult.Issues.Issues[0].Body);
  Assert.AreEqual('TKasse.Buchen,TKasse,Shop.Lager', string.Join(',', mResult.Names));
end;

procedure TAtlasMentionLoadTests.FetchFailures;
var
  mTracker: IAtlasTrackerProvider;
  mCall: TAtlasTrackerCall;
begin
  mTracker := TAtlasGitHubTracker.Create;
  FPages.Reject(cPage, 401);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(TAtlasMentionLoad.Fetch(mTracker, Call, False, 1).Error));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasMentionLoad.Fetch(nil, Call, False, 1).Error));
  mCall := Call;
  mCall.Transport := nil;
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(TAtlasMentionLoad.Fetch(mTracker, mCall, False, 1).Error));
end;

procedure TAtlasMentionLoadTests.BuildAnswersPerUnit;
var
  mBook: IAtlasMentionBook;
  mComplete: Boolean;
begin
  mBook := TAtlasMentionLoad.Build(Issues([
    TAtlasIssueText.Create('#7', 'Buchen', 'TKasse.Buchen'),
    TAtlasIssueText.Create('#8', 'Verweis', '/blob/ab12cd3/Shop.Kasse.pas#L2-L2')]),
    '{"complete":true,"units":[{"name":"Shop.Kasse","file":"C:/P/Shop.Kasse.pas"}],' +
    '"symbols":[{"name":"TKasse.Buchen","unit":"Shop.Kasse"}]}', OldText, mComplete);
  Assert.IsTrue(mComplete);
  Assert.AreEqual(Double(cFetched), Double(mBook.Fetched), 'Zeitpunkt des Abrufs');
  Assert.AreEqual('#7,#8', string.Join(',', mBook.KeysOf('Shop.Kasse')));
  Assert.AreEqual('#7,#8', string.Join(',', mBook.KeysAt('Shop.Kasse', 'procedure TKasse.Buchen;',
    TAtlasMentionPrecision.Symbol)));
end;

procedure TAtlasMentionLoadTests.ClassAloneBindsToProjectFile;
var
  mBook: IAtlasMentionBook;
  mComplete: Boolean;
begin
  mBook := TAtlasMentionLoad.Build(Issues([TAtlasIssueText.Create('#7', 'TKasse rundet falsch', '')]),
    '{"complete":true,"units":[],"symbols":[{"name":"TKasse","unit":"Shop.Kasse","file":"C:/P/Shop.Kasse.pas",' +
    '"kind":"type"}]}', nil, mComplete);
  Assert.AreEqual('Shop.Kasse', mBook.UnitOf('C:\P\Shop.Kasse.pas'));
  Assert.AreEqual('', mBook.UnitOf('D:\Fremd\Shop.Kasse.pas'), 'gleicher Name an anderer Stelle');
  Assert.AreEqual('#7', string.Join(',', mBook.KeysOf('Shop.Kasse')));
end;

procedure TAtlasMentionLoadTests.NestedClassesAreMarked;
const
  cAnswer = '{"complete":true,"units":[],"symbols":[' +
    '{"name":"TOuter.TInner","unit":"Shop.Kasse","file":"","kind":"type"},' +
    '{"name":"TOuter.TInner.Run","unit":"Shop.Kasse","file":"","kind":"method"},' +
    '{"name":"TOuter","unit":"Shop.Kasse","file":"","kind":"type"}]}';
  cText = 'unit Shop.Kasse;'#13#10'type'#13#10'  TOuter = class'#13#10'    TInner = class'#13#10 +
    'procedure TOuter.TInner.Run;';
var
  mBook: IAtlasMentionBook;
  mComplete: Boolean;
begin
  mBook := TAtlasMentionLoad.Build(Issues([TAtlasIssueText.Create('#7', 'TOuter.TInner.Run', ''),
    TAtlasIssueText.Create('#8', 'TOuter.TInner', ''), TAtlasIssueText.Create('#9', 'TOuter.TInner.Fehlt', '')]),
    cAnswer, nil, mComplete);
  Assert.AreEqual('#7', string.Join(',', mBook.KeysAt('Shop.Kasse', 'procedure TOuter.TInner.Run;',
    TAtlasMentionPrecision.Symbol)));
  Assert.AreEqual('#8,#9', string.Join(',', mBook.KeysAt('Shop.Kasse', '    TInner = class',
    TAtlasMentionPrecision.Symbol)));
  Assert.AreEqual('', string.Join(',', mBook.KeysAt('Shop.Kasse', '  TOuter = class',
    TAtlasMentionPrecision.Symbol)));
  Assert.AreEqual(5, TAtlasMentionLists.LineOf(cText, mBook.PlacesOf('Shop.Kasse', '#7')[0]));
  Assert.AreEqual(4, TAtlasMentionLists.LineOf(cText, mBook.PlacesOf('Shop.Kasse', '#8')[0]));
end;

procedure TAtlasMentionLoadTests.BuildWithoutAnswer;
var
  mComplete: Boolean;
begin
  Assert.IsNull(TAtlasMentionLoad.Build(TAtlasOpenIssues.Empty, '', nil, mComplete));
  Assert.IsFalse(mComplete);
end;

procedure TAtlasMentionLoadTests.FiveHundredIssues;
const
  cIssues = 500;
  cParagraphs = 30;
var
  mIssues: TArray<TAtlasIssueText>;
  mBody: TArray<string>;
  mIndex: Integer;
  mWatch: TStopwatch;
  mComplete: Boolean;
  mBook: IAtlasMentionBook;
begin
  SetLength(mBody, cParagraphs);
  for mIndex := 0 to High(mBody) do
  begin
    mBody[mIndex] := Format('Der Dialog aus Shop.Kasse.pas:%d ruft TKasse.Buchen%d; danach zeigt die Leiste den Stand.',
      [mIndex + 1, mIndex]);
  end;
  SetLength(mIssues, cIssues);
  for mIndex := 0 to High(mIssues) do
  begin
    mIssues[mIndex] := TAtlasIssueText.Create('#' + IntToStr(mIndex), 'Issue', string.Join(#10, mBody));
  end;
  mWatch := TStopwatch.StartNew;
  for mIndex := 0 to High(mIssues) do
  begin
    mIssues[mIndex] := TAtlasIssueMentions.Extract(mIssues[mIndex]);
  end;
  Assert.IsTrue(Length(TAtlasIssueMentions.Candidates(mIssues)) > 0);
  mBook := TAtlasMentionLoad.Build(Issues(mIssues), '{"complete":true,"units":[{"name":"Shop.Kasse","file":""}],' +
    '"symbols":[{"name":"TKasse","unit":"Shop.Kasse"}]}', nil, mComplete);
  mWatch.Stop;
  Assert.AreEqual(cIssues, Integer(Length(mBook.KeysOf('Shop.Kasse'))));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 3000, 'Dauer ' + IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionLoadTests);

end.
