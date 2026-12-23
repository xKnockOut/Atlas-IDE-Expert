/// <summary>Tests für das Lesen des Unit-Dateikatalogs im Hintergrund (#4019): Ein fertiger Katalog antwortet sofort,
/// ein langsamer (Netzlaufwerk) hält die Anfrage höchstens die erlaubte Zeit auf und steht danach bereit, jeder Katalog
/// wird einmal gelesen, Freigeben bricht ab. Der Katalog ist gefälscht und wartet auf ein Ereignis.</summary>
unit Atlas.Common.Projects.UnitFileLoader.Tests;

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.UnitFileLoader;

type
  /// <summary>Lesen des Katalogs im Hintergrund.</summary>
  [TestFixture]
  TUnitFileLoaderTests = class
  private
    /// <summary>Prüfling.</summary>
    FLoader: TUnitFileLoader;
    /// <summary>Gibt das Lesen der gefälschten Kataloge frei.</summary>
    FRelease: TEvent;
    /// <summary>Zeilen für das Protokoll.</summary>
    FLog: string;
  public
    /// <summary>Legt Ereignis und Prüfling an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt wartende Kataloge und den Prüfling frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein langsamer Katalog antwortet erst leer und nach dem Lesen vollständig.</summary>
    [Test]
    procedure SlowCatalogAnswersEmptyThenReady;
    /// <summary>Ein schneller Katalog antwortet schon der ersten Anfrage.</summary>
    [Test]
    procedure FastCatalogAnswersWithinTheWait;
    /// <summary>Hat eine Anfrage vergeblich gewartet, antworten die nächsten sofort, bis das Lesen endet; ein anderer
    /// Katalog behält seine Wartezeit.</summary>
    [Test]
    procedure OnlyFirstRequestWaits;
    /// <summary>Mehrere Anfragen lesen einen Katalog nur einmal.</summary>
    [Test]
    procedure CatalogIsReadOnce;
    /// <summary>Load meldet die Dateien, sobald sie gelesen sind.</summary>
    [Test]
    procedure LoadCallsBackWithTheFiles;
    /// <summary>Ein Fehler steht im Protokoll, der nächste Katalog wird trotzdem gelesen.</summary>
    [Test]
    procedure FailureIsLoggedAndNextCatalogStillRuns;
    /// <summary>Freigeben bricht ein laufendes Lesen ab.</summary>
    [Test]
    procedure FreeingCancelsTheRead;
    /// <summary>Ohne Katalog gibt es keine Dateien.</summary>
    [Test]
    procedure WithoutCatalogNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics;

type
  /// <summary>Katalog mit einer Unit, dessen Lesen auf ein Ereignis wartet und die Aufrufe zählt.</summary>
  TFakeCatalog = class(TInterfacedObject, IUnitFileCatalog)
  private
    FRelease: TEvent;
    /// <summary>Gesetzt, sobald ein Lesen läuft.</summary>
    FReading: TEvent;
    FReady: Boolean;
    FFails: Boolean;
  public
    Reads: Integer;
    Cancelled: Boolean;
    /// <summary>ARelease gibt das Lesen frei; AFails wirft stattdessen.</summary>
    constructor Create(ARelease: TEvent; AFails: Boolean);
    destructor Destroy; override;
    /// <summary>Wartet, bis ein Lesen läuft; False, wenn in fünf Sekunden keins beginnt.</summary>
    function WaitForRead: Boolean;
    /// <inheritdoc/>
    function TryUnitFiles(out AFiles: TArray<TUnitFileEntry>): Boolean;
    /// <inheritdoc/>
    procedure ReadUnitFiles(const ACancelled: TUnitFilesCancelled);
  end;

{ TFakeCatalog }

constructor TFakeCatalog.Create(ARelease: TEvent; AFails: Boolean);
begin
  inherited Create;
  FRelease := ARelease;
  FFails := AFails;
  FReading := TEvent.Create(nil, True, False, '');
end;

destructor TFakeCatalog.Destroy;
begin
  FReading.Free;
  inherited Destroy;
end;

function TFakeCatalog.WaitForRead: Boolean;
begin
  Result := FReading.WaitFor(5000) = wrSignaled;
end;

function TFakeCatalog.TryUnitFiles(out AFiles: TArray<TUnitFileEntry>): Boolean;
begin
  AFiles := nil;
  Result := FReady;
  if Result then
  begin
    SetLength(AFiles, 1);
    AFiles[0].UnitName := 'Lib.Quelle';
  end;
end;

procedure TFakeCatalog.ReadUnitFiles(const ACancelled: TUnitFilesCancelled);
begin
  Inc(Reads);
  FReading.SetEvent;
  if FFails then
  begin
    raise EInOutError.Create('Laufwerk fehlt');
  end;
  while (FRelease.WaitFor(5) <> wrSignaled) and not Cancelled do
  begin
    Cancelled := ACancelled();
  end;
  FReady := not Cancelled;
end;

{ TUnitFileLoaderTests }

procedure TUnitFileLoaderTests.Setup;
begin
  FLog := '';
  FRelease := TEvent.Create(nil, True, False, '');
  FLoader := TUnitFileLoader.Create(
    procedure(const AMessage: string)
    begin
      FLog := FLog + AMessage + '|';
    end);
end;

procedure TUnitFileLoaderTests.TearDown;
begin
  FLoader.Free;
  FRelease.Free;
  FLog := '';
end;

procedure TUnitFileLoaderTests.SlowCatalogAnswersEmptyThenReady;
var
  mCatalog: IUnitFileCatalog;
  mFiles: TArray<TUnitFileEntry>;
begin
  mCatalog := TFakeCatalog.Create(FRelease, False);
  Assert.AreEqual(0, Integer(Length(FLoader.Files(mCatalog, 20))), 'Laufwerk antwortet noch nicht');
  FRelease.SetEvent;
  FLoader.WaitIdle;
  mFiles := FLoader.Files(mCatalog, 0);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('Lib.Quelle', mFiles[0].UnitName);
  Assert.Contains(FLog, 'index stage=unitFiles units=1 ms=');
end;

procedure TUnitFileLoaderTests.FastCatalogAnswersWithinTheWait;
var
  mCatalog: IUnitFileCatalog;
begin
  mCatalog := TFakeCatalog.Create(FRelease, False);
  FRelease.SetEvent;
  Assert.AreEqual(1, Integer(Length(FLoader.Files(mCatalog, 5000))));
end;

procedure TUnitFileLoaderTests.OnlyFirstRequestWaits;
var
  mCatalog, mOther: IUnitFileCatalog;
  mWatch: TStopwatch;
begin
  mCatalog := TFakeCatalog.Create(FRelease, False);
  mOther := TFakeCatalog.Create(FRelease, False);
  // Eine Anfrage ohne Wartezeit verbraucht die erste nicht.
  FLoader.Files(mCatalog, 0);
  mWatch := TStopwatch.StartNew;
  FLoader.Files(mCatalog, 60);
  Assert.IsTrue(mWatch.ElapsedMilliseconds >= 40, 'erste Anfrage wartet');
  mWatch := TStopwatch.StartNew;
  FLoader.Files(mOther, 60);
  Assert.IsTrue(mWatch.ElapsedMilliseconds >= 40, 'anderer Katalog wartet');
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(0, Integer(Length(FLoader.Files(mCatalog, 3000))));
  Assert.AreEqual(0, Integer(Length(FLoader.Files(mOther, 3000))));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, 'weitere Anfragen warten nicht');
  FRelease.SetEvent;
  FLoader.WaitIdle;
  Assert.AreEqual(1, Integer(Length(FLoader.Files(mCatalog, 0))), 'nach dem Lesen');
end;

procedure TUnitFileLoaderTests.CatalogIsReadOnce;
var
  mFake: TFakeCatalog;
  mCatalog: IUnitFileCatalog;
begin
  mFake := TFakeCatalog.Create(FRelease, False);
  mCatalog := mFake;
  FLoader.Files(mCatalog, 0);
  FLoader.Files(mCatalog, 0);
  FRelease.SetEvent;
  FLoader.WaitIdle;
  FLoader.Files(mCatalog, 0);
  FLoader.WaitIdle;
  Assert.AreEqual(1, mFake.Reads);
end;

procedure TUnitFileLoaderTests.LoadCallsBackWithTheFiles;
var
  mCatalog: IUnitFileCatalog;
  mCount: Integer;
begin
  mCount := 0;
  mCatalog := TFakeCatalog.Create(FRelease, False);
  FRelease.SetEvent;
  FLoader.Load(mCatalog,
    procedure(const AFiles: TArray<TUnitFileEntry>)
    begin
      Inc(mCount, Length(AFiles));
    end);
  FLoader.WaitIdle;
  Assert.AreEqual(1, mCount);
  // Auch bei fertigem Katalog kommt die Meldung.
  FLoader.Load(mCatalog,
    procedure(const AFiles: TArray<TUnitFileEntry>)
    begin
      Inc(mCount, Length(AFiles));
    end);
  FLoader.WaitIdle;
  Assert.AreEqual(2, mCount);
end;

procedure TUnitFileLoaderTests.FailureIsLoggedAndNextCatalogStillRuns;
var
  mBroken, mCatalog: IUnitFileCatalog;
begin
  FRelease.SetEvent;
  mBroken := TFakeCatalog.Create(FRelease, True);
  mCatalog := TFakeCatalog.Create(FRelease, False);
  Assert.AreEqual(0, Integer(Length(FLoader.Files(mBroken, 5000))));
  Assert.Contains(FLog, 'index stage=unitFiles failed: Laufwerk fehlt');
  Assert.AreEqual(1, Integer(Length(FLoader.Files(mCatalog, 5000))));
end;

procedure TUnitFileLoaderTests.FreeingCancelsTheRead;
var
  mFake: TFakeCatalog;
  mCatalog: IUnitFileCatalog;
begin
  mFake := TFakeCatalog.Create(FRelease, False);
  mCatalog := mFake;
  FLoader.Files(mCatalog, 0);
  // Erst freigeben, wenn das Lesen läuft: Ein Auftrag in der Schlange fiele ohne Lesen weg.
  Assert.IsTrue(mFake.WaitForRead, 'Lesen läuft');
  FreeAndNil(FLoader);
  Assert.IsTrue(mFake.Cancelled);
end;

procedure TUnitFileLoaderTests.WithoutCatalogNothing;
begin
  Assert.AreEqual(0, Integer(Length(FLoader.Files(nil, 5000))));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitFileLoaderTests);

end.
