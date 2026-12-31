unit Atlas.IDE.Tracker.Issues.Internals.NewIssueSimilar.Tests;

// Tests der ähnlichen Issues beim Anlegen (#3805) ohne Netz, VCL und IDE: Suchbegriffe aus Titel, Beschreibung und
// Ausnahmetext, Rangfolge der Treffer, Kommentarentwurf und die Entscheidung je Eingabe, ob gesucht wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueSimilar;

type
  /// <summary>Suchbegriffe aus Titel und Beschreibung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueSimilarTermsTests = class
  private
    /// <summary>Prüft beide Suchtexte zum Titel ATitle.</summary>
    procedure Check(const ATitle, AQuery, AWider: string);
    /// <summary>Prüft beide Suchtexte zur Beschreibung AText bei leerem Titel.</summary>
    procedure CheckText(const AText, AQuery, AWider: string);
  public
    [Test]
    procedure GermanEnglishAndMixedTitles;
    [Test]
    procedure QuerySyntaxNeverSurvives;
    [Test]
    procedure IdentifiersBeforeLongWordsAtMostFour;
    [Test]
    procedure DuplicatesByStemAndNumbersFallAway;
    [Test]
    procedure ShortSingleTermDoesNotSearch;
    [Test]
    procedure StemsSplitIdentifiers;
    [Test]
    procedure EmptyTitleTakesFirstTextLine;
    [Test]
    procedure EmptyTitleWithExceptionQuotesTheClass;
    /// <summary>Die Meldung steht im Text der IDE in Anführungszeichen, die CleanMessage sonst entfernt.</summary>
    [Test]
    procedure ExceptionTextOfTheIdeKeepsItsMessage;
    /// <summary>Dateien und Methoden mit großem „E“ (ERechnung.pas, TKunde.EMailSenden) sind keine Ausnahmeklassen.
    /// </summary>
    [Test]
    procedure PartsOfDottedNamesAreNoExceptions;
    [Test]
    procedure TitleWithoutTermsFallsBackToDescription;
    [Test]
    procedure FixedQueryKeepsStemsOfTheTitle;
    [Test]
    procedure SameAsComparesSearches;
  end;

  /// <summary>Rangfolge der Treffer und Kommentarentwurf.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueSimilarRankTests = class
  private
    FIssues: TArray<TAtlasTrackerIssue>;
    /// <summary>Treffer AKey mit Titel und Zustand anhängen.</summary>
    procedure Add(const AKey, ATitle: string; const AState: string = 'open'; AResolved: Boolean = False);
    /// <summary>Kennungen in der Rangfolge zum Titel ATitle, mit Leerzeichen.</summary>
    function Ranked(const ATitle: string; const AProvider: string = 'youtrack'; const AEndState: string = ''): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RareWordBeforeCommonWord;
    [Test]
    procedure IdentifierMatchesPlainWord;
    [Test]
    procedure TitleBeforeDescriptionAndTrackerOrder;
    [Test]
    procedure ResolvedBehindOpenEvenWithMorePoints;
    [Test]
    procedure ResolvedByFlagEndStateAndName;
    [Test]
    procedure AtMostFiveAndEachKeyOnce;
    [Test]
    procedure KeepsStateAndDate;
    [Test]
    procedure CommentTextJoinsTitleAndDescription;
  end;

  /// <summary>Entscheidung je Eingabe.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueSimilarWatchTests = class
  private
    FWatch: TAtlasNewIssueSimilarWatch;
    FNewTarget: Boolean;
    /// <summary>Eingabe ATitle im Projekt AProject; merkt FNewTarget.</summary>
    function Input(const ATitle: string; const AProject: string = 'ATL';
      const ADescription: string = ''): TAtlasNewIssueSimilarStep;
    /// <summary>Prüft Schritt und FNewTarget.</summary>
    procedure Check(AExpected, AStep: TAtlasNewIssueSimilarStep; ANewTarget: Boolean; const AMessage: string);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SameTermsKeep;
    [Test]
    procedure OtherProjectSearchesAgain;
    [Test]
    procedure WithoutTermsOrTrackerClears;
    [Test]
    procedure DescriptionCountsOnlyWithoutTitle;
    /// <summary>Gesucht wird nach dem eigenen Titel und Text, nie nach dem, was eine Vorlage mitbringt.</summary>
    [Test]
    procedure TemplateTextDoesNotCount;
    [Test]
    procedure BugDraftUsesItsQueryUntilTheTitleChanges;
    [Test]
    procedure StartForgetsTheLastDialog;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

{ TAtlasNewIssueSimilarTermsTests }

procedure TAtlasNewIssueSimilarTermsTests.Check(const ATitle, AQuery, AWider: string);
var
  mTerms: TAtlasNewIssueSimilarTerms;
begin
  mTerms := TAtlasNewIssueSimilarity.TermsOf(ATitle);
  Assert.AreEqual(AQuery, mTerms.Query, False, ATitle);
  Assert.AreEqual(AWider, mTerms.Wider, False, ATitle);
end;

procedure TAtlasNewIssueSimilarTermsTests.CheckText(const AText, AQuery, AWider: string);
var
  mTerms: TAtlasNewIssueSimilarTerms;
begin
  mTerms := TAtlasNewIssueSimilarity.TermsFor('', AText);
  Assert.AreEqual(AQuery, mTerms.Query, False, AText);
  Assert.AreEqual(AWider, mTerms.Wider, False, AText);
end;

procedure TAtlasNewIssueSimilarTermsTests.GermanEnglishAndMixedTitles;
begin
  Check('Speicherleck beim Schließen', 'speicherleck schließen', 'speicherleck');
  Check('Fehler: TKunde.Laden (Zeile 12) wirft "nil"', 'tkunde laden zeile wirft', 'tkunde laden');
  Check('project: ATL -state: Fixed', 'atl project state fixed', 'atl project');
  Check('Access violation when closing the "Options" dialog (Win64)', 'violation closing options access',
    'violation closing');
  Check('Größe ändern', 'ändern größe', 'ändern');
  Check('Zugriffsverletzung beim Schl', 'zugriffsverletzung schl', 'zugriffsverletzung');
  Check('AV beim Speichern', 'speichern', '');
  Check('Der Fehler ist', '', '');
  Check('', '', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.QuerySyntaxNeverSurvives;
var
  mTerms: TAtlasNewIssueSimilarTerms;
  mChar: Char;
begin
  mTerms := TAtlasNewIssueSimilarity.TermsOf('(Kasse): "Rabatt" {State} #12 -tag „Größe“ – NOT laden OR AND');
  for mChar in '(){}:#-"„“–' do
  begin
    Assert.AreEqual(0, Pos(mChar, mTerms.Query), mTerms.Query);
  end;
  Assert.AreEqual('rabatt kasse state größe', mTerms.Query, False);
  // Kleinschreibung: OR und NOT wären sonst Operatoren.
  Check('OR NOT AND XOR Rabatt', 'xor rabatt', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.IdentifiersBeforeLongWordsAtMostFour;
begin
  Check('Win64 Zugriffsverletzungsfehler in TKunde beim foo_bar', 'foo_bar tkunde zugriffsverletzungsfehler win64',
    'foo_bar tkunde');
  Check('Rechnungsdruck verliert Kopfzeile Fusszeile Logo Rand', 'rechnungsdruck kopfzeile fusszeile verliert',
    'rechnungsdruck kopfzeile');
  Check('Rabatt ' + StringOfChar('x', 61), 'rabatt', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.DuplicatesByStemAndNumbersFallAway;
begin
  Check('Rechnung und Rechnungen drucken', 'rechnung drucken', 'rechnung');
  Check('1234 5678 Rabatt 12_34 ___', 'rabatt', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.ShortSingleTermDoesNotSearch;
begin
  Check('Save', '', '');
  Check('Saves', 'saves', '');
  Assert.AreEqual(0, Integer(Length(TAtlasNewIssueSimilarity.TermsOf('Save').Stems)), 'ohne Suche keine Stämme');
  // Der stärkere von zwei Begriffen ist allein zu kurz für eine zweite Suche.
  Check('Save Icon', 'save icon', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.StemsSplitIdentifiers;
begin
  Assert.AreEqual('kund lad laedt kundennumm', string.Join(' ',
    TAtlasNewIssueSimilarity.TermsOf('Fehler: TKunde.Laden, TKunde lädt Kundennummer').Stems));
end;

procedure TAtlasNewIssueSimilarTermsTests.EmptyTitleTakesFirstTextLine;
begin
  CheckText('## Beschreibung'#10#10'Fundstelle: `Main.pas`, Zeile 3'#10'Verhalten:'#10'```pascal'#10 +
    'begin Kassenbuch'#10'```'#10'_No response_'#10'Rabatt wird doppelt gerechnet'#10'Zweite Textzeile',
    'gerechnet doppelt rabatt', 'gerechnet doppelt');
  CheckText('~~~'#10'nur Quelltext'#10'~~~', '', '');
  CheckText('', '', '');
end;

procedure TAtlasNewIssueSimilarTermsTests.EmptyTitleWithExceptionQuotesTheClass;
begin
  CheckText('Beim Buchen:'#10'```'#10'`EAccessViolation`: Zugriffsverletzung bei Adresse 00401234 in Modul ' +
    '"Kasse.exe"'#10'```', '"EAccessViolation" zugriffsverletzung adresse modul',
    '"EAccessViolation" zugriffsverletzung');
  CheckText('EAbort', '"EAbort"', '');
  CheckText('ERROR beim Start der Kasse zum ENDE', 'ende start kasse', 'ende start');
end;

procedure TAtlasNewIssueSimilarTermsTests.ExceptionTextOfTheIdeKeepsItsMessage;
begin
  CheckText('Im Projekt Kasse.exe ist eine Exception der Klasse EDatabaseError mit der Meldung ''Feld Preis nicht ' +
    'gefunden'' aufgetreten.', '"EDatabaseError" gefunden preis feld', '"EDatabaseError" gefunden');
  CheckText('Project Kasse.exe raised exception class EConvertError with message '''''' is not a valid integer ' +
    'value''.', '"EConvertError" integer valid value', '"EConvertError" integer');
end;

procedure TAtlasNewIssueSimilarTermsTests.PartsOfDottedNamesAreNoExceptions;
begin
  CheckText('Fundstelle: `ERechnung.pas`, Zeile 3', '', '');
  CheckText('Methode: `TKunde.EMailSenden`', '', '');
  CheckText('```pascal'#10'EMail.Text := Kunde.EMail;'#10'```', '', '');
  // Absturzfall des Servers: die Fakten davor nennen auch Namen mit „E“.
  CheckText('- Methode: `TExport.ERechnungSchreiben`'#10'- Datei: `ERechnung.pas`, Zeile 3'#10 +
    '- Ausnahme: `EStreamError`: Datei gesperrt', '"EStreamError" gesperrt datei', '"EStreamError" gesperrt');
  CheckText('```pascal'#10'raise EKasseGesperrt.Create(''Kasse gesperrt'');'#10'```',
    '"EKasseGesperrt" gesperrt kasse', '"EKasseGesperrt" gesperrt');
  CheckText('Es kam EAbort. Danach war Ruhe', '"EAbort" danach ruhe war', '"EAbort" danach');
end;

procedure TAtlasNewIssueSimilarTermsTests.TitleWithoutTermsFallsBackToDescription;
begin
  Assert.AreEqual('rabatt', TAtlasNewIssueSimilarity.TermsFor('Fehler: ', 'Rabatt').Query, False, 'nur Vorsatz');
  Assert.AreEqual('kassenbuch', TAtlasNewIssueSimilarity.TermsFor('Kassenbuch', 'Rabatt').Query, False,
    'Titel vor Beschreibung');
end;

procedure TAtlasNewIssueSimilarTermsTests.FixedQueryKeepsStemsOfTheTitle;
var
  mTerms: TAtlasNewIssueSimilarTerms;
begin
  mTerms := TAtlasNewIssueSimilarity.TermsOfQuery('EAccessViolation TMain.FormClose', 'Zugriffsverletzung');
  Assert.AreEqual('EAccessViolation TMain.FormClose', mTerms.Query, False);
  Assert.AreEqual('', mTerms.Wider);
  Assert.AreEqual(1, Integer(Length(mTerms.Stems)));
end;

procedure TAtlasNewIssueSimilarTermsTests.SameAsComparesSearches;
var
  mTerms: TAtlasNewIssueSimilarTerms;
begin
  mTerms := TAtlasNewIssueSimilarity.TermsOf('Speicherleck beim Schließen');
  Assert.IsTrue(mTerms.SameAs(TAtlasNewIssueSimilarity.TermsOf('Das Speicherleck: Schließen!')));
  Assert.IsFalse(mTerms.SameAs(TAtlasNewIssueSimilarity.TermsOf('Speicherleck')));
  Assert.IsTrue(TAtlasNewIssueSimilarTerms.None.SameAs(TAtlasNewIssueSimilarity.TermsOf('')));
end;

{ TAtlasNewIssueSimilarRankTests }

procedure TAtlasNewIssueSimilarRankTests.SetUp;
begin
  FIssues := nil;
end;

procedure TAtlasNewIssueSimilarRankTests.TearDown;
begin
  FIssues := nil;
end;

procedure TAtlasNewIssueSimilarRankTests.Add(const AKey, ATitle, AState: string; AResolved: Boolean);
var
  mIssue: TAtlasTrackerIssue;
begin
  mIssue := TAtlasTrackerIssue.Empty;
  mIssue.Key := AKey;
  mIssue.Title := ATitle;
  mIssue.State := AState;
  mIssue.Resolved := AResolved;
  FIssues := FIssues + [mIssue];
end;

function TAtlasNewIssueSimilarRankTests.Ranked(const ATitle, AProvider, AEndState: string): string;
var
  mIssue: TAtlasNewIssueSimilar;
begin
  Result := '';
  for mIssue in TAtlasNewIssueSimilarity.Rank(FIssues, TAtlasNewIssueSimilarity.TermsOf(ATitle).Stems, AProvider,
    TArray<string>.Create(AEndState)) do
  begin
    Result := Trim(Result + ' ' + mIssue.Key);
    if mIssue.Resolved then
    begin
      Result := Result + '*';
    end;
  end;
end;

procedure TAtlasNewIssueSimilarRankTests.RareWordBeforeCommonWord;
begin
  Add('A-1', 'Dialog öffnen');
  Add('A-2', 'Speicherleck im Editor');
  Add('A-3', 'Dialog schließt nicht');
  Assert.AreEqual('A-2 A-1 A-3', Ranked('Speicherleck Dialog'));
end;

procedure TAtlasNewIssueSimilarRankTests.IdentifierMatchesPlainWord;
begin
  Add('A-1', 'Rabatt falsch');
  Add('A-2', 'Kunde wird nicht geladen');
  Add('A-3', 'TKunde.Laden wirft');
  Assert.AreEqual('A-3 A-2 A-1', Ranked('TKunde wirft beim Start'));
end;

procedure TAtlasNewIssueSimilarRankTests.TitleBeforeDescriptionAndTrackerOrder;
begin
  Add('A-1', 'Etwas anderes');
  Add('A-2', 'Noch etwas anderes');
  Add('A-3', 'Speicherlecks');
  Assert.AreEqual('A-3 A-1 A-2', Ranked('Speicherleck'), 'nur in der Beschreibung gefunden steht hinten');
end;

procedure TAtlasNewIssueSimilarRankTests.ResolvedBehindOpenEvenWithMorePoints;
begin
  Add('A-1', 'Speicherleck im Dialog', 'Erledigt', True);
  Add('A-2', 'Dialog');
  Assert.AreEqual('A-2 A-1*', Ranked('Speicherleck Dialog'));
end;

procedure TAtlasNewIssueSimilarRankTests.ResolvedByFlagEndStateAndName;
begin
  Add('A-1', 'Speicherleck', 'Abgenommen');
  Add('A-2', 'Speicherleck', 'Offen');
  Assert.AreEqual('A-1 A-2', Ranked('Speicherleck'), 'unbekannter Name ohne Zeitstempel gilt als offen');
  Assert.AreEqual('A-2 A-1*', Ranked('Speicherleck', 'youtrack', 'Abgenommen'));
  FIssues := nil;
  Add('#1', 'Speicherleck', 'closed');
  Add('#2', 'Speicherleck');
  Assert.AreEqual('#2 #1*', Ranked('Speicherleck', 'github'));
end;

procedure TAtlasNewIssueSimilarRankTests.AtMostFiveAndEachKeyOnce;
begin
  Add('A-1', 'Speicherleck');
  Add('a-1', 'Speicherleck');
  Add('A-2', 'Speicherleck');
  Add('A-3', 'Speicherleck');
  Add('A-4', 'Speicherleck');
  Add('A-5', 'Speicherleck');
  Add('A-6', 'Speicherleck');
  Assert.AreEqual('A-1 A-2 A-3 A-4 A-5', Ranked('Speicherleck'));
  FIssues := nil;
  Assert.AreEqual('', Ranked('Speicherleck'));
end;

procedure TAtlasNewIssueSimilarRankTests.KeepsStateAndDate;
var
  mFound: TArray<TAtlasNewIssueSimilar>;
begin
  Add('A-1', 'Speicherleck', 'In Arbeit');
  FIssues[0].Created := EncodeDate(2026, 11, 30);
  mFound := TAtlasNewIssueSimilarity.Rank(FIssues, nil, 'youtrack', nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('A-1 Speicherleck (In Arbeit)', mFound[0].Text);
  Assert.AreEqual(EncodeDate(2026, 11, 30), mFound[0].Created, 1 / SecsPerDay);
end;

procedure TAtlasNewIssueSimilarRankTests.CommentTextJoinsTitleAndDescription;
begin
  Assert.AreEqual('Leck'#10#10'Fundstelle: `Main.pas`',
    TAtlasNewIssueSimilarity.CommentText(' Leck ', 'Fundstelle: `Main.pas`'#10));
  Assert.AreEqual('Leck', TAtlasNewIssueSimilarity.CommentText('Leck', ' '));
  Assert.AreEqual('Text', TAtlasNewIssueSimilarity.CommentText('', 'Text'));
end;

{ TAtlasNewIssueSimilarWatchTests }

procedure TAtlasNewIssueSimilarWatchTests.SetUp;
begin
  FWatch := TAtlasNewIssueSimilarWatch.Create;
  FWatch.Start('', '');
end;

procedure TAtlasNewIssueSimilarWatchTests.TearDown;
begin
  FreeAndNil(FWatch);
end;

function TAtlasNewIssueSimilarWatchTests.Input(const ATitle, AProject, ADescription: string):
  TAtlasNewIssueSimilarStep;
var
  mInput: TAtlasNewIssueSimilarInput;
begin
  mInput := Default(TAtlasNewIssueSimilarInput);
  if AProject <> '' then
  begin
    mInput.Target := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', AProject, '');
  end;
  mInput.Title := ATitle;
  mInput.Description := ADescription;
  mInput.OwnTitle := ATitle;
  mInput.OwnText := ADescription;
  Result := FWatch.Input(mInput, FNewTarget);
end;

procedure TAtlasNewIssueSimilarWatchTests.Check(AExpected, AStep: TAtlasNewIssueSimilarStep; ANewTarget: Boolean;
  const AMessage: string);
begin
  Assert.AreEqual<TAtlasNewIssueSimilarStep>(AExpected, AStep, AMessage);
  Assert.AreEqual(ANewTarget, FNewTarget, AMessage);
end;

procedure TAtlasNewIssueSimilarWatchTests.SameTermsKeep;
begin
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck'), True, 'erste Eingabe');
  Assert.AreEqual('speicherleck', FWatch.Terms.Query);
  Assert.AreEqual('ATL', FWatch.Target.Project);
  Check(TAtlasNewIssueSimilarStep.Keep, Input('Das Speicherleck '), False, 'gleiche Begriffe');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck Dialog'), False, 'ein Begriff mehr');
end;

procedure TAtlasNewIssueSimilarWatchTests.OtherProjectSearchesAgain;
begin
  Input('Speicherleck');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck', 'BER'), True, 'anderes Projekt');
  Assert.AreEqual('BER', FWatch.Target.Project);
  Check(TAtlasNewIssueSimilarStep.Keep, Input('Speicherleck', 'ber'), False, 'gleiches Projekt klein geschrieben');
  Check(TAtlasNewIssueSimilarStep.Clear, Input('', 'ATL'), True, 'anderes Projekt ohne Begriffe');
end;

procedure TAtlasNewIssueSimilarWatchTests.WithoutTermsOrTrackerClears;
begin
  Check(TAtlasNewIssueSimilarStep.Clear, Input(''), True, 'ohne Begriffe');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck'), False, 'Ziel schon bekannt');
  Check(TAtlasNewIssueSimilarStep.Clear, Input('Der'), False, 'nur Füllwort');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck'), False, 'nach dem Leeren wieder');
  Check(TAtlasNewIssueSimilarStep.Clear, Input('Speicherleck', ''), True, 'ohne Tracker');
end;

procedure TAtlasNewIssueSimilarWatchTests.DescriptionCountsOnlyWithoutTitle;
begin
  Check(TAtlasNewIssueSimilarStep.Search, Input('', 'ATL', 'Rabatt fehlt'), True, 'Beschreibung');
  Input('Speicherleck', 'ATL', 'Rabatt fehlt');
  Check(TAtlasNewIssueSimilarStep.Keep, Input('Speicherleck', 'ATL', 'Kassenbuch'), False, 'Titel gilt');
end;

procedure TAtlasNewIssueSimilarWatchTests.TemplateTextDoesNotCount;
var
  mInput: TAtlasNewIssueSimilarInput;
begin
  mInput := Default(TAtlasNewIssueSimilarInput);
  mInput.Target := TAtlasTrackerTarget.Create('github', 'https://github.com', 'acme/kasse', '');
  mInput.Title := 'Feature request:';
  mInput.Description := 'Describe the solution';
  Check(TAtlasNewIssueSimilarStep.Clear, FWatch.Input(mInput, FNewTarget), True, 'nur Vorlage');
  mInput.OwnText := 'Rabatt';
  Check(TAtlasNewIssueSimilarStep.Search, FWatch.Input(mInput, FNewTarget), False, 'eigener Text');
  Assert.AreEqual('rabatt', FWatch.Terms.Query);
  mInput.OwnTitle := 'Kassenbuch';
  Check(TAtlasNewIssueSimilarStep.Search, FWatch.Input(mInput, FNewTarget), False, 'eigener Titel');
  Assert.AreEqual('kassenbuch', FWatch.Terms.Query);
end;

procedure TAtlasNewIssueSimilarWatchTests.BugDraftUsesItsQueryUntilTheTitleChanges;
begin
  FWatch.Start('Zugriffsverletzung in TMain.FormClose', 'EAccessViolation TMain.FormClose');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Zugriffsverletzung in TMain.FormClose'), True, 'vorgeschlagen');
  Assert.AreEqual('EAccessViolation TMain.FormClose', FWatch.Terms.Query, False);
  Check(TAtlasNewIssueSimilarStep.Keep, Input('[Bug]: Zugriffsverletzung in TMain.FormClose'), False,
    'Vorsatz der Vorlage');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Zugriffsverletzung'), False, 'geänderter Titel');
  Assert.AreEqual('zugriffsverletzung', FWatch.Terms.Query, False);
end;

procedure TAtlasNewIssueSimilarWatchTests.StartForgetsTheLastDialog;
begin
  Input('Speicherleck');
  FWatch.Start('', '');
  Check(TAtlasNewIssueSimilarStep.Search, Input('Speicherleck'), True, 'neuer Dialog');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewIssueSimilarTermsTests);
  TDUnitX.RegisterTestFixture(TAtlasNewIssueSimilarRankTests);
  TDUnitX.RegisterTestFixture(TAtlasNewIssueSimilarWatchTests);

end.
