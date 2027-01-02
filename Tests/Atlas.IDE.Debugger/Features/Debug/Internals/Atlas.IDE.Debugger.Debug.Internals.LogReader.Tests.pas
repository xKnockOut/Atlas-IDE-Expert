unit Atlas.IDE.Debugger.Debug.Internals.LogReader.Tests;

// Thread zum Mitlesen von Logdateien (#4002): Rest nach dem Ende, Reihenfolge, Obergrenze, Abbruch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLogReaderTests = class
  public
    [Test]
    procedure FinishReadsTheRest;
    [Test]
    procedure StartsBeforeReading;
    [Test]
    procedure TakeLinesEmptiesTheList;
    [Test]
    procedure BlankLinesAreLeftOut;
    [Test]
    procedure KeepsTheNewestLines;
    [Test]
    procedure ReadsWithoutFinishAndFreeStopsIt;
    /// <summary>Ein Fehler beim Lesen beendet den Thread; was bis dahin kam, bleibt abholbar.</summary>
    [Test]
    procedure ErrorEndsReadingAndKeepsTheLines;
    /// <summary>Hängt der Dateizugriff (Netzlaufwerk ohne Verbindung), kehrt der Abbau trotzdem zurück; die Threads
    /// werden frei, sobald sie enden.</summary>
    [Test]
    procedure StopAllDoesNotWaitForHangingFiles;
    /// <summary>Wartende Leser enden sofort und sind danach freigegeben.</summary>
    [Test]
    procedure StopAllFreesIdleReaders;
    /// <summary>Die Liste liefert die Zeilen in der Reihenfolge der Dateien und vergisst, was zu Ende gelesen ist.
    /// </summary>
    [Test]
    procedure ReadersCollectAndForgetFinishedFiles;
    /// <summary>StopAll leert die Liste, auch wenn ein Dateizugriff noch hängt.</summary>
    [Test]
    procedure ReadersStopAllLeavesNothing;
    /// <summary>Liste im Dialog geändert: Die unveränderte Datei liest derselbe Thread weiter, die entfernte liest nur
    /// noch ihren Rest (#4308).</summary>
    [Test]
    procedure KeepOnlyLeavesUnchangedReadersRunning;
    /// <summary>Nach dem Ende des Programms liest der Thread auch eine Datei, die unverändert aussieht.</summary>
    [Test]
    procedure LastReadHappensAnyway;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Internals.LogReader;

const
  /// <summary>Gruppe, bei der TFakeTail nicht lesen kann.</summary>
  cBroken = '!';
  /// <summary>Erfundenes Package der hängenden Threads: Der Test entlädt nichts und hält nichts fest.</summary>
  cModule = $5A5B0000;

type
  /// <summary>Logdatei, deren Zeilen feststehen: je Aufruf von Poll eine Gruppe; bei der Gruppe cBroken scheitert das
  /// Lesen.</summary>
  TFakeTail = class(TInterfacedObject, IAtlasLogTail)
  private
    FParts: TArray<string>;
    FRest: string;
    FNext: Integer;
    FStarted: Boolean;
    FFileName: string;
    /// <summary>Anzahl der Aufrufe von ReadAnyway, die dem Test gehört; nil ohne.</summary>
    FAnyway: PInteger;
  public
    /// <summary>Gruppen AParts mit durch „|“ getrennten Zeilen, dazu die angefangene Zeile ARest.</summary>
    constructor Create(const AParts: TArray<string>; const ARest: string);
    procedure Start;
    function Poll(out ALines: TArray<string>): Boolean;
    procedure ReadAnyway;
    function Flush: TArray<string>;
    function FileName: string;
  end;

  /// <summary>Logdatei, deren Zugriff hängt, bis das Tor aufgeht.</summary>
  THangingTail = class(TInterfacedObject, IAtlasLogTail)
  private
    FGate: TEvent;
    FEntered: TEvent;
  public
    /// <summary>Poll meldet Entered und wartet auf AGate, das dem Test gehört.</summary>
    constructor Create(AGate: TEvent);
    destructor Destroy; override;
    procedure Start;
    function Poll(out ALines: TArray<string>): Boolean;
    procedure ReadAnyway;
    function Flush: TArray<string>;
    function FileName: string;
    /// <summary>Gesetzt, sobald das Lesen begonnen hat.</summary>
    property Entered: TEvent read FEntered;
  end;

constructor THangingTail.Create(AGate: TEvent);
begin
  inherited Create;
  FGate := AGate;
  FEntered := TEvent.Create(nil, True, False, '');
end;

destructor THangingTail.Destroy;
begin
  FreeAndNil(FEntered);
  inherited Destroy;
end;

procedure THangingTail.Start;
begin
  // Erst das Lesen hängt.
end;

function THangingTail.Poll(out ALines: TArray<string>): Boolean;
begin
  ALines := nil;
  Result := False;
  FEntered.SetEvent;
  FGate.WaitFor(10000);
end;

procedure THangingTail.ReadAnyway;
begin
  // Poll liest hier immer.
end;

function THangingTail.Flush: TArray<string>;
begin
  Result := nil;
end;

function THangingTail.FileName: string;
begin
  Result := '\\server\log\app.log';
end;

constructor TFakeTail.Create(const AParts: TArray<string>; const ARest: string);
begin
  inherited Create;
  FParts := AParts;
  FRest := ARest;
  FFileName := 'C:\Logs\app.log';
end;

procedure TFakeTail.Start;
begin
  FStarted := True;
end;

function TFakeTail.Poll(out ALines: TArray<string>): Boolean;
begin
  ALines := nil;
  if not FStarted then
  begin
    ALines := TArray<string>.Create('nicht gestartet');
  end;
  if (FNext < Length(FParts)) and (FParts[FNext] = cBroken) then
  begin
    raise EReadError.Create('gestört');
  end;
  if FNext < Length(FParts) then
  begin
    ALines := ALines + FParts[FNext].Split(['|']);
    Inc(FNext);
  end;
  Result := FNext < Length(FParts);
end;

procedure TFakeTail.ReadAnyway;
begin
  if FAnyway <> nil then
  begin
    Inc(FAnyway^);
  end;
end;

function TFakeTail.Flush: TArray<string>;
begin
  Result := nil;
  if FRest <> '' then
  begin
    Result := TArray<string>.Create(FRest);
  end;
end;

function TFakeTail.FileName: string;
begin
  Result := FFileName;
end;

/// <summary>Liest ATail bis zum Ende und liefert den Thread, der dann beendet ist.</summary>
function FinishedReader(const ATail: IAtlasLogTail): TAtlasLogReader;
begin
  Result := TAtlasLogReader.Create(ATail);
  Result.Finish;
  Result.WaitFor;
end;

/// <summary>Thread, dessen Dateizugriff gerade auf AGate wartet.</summary>
function HangingReader(AGate: TEvent): TAtlasLogReader;
var
  mHanging: THangingTail;
  mTail: IAtlasLogTail;
begin
  mHanging := THangingTail.Create(AGate);
  mTail := mHanging;
  Result := TAtlasLogReader.Create(mTail);
  Assert.IsTrue(mHanging.Entered.WaitFor(5000) = wrSignaled, 'Lesen begonnen');
end;

/// <summary>Eine Logdatei mit den Gruppen AParts und der angefangenen Zeile ARest.</summary>
function Tail(const AParts: TArray<string>; const ARest: string = ''): IAtlasLogTail;
begin
  Result := TFakeTail.Create(AParts, ARest);
end;

{ TAtlasLogReaderTests }

procedure TAtlasLogReaderTests.FinishReadsTheRest;
var
  mReader: TAtlasLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a|b', 'c'), 'd'));
  try
    Assert.IsTrue(mReader.Finished);
    Assert.AreEqual('a|b|c|d', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.StartsBeforeReading;
var
  mReader: TAtlasLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a')));
  try
    Assert.AreEqual('a', string.Join('|', mReader.TakeLines), 'nicht „nicht gestartet“');
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.TakeLinesEmptiesTheList;
var
  mReader: TAtlasLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a')));
  try
    mReader.TakeLines;
    Assert.AreEqual('', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.BlankLinesAreLeftOut;
var
  mReader: TAtlasLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a||  |b')));
  try
    Assert.AreEqual('a|b', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.KeepsTheNewestLines;
var
  mReader: TAtlasLogReader;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, TAtlasLogReader.cMaxWaiting + 2);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := IntToStr(mIndex);
  end;
  mReader := FinishedReader(Tail(TArray<string>.Create(string.Join('|', mLines))));
  try
    mLines := mReader.TakeLines;
    Assert.AreEqual(TAtlasLogReader.cMaxWaiting, Integer(Length(mLines)));
    Assert.AreEqual('2', mLines[0]);
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.ReadsWithoutFinishAndFreeStopsIt;
var
  mReader: TAtlasLogReader;
  mLines: TArray<string>;
  mTries: Integer;
begin
  mReader := TAtlasLogReader.Create(Tail(TArray<string>.Create('a')));
  try
    mLines := nil;
    mTries := 0;
    while (mLines = nil) and (mTries < 1000) do
    begin
      Sleep(5);
      mLines := mReader.TakeLines;
      Inc(mTries);
    end;
    Assert.AreEqual('a', string.Join('|', mLines));
    Assert.IsFalse(mReader.Finished, 'läuft bis zum Ende des Programms');
  finally
    // Ohne Finish: bricht das Warten ab.
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.ErrorEndsReadingAndKeepsTheLines;
var
  mReader: TAtlasLogReader;
begin
  mReader := TAtlasLogReader.Create(Tail(TArray<string>.Create('a|b', cBroken, 'c'), 'd'));
  try
    mReader.WaitFor;
    Assert.IsTrue(mReader.Finished, 'auch ohne Finish');
    Assert.AreEqual('a|b', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasLogReaderTests.StopAllDoesNotWaitForHangingFiles;
var
  mGate: TEvent;
  mReaders: TArray<TAtlasLogReader>;
  mWatch: TStopwatch;
begin
  mGate := TEvent.Create(nil, True, False, '');
  try
    mReaders := TArray<TAtlasLogReader>.Create(HangingReader(mGate), HangingReader(mGate));
    mWatch := TStopwatch.StartNew;
    TAtlasLogReader.StopAll(mReaders, cModule);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, 'eine Zeitgrenze für alle Leser');
    Assert.AreEqual(2, TAtlasOverdueThreads.Pending(cModule), 'beide hängen noch');
  finally
    mGate.SetEvent;
    Assert.IsTrue(TAtlasOverdueThreads.Settle(cModule, 5000), 'nach dem Zugriff beendet und freigegeben');
    mReaders := nil;
    mGate.Free;
  end;
end;

procedure TAtlasLogReaderTests.StopAllFreesIdleReaders;
var
  mReaders: TArray<TAtlasLogReader>;
begin
  mReaders := TArray<TAtlasLogReader>.Create(TAtlasLogReader.Create(Tail(TArray<string>.Create('a'))),
    TAtlasLogReader.Create(Tail(TArray<string>.Create('b'))));
  TAtlasLogReader.StopAll(mReaders, cModule);
  Assert.AreEqual(0, TAtlasOverdueThreads.Pending(cModule), 'keiner bleibt übrig');
end;

procedure TAtlasLogReaderTests.ReadersCollectAndForgetFinishedFiles;
var
  mReaders: IAtlasLogReaders;
  mLines: TArray<string>;
  mTries: Integer;
begin
  mReaders := TAtlasLogReaders.Create;
  Assert.IsFalse(mReaders.Busy);
  mReaders.Add(Tail(TArray<string>.Create('a|b')));
  mReaders.Add(Tail(TArray<string>.Create('c'), 'd'));
  Assert.IsTrue(mReaders.Busy);
  mReaders.Finish;
  mLines := nil;
  mTries := 0;
  while mReaders.Busy and (mTries < 1000) do
  begin
    Sleep(5);
    mLines := mLines + mReaders.TakeLines;
    Inc(mTries);
  end;
  Assert.IsFalse(mReaders.Busy, 'zu Ende gelesen');
  TArray.Sort<string>(mLines);
  Assert.AreEqual('a|b|c|d', string.Join('|', mLines));
end;

procedure TAtlasLogReaderTests.ReadersStopAllLeavesNothing;
var
  mGate: TEvent;
  mHanging: THangingTail;
  mTail: IAtlasLogTail;
  mReaders: IAtlasLogReaders;
begin
  mGate := TEvent.Create(nil, True, False, '');
  try
    mHanging := THangingTail.Create(mGate);
    mTail := mHanging;
    mReaders := TAtlasLogReaders.Create;
    mReaders.Add(mTail);
    Assert.IsTrue(mHanging.Entered.WaitFor(5000) = wrSignaled, 'Lesen begonnen');
    mReaders.StopAll(cModule);
    Assert.IsFalse(mReaders.Busy);
    Assert.AreEqual(1, TAtlasOverdueThreads.Pending(cModule), 'hängt noch');
  finally
    mGate.SetEvent;
    Assert.IsTrue(TAtlasOverdueThreads.Settle(cModule, 5000), 'nach dem Zugriff beendet und freigegeben');
    mReaders := nil;
    mGate.Free;
  end;
end;

/// <summary>Logdatei AFileName mit der Zeile ALine.</summary>
function NamedTail(const AFileName, ALine: string): IAtlasLogTail;
var
  mTail: TFakeTail;
begin
  mTail := TFakeTail.Create(TArray<string>.Create(ALine), '');
  Result := mTail;
  mTail.FFileName := AFileName;
end;

procedure TAtlasLogReaderTests.KeepOnlyLeavesUnchangedReadersRunning;
var
  mReaders: IAtlasLogReaders;
  mLines: TArray<string>;
  mTries: Integer;
begin
  mReaders := TAtlasLogReaders.Create;
  mReaders.Add(NamedTail('C:\Logs\a.log', 'a'));
  mReaders.Add(NamedTail('C:\Logs\b.log', 'b'));
  Assert.IsTrue(mReaders.Follows('c:\logs\A.log'));
  mReaders.KeepOnly(TArray<string>.Create('C:\Logs\A.log', 'C:\Logs\neu.log'));
  Assert.IsTrue(mReaders.Follows('C:\Logs\a.log'), 'läuft weiter');
  Assert.IsFalse(mReaders.Follows('C:\Logs\b.log'), 'entfernt: wieder eingetragen beginnt sie neu');
  Assert.IsFalse(mReaders.Follows('C:\Logs\neu.log'), 'noch nicht begonnen');
  mLines := nil;
  mTries := 0;
  while (Length(mLines) < 2) and (mTries < 1000) do
  begin
    Sleep(5);
    mLines := mLines + mReaders.TakeLines;
    Inc(mTries);
  end;
  TArray.Sort<string>(mLines);
  Assert.AreEqual('a|b', string.Join('|', mLines), 'auch der Rest der entfernten, jede Zeile einmal');
  mReaders.Finish;
  Assert.IsFalse(mReaders.Follows('C:\Logs\a.log'), 'liest nur noch den Rest');
end;

procedure TAtlasLogReaderTests.LastReadHappensAnyway;
var
  mTail: TFakeTail;
  mRead: IAtlasLogTail;
  mCount: Integer;
begin
  mCount := 0;
  mTail := TFakeTail.Create(TArray<string>.Create('a'), '');
  mRead := mTail;
  mTail.FAnyway := @mCount;
  FinishedReader(mRead).Free;
  Assert.AreEqual(1, mCount);
end;

end.
