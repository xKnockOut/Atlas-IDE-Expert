/// <summary>Ablauf der Prüfung der Änderungen (#2585) mit Attrappen für Server, Uhr, Hintergrund und Editor: Scheiben,
/// Warten, Abbruch, Commit-Dialog und Zurücksetzen.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Providers.Flow.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

type
  /// <summary>Ergebnisfenster, das nur mitschreibt.</summary>
  TChangesCheckWindow = class(TInterfacedObject, IAtlasResultsItems)
  private
    FList: TAtlasResultsItemList;
    FShown: Integer;
    FRefreshed: Integer;
    { IAtlasResultsItems }
    /// <inheritdoc/>
    procedure ShowItems(const AList: TAtlasResultsItemList);
    /// <inheritdoc/>
    function RefreshItems(const AList: TAtlasResultsItemList): Boolean;
    /// <inheritdoc/>
    procedure ReleaseItems(const AOwner: string);
  public
    /// <summary>Zuletzt gezeigte Liste.</summary>
    property List: TAtlasResultsItemList read FList;
    /// <summary>Wie oft das Fenster geöffnet wurde.</summary>
    property Shown: Integer read FShown;
    /// <summary>Wie oft nur eine schon gezeigte Liste erneuert werden sollte.</summary>
    property Refreshed: Integer read FRefreshed;
  end;

  /// <summary>IDE, Server und Uhr um den Ablauf herum. Der Server antwortet erst mit Answer, der Hintergrund arbeitet
  /// erst mit RunWork.</summary>
  TChangesCheckIde = class
  private
    FLanguage: TAtlasLanguage;
    FStatus: IAtlasStatusRegistry;
    FWindow: TChangesCheckWindow;
    FWindowRef: IAtlasResultsItems;
    FServer: Boolean;
    FRequests: TArray<string>;
    FDone: TProc<string>;
    FWork: TProc;
    FWorkDone: TProc;
    FBeforeCommit: Boolean;
    FChangedLines: Boolean;
    FDialog: Boolean;
    FProject: string;
    FTexts: TArray<TAtlasChangesCheckText>;
    FEdits: string;
    FMarker: string;
    FNotice: string;
    FAlarm: Boolean;
    FReport: string;
    FBeat: Boolean;
    FTicks: UInt64;
    FUtc: TDateTime;
    FFlow: IAtlasChangesCheckFlow;
    /// <summary>Einstellungen, Projekt, Puffer und Commit-Dialog in AServices.</summary>
    procedure AddIde(var AServices: TAtlasChangesCheckServices);
    /// <summary>Server, Hintergrund und Ausgaben in AServices.</summary>
    procedure AddOutside(var AServices: TAtlasChangesCheckServices);
    /// <summary>Text der Statuszeile; '' ohne sie.</summary>
    function StatusText: string;
  public
    /// <summary>Deutsche Texte, Server an, Projekt offen, beide Einstellungen aus; der Ablauf läuft.</summary>
    constructor Create;
    /// <summary>Hält den Ablauf an.</summary>
    destructor Destroy; override;
    /// <summary>Beantwortet die letzte Anfrage mit AJson.</summary>
    procedure Answer(const AJson: string);
    /// <summary>Lässt den Hintergrund seine Arbeit tun und melden; ohne Arbeit nichts.</summary>
    procedure RunWork;
    /// <summary>AMs später kommt ein Takt.</summary>
    procedure TickAfter(AMs: Cardinal);
    /// <summary>Klickt auf die Statuszeile.</summary>
    procedure ClickStatus;
    /// <summary>Der geprüfte Ablauf.</summary>
    property Flow: IAtlasChangesCheckFlow read FFlow;
    /// <summary>Läuft der Server?</summary>
    property Server: Boolean read FServer write FServer;
    /// <summary>Argumente aller Anfragen, die älteste zuerst.</summary>
    property Requests: TArray<string> read FRequests;
    /// <summary>vcs.checkChanges.beforeCommit.</summary>
    property BeforeCommit: Boolean read FBeforeCommit write FBeforeCommit;
    /// <summary>vcs.checkChanges.changedLinesOnly.</summary>
    property ChangedLines: Boolean read FChangedLines write FChangedLines;
    /// <summary>Ein neuer Commit-Dialog liegt vorn; der Ablauf bekommt ihn nur einmal genannt.</summary>
    property Dialog: Boolean read FDialog write FDialog;
    /// <summary>Aktives Projekt.</summary>
    property Project: string read FProject write FProject;
    /// <summary>Ungespeicherte Texte, die der Server nicht kennt.</summary>
    property Texts: TArray<TAtlasChangesCheckText> read FTexts write FTexts;
    /// <summary>Kennzeichen der ungespeicherten Puffer.</summary>
    property Edits: string read FEdits write FEdits;
    /// <summary>Marke der Arbeitskopie.</summary>
    property Marker: string read FMarker write FMarker;
    /// <summary>Text des letzten Hinweises; '' ohne bzw. weggenommen.</summary>
    property Notice: string read FNotice;
    /// <summary>Nannte der letzte Hinweis Fehler?</summary>
    property Alarm: Boolean read FAlarm;
    /// <summary>Letzte Meldung.</summary>
    property Report: string read FReport write FReport;
    /// <summary>Läuft der Takt?</summary>
    property Beat: Boolean read FBeat;
    /// <summary>Jetzige Zeit in UTC.</summary>
    property Utc: TDateTime read FUtc write FUtc;
    /// <summary>Ergebnisfenster.</summary>
    property Window: TChangesCheckWindow read FWindow;
    /// <summary>Text der Statuszeile; '' ohne sie.</summary>
    property StatusLine: string read StatusText;
  end;

  /// <summary>Lauf der Prüfung: Anfrage, Scheiben, Warten, Fehler, Abbruch und Commit-Dialog.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckFlowTests = class
  private
    FIde: TChangesCheckIde;
    /// <summary>Prüft bis zur Antwort AJson.</summary>
    procedure CheckAnswered(const AJson: string);
  public
    /// <summary>Neue Umgebung mit laufendem Ablauf.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Ablauf an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die erste Anfrage nennt Projekt, Umfang und ungespeicherte Texte; die Statuszeile zeigt den Lauf.
    /// </summary>
    [Test]
    procedure CheckAsksForFirstSlice;
    /// <summary>Weitere Scheiben folgen von selbst; am Ende stehen alle Dateien im Ergebnisfenster.</summary>
    [Test]
    procedure SlicesFollowUntilDone;
    /// <summary>Mehrere Hundert Dateien in vielen Scheiben kommen vollständig an.</summary>
    [Test]
    procedure ManyFilesArriveCompletely;
    /// <summary>Befunde stehen in der Statuszeile; ein Klick zeigt sie noch einmal.</summary>
    [Test]
    procedure ClickShowsFindingsAgain;
    /// <summary>Ein Klick während der Prüfung bricht ab; die Antwort danach zählt nicht.</summary>
    [Test]
    procedure ClickCancelsRunningCheck;
    /// <summary>Eine neue Prüfung ersetzt die laufende und nennt dem Server deren Lauf.</summary>
    [Test]
    procedure NewCheckReplacesRunningOne;
    /// <summary>Nach einem Abbruch gibt der Ablauf den Lauf im Server frei, auch wenn dessen Kennung erst danach
    /// kommt (#4346).</summary>
    [Test]
    procedure CancelReleasesServerRun;
    /// <summary>Ohne Projekt in einer Arbeitskopie eine Meldung, keine Anfrage.</summary>
    [Test]
    procedure CheckNeedsProject;
    /// <summary>Ohne Server wartet der Ablauf, fragt mit den dann gültigen Texten wieder und gibt später auf.</summary>
    [Test]
    procedure WaitsForServer;
    /// <summary>Lädt der Index, kommt dieselbe Scheibe noch einmal, bis zur Grenze.</summary>
    [Test]
    procedure WaitsForIndex;
    /// <summary>Lädt der Index mitten im Lauf neu, geht es an derselben Stelle weiter.</summary>
    [Test]
    procedure IndexReloadKeepsPosition;
    /// <summary>Kennt der Server den Lauf nicht mehr, beginnt die Prüfung einmal von vorn, nicht öfter.</summary>
    [Test]
    procedure ExpiredRunStartsOverOnce;
    /// <summary>Fehler des Servers und unbrauchbare Antworten enden mit einer Meldung ohne Statuszeile.</summary>
    [Test]
    procedure FailuresAreReported;
    /// <summary>Keine Änderungen: Meldung statt eines leeren Fensters.</summary>
    [Test]
    procedure NoChangesOpenNoWindow;
    /// <summary>Nur Dateien, die Atlas nicht prüft: Liste und Meldung, aber nicht „sauber“.</summary>
    [Test]
    procedure OnlyUncheckedFilesAreNotClean;
    /// <summary>Ein Commit-Dialog startet die Prüfung nur mit der Einstellung; Befunde kommen als Hinweis, ohne ein
    /// Fenster zu öffnen.</summary>
    [Test]
    procedure CommitDialogStartsCheck;
    /// <summary>Ohne Befunde und ohne Arbeitskopie bleibt der Commit-Dialog ungestört.</summary>
    [Test]
    procedure CommitDialogStaysQuiet;
    /// <summary>Öffnet sich der Commit-Dialog während einer Prüfung, meldet diese ihre Befunde.</summary>
    [Test]
    procedure CommitDialogJoinsRunningCheck;
    /// <summary>Der Takt läuft nur mit der Einstellung oder solange es etwas zu verfolgen gibt.</summary>
    [Test]
    procedure BeatRunsOnlyWhenNeeded;
  end;

  /// <summary>Wann ein Ergebnis nicht mehr gilt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckFlowResetTests = class
  private
    FIde: TChangesCheckIde;
    /// <summary>Arbeitskopie auf der Platte mit einer geänderten Datei.</summary>
    FFolder: string;
    FFile: string;
    /// <summary>Prüft FFile ohne Befund; der Hintergrund hat den Stand danach aufgenommen.</summary>
    procedure CheckClean;
    /// <summary>Gibt FFile die Schreibzeit AUtc.</summary>
    procedure TouchFile(const AUtc: TDateTime);
  public
    /// <summary>Arbeitskopie mit einer Datei, eine Stunde vor der Prüfung geschrieben.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Ablauf an und löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Änderung bleibt das Ergebnis über viele Takte stehen.</summary>
    [Test]
    procedure ResultStaysWithoutChange;
    /// <summary>Ein geänderter Puffer setzt zurück.</summary>
    [Test]
    procedure EditedBufferResets;
    /// <summary>Speichern in der Arbeitskopie setzt sofort zurück; anderswo Gespeichertes nicht.</summary>
    [Test]
    procedure SavedFileResets;
    /// <summary>Wurde vor der Prüfung gespeichert und erst danach gemeldet, gilt das Ergebnis weiter.</summary>
    [Test]
    procedure LateSaveNoticeKeepsResult;
    /// <summary>Commit oder Wechsel des Branchs (Marke der Arbeitskopie) setzt zurück.</summary>
    [Test]
    procedure CommitResets;
    /// <summary>Eine außerhalb der IDE geänderte Datei setzt zurück.</summary>
    [Test]
    procedure FileChangedOutsideResets;
    /// <summary>Schrieb jemand während der Prüfung in eine Datei, gilt das Ergebnis nicht.</summary>
    [Test]
    procedure FileWrittenDuringCheckResets;
    /// <summary>Wer während der Prüfung tippt, sieht das Ergebnis und die Meldung, aber keine Statuszeile.</summary>
    [Test]
    procedure EditDuringCheckIsReported;
    /// <summary>Ein Commit während der Prüfung macht ihr Ergebnis ungültig.</summary>
    [Test]
    procedure CommitDuringCheckResets;
    /// <summary>Ein Projekt aus einer anderen Arbeitskopie beendet Prüfung und Ergebnis, eines aus derselben nicht.
    /// </summary>
    [Test]
    procedure OtherWorkingCopyEndsCheck;
    /// <summary>Vor der ersten Antwort ist die Arbeitskopie unbekannt: Erst danach zählt ein anderes Projekt
    /// (#4346).</summary>
    [Test]
    procedure ProjectChangeWaitsForFirstAnswer;
    /// <summary>Wer den Stand der vorigen Prüfung noch liest, nimmt keinen Stempel der unvollständigen neuen auf
    /// (#4346).</summary>
    [Test]
    procedure LateLookKeepsNewResult;
    /// <summary>Nach dem Anhalten erreicht keine Antwort mehr den Ablauf.</summary>
    [Test]
    procedure CloseDropsAnswers;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.Files,
  Atlas.Tests.TempFolder,
  Atlas.Text.Json,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Display,
  Atlas.IDE.VersionControl.ChangesCheck.Providers.Flow,
  Atlas.IDE.VersionControl.ChangesCheck.Providers.Plan;

const
  /// <summary>Abstand, nach dem ein wartender Ablauf wieder fragt und ein Ergebnis neu geprüft wird.</summary>
  cLaterMs = 3000;
  /// <summary>Länger, als der Ablauf auf Server oder Index wartet.</summary>
  cTooLateMs = 3600000;

/// <summary>Projekt der Tests.</summary>
function KasseProject: string;
begin
  Result := TTestData.Native('C:\Kasse\Kasse.dproj');
end;

/// <summary>Erfundener Windows-Pfad in der Form des Systems; ein Pfad ohne Laufwerk C: (unter Linux der echte
/// Testordner) bleibt, wie er ist.</summary>
function SystemPath(const APath: string): string;
begin
  Result := APath;
  if APath.StartsWith('C:\') then
  begin
    Result := TTestData.Native(APath);
  end;
end;

/// <summary>Datei AFile einer Antwort, geprüft, mit den Befunden AFindings (JSON, mit Komma getrennt).</summary>
function FileJson(const AFile, AFindings: string): string;
begin
  Result := '{"file":' + TJsonText.Quote(SystemPath(AFile)) + ',"kind":"modified","checked":true,"findings":[' +
    AFindings + ']}';
end;

/// <summary>Befund der Schwere ASeverity.</summary>
function FindingJson(const ASeverity: string): string;
begin
  Result := '{"rule":"regel-x","severity":"' + ASeverity + '","line":4,"message":"Meldung"}';
end;

/// <summary>Antwort des Laufs r1 in ARoot bis vor Datei ANext von ATotal mit den Dateien AFiles.</summary>
function SliceJson(const ARoot: string; ANext, ATotal: Integer; const AFiles: string): string;
begin
  Result := '{"run":"r1","vcs":"git","root":' + TJsonText.Quote(SystemPath(ARoot)) +
    ',"total":' + ATotal.ToString + ',"next":' + ANext.ToString +
    ',"done":' + TJsonText.Bool(ANext >= ATotal) + ',"files":[' + AFiles + ']}';
end;

/// <summary>Fertige Antwort mit genau der Datei C:\Kasse\A.pas und den Befunden AFindings.</summary>
function OneFileJson(const AFindings: string): string;
begin
  Result := SliceJson('C:\Kasse', 1, 1, FileJson('C:\Kasse\A.pas', AFindings));
end;

/// <summary>Wert AName der Anfrage ARequest als Text.</summary>
function ValueOf(const ARequest, AName: string): string;
var
  mBegin, mEnd: Integer;
begin
  Result := '';
  mBegin := Pos('"' + AName + '":', ARequest);
  if mBegin > 0 then
  begin
    mBegin := mBegin + Length(AName) + Length('"":');
    mEnd := mBegin;
    while (mEnd <= Length(ARequest)) and not CharInSet(ARequest[mEnd], [',', '}']) do
    begin
      Inc(mEnd);
    end;
    Result := Copy(ARequest, mBegin, mEnd - mBegin).Trim(['"']);
  end;
end;

{ TChangesCheckWindow }

procedure TChangesCheckWindow.ShowItems(const AList: TAtlasResultsItemList);
begin
  FList := AList;
  Inc(FShown);
end;

function TChangesCheckWindow.RefreshItems(const AList: TAtlasResultsItemList): Boolean;
begin
  FList := AList;
  Inc(FRefreshed);
  Result := True;
end;

procedure TChangesCheckWindow.ReleaseItems(const AOwner: string);
begin
  // Die Liste der Prüfung hat keine eigenen Aktionen.
end;

{ TChangesCheckIde }

constructor TChangesCheckIde.Create;
var
  mServices: TAtlasChangesCheckServices;
begin
  inherited Create;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FStatus := TAtlasStatusRegistry.Create;
  FWindow := TChangesCheckWindow.Create;
  FWindowRef := FWindow;
  FServer := True;
  FProject := KasseProject;
  FMarker := 'HEAD 1';
  FTicks := 100000;
  FUtc := EncodeDateTime(2026, 12, 22, 10, 0, 0, 0);
  mServices := Default(TAtlasChangesCheckServices);
  mServices.Plan := TAtlasChangesCheckPlan.Create;
  mServices.Display := TAtlasChangesCheckDisplay.Create(FStatus);
  AddIde(mServices);
  AddOutside(mServices);
  FFlow := TAtlasChangesCheckFlow.Create(mServices);
  FFlow.ApplySettings;
end;

destructor TChangesCheckIde.Destroy;
begin
  FFlow.Close;
  FFlow := nil;
  TAtlasStrings.Language := FLanguage;
  inherited Destroy;
end;

procedure TChangesCheckIde.AddIde(var AServices: TAtlasChangesCheckServices);
begin
  AServices.BeforeCommit :=
    function: Boolean
    begin
      Result := FBeforeCommit;
    end;
  AServices.ChangedLinesOnly :=
    function: Boolean
    begin
      Result := FChangedLines;
    end;
  AServices.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  AServices.CommitDialogOpened :=
    function: Boolean
    begin
      Result := FDialog;
      FDialog := False;
    end;
  AServices.UnsentTexts :=
    function: TArray<TAtlasChangesCheckText>
    begin
      Result := FTexts;
    end;
  AServices.Edits :=
    function: string
    begin
      Result := FEdits;
    end;
  AServices.Marker :=
    function(AProject: string): string
    begin
      Result := FMarker;
    end;
  AServices.Results :=
    function: IAtlasResultsItems
    begin
      Result := FWindowRef;
    end;
end;

procedure TChangesCheckIde.AddOutside(var AServices: TAtlasChangesCheckServices);
begin
  AServices.Ask :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      if FServer then
      begin
        FRequests := FRequests + [AArguments];
        FDone := ADone;
      end;
    end;
  AServices.Work :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := True;
      FWork := AWork;
      FWorkDone := ADone;
    end;
  AServices.Notify :=
    procedure(AText: string; AHasErrors: Boolean)
    begin
      FNotice := AText;
      FAlarm := AHasErrors;
    end;
  AServices.Dismiss :=
    procedure
    begin
      FNotice := '';
    end;
  AServices.Report :=
    procedure(AText: string)
    begin
      FReport := AText;
    end;
  AServices.Beat :=
    procedure(AOn: Boolean)
    begin
      FBeat := AOn;
    end;
  AServices.Ticks :=
    function: UInt64
    begin
      Result := FTicks;
    end;
  AServices.UtcNow :=
    function: TDateTime
    begin
      Result := FUtc;
    end;
end;

function TChangesCheckIde.StatusText: string;
var
  mItem: IAtlasStatusItem;
begin
  Result := '';
  mItem := FStatus.Find('atlas.vcs.changes');
  if mItem <> nil then
  begin
    Result := mItem.Text;
  end;
end;

procedure TChangesCheckIde.Answer(const AJson: string);
var
  mDone: TProc<string>;
begin
  mDone := FDone;
  FDone := nil;
  Assert.IsTrue(Assigned(mDone), 'keine offene Anfrage');
  mDone(AJson);
end;

procedure TChangesCheckIde.RunWork;
var
  mWork, mDone: TProc;
begin
  mWork := FWork;
  mDone := FWorkDone;
  FWork := nil;
  FWorkDone := nil;
  if Assigned(mWork) then
  begin
    mWork();
    mDone();
  end;
end;

procedure TChangesCheckIde.TickAfter(AMs: Cardinal);
begin
  Inc(FTicks, AMs);
  FFlow.Tick;
end;

procedure TChangesCheckIde.ClickStatus;
var
  mItem: IAtlasStatusItem;
begin
  mItem := FStatus.Find('atlas.vcs.changes');
  Assert.IsNotNull(mItem, 'keine Statuszeile');
  mItem.Execute;
end;

{ TAtlasChangesCheckFlowTests }

procedure TAtlasChangesCheckFlowTests.Setup;
begin
  FIde := TChangesCheckIde.Create;
end;

procedure TAtlasChangesCheckFlowTests.TearDown;
begin
  FreeAndNil(FIde);
end;

procedure TAtlasChangesCheckFlowTests.CheckAnswered(const AJson: string);
begin
  FIde.Flow.Check(KasseProject);
  FIde.Answer(AJson);
end;

procedure TAtlasChangesCheckFlowTests.CheckAsksForFirstSlice;
var
  mTexts: TArray<TAtlasChangesCheckText>;
begin
  SetLength(mTexts, 1);
  mTexts[0].FileName := TTestData.Native('C:\Kasse\Beleg.pas');
  mTexts[0].Text := 'unit Beleg;';
  FIde.Texts := mTexts;
  FIde.ChangedLines := True;
  FIde.Flow.Check(KasseProject);
  Assert.AreEqual(1, Integer(Length(FIde.Requests)), 'eine Anfrage');
  Assert.AreEqual(TJsonText.Quote(KasseProject).Trim(['"']).Replace('\/', '/'),
    ValueOf(FIde.Requests[0], 'folder').Replace('\/', '/'));
  Assert.AreEqual('0', ValueOf(FIde.Requests[0], 'from'), 'von vorn');
  Assert.AreEqual('true', ValueOf(FIde.Requests[0], 'changedLines'), 'nur geänderte Zeilen');
  Assert.AreEqual('unit Beleg;', ValueOf(FIde.Requests[0], 'text'), 'ungespeicherter Text');
  Assert.AreEqual('Änderungen werden geprüft …', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowTests.SlicesFollowUntilDone;
begin
  CheckAnswered(SliceJson('C:\Kasse', 2, 3, FileJson('C:\Kasse\A.pas', '') + ',' + FileJson('C:\Kasse\B.pas', '')));
  Assert.AreEqual('Änderungen werden geprüft: 2 von 3', FIde.StatusLine);
  Assert.AreEqual(2, Integer(Length(FIde.Requests)), 'zweite Scheibe');
  Assert.AreEqual('2', ValueOf(FIde.Requests[1], 'from'));
  Assert.AreEqual('r1', ValueOf(FIde.Requests[1], 'run'));
  Assert.AreEqual(0, FIde.Window.Shown, 'noch kein Ergebnis');
  FIde.Answer(SliceJson('C:\Kasse', 3, 3, FileJson('C:\Kasse\C.pas', '')));
  Assert.AreEqual(2, Integer(Length(FIde.Requests)), 'fertig');
  Assert.AreEqual(1, FIde.Window.Shown, 'Fenster');
  Assert.AreEqual(3, Integer(Length(FIde.Window.List.Groups)), 'alle Dateien');
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine);
  Assert.AreEqual('', FIde.Notice, 'kein Hinweis nach dem Befehl');
end;

procedure TAtlasChangesCheckFlowTests.ManyFilesArriveCompletely;
const
  cSlices = 20;
  cPerSlice = 25;
var
  mSlice, mIndex: Integer;
  mFiles: TArray<string>;
begin
  FIde.Flow.Check(KasseProject);
  for mSlice := 0 to cSlices - 1 do
  begin
    mFiles := nil;
    SetLength(mFiles, cPerSlice);
    for mIndex := 0 to cPerSlice - 1 do
    begin
      mFiles[mIndex] := FileJson(Format('C:\Kasse\U%d.pas', [mSlice * cPerSlice + mIndex]), '');
    end;
    FIde.Answer(SliceJson('C:\Kasse', (mSlice + 1) * cPerSlice, cSlices * cPerSlice, string.Join(',', mFiles)));
  end;
  Assert.AreEqual(cSlices * cPerSlice, Integer(Length(FIde.Window.List.Groups)), 'Dateien');
  Assert.AreEqual('✓ U499.pas (0)', FIde.Window.List.Groups[499].Caption);
  Assert.AreEqual(cSlices, Integer(Length(FIde.Requests)), 'Anfragen');
end;

procedure TAtlasChangesCheckFlowTests.ClickShowsFindingsAgain;
begin
  CheckAnswered(OneFileJson(FindingJson('error') + ',' + FindingJson('hint')));
  Assert.AreEqual('2 Befunde in Änderungen', FIde.StatusLine);
  Assert.AreEqual(1, FIde.Window.Shown, 'nach dem Befehl');
  FIde.ClickStatus;
  Assert.AreEqual(2, FIde.Window.Shown, 'nach dem Klick');
  Assert.AreEqual('✖ A.pas (2)', FIde.Window.List.Groups[0].Caption);
  Assert.AreEqual('2 Befunde in Änderungen', FIde.StatusLine, 'gilt weiter');
  Assert.AreEqual(1, Integer(Length(FIde.Requests)), 'keine neue Prüfung');
end;

procedure TAtlasChangesCheckFlowTests.ClickCancelsRunningCheck;
begin
  FIde.Flow.Check(KasseProject);
  FIde.ClickStatus;
  Assert.AreEqual('', FIde.StatusLine);
  Assert.AreEqual('Atlas: Prüfung der Änderungen abgebrochen.', FIde.Report);
  FIde.Answer(OneFileJson(''));
  Assert.AreEqual('', FIde.StatusLine, 'späte Antwort');
  Assert.AreEqual(0, FIde.Window.Shown, 'kein Fenster');
end;

procedure TAtlasChangesCheckFlowTests.NewCheckReplacesRunningOne;
var
  mFirst: TProc<string>;
begin
  CheckAnswered(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  mFirst := FIde.FDone;
  FIde.Flow.Check(KasseProject);
  Assert.AreEqual(3, Integer(Length(FIde.Requests)), 'neue Anfrage');
  Assert.AreEqual('0', ValueOf(FIde.Requests[2], 'from'), 'von vorn');
  Assert.AreEqual('r1', ValueOf(FIde.Requests[2], 'run'), 'ersetzt den alten Lauf');
  mFirst(SliceJson('C:\Kasse', 2, 2, FileJson('C:\Kasse\B.pas', '')));
  Assert.AreEqual(0, FIde.Window.Shown, 'Antwort des alten Laufs');
  FIde.Answer(OneFileJson(''));
  Assert.AreEqual(1, Integer(Length(FIde.Window.List.Groups)), 'nur Dateien des neuen Laufs');
  FIde.Flow.Check(KasseProject);
  Assert.AreEqual('', ValueOf(FIde.Requests[3], 'run'), 'fertige Läufe hat der Server schon freigegeben');
end;

procedure TAtlasChangesCheckFlowTests.CancelReleasesServerRun;
begin
  CheckAnswered(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  FIde.ClickStatus;
  Assert.AreEqual(3, Integer(Length(FIde.Requests)), 'Freigabe');
  Assert.AreEqual('true', ValueOf(FIde.Requests[2], 'release'));
  Assert.AreEqual('r1', ValueOf(FIde.Requests[2], 'run'));
  Assert.AreNotEqual('', ValueOf(FIde.Requests[2], 'folder'), 'ohne Ordner lehnt der Server ab');
  FIde.Answer('{"run":"r1","done":true}');
  Assert.AreEqual('', FIde.StatusLine, 'Antwort der Freigabe');
  FIde.Flow.Check(KasseProject);
  Assert.AreEqual('', ValueOf(FIde.Requests[3], 'run'), 'nichts zu ersetzen');
  FIde.ClickStatus;
  Assert.AreEqual(4, Integer(Length(FIde.Requests)), 'Kennung noch unbekannt');
  FIde.Answer(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  Assert.AreEqual(5, Integer(Length(FIde.Requests)), 'nach der späten Antwort');
  Assert.AreEqual('true', ValueOf(FIde.Requests[4], 'release'));
end;

procedure TAtlasChangesCheckFlowTests.CheckNeedsProject;
begin
  FIde.Flow.Check('');
  Assert.AreEqual(0, Integer(Length(FIde.Requests)));
  Assert.AreEqual('Atlas: Änderungen nicht geprüft, weil das Projekt in keiner Arbeitskopie von Git oder SVN liegt.',
    FIde.Report);
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowTests.WaitsForServer;
var
  mTexts: TArray<TAtlasChangesCheckText>;
begin
  FIde.Server := False;
  FIde.Flow.Check(KasseProject);
  Assert.AreEqual('Änderungen prüfen: wartet auf den Atlas-Server', FIde.StatusLine);
  FIde.TickAfter(1);
  FIde.Server := True;
  SetLength(mTexts, 1);
  mTexts[0].FileName := TTestData.Native('C:\Kasse\Beleg.pas');
  mTexts[0].Text := 'unit Neuer;';
  FIde.Texts := mTexts;
  FIde.TickAfter(1);
  Assert.AreEqual(0, Integer(Length(FIde.Requests)), 'nicht in jedem Takt');
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual(1, Integer(Length(FIde.Requests)), 'wieder gefragt');
  Assert.AreEqual('unit Neuer;', ValueOf(FIde.Requests[0], 'text'), 'jetziger Text');
  FIde.Answer(OneFileJson(''));
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine);
  FIde.Server := False;
  FIde.Flow.Check(KasseProject);
  FIde.TickAfter(cTooLateMs);
  Assert.AreEqual('', FIde.StatusLine, 'aufgegeben');
  Assert.AreEqual('Atlas: Änderungen nicht geprüft, weil der Atlas-Server nicht läuft.', FIde.Report);
end;

procedure TAtlasChangesCheckFlowTests.WaitsForIndex;
const
  cLoading = '{"error":"indexLoading","message":"lädt"}';
begin
  CheckAnswered(cLoading);
  Assert.AreEqual('Änderungen prüfen: wartet auf den Index', FIde.StatusLine);
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual(2, Integer(Length(FIde.Requests)), 'wieder gefragt');
  Assert.AreEqual('Änderungen prüfen: wartet auf den Index', FIde.StatusLine, 'bis zur Antwort');
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual(2, Integer(Length(FIde.Requests)), 'nicht vor der Antwort');
  FIde.Answer(cLoading);
  FIde.TickAfter(cTooLateMs);
  FIde.Answer(cLoading);
  Assert.AreEqual('', FIde.StatusLine, 'aufgegeben');
  Assert.AreEqual('Atlas: Änderungen nicht geprüft, weil der Index noch lädt.', FIde.Report);
end;

procedure TAtlasChangesCheckFlowTests.IndexReloadKeepsPosition;
begin
  CheckAnswered(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  FIde.Answer('{"error":"indexLoading"}');
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual(3, Integer(Length(FIde.Requests)), 'wieder gefragt');
  Assert.AreEqual('1', ValueOf(FIde.Requests[2], 'from'), 'dieselbe Scheibe');
  Assert.AreEqual('r1', ValueOf(FIde.Requests[2], 'run'), 'derselbe Lauf');
  FIde.Answer(SliceJson('C:\Kasse', 2, 2, FileJson('C:\Kasse\B.pas', '')));
  Assert.AreEqual(2, Integer(Length(FIde.Window.List.Groups)), 'beide Dateien');
end;

procedure TAtlasChangesCheckFlowTests.ExpiredRunStartsOverOnce;
const
  cExpired = '{"error":"expired","message":"Der Prüflauf ist abgelaufen"}';
begin
  CheckAnswered(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  FIde.Answer(cExpired);
  Assert.AreEqual('0', ValueOf(FIde.Requests[2], 'from'), 'von vorn');
  Assert.AreEqual('', ValueOf(FIde.Requests[2], 'run'), 'ohne den alten Lauf');
  FIde.Answer(SliceJson('C:\Kasse', 1, 2, FileJson('C:\Kasse\A.pas', '')));
  FIde.Answer(cExpired);
  Assert.AreEqual(4, Integer(Length(FIde.Requests)), 'nicht noch einmal');
  Assert.AreEqual('', FIde.StatusLine);
  Assert.AreEqual('Atlas: Änderungen nicht geprüft: Der Prüflauf ist abgelaufen', FIde.Report);
end;

procedure TAtlasChangesCheckFlowTests.FailuresAreReported;
const
  cAnswers: array[0..3] of string = ('{"error":"toolMissing","message":"git fehlt"}', '{"error":"noWorkingCopy"}',
    '', '{"run":"r1","root":"/Kasse","total":3,"next":0,"done":false}');
  cReports: array[0..3] of string = ('Atlas: Änderungen nicht geprüft: git fehlt',
    'Atlas: Änderungen nicht geprüft, weil das Projekt in keiner Arbeitskopie von Git oder SVN liegt.',
    'Atlas: Änderungen nicht geprüft, weil der Atlas-Server keine brauchbare Antwort geliefert hat.',
    'Atlas: Änderungen nicht geprüft, weil der Atlas-Server keine brauchbare Antwort geliefert hat.');
var
  mIndex: Integer;
begin
  for mIndex := Low(cAnswers) to High(cAnswers) do
  begin
    FIde.Report := '';
    CheckAnswered(cAnswers[mIndex]);
    Assert.AreEqual(cReports[mIndex], FIde.Report);
    Assert.AreEqual('', FIde.StatusLine, cAnswers[mIndex]);
  end;
  Assert.AreEqual(0, FIde.Window.Shown, 'kein Fenster');
end;

procedure TAtlasChangesCheckFlowTests.NoChangesOpenNoWindow;
begin
  CheckAnswered(SliceJson('C:\Kasse', 0, 0, ''));
  Assert.AreEqual('Atlas: Es gibt keine Änderungen zu prüfen.', FIde.Report);
  Assert.AreEqual(0, FIde.Window.Shown);
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowTests.OnlyUncheckedFilesAreNotClean;
begin
  CheckAnswered(SliceJson('C:\Kasse', 1, 1, '{"file":' +
    TJsonText.Quote(TTestData.Native('C:\Kasse\LIESMICH.md')) + ',"kind":"modified","checked":false}'));
  Assert.AreEqual('Atlas: Unter den Änderungen ist keine Datei, die Atlas prüft.', FIde.Report);
  Assert.AreEqual(1, FIde.Window.Shown, 'die Liste zeigt, was geändert ist');
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowTests.CommitDialogStartsCheck;
begin
  FIde.Dialog := True;
  FIde.TickAfter(1);
  Assert.AreEqual(0, Integer(Length(FIde.Requests)), 'Einstellung aus');
  FIde.BeforeCommit := True;
  FIde.Dialog := True;
  FIde.TickAfter(1);
  FIde.TickAfter(1);
  Assert.AreEqual(1, Integer(Length(FIde.Requests)), 'einmal je Dialog');
  FIde.Answer(OneFileJson(FindingJson('warning')));
  Assert.AreEqual('Atlas meldet 1 Befund in 1 Datei.', FIde.Notice);
  Assert.IsFalse(FIde.Alarm, 'nur eine Warnung');
  Assert.AreEqual('1 Befund in Änderungen', FIde.StatusLine);
  Assert.AreEqual(0, FIde.Window.Shown, 'kein Fenster über dem Dialog');
  Assert.AreEqual(1, FIde.Window.Refreshed, 'eine schon gezeigte Liste folgt');
  FIde.Flow.ShowResults;
  Assert.AreEqual(1, FIde.Window.Shown, '„Anzeigen“');
end;

procedure TAtlasChangesCheckFlowTests.CommitDialogStaysQuiet;
begin
  FIde.BeforeCommit := True;
  FIde.Dialog := True;
  FIde.TickAfter(1);
  FIde.Answer(OneFileJson(''));
  Assert.AreEqual('', FIde.Notice, 'ohne Befund kein Hinweis');
  Assert.AreEqual('', FIde.Report, 'ohne Befund keine Meldung');
  FIde.Dialog := True;
  FIde.TickAfter(1);
  FIde.Answer('{"error":"noWorkingCopy"}');
  FIde.Dialog := True;
  FIde.TickAfter(1);
  FIde.Answer(SliceJson('C:\Kasse', 0, 0, ''));
  Assert.AreEqual('', FIde.Report, 'ohne Arbeitskopie und ohne Änderungen keine Meldung');
  FIde.Project := '';
  FIde.Dialog := True;
  FIde.TickAfter(1);
  Assert.AreEqual(3, Integer(Length(FIde.Requests)), 'ohne Projekt keine Anfrage');
  Assert.AreEqual('', FIde.Report, 'ohne Projekt keine Meldung');
end;

procedure TAtlasChangesCheckFlowTests.CommitDialogJoinsRunningCheck;
begin
  FIde.BeforeCommit := True;
  FIde.Flow.Check(KasseProject);
  FIde.Dialog := True;
  FIde.TickAfter(1);
  Assert.AreEqual(1, Integer(Length(FIde.Requests)), 'keine zweite Prüfung');
  FIde.Answer(OneFileJson(FindingJson('error')));
  Assert.AreEqual('Atlas meldet 1 Befund in 1 Datei.', FIde.Notice);
  Assert.IsTrue(FIde.Alarm, 'ein Fehler');
  Assert.AreEqual(1, FIde.Window.Shown, 'der Befehl zeigt sein Ergebnis');
end;

procedure TAtlasChangesCheckFlowTests.BeatRunsOnlyWhenNeeded;
begin
  FIde.Flow.ApplySettings;
  Assert.IsFalse(FIde.Beat, 'nichts zu verfolgen');
  FIde.Flow.Check(KasseProject);
  Assert.IsTrue(FIde.Beat, 'Prüfung läuft');
  FIde.ClickStatus;
  Assert.IsFalse(FIde.Beat, 'abgebrochen');
  FIde.BeforeCommit := True;
  FIde.Flow.ApplySettings;
  Assert.IsTrue(FIde.Beat, 'wartet auf den Commit-Dialog');
  FIde.BeforeCommit := False;
  FIde.Flow.ApplySettings;
  Assert.IsFalse(FIde.Beat, 'Einstellung aus');
end;

{ TAtlasChangesCheckFlowResetTests }

procedure TAtlasChangesCheckFlowResetTests.Setup;
begin
  FIde := TChangesCheckIde.Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-changesflow-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FFile := TPath.Combine(FFolder, 'A.pas');
  TFile.WriteAllText(FFile, 'unit A;');
  TouchFile(IncHour(FIde.Utc, -1));
  FIde.Project := TPath.Combine(FFolder, 'Kasse.dproj');
end;

procedure TAtlasChangesCheckFlowResetTests.TearDown;
begin
  FreeAndNil(FIde);
  TTestTempFolder.Remove(FFolder);
  FFile := '';
end;

procedure TAtlasChangesCheckFlowResetTests.TouchFile(const AUtc: TDateTime);
begin
  TFile.SetLastWriteTime(FFile, TTimeZone.Local.ToLocalTime(AUtc));
end;

procedure TAtlasChangesCheckFlowResetTests.CheckClean;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.RunWork;
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, '')));
  FIde.TickAfter(1);
  FIde.RunWork;
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine, 'geprüft');
end;

procedure TAtlasChangesCheckFlowResetTests.ResultStaysWithoutChange;
var
  mIndex: Integer;
begin
  CheckClean;
  for mIndex := 1 to 5 do
  begin
    FIde.TickAfter(cLaterMs);
    FIde.RunWork;
  end;
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.EditedBufferResets;
begin
  CheckClean;
  FIde.Edits := 'Beleg.pas#2';
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.SavedFileResets;
var
  mOther: string;
begin
  CheckClean;
  mOther := TPath.GetTempFileName;
  try
    FIde.Flow.FileSaved(mOther);
    Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine, 'andere Arbeitskopie');
  finally
    TFile.Delete(mOther);
  end;
  TouchFile(IncSecond(FIde.Utc, 5));
  FIde.Flow.FileSaved(FFile);
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.LateSaveNoticeKeepsResult;
begin
  CheckClean;
  FIde.Flow.FileSaved(FFile);
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.CommitResets;
begin
  CheckClean;
  FIde.Marker := 'HEAD 2';
  FIde.TickAfter(cLaterMs);
  FIde.RunWork;
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.FileChangedOutsideResets;
begin
  CheckClean;
  TouchFile(IncMinute(FIde.Utc, -10));
  FIde.TickAfter(cLaterMs);
  FIde.RunWork;
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.FileWrittenDuringCheckResets;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.RunWork;
  TouchFile(IncSecond(FIde.Utc, 2));
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, '')));
  FIde.TickAfter(1);
  FIde.RunWork;
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.EditDuringCheckIsReported;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.Edits := 'Beleg.pas#2';
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, FindingJson('hint'))));
  Assert.AreEqual(1, FIde.Window.Shown, 'Ergebnis');
  Assert.AreEqual('Atlas: Während der Prüfung haben sich Dateien geändert; das Ergebnis gilt nicht für den ' +
    'jetzigen Stand.', FIde.Report);
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.CommitDuringCheckResets;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.RunWork;
  FIde.Marker := 'HEAD 2';
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, '')));
  FIde.TickAfter(1);
  FIde.RunWork;
  Assert.AreEqual('', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.OtherWorkingCopyEndsCheck;
begin
  CheckClean;
  FIde.Project := TPath.Combine(TPath.Combine(FFolder, 'Druck'), 'Druck.dproj');
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine, 'dieselbe Arbeitskopie');
  FIde.Project := '/Lager/Lager.dproj';
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('', FIde.StatusLine, 'andere Arbeitskopie');
  FIde.Flow.Check(FIde.Project);
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('Änderungen werden geprüft …', FIde.StatusLine, 'neue Prüfung');
  FIde.Project := '';
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('', FIde.StatusLine, 'Projekt geschlossen');
  FIde.Answer(SliceJson('/Lager', 1, 1, FileJson('/Lager/A.pas', '')));
  Assert.AreEqual('', FIde.StatusLine, 'späte Antwort');
end;

procedure TAtlasChangesCheckFlowResetTests.ProjectChangeWaitsForFirstAnswer;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.Project := TPath.Combine(TPath.Combine(FFolder, 'Druck'), 'Druck.dproj');
  FIde.TickAfter(cLaterMs);
  Assert.AreEqual('Änderungen werden geprüft …', FIde.StatusLine, 'noch unbekannt');
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, '')));
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine, 'dieselbe Arbeitskopie');
  FIde.Flow.Check(FIde.Project);
  FIde.Project := '/Lager/Lager.dproj';
  FIde.TickAfter(cLaterMs);
  FIde.Answer(SliceJson(FFolder, 1, 2, FileJson(FFile, '')));
  Assert.AreEqual('', FIde.StatusLine, 'andere Arbeitskopie');
  Assert.AreEqual('true', ValueOf(FIde.Requests[High(FIde.Requests)], 'release'), 'Lauf freigegeben');
  Assert.AreEqual(1, FIde.Window.Shown, 'kein Ergebnis der fremden');
end;

procedure TAtlasChangesCheckFlowResetTests.LateLookKeepsNewResult;
var
  mOther: string;
begin
  mOther := TPath.Combine(FFolder, 'B.pas');
  TFile.WriteAllText(mOther, 'unit B;');
  TFile.SetLastWriteTime(mOther, TTimeZone.Local.ToLocalTime(IncHour(FIde.Utc, -1)));
  CheckClean;
  FIde.TickAfter(cLaterMs);
  FIde.Flow.Check(FIde.Project);
  FIde.Answer(SliceJson(FFolder, 1, 2, FileJson(FFile, '')));
  // Die Arbeit für die alte Prüfung wird fertig; danach liest der Hintergrund für die neue.
  FIde.RunWork;
  FIde.RunWork;
  FIde.Answer(SliceJson(FFolder, 2, 2, FileJson(mOther, '')));
  FIde.TickAfter(1);
  FIde.RunWork;
  FIde.TickAfter(cLaterMs);
  FIde.RunWork;
  Assert.AreEqual('✓ Änderungen sauber', FIde.StatusLine);
end;

procedure TAtlasChangesCheckFlowResetTests.CloseDropsAnswers;
begin
  FIde.Flow.Check(FIde.Project);
  FIde.Flow.Close;
  Assert.AreEqual('', FIde.StatusLine, 'Statuszeile');
  FIde.RunWork;
  FIde.Answer(SliceJson(FFolder, 1, 1, FileJson(FFile, FindingJson('error'))));
  FIde.TickAfter(cLaterMs);
  FIde.Flow.FileSaved(FFile);
  FIde.Flow.ShowResults;
  Assert.AreEqual('', FIde.StatusLine, 'nach der Antwort');
  Assert.AreEqual('', FIde.Notice, 'Hinweis');
  Assert.AreEqual(0, FIde.Window.Shown, 'Fenster');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckFlowTests);
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckFlowResetTests);

end.
