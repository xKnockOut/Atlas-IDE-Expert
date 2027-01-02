unit Atlas.IDE.Tracker.Issues.Internals.Preview.Tests;

// Entscheidungen des Fensters „Atlas-Issue“ (#1264) ohne Fenster: Verlauf
// Zurück/Vor, Abzeichen in fester Reihenfolge, Zeitabstände, eingeklappte
// Kommentare, Bildadressen (Anhänge), was geladen bzw. im Browser geöffnet
// werden darf, Fehler → Befehl zum Beheben, Kennung aus der Eingabe und
// Dateinamen für Anhänge.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuePreviewTests = class
  public
    [Test]
    procedure HistoryBackForwardAndTruncate;
    [Test]
    procedure HistoryKeepsMaxEntries;
    /// <summary>Neue Kennung nach einem Projektwechsel: Jeder Eintrag zum Issue nennt sie, Stelle und übrige
    /// Einträge bleiben.</summary>
    [Test]
    procedure HistoryRenamesAnIssue;
    [Test]
    procedure BadgesInFixedOrder;
    [Test]
    procedure CollapsedComments;
    /// <summary>#1271: Aus einer Meldung öffnet die Vorschau am ersten neuen Kommentar.</summary>
    [Test]
    procedure CommentAtAnchor;
    [Test]
    procedure ImageUrlFromAttachments;
    /// <summary>Abnahme: Bilder nur vom Server des Tokens, nie eine Anfrage an einen Rechner aus dem Text.</summary>
    [Test]
    procedure MayLoadOnlyFromApiServer;
    [Test]
    procedure MayBrowseOnlyWebWithoutUser;
    [Test]
    procedure FixPerError;
    [Test]
    procedure MissingTransportPerCause;
    [Test]
    procedure LoadStepPendingFirst;
    [Test]
    procedure LinkOpenPreviewPageOrIssue;
    [Test]
    procedure KeyFromInput;
    /// <summary>#4594: Der Teil hinter „/issue/“ zählt, nicht der Titel dahinter.</summary>
    [Test]
    procedure KeyFromAddressWithTitle;
    /// <summary>#4594: Hinter dem letzten Bindestrich stehen nur Ziffern.</summary>
    [Test]
    procedure WordsAreNoKeys;
    [Test]
    procedure SafeFileNames;
    /// <summary>Abnahme (#1455 Paket 2d): Browse öffnet nur, was MayBrowse erlaubt, und nur über die Shell des
    /// Trackers.</summary>
    [Test]
    procedure BrowseOnlyAllowedThroughShell;
    /// <summary>Ausführbares und Dateien ohne Endung zeigt Atlas im Explorer, alles andere öffnet es.</summary>
    [Test]
    procedure OpenDownloadedRevealsRisky;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Keys,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Shell, die nur mitschreibt.</summary>
  TAtlasPreviewShell = class(TInterfacedObject, IAtlasTrackerShell)
  private
    FLog: string;
  public
    function Open(const ATarget: string): Boolean;
    function OpenFile(const AFileName: string): Boolean;
    function Reveal(const AFileName: string): Boolean;
    property Calls: string read FLog;
  end;

{ TAtlasPreviewShell }

function TAtlasPreviewShell.Open(const ATarget: string): Boolean;
begin
  FLog := FLog + 'open:' + ATarget + ';';
  Result := True;
end;

function TAtlasPreviewShell.OpenFile(const AFileName: string): Boolean;
begin
  FLog := FLog + 'file:' + AFileName + ';';
  Result := True;
end;

function TAtlasPreviewShell.Reveal(const AFileName: string): Boolean;
begin
  FLog := FLog + 'reveal:' + AFileName + ';';
  Result := True;
end;

function Entry(const AKey: string): TAtlasIssueHistoryEntry;
begin
  Result := TAtlasIssueHistoryEntry.Create(TAtlasTrackerTarget.Create('github', 'https://github.com',
    'beispiel/atlas', ''), AKey);
end;

{ TAtlasIssuePreviewTests }

procedure TAtlasIssuePreviewTests.HistoryBackForwardAndTruncate;
var
  mHistory: TAtlasIssueHistory;
  mEntry: TAtlasIssueHistoryEntry;
begin
  mHistory := TAtlasIssueHistory.Create;
  try
    Assert.IsFalse(mHistory.Current(mEntry));
    Assert.IsFalse(mHistory.CanBack);
    mHistory.Visit(Entry('#1'));
    mHistory.Visit(Entry('#2'));
    mHistory.Visit(Entry('#2'));
    mHistory.Visit(Entry('#3'));
    Assert.AreEqual(Integer(3), mHistory.Count, 'dasselbe Issue zweimal ist ein Eintrag');
    Assert.IsTrue(mHistory.CanBack);
    Assert.IsFalse(mHistory.CanForward);
    Assert.IsTrue(mHistory.GoBack(mEntry));
    Assert.AreEqual('#2', mEntry.Key);
    Assert.IsTrue(mHistory.GoBack(mEntry));
    Assert.AreEqual('#1', mEntry.Key);
    Assert.IsFalse(mHistory.GoBack(mEntry));
    Assert.IsTrue(mHistory.GoForward(mEntry));
    Assert.AreEqual('#2', mEntry.Key);
    // Neues Issue mitten im Verlauf: Vor-Einträge entfallen.
    mHistory.Visit(Entry('#9'));
    Assert.IsFalse(mHistory.CanForward);
    Assert.AreEqual(Integer(3), mHistory.Count);
    Assert.IsTrue(mHistory.Current(mEntry));
    Assert.AreEqual('#9', mEntry.Key);
    mHistory.Clear;
    Assert.AreEqual(Integer(0), mHistory.Count);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasIssuePreviewTests.HistoryKeepsMaxEntries;
var
  mHistory: TAtlasIssueHistory;
  mEntry: TAtlasIssueHistoryEntry;
  mIndex: Integer;
begin
  mHistory := TAtlasIssueHistory.Create;
  try
    for mIndex := 1 to TAtlasIssueHistory.cMaxEntries + 5 do
    begin
      mHistory.Visit(Entry('#' + IntToStr(mIndex)));
    end;
    Assert.AreEqual(Integer(TAtlasIssueHistory.cMaxEntries), mHistory.Count);
    repeat
      // Bis zum ältesten Eintrag zurück.
    until not mHistory.GoBack(mEntry);
    Assert.AreEqual('#6', mEntry.Key, 'die ältesten fallen heraus');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasIssuePreviewTests.HistoryRenamesAnIssue;
var
  mHistory: TAtlasIssueHistory;
  mEntry, mMoved: TAtlasIssueHistoryEntry;
begin
  mMoved := TAtlasIssueHistoryEntry.Create(TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud',
    'NEU', ''), 'NEU-7');
  mHistory := TAtlasIssueHistory.Create;
  try
    mHistory.Rename(Entry('#1'), mMoved);
    Assert.AreEqual(Integer(0), mHistory.Count, 'leer bleibt leer');
    mHistory.Visit(Entry('#1'));
    mHistory.Visit(Entry('#2'));
    mHistory.Visit(Entry('#1'));
    mHistory.Visit(Entry('#3'));
    mHistory.GoBack(mEntry);
    mHistory.Rename(Entry('#1'), mMoved);
    Assert.IsTrue(mHistory.Current(mEntry));
    Assert.AreEqual('NEU-7', mEntry.Key);
    Assert.AreEqual('NEU', mEntry.Target.Project);
    Assert.IsTrue(mHistory.CanForward, 'die Stelle bleibt');
    Assert.IsTrue(mHistory.GoBack(mEntry));
    Assert.AreEqual('#2', mEntry.Key);
    Assert.IsTrue(mHistory.GoBack(mEntry));
    Assert.AreEqual('NEU-7', mEntry.Key);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasIssuePreviewTests.BadgesInFixedOrder;
var
  mDetails: TAtlasTrackerDetails;
  mBadges: TArray<TAtlasIssueBadge>;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-1';
  mDetails.Sprint := 'Sprint 42';
  mDetails.State := 'Offen';
  mDetails.Labels := TArray<string>.Create('ui', 'plugin');
  mDetails.Updated := 46000;
  mBadges := TAtlasIssuePreview.Badges(mDetails);
  Assert.AreEqual(Integer(5), Integer(Length(mBadges)), 'leere Felder entfallen');
  Assert.AreEqual<TAtlasIssueBadgeKind>(TAtlasIssueBadgeKind.State, mBadges[0].Kind);
  Assert.AreEqual<TAtlasIssueBadgeKind>(TAtlasIssueBadgeKind.Sprint, mBadges[1].Kind);
  Assert.AreEqual<TAtlasIssueBadgeKind>(TAtlasIssueBadgeKind.LabelName, mBadges[2].Kind);
  Assert.AreEqual('ui', mBadges[2].Text);
  Assert.AreEqual('plugin', mBadges[3].Text);
  Assert.AreEqual<TAtlasIssueBadgeKind>(TAtlasIssueBadgeKind.Updated, mBadges[4].Kind);
  Assert.AreEqual(Double(46000), Double(mBadges[4].Time), 0.0001);
end;

procedure TAtlasIssuePreviewTests.CollapsedComments;
begin
  Assert.AreEqual(Integer(0), TAtlasIssuePreview.CollapsedComments(3, False));
  Assert.AreEqual(Integer(9), TAtlasIssuePreview.CollapsedComments(12, False));
  Assert.AreEqual(Integer(0), TAtlasIssuePreview.CollapsedComments(12, True));
end;

procedure TAtlasIssuePreviewTests.CommentAtAnchor;
var
  mComments: TArray<TAtlasTrackerComment>;
  mIndex: Integer;
begin
  SetLength(mComments, 4);
  for mIndex := 0 to High(mComments) do
  begin
    mComments[mIndex].Author := 'anna';
    mComments[mIndex].Created := EncodeDateTime(2026, 1, 1, 10, mIndex * 10, 0, 0);
  end;
  Assert.AreEqual(Integer(2), TAtlasIssuePreview.CommentAt(mComments, EncodeDateTime(2026, 1, 1, 10, 20, 0, 0)));
  Assert.AreEqual(Integer(2), TAtlasIssuePreview.CommentAt(mComments, EncodeDateTime(2026, 1, 1, 10, 20, 1, 0)),
    'Millisekunden und Sekunden des Trackers weichen ab');
  Assert.AreEqual(Integer(3), TAtlasIssuePreview.CommentAt(mComments, EncodeDateTime(2026, 1, 1, 10, 25, 0, 0)));
  Assert.AreEqual(Integer(3), TAtlasIssuePreview.CommentAt(mComments, EncodeDateTime(2026, 1, 1, 11, 0, 0, 0)),
    'Kommentar inzwischen gelöscht: der letzte');
  Assert.AreEqual(Integer(-1), TAtlasIssuePreview.CommentAt(mComments, 0), 'ohne Anker oben');
  Assert.AreEqual(Integer(-1), TAtlasIssuePreview.CommentAt(nil, EncodeDateTime(2026, 1, 1, 10, 0, 0, 0)));
end;

procedure TAtlasIssuePreviewTests.ImageUrlFromAttachments;
var
  mDetails: TAtlasTrackerDetails;
  mAttachment: TAtlasTrackerAttachment;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mAttachment := Default(TAtlasTrackerAttachment);
  mAttachment.Name := 'Skizze.png';
  mAttachment.Url := 'https://beispiel.youtrack.cloud/api/files/1-2?sign=x';
  mDetails.Attachments := [mAttachment];
  Assert.AreEqual(mAttachment.Url, TAtlasIssuePreview.ImageUrl(mDetails, 'skizze.png'), 'Name des Anhangs');
  Assert.AreEqual('https://h.de/a.png', TAtlasIssuePreview.ImageUrl(mDetails, ' https://h.de/a.png '));
  Assert.AreEqual('', TAtlasIssuePreview.ImageUrl(mDetails, 'fehlt.png'));
end;

procedure TAtlasIssuePreviewTests.MayLoadOnlyFromApiServer;
const
  cApi = 'https://beispiel.youtrack.cloud';
begin
  Assert.IsTrue(TAtlasIssuePreview.MayLoad('https://beispiel.youtrack.cloud/api/files/1?sign=x', cApi));
  Assert.IsFalse(TAtlasIssuePreview.MayLoad('https://boese.example.com/pixel.png', cApi), 'fremder Rechner');
  Assert.IsFalse(TAtlasIssuePreview.MayLoad('http://beispiel.youtrack.cloud/a.png', 'http://beispiel.youtrack.cloud'),
    'nur https');
  Assert.IsFalse(TAtlasIssuePreview.MayLoad('https://user@beispiel.youtrack.cloud/a.png', cApi), 'mit Benutzer');
  Assert.IsFalse(TAtlasIssuePreview.MayLoad('https://beispiel.youtrack.cloud/a.png', ''));
  Assert.IsFalse(TAtlasIssuePreview.MayLoad('skizze.png', cApi), 'relativ');
end;

procedure TAtlasIssuePreviewTests.MayBrowseOnlyWebWithoutUser;
begin
  Assert.IsTrue(TAtlasIssuePreview.MayBrowse('https://github.com/a/b/issues/1'));
  Assert.IsTrue(TAtlasIssuePreview.MayBrowse('http://intern/issue/ATL-1'));
  Assert.IsFalse(TAtlasIssuePreview.MayBrowse('file:///C:/Windows/notepad.exe'));
  Assert.IsFalse(TAtlasIssuePreview.MayBrowse('javascript:alert(1)'));
  Assert.IsFalse(TAtlasIssuePreview.MayBrowse('https://user:pass@h.de/'));
end;

procedure TAtlasIssuePreviewTests.FixPerError;
begin
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.EnterToken, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.Unauthorized));
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.Settings, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.NotConfigured));
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.Browser, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.NotFound));
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.Retry, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.Timeout));
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.Retry, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.Network));
  Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.None, TAtlasIssuePreview.FixOf(TAtlasCiFetchError.None));
end;

procedure TAtlasIssuePreviewTests.MissingTransportPerCause;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, TAtlasIssuePreview.MissingTransport(False,
    True));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, TAtlasIssuePreview.MissingTransport(True,
    False));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, TAtlasIssuePreview.MissingTransport(True, True),
    'Anbieter da, Token fehlt');
end;

procedure TAtlasIssuePreviewTests.LoadStepPendingFirst;
begin
  Assert.AreEqual<TAtlasIssueLoadStep>(TAtlasIssueLoadStep.Pending, TAtlasIssuePreview.LoadStep(True, 1, 2, True));
  Assert.AreEqual<TAtlasIssueLoadStep>(TAtlasIssueLoadStep.Outdated, TAtlasIssuePreview.LoadStep(False, 1, 2, True));
  Assert.AreEqual<TAtlasIssueLoadStep>(TAtlasIssueLoadStep.Show, TAtlasIssuePreview.LoadStep(False, 2, 2, True));
  Assert.AreEqual<TAtlasIssueLoadStep>(TAtlasIssueLoadStep.Fail, TAtlasIssuePreview.LoadStep(False, 2, 2, False));
end;

procedure TAtlasIssuePreviewTests.LinkOpenPreviewPageOrIssue;
var
  mLink: TAtlasTrackerLink;
begin
  mLink := Default(TAtlasTrackerLink);
  mLink.Key := 'ATL-9';
  mLink.Local := True;
  mLink.Page := 'https://youtrack.example/issue/ATL-9';
  Assert.AreEqual<TAtlasIssueLinkOpen>(TAtlasIssueLinkOpen.Preview, TAtlasIssuePreview.LinkOpen(mLink, True));
  Assert.AreEqual<TAtlasIssueLinkOpen>(TAtlasIssueLinkOpen.Page, TAtlasIssuePreview.LinkOpen(mLink, False),
    'Vorschau aus');
  mLink.Page := '';
  Assert.AreEqual<TAtlasIssueLinkOpen>(TAtlasIssueLinkOpen.IssuePage, TAtlasIssuePreview.LinkOpen(mLink, False));
  mLink.Local := False;
  Assert.AreEqual<TAtlasIssueLinkOpen>(TAtlasIssueLinkOpen.IssuePage, TAtlasIssuePreview.LinkOpen(mLink, True),
    'fremdes Issue ohne Seite');
end;

procedure TAtlasIssuePreviewTests.KeyFromInput;
begin
  Assert.AreEqual('#753', TAtlasTrackerKeys.KeyOf('github', '#753'));
  Assert.AreEqual('#753', TAtlasTrackerKeys.KeyOf('github', ' 0753 '));
  Assert.AreEqual('#753', TAtlasTrackerKeys.KeyOf('github', 'https://github.com/a/b/issues/753#issuecomment-1'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('github', 'ATL-1'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('github', '#0'));
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack', 'atl-12'));
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack', 'https://firma.youtrack.cloud/issue/ATL-12/'));
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack', 'https://firma.youtrack.cloud/issue/ATL-12?x=1'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', '12'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', 'ATL-'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', 'ATL 12'));
  Assert.AreEqual('#753', TAtlasTrackerKeys.KeyExample('github'));
  Assert.AreEqual('ATL-123', TAtlasTrackerKeys.KeyExample('youtrack'));
end;

procedure TAtlasIssuePreviewTests.SafeFileNames;
begin
  Assert.AreEqual('log.txt', TAtlasAttachFile.SafeFileName('log.txt'));
  Assert.AreEqual('boese.exe', TAtlasAttachFile.SafeFileName('..\..\Windows\boese.exe'));
  Assert.AreEqual('passwd', TAtlasAttachFile.SafeFileName('../../etc/passwd'));
  Assert.AreEqual('a_b_.txt', TAtlasAttachFile.SafeFileName('a:b?.txt'));
  Assert.AreEqual('bashrc', TAtlasAttachFile.SafeFileName('.bashrc'));
  Assert.AreEqual('anhang', TAtlasAttachFile.SafeFileName(' .. '));
  Assert.AreEqual(Integer(120), Integer(Length(TAtlasAttachFile.SafeFileName(StringOfChar('x', 300)))));
  // #4629: Die Endung bleibt, sonst gilt der Anhang als riskant.
  Assert.AreEqual(StringOfChar('x', 116) + '.png', TAtlasAttachFile.SafeFileName(StringOfChar('x', 300) + '.png'));
  Assert.AreEqual(StringOfChar('x', 120),
    TAtlasAttachFile.SafeFileName(StringOfChar('x', 130) + '.' + StringOfChar('y', 130)), 'zu lang für eine Endung');
end;

procedure TAtlasIssuePreviewTests.BrowseOnlyAllowedThroughShell;
var
  mShell: TAtlasPreviewShell;
  mRef: IAtlasTrackerShell;
begin
  mShell := TAtlasPreviewShell.Create;
  mRef := mShell;
  TTrackerTestEnvironment.Install(nil, mRef);
  try
    Assert.IsTrue(TAtlasIssuePreview.Browse(TTrackerTestEnvironment.Shell, 'https://github.com/a/b/issues/1'));
    Assert.IsFalse(TAtlasIssuePreview.Browse(TTrackerTestEnvironment.Shell, 'file:///C:/Windows/notepad.exe'));
    Assert.IsFalse(TAtlasIssuePreview.Browse(TTrackerTestEnvironment.Shell, 'https://user:pass@h.de/'));
    Assert.IsFalse(TAtlasIssuePreview.BrowseIssue(TTrackerTestEnvironment.Shell, nil, Entry('#1').Target, '#1'),
      'ohne Anbieter');
    Assert.AreEqual('open:https://github.com/a/b/issues/1;', mShell.Calls);
  finally
    TTrackerTestEnvironment.Uninstall;
  end;
  Assert.IsFalse(TAtlasIssuePreview.Browse(TTrackerTestEnvironment.Shell, 'https://github.com/a/b/issues/1'),
    'ohne Shell');
end;

procedure TAtlasIssuePreviewTests.OpenDownloadedRevealsRisky;
var
  mShell: TAtlasPreviewShell;
  mRef: IAtlasTrackerShell;
begin
  Assert.IsTrue(TAtlasIssuePreview.IsRisky('setup.EXE'));
  Assert.IsTrue(TAtlasIssuePreview.IsRisky('README'));
  Assert.IsFalse(TAtlasIssuePreview.IsRisky('bild.png'));
  mShell := TAtlasPreviewShell.Create;
  mRef := mShell;
  TTrackerTestEnvironment.Install(nil, mRef);
  try
    TAtlasIssuePreview.OpenDownloaded(TTrackerTestEnvironment.Shell, 'a.cmd');
    TAtlasIssuePreview.OpenDownloaded(TTrackerTestEnvironment.Shell, 'b.pdf');
    Assert.AreEqual('reveal:a.cmd;file:b.pdf;', mShell.Calls);
  finally
    TTrackerTestEnvironment.Uninstall;
  end;
end;

procedure TAtlasIssuePreviewTests.KeyFromAddressWithTitle;
begin
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack',
    'https://firma.youtrack.cloud/issue/ATL-12/mein-titel'));
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack',
    'https://firma.youtrack.cloud/youtrack/issue/ATL-12/titel-7/?backUrl=/agiles/1-2#focus=Comments-4-5.0-0'));
  Assert.AreEqual('ATL-12', TAtlasTrackerKeys.KeyOf('youtrack', 'https://firma.youtrack.cloud/ATL-12'), 'ohne /issue/');
end;

procedure TAtlasIssuePreviewTests.WordsAreNoKeys;
begin
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', 'foo-bar'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', 'ATL-12a'));
  Assert.AreEqual('', TAtlasTrackerKeys.KeyOf('youtrack', '-12'));
  Assert.AreEqual('APP_2-7', TAtlasTrackerKeys.KeyOf('youtrack', 'app_2-7'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuePreviewTests);

end.
