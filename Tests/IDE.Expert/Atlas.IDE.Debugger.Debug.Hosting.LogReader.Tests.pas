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
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Hosting.LogReader;

type
  /// <summary>Logdatei, deren Zeilen feststehen: je Aufruf von Poll eine Gruppe.</summary>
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

/// <summary>Liest ATails bis zum Ende und liefert den Thread, der dann beendet ist.</summary>
function FinishedReader(const ATails: TArray<IAtlasLogTail>): TAtlasIdeLogReader;
begin
  Result := TAtlasIdeLogReader.Create(ATails);
  Result.Finish;
  Result.WaitFor;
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
  mReader := FinishedReader(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create('a|b', 'c'), 'd')));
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
  mReader := FinishedReader(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create('a')),
    Tail(TArray<string>.Create('b'))));
  try
    Assert.AreEqual('a|b', string.Join('|', mReader.TakeLines));
  finally
    mReader.Free;
  end;
end;

procedure TAtlasIdeLogReaderTests.TakeLinesEmptiesTheList;
var
  mReader: TAtlasIdeLogReader;
begin
  mReader := FinishedReader(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create('a'))));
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
  mReader := FinishedReader(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create('a||  |b'))));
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
  mReader := FinishedReader(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create(string.Join('|', mLines)))));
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
  mReader := TAtlasIdeLogReader.Create(TArray<IAtlasLogTail>.Create(Tail(TArray<string>.Create('a'))));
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

end.
