unit Atlas.IDE.Debugger.Debug.Internals.EventSites.Tests;

// Tests für die Ausgabestellen im Ereignisprotokoll (#4002): Texte vormerken, bündeln, Antwort lesen und merken.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasEventSitesTests = class
  public
    /// <summary>Anfrage mit Text, Höchstzahl und eigenen Routinen; danach ist nichts mehr offen.</summary>
    [Test]
    procedure RequestNamesTextAndRoutines;
    /// <summary>Antwort: Stellen je Text, auch für den nächsten Eintrag mit demselben Text.</summary>
    [Test]
    procedure AnswerIsKeptPerText;
    /// <summary>Ohne Treffer gilt der Text als bekannt und wird nicht noch einmal gefragt.</summary>
    [Test]
    procedure NoMatchIsKnown;
    /// <summary>Von mehreren Mustern zählen nur die Stellen mit dem Muster des besten Treffers.</summary>
    [Test]
    procedure KeepsOnlySitesOfBestPattern;
    /// <summary>Gibt es mehr Stellen, als gezeigt werden, bleibt genau eine weitere als Zeichen dafür (#4308).
    /// </summary>
    [Test]
    procedure SixthSiteTellsThatThereAreMore;
    /// <summary>Datei mit Zeile, andere Art, leerer Text: nichts zu fragen; erzwungen trotz Datei mit Zeile.</summary>
    [Test]
    procedure SkipsLinesWithOwnTarget;
    /// <summary>Was schon vorgemerkt ist, wird nicht noch einmal nach einem eigenen Sprungziel durchsucht; erst nach
    /// der Antwort gilt es nicht mehr als vorgemerkt.</summary>
    [Test]
    procedure WaitingTextIsNotSearchedAgain;
    /// <summary>„Wort.Wort“ im Text (Servername, Datei) ist kein Grund, nicht zu fragen.</summary>
    [Test]
    procedure AsksForLinesWithDottedWords;
    /// <summary>Höchstens eine Anfrage unterwegs, höchstens fünfzig Texte, die zuletzt vorgemerkten; der Rest folgt.
    /// </summary>
    [Test]
    procedure OneRequestWithNewestTexts;
    /// <summary>Wer schnell blättert, füllt keine endlose Liste: Die ältesten Vormerkungen fallen weg.</summary>
    [Test]
    procedure OldestWaitingTextsAreDropped;
    /// <summary>Ohne Antwort oder ohne gelesene Units wird der Text von selbst wieder gefragt.</summary>
    [Test]
    procedure FailedRequestAsksAgain;
    /// <summary>Solange der Server den Index aufbaut, gelten Stellen nur vorläufig und werden noch einmal gefragt.
    /// </summary>
    [Test]
    procedure AnswerFromGrowingIndexIsProvisional;
    /// <summary>Nach Clear bleibt die Antwort der alten Anfrage wirkungslos.</summary>
    [Test]
    procedure OutdatedAnswerIsIgnored;
    /// <summary>Andere Routinen vergessen die Stellen, dieselben nicht.</summary>
    [Test]
    procedure ChangedRoutinesForgetSites;
    /// <summary>Mehrzeilige Ausgabe: gefragt wird mit der ersten nicht leeren Zeile.</summary>
    [Test]
    procedure MultilineUsesFirstLine;
    /// <summary>Zeile aus einer Logdatei: Gefragt und gemerkt wird ohne Datum und Uhrzeit am Anfang.</summary>
    [Test]
    procedure LogLineIsAskedWithoutTimestamp;
    /// <summary>Was nur ähnlich wie ein Zeitstempel beginnt, bleibt; ebenso eine Zeile nur aus dem Zeitstempel.
    /// </summary>
    [Test]
    procedure OnlyTimestampsAreCutOff;
    /// <summary>„Unit:Zeile“ ohne Ordner und Endung, Zeile ab 1.</summary>
    [Test]
    procedure PlaceNamesUnitAndLine;
    /// <summary>Auswahlmenü: Stelle und Quelltextzeile, gekürzt; ohne Quelltext das Muster.</summary>
    [Test]
    procedure MenuTextShowsSourceLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Atlas.IDE.Debugger.Debug.Internals.EventSites;

const
  cMatch = '{"pattern":"%s","file":"C:/P/%s","line":%d,"character":4,"values":"","partner":"","call":"","routine":"",' +
    '"exact":%s}';

function Entry(const AText: string): TAtlasEventEntry;
begin
  Result := TAtlasEventEntry.Create(0, TAtlasEventKind.Output, '', AText);
end;

/// <summary>Zeile AText aus einer Logdatei.</summary>
function LogEntry(const AText: string): TAtlasEventEntry;
begin
  Result := TAtlasEventEntry.Create(0, TAtlasEventKind.Log, '', AText);
end;

function Match(const APattern, AFile: string; ALine: Integer; const AExact: string = 'false'): string;
begin
  Result := Format(cMatch, [APattern, AFile, ALine, AExact]);
end;

function Answer(const AText, AMatches: string; AUnits: Integer = 3): string;
begin
  Result := Format('{"units":%d,"patterns":9,"lines":[{"text":"%s","matches":[%s]}]}', [AUnits, AText, AMatches]);
end;

/// <summary>Fragt AText an und übernimmt AJson als Antwort.</summary>
function Learn(const ASites: IAtlasEventSites; const AText, AJson: string): Boolean;
var
  mRequest: TAtlasEventSiteRequest;
begin
  Assert.IsTrue(ASites.Want(Entry(AText), False), AText);
  Assert.IsTrue(ASites.NextRequest(mRequest), AText);
  Result := ASites.Accept(mRequest.Id, AJson).Changed;
end;

/// <summary>Beantwortet die nächste Anfrage mit AJson; sie muss genau nach AText fragen.</summary>
function Reply(const ASites: IAtlasEventSites; const AText, AJson: string): TAtlasEventSiteAnswer;
var
  mRequest: TAtlasEventSiteRequest;
begin
  Assert.IsTrue(ASites.NextRequest(mRequest), 'von selbst wieder gefragt: ' + AText);
  Assert.IsTrue(mRequest.ArgumentsJson.StartsWith('[{"text":"' + AText + '",'), mRequest.ArgumentsJson);
  Result := ASites.Accept(mRequest.Id, AJson);
end;

{ TAtlasEventSitesTests }

procedure TAtlasEventSitesTests.RequestNamesTextAndRoutines;
var
  mSites: IAtlasEventSites;
  mRequest: TAtlasEventSiteRequest;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsFalse(mSites.NextRequest(mRequest), 'nichts vorgemerkt');
  mSites.SetRoutines(' TLogger.Warn ; ;Log');
  Assert.IsTrue(mSites.Want(Entry('  Pfad "C:\Daten" fehlt '), False));
  Assert.IsTrue(mSites.NextRequest(mRequest));
  Assert.AreEqual('[{"text":"Pfad \"C:\\Daten\" fehlt","limit":6,"outputRoutines":["TLogger.Warn","Log"]}]',
    mRequest.ArgumentsJson);
end;

procedure TAtlasEventSitesTests.AnswerIsKeptPerText;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsFalse(mSites.TryGet(Entry('Server bereit'), mFound));
  Assert.IsTrue(Learn(mSites, 'Server bereit', Answer('Server bereit', Match('Server bereit', 'Main.pas', 76,
    'true'))));
  Assert.IsTrue(mSites.TryGet(Entry('Server bereit '), mFound));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('C:/P/Main.pas'.Replace('/', PathDelim), mFound[0].FileName);
  Assert.AreEqual(76, mFound[0].Line);
  Assert.AreEqual(4, mFound[0].Character);
  Assert.AreEqual('Server bereit', mFound[0].Pattern);
  Assert.IsFalse(mSites.Want(Entry('Server bereit'), False), 'schon bekannt');
end;

procedure TAtlasEventSitesTests.NoMatchIsKnown;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsFalse(Learn(mSites, 'fremd', Answer('fremd', '')), 'keine neue Stelle');
  Assert.IsTrue(mSites.TryGet(Entry('fremd'), mFound));
  Assert.AreEqual(0, Integer(Length(mFound)));
  Assert.IsFalse(mSites.Want(Entry('fremd'), False));
end;

procedure TAtlasEventSitesTests.KeepsOnlySitesOfBestPattern;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  Learn(mSites, 'Abfrage KUNDEN: 12', Answer('Abfrage KUNDEN: 12', Match('Abfrage %s: %d', 'A.pas', 1) + ',' +
    Match('Abfrage %s: %d', 'B.pas', 2) + ',' + Match('%s: %d', 'C.pas', 3)));
  Assert.IsTrue(mSites.TryGet(Entry('Abfrage KUNDEN: 12'), mFound));
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('A:2', mFound[0].Place);
  Assert.AreEqual('B:3', mFound[1].Place);
end;

procedure TAtlasEventSitesTests.SixthSiteTellsThatThereAreMore;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
  mMatches: string;
  mIndex: Integer;
begin
  mSites := TAtlasEventSites.Create;
  mSites.Want(Entry('Start'), False);
  mMatches := Match('Start', 'A.pas', 1);
  for mIndex := 2 to TAtlasEventSites.cLimit do
  begin
    mMatches := mMatches + ',' + Match('Start', 'A.pas', mIndex);
  end;
  Reply(mSites, 'Start', Answer('Start', mMatches));
  Assert.IsTrue(mSites.TryGet(Entry('Start'), mFound));
  Assert.AreEqual(cAtlasEventSiteMaxShown + 1, Integer(Length(mFound)));
end;

procedure TAtlasEventSitesTests.SkipsLinesWithOwnTarget;
var
  mSites: IAtlasEventSites;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsFalse(mSites.Want(Entry('Fehler in Main.pas(12)'), False), 'Datei und Zeile');
  Assert.IsFalse(mSites.Want(Entry('   '), True), 'leer');
  Assert.IsFalse(mSites.Want(TAtlasEventEntry.Create(0, TAtlasEventKind.Module, '', 'x.dll geladen'), True), 'Modul');
  Assert.IsTrue(mSites.Want(Entry('Fehler in Main.pas(12)'), True), 'erzwungen');
end;

procedure TAtlasEventSitesTests.WaitingTextIsNotSearchedAgain;
var
  mSites: IAtlasEventSites;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsFalse(mSites.Want(Entry('Fehler in Main.pas(12)'), False), 'nennt die Stelle selbst');
  Assert.IsFalse(mSites.Want(Entry('Fehler in Main.pas(12)'), False), 'noch einmal gezeichnet');
  Assert.IsTrue(mSites.Want(Entry('Fehler in Main.pas(12)'), True), 'erzwungen');
  Assert.IsTrue(mSites.Want(Entry('Fehler in Main.pas(12)'), False), 'wartet schon auf die Anfrage');
  mSites.Clear;
  Assert.IsFalse(mSites.Want(Entry('Fehler in Main.pas(12)'), False), 'nach Clear neu geprüft');
  Assert.IsFalse(mSites.Want(Entry('Fehler'#10'in Main.pas(12)'), False), 'Stelle in der zweiten Zeile');
  Assert.IsTrue(mSites.Want(Entry('Fehler'), False), 'dieselbe erste Zeile ohne Stelle');
end;

procedure TAtlasEventSitesTests.AsksForLinesWithDottedWords;
var
  mSites: IAtlasEventSites;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsTrue(mSites.Want(Entry('Verbindung zu fb.firma.local getrennt'), False), 'Servername');
  Assert.IsTrue(mSites.Want(Entry('kunden.fdb geöffnet'), False), 'Datei ohne Zeile');
  Assert.IsTrue(mSites.Want(Entry('Kunden.TKunde.Lies ruft'), False), 'Symbol');
end;

procedure TAtlasEventSitesTests.OneRequestWithNewestTexts;
var
  mSites: IAtlasEventSites;
  mFirst, mSecond: TAtlasEventSiteRequest;
  mIndex: Integer;
begin
  mSites := TAtlasEventSites.Create;
  for mIndex := 1 to TAtlasEventSites.cMaxLines + 2 do
  begin
    Assert.IsTrue(mSites.Want(Entry('Zeile ' + IntToStr(mIndex)), False));
  end;
  Assert.IsTrue(mSites.Want(Entry('Zeile 3'), False), 'noch einmal gesehen: wieder vorn');
  Assert.IsTrue(mSites.NextRequest(mFirst));
  Assert.IsTrue(mFirst.ArgumentsJson.Contains('Zeile 52\nZeile 3"'), 'zuletzt vorgemerkte am Ende');
  Assert.IsFalse(mFirst.ArgumentsJson.Contains('Zeile 1\n'), 'älteste später');
  Assert.IsFalse(mFirst.ArgumentsJson.Contains('Zeile 2\n'), 'älteste später');
  Assert.IsFalse(mSites.Want(Entry('Zeile 52'), False), 'schon gefragt');
  Assert.IsTrue(mSites.Want(Entry('neu'), False));
  Assert.IsFalse(mSites.NextRequest(mSecond), 'eine Anfrage läuft');
  mSites.Accept(mFirst.Id, Answer('Zeile 52', ''));
  Assert.IsTrue(mSites.NextRequest(mSecond));
  Assert.AreEqual('[{"text":"Zeile 1\nZeile 2\nneu","limit":6,"outputRoutines":[]}]', mSecond.ArgumentsJson);
end;

procedure TAtlasEventSitesTests.OldestWaitingTextsAreDropped;
var
  mSites: IAtlasEventSites;
  mRequest: TAtlasEventSiteRequest;
  mIndex, mRequests: Integer;
begin
  mSites := TAtlasEventSites.Create;
  for mIndex := 0 to TAtlasEventSites.cMaxWanted do
  begin
    mSites.Want(Entry('Zeile ' + IntToStr(mIndex) + '.'), False);
  end;
  mRequests := 0;
  while mSites.NextRequest(mRequest) do
  begin
    Inc(mRequests);
    Assert.IsFalse(mRequest.ArgumentsJson.Contains('Zeile 0.'), 'die älteste');
    mSites.Accept(mRequest.Id, Answer('Zeile 1.', ''));
  end;
  Assert.AreEqual(TAtlasEventSites.cMaxWanted div TAtlasEventSites.cMaxLines, mRequests);
end;

procedure TAtlasEventSitesTests.FailedRequestAsksAgain;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
  mRequest: TAtlasEventSiteRequest;
  mAnswer: TAtlasEventSiteAnswer;
begin
  mSites := TAtlasEventSites.Create;
  mSites.Want(Entry('Hallo'), False);
  mAnswer := Reply(mSites, 'Hallo', '');
  Assert.IsTrue(mAnswer.Current);
  Assert.IsFalse(mAnswer.Complete, 'keine Antwort');
  Assert.IsFalse(mSites.TryGet(Entry('Hallo'), mFound), 'keine Antwort');
  mAnswer := Reply(mSites, 'Hallo', '{"units":0,"patterns":0,"lines":[{"text":"Hallo","matches":[]}]}');
  Assert.IsFalse(mAnswer.Complete, 'Index noch leer');
  Assert.IsFalse(mSites.TryGet(Entry('Hallo'), mFound), 'Index noch leer');
  mAnswer := Reply(mSites, 'Hallo', Answer('Hallo', Match('Hallo', 'A.pas', 1)));
  Assert.IsTrue(mAnswer.Changed);
  Assert.IsTrue(mAnswer.Complete);
  Assert.IsFalse(mSites.NextRequest(mRequest), 'beantwortet');
end;

procedure TAtlasEventSitesTests.AnswerFromGrowingIndexIsProvisional;
const
  cGrowing = '{"units":2,"patterns":9,"indexing":true,"lines":[{"text":"Hallo","matches":[%s]}]}';
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
  mAnswer: TAtlasEventSiteAnswer;
begin
  mSites := TAtlasEventSites.Create;
  mSites.Want(Entry('Hallo'), False);
  mAnswer := Reply(mSites, 'Hallo', Format(cGrowing, ['']));
  Assert.IsFalse(mAnswer.Changed);
  Assert.IsFalse(mAnswer.Complete);
  Assert.IsFalse(mSites.TryGet(Entry('Hallo'), mFound), '„keine Stelle“ wäre voreilig');
  mAnswer := Reply(mSites, 'Hallo', Format(cGrowing, [Match('%s', 'A.pas', 1)]));
  Assert.IsTrue(mAnswer.Changed, 'schon zeigen');
  Assert.IsTrue(mSites.TryGet(Entry('Hallo'), mFound));
  Assert.AreEqual('A:2', mFound[0].Place);
  mAnswer := Reply(mSites, 'Hallo', Answer('Hallo', Match('Hallo', 'B.pas', 7)));
  Assert.IsTrue(mAnswer.Changed);
  Assert.IsTrue(mAnswer.Complete);
  Assert.IsTrue(mSites.TryGet(Entry('Hallo'), mFound));
  Assert.AreEqual('B:8', mFound[0].Place, 'die bessere Stelle aus dem ganzen Projekt');
end;

procedure TAtlasEventSitesTests.OutdatedAnswerIsIgnored;
var
  mSites: IAtlasEventSites;
  mOld, mNew: TAtlasEventSiteRequest;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  mSites.Want(Entry('Hallo'), False);
  Assert.IsTrue(mSites.NextRequest(mOld));
  mSites.Clear;
  mSites.Want(Entry('Hallo'), False);
  Assert.IsTrue(mSites.NextRequest(mNew), 'Clear vergisst die laufende Anfrage');
  Assert.IsFalse(mSites.Accept(mOld.Id, Answer('Hallo', Match('Hallo', 'Alt.pas', 1))).Current);
  Assert.IsFalse(mSites.TryGet(Entry('Hallo'), mFound));
  Assert.IsTrue(mSites.Accept(mNew.Id, Answer('Hallo', Match('Hallo', 'Neu.pas', 1))).Changed);
  Assert.IsTrue(mSites.TryGet(Entry('Hallo'), mFound));
  Assert.AreEqual('Neu:2', mFound[0].Place);
end;

procedure TAtlasEventSitesTests.ChangedRoutinesForgetSites;
var
  mSites: IAtlasEventSites;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  mSites.SetRoutines('Log');
  Learn(mSites, 'Hallo', Answer('Hallo', Match('Hallo', 'A.pas', 1)));
  mSites.SetRoutines(' Log; ');
  Assert.IsTrue(mSites.TryGet(Entry('Hallo'), mFound), 'dieselben Routinen');
  mSites.SetRoutines('Log; TLogger.Warn');
  Assert.IsFalse(mSites.TryGet(Entry('Hallo'), mFound));
end;

procedure TAtlasEventSitesTests.MultilineUsesFirstLine;
var
  mSites: IAtlasEventSites;
  mRequest: TAtlasEventSiteRequest;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsTrue(mSites.Want(Entry(#13#10' Fehler beim Lesen'#13#10'Stapel folgt'), False));
  Assert.IsTrue(mSites.NextRequest(mRequest));
  Assert.IsTrue(mRequest.ArgumentsJson.StartsWith('[{"text":"Fehler beim Lesen",'), mRequest.ArgumentsJson);
end;

procedure TAtlasEventSitesTests.LogLineIsAskedWithoutTimestamp;
var
  mSites: IAtlasEventSites;
  mRequest: TAtlasEventSiteRequest;
  mFound: TArray<TAtlasEventSite>;
begin
  mSites := TAtlasEventSites.Create;
  Assert.IsTrue(mSites.Want(LogEntry('2026-12-22 08:15:03,120 WARN Verbindung getrennt'), False));
  Assert.IsTrue(mSites.NextRequest(mRequest));
  Assert.Contains(mRequest.ArgumentsJson, '"text":"WARN Verbindung getrennt"');
  mSites.Accept(mRequest.Id, Answer('WARN Verbindung getrennt', Match('Verbindung getrennt', 'Data.pas', 76)));
  Assert.IsTrue(mSites.TryGet(LogEntry('2026-12-22 08:15:09,001 WARN Verbindung getrennt'), mFound),
    'dieselbe Meldung zu einer anderen Zeit');
  Assert.AreEqual(1, Integer(Length(mFound)));
end;

procedure TAtlasEventSitesTests.OnlyTimestampsAreCutOff;
const
  cStamped: array[0..8] of string = ('08:15:03 Start', '[08:15:03.120] Start', '2026-12-22T08:15:03.120Z Start',
    '2026-12-22T08:15:03+01:00 Start', '[2026-12-22 08:15:03] - Start', '22.12.2026 08:15:03: Start',
    '12/22/26 08:15:03 | Start', '2026/12/22 8:15 Start', '22.12.2026 Start');
  cKept: array[0..4] of string = ('1.2.34 geladen', '08:15 Uhr Termin', '192.168.10.20 verbunden', '10:20:30',
    'Start 08:15:03');
var
  mSites: TAtlasEventSites;
  mText: string;
begin
  mSites := TAtlasEventSites.Create;
  try
    for mText in cStamped do
    begin
      Assert.AreEqual('Start', mSites.TextOf(LogEntry(mText)), mText);
    end;
    for mText in cKept do
    begin
      Assert.AreEqual(mText, mSites.TextOf(LogEntry(mText)), mText);
    end;
    Assert.AreEqual('Start', mSites.TextOf(LogEntry('08:15:03 Start')));
    Assert.AreEqual('08:15:03 Start', mSites.TextOf(Entry('08:15:03 Start')), 'nur in Logdateien');
  finally
    mSites.Free;
  end;
end;

procedure TAtlasEventSitesTests.PlaceNamesUnitAndLine;
var
  mSite: TAtlasEventSite;
begin
  mSite := Default(TAtlasEventSite);
  mSite.FileName := 'C:/Projekt/Src/Data.Connect.pas';
  mSite.Line := 76;
  Assert.AreEqual('Data.Connect:77', mSite.Place);
end;

procedure TAtlasEventSitesTests.MenuTextShowsSourceLine;
var
  mSite: TAtlasEventSite;
  mText: string;
begin
  mSite := Default(TAtlasEventSite);
  mSite.FileName := 'Main.pas';
  mSite.Pattern := 'Zeile %d';
  Assert.AreEqual('Main:1   Log(''x'');', mSite.MenuText('    Log(''x'');  '));
  Assert.AreEqual('Main:1   Zeile %d', mSite.MenuText(''));
  mText := mSite.MenuText(StringOfChar('x', 300));
  Assert.AreEqual(Length('Main:1   ') + cAtlasEventSiteMaxPreview, Integer(Length(mText)));
  Assert.IsTrue(mText.EndsWith('x…'));
end;

end.
