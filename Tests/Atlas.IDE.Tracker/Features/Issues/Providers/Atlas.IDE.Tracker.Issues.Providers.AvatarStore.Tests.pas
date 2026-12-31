/// <summary>Tests des Speichers für Bilder von Personen (#2455) mit nachgestelltem Netz, Hintergrund und Ordner: ein
/// Auftrag zur Zeit, jede Adresse einmal, sieben Tage gültig, vergeblich Versuchtes ruht.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.AvatarStore.Tests;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Providers.AvatarStore,
  Atlas.IDE.Tracker.Issues.Internals.Files.TestSupport;

type
  /// <summary>Datei im nachgestellten Ordner.</summary>
  TAtlasFakeAvatarFile = record
    /// <summary>Inhalt.</summary>
    Data: TBytes;
    /// <summary>Letzte Änderung.</summary>
    Time: TDateTime;
  end;

  /// <summary>Dateien im Speicher; nur, was der Speicher der Bilder braucht.</summary>
  TAtlasFakeAvatarFiles = class(TAtlasTrackerTestFiles, IAtlasTrackerFiles)
  private
    /// <summary>Dateien nach Namen.</summary>
    FFiles: TDictionary<string, TAtlasFakeAvatarFile>;
    /// <summary>Zeit, die eine geschriebene Datei bekommt.</summary>
    FNow: TDateTime;
    /// <summary>Schreiben lehnt der Ordner ab.</summary>
    FReadOnly: Boolean;
  public
    /// <summary>Leerer Ordner zur Zeit ANow.</summary>
    constructor Create(ANow: TDateTime);
    /// <summary>Gibt die Dateien frei.</summary>
    destructor Destroy; override;
    /// <summary>Datei AFileName mit AData und der Zeit ATime anlegen.</summary>
    procedure Seed(const AFileName: string; const AData: TBytes; ATime: TDateTime);
    /// <summary>Jeder Ordner gilt als vorhanden.</summary>
    function FolderExists(const AFolder: string): Boolean;
    /// <summary>Anfang der Datei aus dem Speicher.</summary>
    function ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
    /// <summary>Datei im Speicher ablegen; False bei ReadOnly.</summary>
    function WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
    /// <summary>Datei aus dem Speicher nehmen.</summary>
    function DeleteFile(const AFileName: string): Boolean;
    /// <summary>Alle Dateien; Ordner und Maske zählen nicht.</summary>
    function Files(const AFolder, AMask: string): TArray<string>;
    /// <summary>Zeit der Datei; 0 ohne.</summary>
    function WriteTime(const APath: string): TDateTime;
    /// <summary>Zeit, die eine geschriebene Datei bekommt.</summary>
    property Now: TDateTime read FNow write FNow;
    /// <summary>Schreiben lehnt der Ordner ab.</summary>
    property ReadOnly: Boolean read FReadOnly write FReadOnly;
  end;

  /// <summary>Tests von TAtlasAvatarStore; der Hintergrund läuft erst mit Finish.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarStoreTests = class
  private
    /// <summary>Speicher im Test.</summary>
    FStore: IAtlasAvatars;
    /// <summary>Derselbe Speicher als Objekt; gehört FStore.</summary>
    FStoreObject: TAtlasAvatarStore;
    /// <summary>Ordner im Test.</summary>
    FFiles: TAtlasFakeAvatarFiles;
    /// <summary>Hält FFiles.</summary>
    FFilesRef: IAtlasTrackerFiles;
    /// <summary>Antworten des Netzes nach Adresse; fehlt eine, scheitert die Abfrage.</summary>
    FNet: TDictionary<string, TBytes>;
    /// <summary>Gefragte Adressen der Reihe nach.</summary>
    FAsked: TStringList;
    /// <summary>Gemeldete Adressen der Reihe nach.</summary>
    FReported: TStringList;
    /// <summary>Jetzt.</summary>
    FNow: TDateTime;
    /// <summary>Der Hintergrund nimmt nichts an.</summary>
    FRefuse: Boolean;
    /// <summary>Bei dieser Adresse bricht die Abfrage mit einer Ausnahme ab; '' = nie.</summary>
    FRaiseAt: string;
    /// <summary>Gestartete Aufträge.</summary>
    FRuns: Integer;
    /// <summary>Ausnahmen, die der Hintergrund gefangen hat.</summary>
    FFailures: Integer;
    /// <summary>Arbeit des wartenden Auftrags.</summary>
    FWork: TProc;
    /// <summary>Ende des wartenden Auftrags.</summary>
    FDone: TProc;
    /// <summary>Hintergrund merken statt starten.</summary>
    function Start(const AWork, ADone: TProc): Boolean;
    /// <summary>Nachgestelltes Netz.</summary>
    function Download(const AUrl: string; out AData: TBytes): Boolean;
    /// <summary>Wartenden Auftrag ausführen und melden.</summary>
    procedure Finish;
    /// <summary>Aufträge ausführen, bis keiner mehr wartet.</summary>
    procedure FinishAll;
    /// <summary>Zeit um ADays Tage vorstellen.</summary>
    procedure Later(ADays: Double);
    /// <summary>Speicher neu anlegen, wie nach einem Neustart der IDE; AFolder '' = nur im Speicher.</summary>
    procedure Restart(const AFolder: string);
    /// <summary>Bild zu AUrl ist da und gleich AData?</summary>
    function Has(const AUrl: string; const AData: TBytes): Boolean;
    /// <summary>AUrl fragen; Ergebnis: Bild da?</summary>
    function Ask(const AUrl: string): Boolean;
  public
    /// <summary>Leerer Speicher mit leerem Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles Gefangene lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erst nichts, nach dem Hintergrund das Bild samt Meldung, danach keine Abfrage mehr.</summary>
    [Test]
    procedure LoadsInBackgroundAndReports;
    /// <summary>Mehrfach gefragt, einmal geladen.</summary>
    [Test]
    procedure SameAddressIsLoadedOnce;
    /// <summary>Ein Auftrag zur Zeit; der nächste nimmt den Rest in Portionen.</summary>
    [Test]
    procedure OneJobWorksOffTheQueue;
    /// <summary>GitHub bekommt eine feste Größe genannt.</summary>
    [Test]
    procedure AsksGitHubForFixedSize;
    /// <summary>PNG, JPEG und GIF gelten als Bild.</summary>
    [Test]
    [TestCase('PNG', '89504E470D0A1A0A0000000D49484452000000600000006008')]
    [TestCase('JPEG', 'FFD8FFE000040000FFC000110800600060')]
    [TestCase('GIF 87a', '474946383761600060000000002C000000006000600000')]
    [TestCase('GIF 89a', '474946383961600060000000002C000000006000600000')]
    procedure KnownFormatsAreAccepted(const AHex: string);
    /// <summary>Kleine Datei mit riesigen Maßen: gilt nicht als Bild und kommt nicht auf die Platte.</summary>
    [Test]
    procedure HugeDimensionsAreRejected;
    /// <summary>Kein Bild: keine Meldung und eine Stunde keine neue Abfrage.</summary>
    [Test]
    [TestCase('Keine Antwort', '-')]
    [TestCase('Seite', '3C68746D6C3E')]
    [TestCase('Kurz', '8950')]
    [TestCase('Nur Kennung', '89504E470D0A1A0A')]
    [TestCase('SVG', '3C737667')]
    procedure FailureRestsForAnHour(const AHex: string);
    /// <summary>RetryAll, z. B. nach einem neuen Token: Vergeblich Versuchtes kommt sofort wieder dran.</summary>
    [Test]
    procedure RetryAllEndsTheRest;
    /// <summary>RetryAll, während ein Auftrag scheitert: Seine Adressen kommen im nächsten gleich noch einmal dran.
    /// </summary>
    [Test]
    procedure RetryAllDuringJobTriesAgain;
    /// <summary>Kommt das Ende eines Auftrags nie an, lädt der Speicher nach einer Frist trotzdem weiter.</summary>
    [Test]
    procedure LostJobDoesNotBlockForever;
    /// <summary>Kommt das Ende eines aufgegebenen Auftrags doch noch, bleibt es bei einem Auftrag zur Zeit.</summary>
    [Test]
    procedure LateEndKeepsOneJob;
    /// <summary>Genau 256 KB gehen, ein Byte mehr nicht.</summary>
    [Test]
    procedure TooLargeIsRejected;
    /// <summary>Ausnahme bei einer Adresse: sie ruht, die übrigen kommen trotzdem.</summary>
    [Test]
    procedure ExceptionKeepsTheOthers;
    /// <summary>Datei bis sieben Tage alt: keine Abfrage im Netz.</summary>
    [Test]
    procedure FreshFileNeedsNoNet;
    /// <summary>Ältere Datei: neu laden und ersetzen.</summary>
    [Test]
    procedure OldFileIsReplaced;
    /// <summary>Ältere Datei ohne Netz: das alte Bild gilt weiter, gefragt wird erst nach einer Stunde.</summary>
    [Test]
    procedure OldFileServesWithoutNet;
    /// <summary>Unbrauchbare Datei: neu laden.</summary>
    [Test]
    procedure BrokenFileIsReplaced;
    /// <summary>Bild im Speicher nach sieben Tagen: gilt weiter, wird erneuert; gemeldet wird nur ein anderes.
    /// </summary>
    [Test]
    procedure KnownImageIsRenewed;
    /// <summary>Der erste Auftrag löscht nur Dateien, die älter als 30 Tage sind.</summary>
    [Test]
    procedure FirstJobPrunesOldFiles;
    /// <summary>Höchstens 200 Bilder; das am längsten nicht gebrauchte fällt weg.</summary>
    [Test]
    procedure MemoryIsLimited;
    /// <summary>Startet der Hintergrund nicht, versucht es die nächste Frage wieder.</summary>
    [Test]
    procedure RefusedRunIsRetried;
    /// <summary>Abgemeldete hören nichts mehr, auch wenn die Abmeldung erst während der Meldung kommt.</summary>
    [Test]
    procedure UnsubscribedHearsNothing;
    /// <summary>Beim Entladen fragt der Auftrag nichts mehr; die Adressen bleiben in der Schlange.</summary>
    [Test]
    procedure ShutdownStopsTheJob;
    /// <summary>Ohne Ordner bzw. ohne Schreibrecht nur im Speicher.</summary>
    [Test]
    procedure WorksWithoutDisk;
    /// <summary>Leere Adresse: nichts, auch keine Abfrage.</summary>
    [Test]
    procedure EmptyAddressIsIgnored;
    /// <summary>Der Dateiname nennt weder Server noch Person und ist je Adresse verschieden.</summary>
    [Test]
    procedure FileNameIsAnonymous;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Tests.Files;

const
  cFolder = 'Ordner';
  cAnna = 'https://firma.youtrack.cloud/hub/anna.png';
  cBen = 'https://firma.youtrack.cloud/hub/ben.png';
  cNow = 46323.5;
  cMinute = 1 / (24 * 60);
  cPngHead = '89504E470D0A1A0A0000000D49484452';
  /// <summary>Kante der Bilder im Test.</summary>
  cEdge = 96;

/// <summary>PNG-Kopf mit AWidth mal AHeight Bildpunkten und das Byte ATail.</summary>
function PngOf(AWidth, AHeight: Integer; ATail: Byte): TBytes;
begin
  Result := TTestData.FromHex(cPngHead + IntToHex(AWidth, 8) + IntToHex(AHeight, 8) + IntToHex(ATail, 2));
end;

/// <summary>Kleines PNG, unterscheidbar durch das Byte ATail.</summary>
function Png(ATail: Byte): TBytes;
begin
  Result := PngOf(cEdge, cEdge, ATail);
end;

{ TAtlasFakeAvatarFiles }

constructor TAtlasFakeAvatarFiles.Create(ANow: TDateTime);
begin
  inherited Create;
  FFiles := TDictionary<string, TAtlasFakeAvatarFile>.Create;
  FNow := ANow;
end;

destructor TAtlasFakeAvatarFiles.Destroy;
begin
  FFiles.Free;
  inherited;
end;

procedure TAtlasFakeAvatarFiles.Seed(const AFileName: string; const AData: TBytes; ATime: TDateTime);
var
  mFile: TAtlasFakeAvatarFile;
begin
  mFile.Data := AData;
  mFile.Time := ATime;
  FFiles.AddOrSetValue(AFileName, mFile);
end;

function TAtlasFakeAvatarFiles.FolderExists(const AFolder: string): Boolean;
begin
  Result := AFolder <> '';
end;

function TAtlasFakeAvatarFiles.ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
var
  mFile: TAtlasFakeAvatarFile;
begin
  AData := nil;
  Result := FFiles.TryGetValue(AFileName, mFile);
  if Result then
  begin
    AData := Copy(mFile.Data, 0, AMaxBytes);
  end;
end;

function TAtlasFakeAvatarFiles.WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
begin
  Result := not FReadOnly;
  if Result then
  begin
    Seed(AFileName, AData, FNow);
  end;
end;

function TAtlasFakeAvatarFiles.DeleteFile(const AFileName: string): Boolean;
begin
  FFiles.Remove(AFileName);
  Result := True;
end;

function TAtlasFakeAvatarFiles.Files(const AFolder, AMask: string): TArray<string>;
begin
  Result := FFiles.Keys.ToArray;
end;

function TAtlasFakeAvatarFiles.WriteTime(const APath: string): TDateTime;
var
  mFile: TAtlasFakeAvatarFile;
begin
  Result := 0;
  if FFiles.TryGetValue(APath, mFile) then
  begin
    Result := mFile.Time;
  end;
end;

{ TAtlasAvatarStoreTests }

procedure TAtlasAvatarStoreTests.Setup;
begin
  FNow := cNow;
  FRefuse := False;
  FRaiseAt := '';
  FRuns := 0;
  FFailures := 0;
  FNet := TDictionary<string, TBytes>.Create;
  FNet.Add(cAnna, Png(1));
  FNet.Add(cBen, Png(2));
  FAsked := TStringList.Create;
  FReported := TStringList.Create;
  FFiles := TAtlasFakeAvatarFiles.Create(cNow);
  FFilesRef := FFiles;
  Restart(cFolder);
end;

procedure TAtlasAvatarStoreTests.TearDown;
begin
  FWork := nil;
  FDone := nil;
  FStoreObject := nil;
  FStore := nil;
  FFiles := nil;
  FFilesRef := nil;
  FreeAndNil(FReported);
  FreeAndNil(FAsked);
  FreeAndNil(FNet);
  FRaiseAt := '';
end;

procedure TAtlasAvatarStoreTests.Restart(const AFolder: string);
var
  mHooks: TAtlasAvatarHooks;
begin
  mHooks.Download :=
    function(const AUrl: string; out AData: TBytes): Boolean
    begin
      Result := Download(AUrl, AData);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Start(AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := FNow;
    end;
  FStoreObject := TAtlasAvatarStore.Create(mHooks, AFolder, FFilesRef);
  FStore := FStoreObject;
  FStore.Subscribe(
    procedure(AUrl: string)
    begin
      FReported.Add(AUrl);
    end);
end;

function TAtlasAvatarStoreTests.Start(const AWork, ADone: TProc): Boolean;
begin
  Result := not FRefuse;
  if Result then
  begin
    Assert.IsFalse(Assigned(FWork), 'nur ein Auftrag zur Zeit');
    Inc(FRuns);
    FWork := AWork;
    FDone := ADone;
  end;
end;

function TAtlasAvatarStoreTests.Download(const AUrl: string; out AData: TBytes): Boolean;
begin
  AData := nil;
  FAsked.Add(AUrl);
  if AUrl = FRaiseAt then
  begin
    raise EInvalidOpException.Create('Abbruch');
  end;
  Result := FNet.TryGetValue(AUrl, AData);
end;

procedure TAtlasAvatarStoreTests.Finish;
var
  mWork, mDone: TProc;
begin
  Assert.IsTrue(Assigned(FWork), 'Auftrag gestartet');
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  try
    mWork();
  except
    // Wie der Hintergrund des Trackers: Ausnahme fangen, das Ende läuft trotzdem.
    on EInvalidOpException do
      Inc(FFailures);
  end;
  mDone();
end;

procedure TAtlasAvatarStoreTests.FinishAll;
begin
  while Assigned(FWork) do
  begin
    Finish;
  end;
end;

procedure TAtlasAvatarStoreTests.Later(ADays: Double);
begin
  FNow := FNow + ADays;
  FFiles.Now := FNow;
end;

function TAtlasAvatarStoreTests.Has(const AUrl: string; const AData: TBytes): Boolean;
var
  mData: TBytes;
begin
  Result := FStore.TryGet(AUrl, mData) and (TTestData.Hex(mData) = TTestData.Hex(AData));
end;

function TAtlasAvatarStoreTests.Ask(const AUrl: string): Boolean;
var
  mData: TBytes;
begin
  Result := FStore.TryGet(AUrl, mData);
end;

procedure TAtlasAvatarStoreTests.LoadsInBackgroundAndReports;
begin
  Assert.IsFalse(Ask(cAnna));
  Assert.AreEqual(0, Integer(FAsked.Count), 'nie im Aufruf selbst');
  Finish;
  Assert.AreEqual(cAnna, FReported.CommaText);
  Assert.IsTrue(Has(cAnna, Png(1)));
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(1, Integer(FAsked.Count));
end;

procedure TAtlasAvatarStoreTests.SameAddressIsLoadedOnce;
begin
  Ask(cAnna);
  Ask(cAnna);
  Ask(cBen);
  Ask(cBen);
  FinishAll;
  Assert.AreEqual(cAnna + ',' + cBen, FAsked.CommaText);
end;

procedure TAtlasAvatarStoreTests.OneJobWorksOffTheQueue;
var
  mIndex: Integer;
begin
  for mIndex := 0 to 2 * TAtlasAvatarStore.cBatch do
  begin
    Ask(cAnna + '?' + IntToStr(mIndex));
  end;
  Finish;
  Assert.AreEqual(1, Integer(FAsked.Count), 'der erste Auftrag kennt nur die erste Frage');
  Finish;
  Assert.AreEqual(1 + TAtlasAvatarStore.cBatch, Integer(FAsked.Count));
  Finish;
  Assert.AreEqual(1 + 2 * TAtlasAvatarStore.cBatch, Integer(FAsked.Count));
  Assert.IsFalse(Assigned(FWork), 'Schlange leer');
end;

procedure TAtlasAvatarStoreTests.AsksGitHubForFixedSize;
const
  cUrl = 'https://avatars.githubusercontent.com/u/1?v=4';
begin
  FNet.Add(cUrl + '&s=' + IntToStr(TAtlasAvatarStore.cPixels), Png(3));
  Ask(cUrl);
  Finish;
  Assert.IsTrue(Has(cUrl, Png(3)));
end;

procedure TAtlasAvatarStoreTests.KnownFormatsAreAccepted(const AHex: string);
begin
  FNet.AddOrSetValue(cAnna, TTestData.FromHex(AHex));
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, TTestData.FromHex(AHex)));
end;

procedure TAtlasAvatarStoreTests.HugeDimensionsAreRejected;
begin
  FNet.AddOrSetValue(cAnna, PngOf(30000, 30000, 0));
  Ask(cAnna);
  Finish;
  Assert.IsFalse(Ask(cAnna));
  Assert.AreEqual(0, Integer(Length(FFiles.Files('', ''))), 'nichts auf der Platte');
end;

procedure TAtlasAvatarStoreTests.RetryAllEndsTheRest;
begin
  FNet.Remove(cAnna);
  Ask(cAnna);
  Finish;
  Ask(cAnna);
  Assert.IsFalse(Assigned(FWork), 'ruht');
  FNet.Add(cAnna, Png(1));
  FStoreObject.RetryAll;
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(1)));
end;

procedure TAtlasAvatarStoreTests.RetryAllDuringJobTriesAgain;
begin
  FNet.Remove(cAnna);
  Ask(cAnna);
  FWork();
  FNet.Add(cAnna, Png(1));
  FStoreObject.RetryAll;
  FWork := nil;
  FDone();
  FinishAll;
  Assert.AreEqual(cAnna + ',' + cAnna, FAsked.CommaText, 'einmal mit, einmal ohne Erfolg');
  Assert.IsTrue(Has(cAnna, Png(1)));
end;

procedure TAtlasAvatarStoreTests.LostJobDoesNotBlockForever;
begin
  Ask(cAnna);
  FWork := nil;
  Later((TAtlasAvatarStore.cMaxRunMinutes - 1) * cMinute);
  Ask(cBen);
  Assert.IsFalse(Assigned(FWork), 'er kann noch laufen');
  Later(2 * cMinute);
  Ask(cBen);
  Finish;
  Assert.IsTrue(Ask(cAnna));
  Assert.IsTrue(Ask(cBen));
end;

procedure TAtlasAvatarStoreTests.LateEndKeepsOneJob;
var
  mLate: TProc;
begin
  Ask(cAnna);
  FWork := nil;
  mLate := FDone;
  Later((TAtlasAvatarStore.cMaxRunMinutes + 1) * cMinute);
  Ask(cBen);
  Assert.IsTrue(Assigned(FWork), 'zweiter Auftrag');
  mLate();
  // Start prüft, dass nur ein Auftrag wartet.
  Ask(cAnna + '?neu');
  Assert.AreEqual(2, FRuns);
  FinishAll;
  Assert.IsTrue(Ask(cAnna));
end;

procedure TAtlasAvatarStoreTests.FailureRestsForAnHour(const AHex: string);
begin
  // „-“: Das Netz antwortet gar nicht.
  if AHex = '-' then
  begin
    FNet.Remove(cAnna);
  end
  else
  begin
    FNet.AddOrSetValue(cAnna, TTestData.FromHex(AHex));
  end;
  Ask(cAnna);
  Finish;
  Assert.IsFalse(Ask(cAnna));
  Later(59 * cMinute);
  Assert.IsFalse(Ask(cAnna));
  Assert.IsFalse(Assigned(FWork), 'ruht');
  Assert.AreEqual(0, Integer(FReported.Count), 'keine Meldung');
  FNet.AddOrSetValue(cAnna, Png(1));
  Later(2 * cMinute);
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(1)), 'nach einer Stunde wieder');
end;

procedure TAtlasAvatarStoreTests.TooLargeIsRejected;
var
  mData: TBytes;
begin
  mData := Png(1);
  SetLength(mData, TAtlasAvatarStore.cMaxBytes + 1);
  FNet.AddOrSetValue(cAnna, mData);
  FNet.AddOrSetValue(cBen, Copy(mData, 0, TAtlasAvatarStore.cMaxBytes));
  Ask(cAnna);
  Ask(cBen);
  FinishAll;
  Assert.IsFalse(Ask(cAnna));
  Assert.IsTrue(Ask(cBen));
  Assert.AreEqual(1, Integer(Length(FFiles.Files('', ''))), 'nur das brauchbare auf der Platte');
end;

procedure TAtlasAvatarStoreTests.ExceptionKeepsTheOthers;
begin
  Ask('https://firma.youtrack.cloud/fehlt');
  FRaiseAt := cAnna;
  Ask(cAnna);
  Ask(cBen);
  FinishAll;
  Assert.AreEqual(1, FFailures);
  Assert.IsFalse(Ask(cAnna));
  Assert.IsTrue(Ask(cBen));
  Assert.IsFalse(Assigned(FWork), 'ruht nach der Ausnahme');
end;

procedure TAtlasAvatarStoreTests.FreshFileNeedsNoNet;
begin
  FFiles.Seed(TAtlasAvatarStore.FileName(cFolder, cAnna), Png(9), cNow - 6.9);
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(9)));
  Assert.AreEqual(0, Integer(FAsked.Count));
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasAvatarStoreTests.OldFileIsReplaced;
var
  mName: string;
  mData: TBytes;
begin
  mName := TAtlasAvatarStore.FileName(cFolder, cAnna);
  FFiles.Seed(mName, Png(9), cNow - 7.1);
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(1)));
  Assert.IsTrue(FFiles.ReadHead(mName, 100, mData));
  Assert.AreEqual(TTestData.Hex(Png(1)), TTestData.Hex(mData), 'Datei ersetzt');
  Assert.AreEqual(Double(cNow), Double(FFiles.WriteTime(mName)), 0.0001);
end;

procedure TAtlasAvatarStoreTests.OldFileServesWithoutNet;
begin
  FFiles.Seed(TAtlasAvatarStore.FileName(cFolder, cAnna), Png(9), cNow - 20);
  FNet.Remove(cAnna);
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(9)));
  Assert.AreEqual(cAnna, FReported.CommaText);
  Assert.IsFalse(Assigned(FWork), 'nicht gleich wieder');
  Later(61 * cMinute);
  Assert.IsTrue(Has(cAnna, Png(9)));
  Finish;
  Assert.AreEqual(2, Integer(FAsked.Count));
  Assert.AreEqual(cAnna, FReported.CommaText, 'nichts Neues');
end;

procedure TAtlasAvatarStoreTests.BrokenFileIsReplaced;
begin
  FFiles.Seed(TAtlasAvatarStore.FileName(cFolder, cAnna), TTestData.FromHex('3C68'), cNow - 1);
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Has(cAnna, Png(1)));
end;

procedure TAtlasAvatarStoreTests.KnownImageIsRenewed;
begin
  Ask(cAnna);
  Finish;
  Later(8);
  Assert.IsTrue(Has(cAnna, Png(1)), 'das alte gilt weiter');
  Finish;
  Assert.AreEqual(2, Integer(FAsked.Count));
  Assert.AreEqual(1, Integer(FReported.Count), 'gleiches Bild');
  Later(8);
  FNet.AddOrSetValue(cAnna, Png(4));
  Ask(cAnna);
  Finish;
  Assert.AreEqual(2, Integer(FReported.Count), 'anderes Bild');
  Assert.IsTrue(Has(cAnna, Png(4)));
end;

procedure TAtlasAvatarStoreTests.FirstJobPrunesOldFiles;
begin
  FFiles.Seed('alt.img', Png(1), cNow - 30.1);
  FFiles.Seed('neu.img', Png(1), cNow - 29.9);
  Ask(cAnna);
  Finish;
  Assert.AreEqual(Double(0), Double(FFiles.WriteTime('alt.img')), 0.0001);
  Assert.AreEqual(Double(cNow - 29.9), Double(FFiles.WriteTime('neu.img')), 0.0001);
  FFiles.Seed('alt.img', Png(1), cNow - 30.1);
  Ask(cBen);
  Finish;
  Assert.IsTrue(FFiles.WriteTime('alt.img') > 0, 'nur einmal je Sitzung');
end;

procedure TAtlasAvatarStoreTests.MemoryIsLimited;
var
  mIndex: Integer;
begin
  Restart('');
  for mIndex := 0 to TAtlasAvatarStore.cMaxImages do
  begin
    FNet.Add(cAnna + '?' + IntToStr(mIndex), Png(1));
    Ask(cAnna + '?' + IntToStr(mIndex));
    // Das erste bleibt in Gebrauch.
    Ask(cAnna + '?0');
    FinishAll;
  end;
  Assert.IsTrue(Ask(cAnna + '?0'), 'zuletzt gebraucht');
  Assert.IsTrue(Ask(cAnna + '?' + IntToStr(TAtlasAvatarStore.cMaxImages)), 'zuletzt geladen');
  Assert.IsTrue(Ask(cAnna + '?2'));
  Assert.IsFalse(Ask(cAnna + '?1'), 'am längsten nicht gebraucht');
end;

procedure TAtlasAvatarStoreTests.RefusedRunIsRetried;
begin
  FRefuse := True;
  Ask(cAnna);
  Ask(cAnna);
  FRefuse := False;
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Ask(cAnna));
  Assert.AreEqual(1, Integer(FAsked.Count));
end;

procedure TAtlasAvatarStoreTests.UnsubscribedHearsNothing;
var
  mFirst, mSecond, mCount: Integer;
  mChanged: TProc<string>;
begin
  mFirst := 0;
  mSecond := 0;
  mCount := 0;
  // Wer zuerst gerufen wird, meldet beide ab.
  mChanged :=
    procedure(AUrl: string)
    begin
      Inc(mCount);
      FStore.Unsubscribe(mFirst);
      FStore.Unsubscribe(mSecond);
    end;
  mFirst := FStore.Subscribe(mChanged);
  mSecond := FStore.Subscribe(mChanged);
  Ask(cAnna);
  Finish;
  Ask(cBen);
  Finish;
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(2, Integer(FReported.Count), 'der andere hört weiter');
end;

procedure TAtlasAvatarStoreTests.ShutdownStopsTheJob;
begin
  Ask(cAnna);
  TAtlasShutdown.Signal;
  try
    FWork();
  finally
    TAtlasShutdown.Reset;
  end;
  Assert.AreEqual(0, Integer(FAsked.Count));
  FWork := nil;
  FDone();
  Finish;
  Assert.IsTrue(Ask(cAnna));
end;

procedure TAtlasAvatarStoreTests.WorksWithoutDisk;
begin
  Restart('');
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Ask(cAnna));
  Assert.AreEqual(0, Integer(Length(FFiles.Files('', ''))));
  Restart(cFolder);
  FFiles.ReadOnly := True;
  Ask(cAnna);
  Finish;
  Assert.IsTrue(Ask(cAnna));
end;

procedure TAtlasAvatarStoreTests.EmptyAddressIsIgnored;
begin
  Assert.IsFalse(Ask(''));
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasAvatarStoreTests.FileNameIsAnonymous;
var
  mName: string;
begin
  mName := TAtlasAvatarStore.FileName(cFolder, cAnna);
  Assert.IsTrue(mName.StartsWith(cFolder) and mName.EndsWith('.img'), mName);
  Assert.IsFalse(mName.ToLower.Contains('anna') or mName.ToLower.Contains('firma'), mName);
  Assert.AreNotEqual(mName, TAtlasAvatarStore.FileName(cFolder, cBen));
  Assert.AreNotEqual(mName, TAtlasAvatarStore.FileName(cFolder, cAnna.ToUpper), 'Groß-/Kleinschreibung zählt');
  Assert.AreEqual('', TAtlasAvatarStore.FileName('', cAnna));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAvatarStoreTests);

end.
