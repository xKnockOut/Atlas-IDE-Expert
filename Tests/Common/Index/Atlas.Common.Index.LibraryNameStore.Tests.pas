unit Atlas.Common.Index.LibraryNameStore.Tests;

// Tests für den Aufbau des Namensindex der Bibliothek im Hintergrund (#4020): Die Anfrage wartet nie, der erste
// Aufbau schreibt den Cache, ein zweiter Start liest nur ihn, eine andere Dateiliste baut neu und übernimmt
// Unverändertes, Aufbau erst auf Freigabe. Dazu die Messung mit vielen synthetischen Units (Benchmark).
// Dateisystem und Cache-Datei liegen im Speicher.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.LibraryNameStore;

type
  [TestFixture]
  TLibraryNameStoreTests = class
  private
    // Dateiname -> Text; auch die Cache-Datei.
    FFiles: TDictionary<string, string>;
    FSourceReads: Integer;
    FLog: string;
    /// <summary>Speicher über FFiles; Lesen einer .pas zählt FSourceReads.</summary>
    function SetupOf: TLibraryNameStoreSetup;
    /// <summary>Legt ACount Units L0001.pas … mit je ANames Routinen und Rümpfen an; liefert ihre Dateien.</summary>
    function AddUnits(ACount, ANames: Integer): TArray<TLibraryNameFile>;
    /// <summary>Namensindex nach fertigem Aufbau.</summary>
    function Built(AStore: TLibraryNameStore; const AFiles: TArray<TLibraryNameFile>): TLibraryNames;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstRequestStartsBuildWithoutWaiting;
    [Test]
    procedure NoBuildUntilAllowed;
    [Test]
    procedure SecondStartReadsOnlyTheCache;
    [Test]
    procedure OtherFilesRebuildAndKeepUnchanged;
    [Test]
    [Category('Benchmark')]
    procedure ThousandsOfUnitsStayFastAndSmall;
  end;

implementation

uses
  System.Diagnostics,
  Atlas.Common.Index.LibraryNameCache;

const
  cCacheFile = 'C:\Cache\namen.atlasnames';

{ TLibraryNameStoreTests }

procedure TLibraryNameStoreTests.Setup;
begin
  FFiles := TDictionary<string, string>.Create;
  FSourceReads := 0;
  FLog := '';
end;

procedure TLibraryNameStoreTests.TearDown;
begin
  FFiles.Free;
end;

function TLibraryNameStoreTests.SetupOf: TLibraryNameStoreSetup;
begin
  Result.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      TMonitor.Enter(FFiles);
      try
        Result := FFiles.TryGetValue(AFileName, AText);
        if Result and AFileName.EndsWith('.pas') then
        begin
          Inc(FSourceReads);
        end;
      finally
        TMonitor.Exit(FFiles);
      end;
    end;
  Result.Io.FileStat :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    var
      mText: string;
    begin
      TMonitor.Enter(FFiles);
      try
        Result := FFiles.TryGetValue(AFileName, mText);
      finally
        TMonitor.Exit(FFiles);
      end;
      AStamp := EncodeDate(2026, 12, 1);
      ASize := Length(mText);
    end;
  Result.WriteText :=
    function(const AFileName, AText: string): Boolean
    begin
      TMonitor.Enter(FFiles);
      try
        FFiles.AddOrSetValue(AFileName, AText);
      finally
        TMonitor.Exit(FFiles);
      end;
      Result := True;
    end;
  Result.Log :=
    procedure(const AMessage: string)
    begin
      FLog := AMessage;
    end;
end;

function TLibraryNameStoreTests.AddUnits(ACount, ANames: Integer): TArray<TLibraryNameFile>;
var
  mUnit, mName: Integer;
  mText: TStringBuilder;
begin
  SetLength(Result, ACount);
  mText := TStringBuilder.Create;
  try
    for mUnit := 0 to ACount - 1 do
    begin
      Result[mUnit].UnitName := Format('L%.4d', [mUnit]);
      Result[mUnit].FileName := 'C:\Lib\' + Result[mUnit].UnitName + '.pas';
      mText.Clear;
      mText.Append('unit ' + Result[mUnit].UnitName + ';'#13#10'interface'#13#10'type'#13#10);
      mText.Append('  TKlasse' + IntToStr(mUnit) + ' = class'#13#10'    procedure Tu;'#13#10'  end;'#13#10);
      for mName := 1 to ANames do
      begin
        mText.Append(Format('function Rechne%d_%d(A, B: Integer): Integer;'#13#10, [mUnit, mName]));
      end;
      mText.Append('implementation'#13#10);
      for mName := 1 to ANames do
      begin
        mText.Append(Format('function Rechne%d_%d(A, B: Integer): Integer;'#13#10'begin'#13#10 +
          '  Result := A + B;'#13#10'end;'#13#10, [mUnit, mName]));
      end;
      mText.Append('end.'#13#10);
      FFiles.AddOrSetValue(Result[mUnit].FileName, mText.ToString);
    end;
  finally
    mText.Free;
  end;
end;

function TLibraryNameStoreTests.Built(AStore: TLibraryNameStore;
  const AFiles: TArray<TLibraryNameFile>): TLibraryNames;
begin
  AStore.Current(AFiles, cCacheFile, True);
  AStore.WaitIdle;
  Result := AStore.Current(AFiles, cCacheFile, True);
end;

procedure TLibraryNameStoreTests.FirstRequestStartsBuildWithoutWaiting;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
  mNames: TLibraryNames;
begin
  mFiles := AddUnits(3, 2);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    mNames := Built(mStore, mFiles);
    Assert.AreEqual(3, Integer(Length(mNames.Units)));
    // Je Unit die Klasse und zwei Routinen; der Rumpf der Klasse bleibt draußen.
    Assert.AreEqual(9, Integer(Length(mNames.Entries)));
    Assert.AreEqual(1, mStore.Builds);
    Assert.IsTrue(FFiles.ContainsKey(cCacheFile));
    Assert.IsTrue(Pos('stage=libraryNames units=3 names=9', FLog) > 0, FLog);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.NoBuildUntilAllowed;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(2, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Assert.AreEqual(0, Integer(Length(mStore.Current(mFiles, cCacheFile, False).Entries)));
    mStore.WaitIdle;
    Assert.AreEqual(0, mStore.Builds);
    Assert.AreEqual(0, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.SecondStartReadsOnlyTheCache;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(4, 3);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, mFiles);
  finally
    mStore.Free;
  end;
  FSourceReads := 0;
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Assert.AreEqual(16, Integer(Length(Built(mStore, mFiles).Entries)));
    Assert.AreEqual(0, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.OtherFilesRebuildAndKeepUnchanged;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(5, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, Copy(mFiles, 0, 3));
    FSourceReads := 0;
    Assert.AreEqual(10, Integer(Length(Built(mStore, mFiles).Entries)));
    Assert.AreEqual(2, FSourceReads);
    Assert.AreEqual(2, mStore.Builds);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.ThousandsOfUnitsStayFastAndSmall;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
  mWatch: TStopwatch;
  mFirstMs, mCachedMs: Int64;
begin
  // 4000 Units mit je 50 Routinen (200.000 Namen, etwa so viele wie RTL, VCL, FMX und Data zusammen): erster
  // Aufbau unter 30 s, zweiter Start aus dem Cache unter 5 s.
  mFiles := AddUnits(4000, 50);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    mWatch := TStopwatch.StartNew;
    Assert.AreEqual(204000, Integer(Length(Built(mStore, mFiles).Entries)));
    mFirstMs := mWatch.ElapsedMilliseconds;
  finally
    mStore.Free;
  end;
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    mWatch := TStopwatch.StartNew;
    Assert.AreEqual(204000, Integer(Length(Built(mStore, mFiles).Entries)));
    mCachedMs := mWatch.ElapsedMilliseconds;
  finally
    mStore.Free;
  end;
  Assert.IsTrue(mFirstMs < 30000, Format('erster Aufbau %d ms', [mFirstMs]));
  Assert.IsTrue(mCachedMs < 5000, Format('aus dem Cache %d ms', [mCachedMs]));
end;

end.
