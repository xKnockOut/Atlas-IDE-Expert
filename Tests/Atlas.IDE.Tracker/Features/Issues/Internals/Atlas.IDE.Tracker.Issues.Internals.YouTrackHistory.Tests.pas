/// <summary>Tests für den Verlauf eines YouTrack-Issues (#2451): Adresse, Einträge je Kategorie und Seiten.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackHistory.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Adresse, Kategorien, Werte und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackHistoryTests = class
  public
    /// <summary>Neueste zuerst, eine Seite; mit Cursor die nächste.</summary>
    [Test]
    procedure PageAddress;
    /// <summary>Je Kategorie ein lesbarer Eintrag; fremde und leere fallen weg.</summary>
    [Test]
    procedure EntryPerCategory;
    /// <summary>Entfernter Wert und gelöschter Kommentar haben nur Removed.</summary>
    [Test]
    procedure PureRemovals;
    /// <summary>Zeit und Person; ohne Person bleibt der Anmeldename leer.</summary>
    [Test]
    procedure TimeAndAuthor;
    /// <summary>Datum, Zeitpunkt, Zeitraum und Zahl sind lesbar.</summary>
    [Test]
    procedure ReadableSimpleValues;
    /// <summary>Lange Texte sind gekürzt und einzeilig.</summary>
    [Test]
    procedure LongTextsAreShort;
    /// <summary>Cursor nur, wenn es Älteres gibt.</summary>
    [Test]
    procedure CursorOnlyWithMore;
    /// <summary>Lesen über den Transport.</summary>
    [Test]
    procedure ReadsPage;
    /// <summary>Ablehnung mit Meldung, ungültige Antwort, ungültige Kennung.</summary>
    [Test]
    procedure Failures;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackHistory,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Adresse des Verlaufs von ATL-7 bis zu den Kategorien.</summary>
  cPages = 'https://beispiel.youtrack.cloud/api/issues/ATL-7/activitiesPage?categories=';

/// <summary>Aufruf über ATransport beim Projekt ATL.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, 5000);
end;

/// <summary>Seite der Beispieldatei.</summary>
function SamplePage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(TAtlasYouTrackHistory.ParsePage(Fixture('YouTrack', 'history-page.json'), YouTrackTarget.Server,
    Result));
end;

/// <summary>Eintrag als „Art Feld: entfernt > neu“.</summary>
function LineOf(const AItem: TAtlasIssueActivity): string;
begin
  Result := Format('%d %s: %s > %s', [Ord(AItem.Kind), AItem.Field, string.Join(',', AItem.Removed),
    string.Join(',', AItem.Added)]);
end;

/// <summary>Einziger Eintrag einer Feldänderung mit Feldtyp AType auf den JSON-Wert AAdded.</summary>
function FieldChange(const AType, AAdded: string): string;
var
  mPage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(TAtlasYouTrackHistory.ParsePage('{"activities":[{"timestamp":1767225600000,' +
    '"category":{"id":"CustomFieldCategory"},"field":{"name":"F","customField":{"fieldType":{"id":"' + AType +
    '"}}},"added":' + AAdded + ',"removed":null}]}', YouTrackTarget.Server, mPage));
  Assert.AreEqual(1, Integer(Length(mPage.Items)));
  Result := string.Join(',', mPage.Items[0].Added);
end;

{ TAtlasYouTrackHistoryTests }

procedure TAtlasYouTrackHistoryTests.PageAddress;
var
  mUrl: string;
begin
  mUrl := TAtlasYouTrackHistory.PageUrl(YouTrackTarget, ' ATL-7 ', '');
  Assert.IsTrue(mUrl.StartsWith(cPages + 'CustomFieldCategory,LinksCategory,AttachmentsCategory,CommentsCategory,' +
    'SprintCategory,SummaryCategory,DescriptionCategory&reverse=true&$top=50&fields=afterCursor%2ChasAfter%2C'), mUrl);
  Assert.IsFalse(mUrl.Contains('&cursor='), mUrl);
  Assert.IsTrue(TAtlasYouTrackHistory.PageUrl(YouTrackTarget, 'ATL-7', 'a+/=').EndsWith('&cursor=a%2B/%3D'));
  Assert.AreEqual('', TAtlasYouTrackHistory.PageUrl(YouTrackTarget, '../x', ''));
end;

procedure TAtlasYouTrackHistoryTests.EntryPerCategory;
var
  mPage: TAtlasIssueActivityPage;
  mItem: TAtlasIssueActivity;
  mText: string;
begin
  mPage := SamplePage;
  mText := '';
  for mItem in mPage.Items do
  begin
    mText := mText + LineOf(mItem) + '|';
  end;
  Assert.AreEqual('0 Zustand: Zur Prüfung > Fertig|0 Bearbeiter: Anna Muster > |0 Komponenten:  > Editor,Server|' +
    '6 hängt ab von:  > ATL-3|8 :  > bild.png|12 :  > Bitte prüfen|12 :  > |9 : Sprint 46 > Sprint 47|' +
    '10 : Alter Titel > Neuer Titel|11 :  > Neu mit Umbruch|', mText);
  Assert.IsFalse(mPage.Truncated);
end;

procedure TAtlasYouTrackHistoryTests.PureRemovals;
var
  mPage: TAtlasIssueActivityPage;
begin
  mPage := SamplePage;
  Assert.AreEqual('0/1', Format('%d/%d', [Length(mPage.Items[1].Added), Length(mPage.Items[1].Removed)]));
  Assert.AreEqual<TAtlasIssueActivityKind>(TAtlasIssueActivityKind.Comment, mPage.Items[6].Kind);
  Assert.AreEqual('0/1', Format('%d/%d', [Length(mPage.Items[6].Added), Length(mPage.Items[6].Removed)]),
    'gelöschter Kommentar ohne Text');
end;

procedure TAtlasYouTrackHistoryTests.TimeAndAuthor;
var
  mPage: TAtlasIssueActivityPage;
begin
  mPage := SamplePage;
  Assert.AreEqual('2026-01-01 00:05:00', FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', mPage.Items[0].Time));
  Assert.AreEqual('anna Anna Muster', mPage.Items[0].Author.Login + ' ' + mPage.Items[0].Author.Name);
  Assert.AreEqual('ben', mPage.Items[1].Author.Login);
  Assert.AreEqual('', mPage.Items[9].Author.Login);
end;

procedure TAtlasYouTrackHistoryTests.ReadableSimpleValues;
var
  mTime: TDateTime;
begin
  Assert.AreEqual(DateToStr(EncodeDate(2026, 1, 1), FormatSettings), FieldChange('date', '1767268800000'));
  mTime := TTimeZone.Local.ToLocalTime(EncodeDateTime(2026, 1, 1, 12, 0, 0, 0));
  Assert.IsTrue(FieldChange('date and time', '[1767268800000]').StartsWith(DateToStr(mTime, FormatSettings)));
  Assert.IsTrue(FieldChange('date and time', '[1767268800000]').EndsWith(FormatDateTime('hh:nn', mTime,
    FormatSettings)));
  Assert.AreEqual('2h 30m', FieldChange('period', '150'));
  Assert.AreEqual('1w 2d', FieldChange('period', '{"presentation":"1w 2d","minutes":3360}'));
  Assert.AreEqual('5', FieldChange('integer', '5'));
  Assert.AreEqual('2.5', FieldChange('float', '2.5'));
  Assert.AreEqual('Müller', FieldChange('string', '"Müller"'));
  Assert.AreEqual('Zeile 1 Zeile 2', FieldChange('text', '{"text":"Zeile 1\nZeile 2"}'));
end;

procedure TAtlasYouTrackHistoryTests.LongTextsAreShort;
var
  mPage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(TAtlasYouTrackHistory.ParsePage('{"activities":[{"timestamp":1,' +
    '"category":{"id":"DescriptionCategory"},"added":"' + StringOfChar(Char('x'), 5000) + '","removed":"' +
    StringOfChar(Char('y'), 5000) + '"}]}', YouTrackTarget.Server, mPage));
  Assert.AreEqual(TAtlasTrackerTextLimits.cMessage, Integer(Length(mPage.Items[0].Added[0])));
  Assert.IsTrue(mPage.Items[0].Added[0].EndsWith('…'));
  Assert.AreEqual(TAtlasTrackerTextLimits.cMessage, Integer(Length(mPage.Items[0].Removed[0])));
end;

procedure TAtlasYouTrackHistoryTests.CursorOnlyWithMore;
var
  mPage: TAtlasIssueActivityPage;
begin
  Assert.AreEqual('Q3Vyc29y+/=', SamplePage.Cursor);
  Assert.IsTrue(TAtlasYouTrackHistory.ParsePage('{"afterCursor":"x","hasAfter":false,"activities":[]}',
    YouTrackTarget.Server, mPage));
  Assert.AreEqual('', mPage.Cursor);
  Assert.AreEqual(0, Integer(Length(mPage.Items)));
end;

procedure TAtlasYouTrackHistoryTests.ReadsPage;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mPage: TAtlasIssueActivityPage;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cPages, 200, Fixture('YouTrack', 'history-page.json'));
  Assert.IsTrue(TAtlasYouTrackHistory.Read(CallOf(mKeep), 'ATL-7', 'weiter', mPage).Succeeded);
  Assert.AreEqual(10, Integer(Length(mPage.Items)));
  Assert.AreEqual('GET ' + TAtlasYouTrackHistory.PageUrl(YouTrackTarget, 'ATL-7', 'weiter'),
    string.Join('|', mTransport.Calls));
end;

procedure TAtlasYouTrackHistoryTests.Failures;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mPage: TAtlasIssueActivityPage;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cPages, 403, '{"error":"Forbidden","error_description":"Kein Leserecht"}');
  mResult := TAtlasYouTrackHistory.Read(CallOf(mKeep), 'ATL-7', '', mPage);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual('Kein Leserecht', mResult.Message);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackHistory.Read(CallOf(mKeep), '../x', '', mPage).Error);
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cPages, 200, '<html>');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackHistory.Read(CallOf(mKeep), 'ATL-7', '', mPage).Error);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackHistoryTests);

end.
