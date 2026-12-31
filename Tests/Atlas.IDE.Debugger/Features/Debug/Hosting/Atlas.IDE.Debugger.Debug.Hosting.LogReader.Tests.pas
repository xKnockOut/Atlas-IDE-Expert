unit Atlas.IDE.Debugger.Debug.Hosting.LogReader.Tests;

// Thread zum Mitlesen von Logdateien (#4002): Rest nach dem Ende, Reihenfolge, Obergrenze, Abbruch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasIdeLogReaderTests = class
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
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Hosting.LogReader;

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
  public
    /// <summary>Gruppen AParts mit durch „|“ getrennten Zeilen, dazu die angefangene Zeile ARest.</summary>
    constructor Create(const AParts: TArray<string>; const ARest: string);
    procedure Start;
    function Poll(out ALines: TArray<string>): Boolean;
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
  Result := 'C:\Logs\app.log';
end;

/// <summary>Liest ATail bis zum Ende und liefert den Thread, der dann beendet ist.</summary>
function FinishedReader(const ATail: IAtlasLogTail): TAtlasIdeLogReader;
begin
  Result := TAtlasIdeLogReader.Create(ATail);
  Result.Finish;
  Result.WaitFor;
end;

/// <summary>Thread, dessen Dateizugriff gerade auf AGate wartet.</summary>
function HangingReader(AGate: TEvent): TAtlasIdeLogReader;
var
  mHanging: THangingTail;
  mTail: IAtlasLogTail;
begin
  mHanging := THangingTail.Create(AGate);
  mTail := mHanging;
  Result := TAtlasIdeLogReader.Create(mTail);
  Assert.IsTrue(mHanging.Entered.WaitFor(5000) = wrSignaled, 'Lesen begonnen');
end;

/// <summary>Eine Logdatei mit den Gruppen AParts und der angefangenen Zeile ARest.</summary>
function Tail(const AParts: TArray<string>; const ARest: string = ''): IAtlasLogTail;
begin
  Result := TFakeTail.Create(AParts, ARest);
end;

{ TAtlasIdeLogReaderTests }

procedure TAtlasIdeLogReaderTests.FinishReadsTheRest;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a|b', 'c'), 'd'));
  try
    Assert.IsTrue(mReader.Finished);
    Assert.AreEqual('a|b|c|d', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.StartsBeforeReading;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a')));
  try
    Assert.AreEqual('a', string.Join('|', mReader.TakeLines), 'nicht „nicht gestartet“');
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.TakeLinesEmptiesTheList;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a')));
  try
    mReader.TakeLines;
    Assert.AreEqual('', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.BlankLinesAreLeftOut;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := FinishedReader(Tail(TArray<string>.Create('a||  |b')));
  try
    Assert.AreEqual('a|b', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.KeepsTheNewestLines;
var
  mReader: TAtlasIdeLogReader;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, TAtlasIdeLogReader.cMaxWaiting + 2);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := IntToStr(mIndex);
  end;
  mReader := FinishedReader(Tail(TArray<string>.Create(string.Join('|', mLines))));
  try
    mLines := mReader.TakeLines;
    Assert.AreEqual(TAtlasIdeLogReader.cMaxWaiting, Integer(Length(mLines)));
    Assert.AreEqual('2', mLines[0]);
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.ReadsWithoutFinishAndFreeStopsIt;
var
  mReader: TAtlasIdeLogReader;
  mLines: TArray<string>;
  mTries: Integer;
begin
  mReader := TAtlasIdeLogReader.Create(Tail(TArray<string>.Create('a')));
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

procedure TAtlasIdeLogReaderTests.ErrorEndsReadingAndKeepsTheLines;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := TAtlasIdeLogReader.Create(Tail(TArray<string>.Create('a|b', cBroken, 'c'), 'd'));
  try
    mReader.WaitFor;
    Assert.IsTrue(mReader.Finished, 'auch ohne Finish');
    Assert.AreEqual('a|b', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.StopAllDoesNotWaitForHangingFiles;
var
  mGate: TEvent;
  mReaders: TArray<TAtlasIdeLogReader>;
  mWatch: TStopwatch;
begin
  mGate := TEvent.Create(nil, True, False, '');
  try
    mReaders := TArray<TAtlasIdeLogReader>.Create(HangingReader(mGate), HangingReader(mGate));
    mWatch := TStopwatch.StartNew;
    TAtlasIdeLogReader.StopAll(mReaders, cModule);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, 'eine Zeitgrenze für alle Leser');
    Assert.AreEqual(2, TAtlasOverdueThreads.Pending(cModule), 'beide hängen noch');
  finally
    mGate.SetEvent;
    Assert.IsTrue(TAtlasOverdueThreads.Settle(cModule, 5000), 'nach dem Zugriff beendet und freigegeben');
    mReaders := nil;
    mGate.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.StopAllFreesIdleReaders;
var
  mReaders: TArray<TAtlasIdeLogReader>;
begin
  mReaders := TArray<TAtlasIdeLogReader>.Create(TAtlasIdeLogReader.Create(Tail(TArray<string>.Create('a'))),
    TAtlasIdeLogReader.Create(Tail(TArray<string>.Create('b'))));
  TAtlasIdeLogReader.StopAll(mReaders, cModule);
  Assert.AreEqual(0, TAtlasOverdueThreads.Pending(cModule), 'keiner bleibt übrig');
end;

end.
