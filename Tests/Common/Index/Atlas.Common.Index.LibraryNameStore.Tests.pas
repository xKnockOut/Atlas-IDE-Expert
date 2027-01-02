/// <summary>Tests für den Aufbau des Namensindex der Bibliothek im Hintergrund (#4020): Die Anfrage wartet nie, der
/// erste Aufbau schreibt den Cache, ein zweiter Start liest nur ihn, eine andere Dateiliste baut neu und übernimmt
/// Unverändertes, Aufbau erst auf Freigabe, eine nicht lesbare Quelle wird nur einmal versucht. Dazu die Messung mit vielen synthetischen Units (Benchmark). Dateisystem
/// und Cache-Datei liegen im Speicher.</summary>
unit Atlas.Common.Index.LibraryNameStore.Tests;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.LibraryNameStore;

type
  /// <summary>Aufbau im Hintergrund mit Dateien im Speicher.</summary>
  [TestFixture]
  TLibraryNameStoreTests = class
  private
    // Dateiname -> Text; auch die Cache-Datei.
    FFiles: TDictionary<string, string>;
    /// <summary>Zahl der gelesenen .pas-Dateien.</summary>
    FSourceReads: Integer;
    /// <summary>Zeilen für das Protokoll.</summary>
    FLog: string;
    /// <summary>Speicher über FFiles; Lesen einer .pas zählt FSourceReads.</summary>
    function SetupOf: TLibraryNameStoreSetup;
    /// <summary>Wie SetupOf, aber das Lesen einer .pas meldet sich über AReading und wartet auf AGate.</summary>
    function HeldSetup(AReading, AGate: TEvent): TLibraryNameStoreSetup;
    /// <summary>Legt ACount Units L0001.pas … mit je ANames Routinen und Rümpfen an; liefert ihre Dateien.</summary>
    function AddUnits(ACount, ANames: Integer): TArray<TLibraryNameFile>;
    /// <summary>Namensindex nach fertigem Aufbau.</summary>
    function Built(AStore: TLibraryNameStore; const AFiles: TArray<TLibraryNameFile>): TLibraryNames; overload;
    /// <summary>Namensindex nach fertigem Aufbau aus ASource.</summary>
    function Built(AStore: TLibraryNameStore; const ASource: TLibraryNameSource): TLibraryNames; overload;
  public
    /// <summary>Leert Dateien, Zähler und Protokoll.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Dateien frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die erste Anfrage kommt leer zurück, während der Aufbau noch liest; die nächste nach seinem Ende hat
    /// alle Namen.</summary>
    [Test]
    procedure FirstRequestStartsBuildWithoutWaiting;
    /// <summary>Ohne Freigabe startet eine Anfrage keinen Aufbau.</summary>
    [Test]
    procedure NoBuildUntilAllowed;
    /// <summary>Nach einer Ausnahme im Aufbau versucht es vor Ablauf von RetryMs keine Anfrage noch einmal, bis Forget
    /// kommt; das Protokoll nennt den Fehler einmal.</summary>
    [Test]
    procedure FailedBuildIsNotRepeatedUntilForget;
    /// <summary>#4338: Nach RetryMs versucht es die nächste Anfrage noch einmal.</summary>
    [Test]
    procedure FailedBuildIsRepeatedAfterDelay;
    /// <summary>#4338: Scheitert eine Unit mit einer Ausnahme, stehen die Namen der übrigen im Namensindex; nach
    /// RetryMs kommt sie dazu.</summary>
    [Test]
    procedure FailedUnitIsReadLater;
    /// <summary>#4338: Refresh liest geänderte Units bei gleicher Dateiliste, Current nicht.</summary>
    [Test]
    procedure RefreshReadsChangedUnits;
    /// <summary>#4338: Zwei Symbolsätze im Wechsel bauen je einmal auf, auch wenn die Anfragen während des Aufbaus
    /// kommen.</summary>
    [Test]
    procedure PlatformsKeepTheirOwnState;
    /// <summary>Nach Forget liest jeder Symbolsatz neu, nicht nur der erste.</summary>
    [Test]
    procedure ForgetAppliesToEveryPlatform;
    /// <summary>Eine andere Dateiliste während eines Aufbaus bricht ihn ab; danach gilt nur der Stand der neuen
    /// Liste.</summary>
    [Test]
    procedure OtherFilesDuringBuildReplaceIt;
    /// <summary>Ein zweiter Start liest keine Unit, nur die Cache-Datei.</summary>
    [Test]
    procedure SecondStartReadsOnlyTheCache;
    /// <summary>Eine andere Dateiliste baut neu auf und liest nur die neuen Units.</summary>
    [Test]
    procedure OtherFilesRebuildAndKeepUnchanged;
    /// <summary>Andere Symbole, andere bedingte Zweige: Nichts aus dem Stand der vorigen Plattform gilt weiter.</summary>
    [Test]
    procedure OtherPlatformReadsAgain;
    /// <summary>Nach dem Vergessen („Index löschen“) bleibt der alte Stand abfragbar, bis alles neu gelesen und
    /// gespeichert ist.</summary>
    [Test]
    procedure ForgetReadsEverythingAgain;
    /// <summary>Bleibt die Cache-Datei beim Löschen liegen, liest der nächste Aufbau sie trotzdem nicht.</summary>
    [Test]
    procedure ForgetIgnoresLeftoverCache;
    /// <summary>Vergessen, während ein Aufbau läuft: Er schreibt keine Cache-Datei mehr.</summary>
    [Test]
    procedure ForgetDuringBuildWritesNoCache;
    /// <summary>Vergessen, während der Aufbau die Cache-Datei schreibt: Sie bleibt nicht gültig liegen.</summary>
    [Test]
    procedure ForgetDuringWriteLeavesNoValidCache;
    /// <summary>Messung: 4000 Units mit 204.000 Namen, erster Aufbau und Start aus dem Cache.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ThousandsOfUnitsStayFastAndSmall;
  end;

implementation

uses
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.LibraryNameCache;

const
  cCacheFile = 'C:\Cache\namen.atlasnames';
  /// <summary>Längstes Warten eines angehaltenen Aufbaus und des Tests auf ihn.</summary>
  cGateMs = 5000;

/// <summary>Quelle ohne Symbole mit der Cache-Datei cCacheFile.</summary>
function SourceOf(const AFiles: TArray<TLibraryNameFile>): TLibraryNameSource;
begin
  Result.Files := AFiles;
  Result.Defines := nil;
  Result.CacheFile := cCacheFile;
end;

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
  FLog := '';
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
  Result.RetryMs := TLibraryNameStore.cRetryMs;
  Result.Log :=
    procedure(const AMessage: string)
    begin
      FLog := AMessage;
    end;
end;

function TLibraryNameStoreTests.HeldSetup(AReading, AGate: TEvent): TLibraryNameStoreSetup;
var
  mReadText: TDocumentReadText;
begin
  Result := SetupOf;
  mReadText := Result.Io.ReadText;
  Result.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      if AFileName.EndsWith('.pas') then
      begin
        AReading.SetEvent;
        // Mit Grenze: Liefe das Lesen im Thread des Tests, hinge er sonst fest.
        AGate.WaitFor(cGateMs);
      end;
      Result := mReadText(AFileName, AText);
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
  Result := Built(AStore, SourceOf(AFiles));
end;

function TLibraryNameStoreTests.Built(AStore: TLibraryNameStore; const ASource: TLibraryNameSource): TLibraryNames;
begin
  AStore.Current(ASource, True);
  AStore.WaitIdle;
  Result := AStore.Current(ASource, True);
end;

procedure TLibraryNameStoreTests.FirstRequestStartsBuildWithoutWaiting;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
  mNames: TLibraryNames;
  mReading, mGate: TEvent;
begin
  mFiles := AddUnits(3, 2);
  mStore := nil;
  mReading := TEvent.Create(nil, True, False, '');
  mGate := TEvent.Create(nil, True, False, '');
  try
    mStore := TLibraryNameStore.Create(HeldSetup(mReading, mGate));
    mNames := mStore.Current(SourceOf(mFiles), True);
    Assert.AreEqual(0, Integer(Length(mNames.Units)), 'erste Antwort');
    Assert.AreEqual(0, mStore.Builds, 'Antwort vor dem Ende des Aufbaus');
    Assert.IsTrue(mReading.WaitFor(cGateMs) = wrSignaled, 'Aufbau läuft');
    mGate.SetEvent;
    mStore.WaitIdle;
    mNames := mStore.Current(SourceOf(mFiles), True);
    Assert.AreEqual(3, Integer(Length(mNames.Units)));
    // Je Unit die Klasse und zwei Routinen; der Rumpf der Klasse bleibt draußen.
    Assert.AreEqual(9, Integer(Length(mNames.Entries)));
    Assert.AreEqual(1, mStore.Builds);
    Assert.IsTrue(FFiles.ContainsKey(cCacheFile));
    Assert.IsTrue(Pos('stage=libraryNames units=3 names=9', FLog) > 0, FLog);
  finally
    mGate.SetEvent;
    mStore.Free;
    mGate.Free;
    mReading.Free;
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
    Assert.AreEqual(0, Integer(Length(mStore.Current(SourceOf(mFiles), False).Entries)));
    mStore.WaitIdle;
    Assert.AreEqual(0, mStore.Builds);
    Assert.AreEqual(0, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.FailedBuildIsNotRepeatedUntilForget;
var
  mStore: TLibraryNameStore;
  mSetup: TLibraryNameStoreSetup;
  mFiles: TArray<TLibraryNameFile>;
  mReadText: TDocumentReadText;
  mBroken: Boolean;
  mFailures: Integer;
begin
  mFiles := AddUnits(2, 1);
  mBroken := True;
  mFailures := 0;
  mSetup := SetupOf;
  mReadText := mSetup.Io.ReadText;
  mSetup.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      if mBroken and (AFileName = cCacheFile) then
      begin
        raise EInOutError.Create('Datenträger fehlt');
      end;
      Result := mReadText(AFileName, AText);
    end;
  mSetup.WriteText :=
    function(const AFileName, AText: string): Boolean
    begin
      if mBroken then
      begin
        raise EInOutError.Create('Datenträger fehlt');
      end;
      Result := True;
    end;
  mSetup.Log :=
    procedure(const AMessage: string)
    begin
      if AMessage.Contains('failed: Datenträger fehlt') then
      begin
        Inc(mFailures);
      end;
    end;
  mStore := TLibraryNameStore.Create(mSetup);
  try
    Built(mStore, mFiles);
    mStore.WaitIdle;
    Assert.AreEqual(1, mFailures, 'zweite Anfrage baut nicht noch einmal');
    mStore.Forget;
    Built(mStore, mFiles);
    mStore.WaitIdle;
    Assert.AreEqual(2, mFailures, 'nach Forget ein neuer Versuch');
    mBroken := False;
    mStore.Forget;
    Assert.AreEqual(4, Integer(Length(Built(mStore, mFiles).Entries)));
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.FailedBuildIsRepeatedAfterDelay;
var
  mStore: TLibraryNameStore;
  mSetup: TLibraryNameStoreSetup;
  mFiles: TArray<TLibraryNameFile>;
  mReadText: TDocumentReadText;
  mBroken: Boolean;
begin
  mFiles := AddUnits(2, 1);
  mBroken := True;
  mSetup := SetupOf;
  mSetup.RetryMs := 0;
  mReadText := mSetup.Io.ReadText;
  mSetup.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      if mBroken and (AFileName = cCacheFile) then
      begin
        raise EInOutError.Create('Datenträger fehlt');
      end;
      Result := mReadText(AFileName, AText);
    end;
  mStore := TLibraryNameStore.Create(mSetup);
  try
    mStore.Current(SourceOf(mFiles), True);
    mStore.WaitIdle;
    Assert.AreEqual(0, mStore.Builds, 'gescheitert');
    mBroken := False;
    Assert.AreEqual(4, Integer(Length(Built(mStore, mFiles).Entries)));
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.FailedUnitIsReadLater;
var
  mStore: TLibraryNameStore;
  mSetup: TLibraryNameStoreSetup;
  mFiles: TArray<TLibraryNameFile>;
  mReadText: TDocumentReadText;
  mBroken: Boolean;
begin
  mFiles := AddUnits(3, 1);
  mBroken := True;
  mSetup := SetupOf;
  mSetup.RetryMs := 0;
  mReadText := mSetup.Io.ReadText;
  mSetup.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      if mBroken and AFileName.EndsWith('L0001.pas') then
      begin
        raise EInOutError.Create('gesperrt');
      end;
      Result := mReadText(AFileName, AText);
    end;
  mStore := TLibraryNameStore.Create(mSetup);
  try
    mStore.Current(SourceOf(mFiles), True);
    mStore.WaitIdle;
    Assert.AreEqual(4, Integer(Length(mStore.Current(SourceOf(mFiles), False).Entries)), 'ohne L0001');
    mBroken := False;
    FSourceReads := 0;
    Assert.AreEqual(6, Integer(Length(Built(mStore, mFiles).Entries)), 'mit L0001');
    Assert.AreEqual(1, FSourceReads, 'nur die gescheiterte');
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.RefreshReadsChangedUnits;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(3, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, mFiles);
    FSourceReads := 0;
    FFiles.AddOrSetValue(mFiles[1].FileName, 'unit L0001; interface type TNeu = class end; implementation end.');
    Built(mStore, mFiles);
    Assert.AreEqual(0, FSourceReads, 'Anfragen lesen bei gleicher Liste nichts');
    mStore.Refresh(SourceOf(mFiles));
    mStore.WaitIdle;
    Assert.AreEqual(1, FSourceReads);
    Assert.AreEqual('TNeu', mStore.Current(SourceOf(mFiles), True).Units[1].Names[0].Name);
    Assert.AreEqual(2, mStore.Builds);
  finally
    mStore.Free;
  end;
end;

/// <summary>AFiles mit dem Symbol ADefine und eigener Cache-Datei.</summary>
function PlatformSource(const AFiles: TArray<TLibraryNameFile>; const ADefine: string): TLibraryNameSource;
begin
  Result := SourceOf(AFiles);
  Result.Defines := TArray<string>.Create(ADefine);
  Result.CacheFile := 'C:\Cache\' + ADefine + '.atlasnames';
end;

procedure TLibraryNameStoreTests.PlatformsKeepTheirOwnState;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
  mReading, mGate: TEvent;
  mRound: Integer;
begin
  mFiles := AddUnits(2, 1);
  mStore := nil;
  mReading := TEvent.Create(nil, True, False, '');
  mGate := TEvent.Create(nil, True, False, '');
  try
    mStore := TLibraryNameStore.Create(HeldSetup(mReading, mGate));
    mStore.Current(PlatformSource(mFiles, 'WIN32'), True);
    Assert.IsTrue(mReading.WaitFor(cGateMs) = wrSignaled, 'Aufbau läuft');
    mStore.Current(PlatformSource(mFiles, 'WIN64'), True);
    mGate.SetEvent;
    mStore.WaitIdle;
    Assert.AreEqual(1, mStore.Builds, 'Win64 bricht den Aufbau für Win32 nicht ab');
    for mRound := 1 to 3 do
    begin
      Built(mStore, PlatformSource(mFiles, 'WIN32'));
      Built(mStore, PlatformSource(mFiles, 'WIN64'));
    end;
    Assert.AreEqual(2, mStore.Builds, 'je Symbolsatz ein Aufbau');
  finally
    mGate.SetEvent;
    mStore.Free;
    mGate.Free;
    mReading.Free;
  end;
end;

procedure TLibraryNameStoreTests.ForgetAppliesToEveryPlatform;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(2, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, PlatformSource(mFiles, 'WIN32'));
    Built(mStore, PlatformSource(mFiles, 'WIN64'));
    FSourceReads := 0;
    mStore.Forget;
    Built(mStore, PlatformSource(mFiles, 'WIN32'));
    Built(mStore, PlatformSource(mFiles, 'WIN64'));
    Assert.AreEqual(4, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.OtherFilesDuringBuildReplaceIt;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
  mNames: TLibraryNames;
  mReading, mGate: TEvent;
begin
  mFiles := AddUnits(4, 1);
  mStore := nil;
  mReading := TEvent.Create(nil, True, False, '');
  mGate := TEvent.Create(nil, True, False, '');
  try
    mStore := TLibraryNameStore.Create(HeldSetup(mReading, mGate));
    mStore.Current(SourceOf(Copy(mFiles, 0, 3)), True);
    Assert.IsTrue(mReading.WaitFor(cGateMs) = wrSignaled, 'Aufbau läuft');
    mStore.Current(SourceOf(Copy(mFiles, 3, 1)), True);
    mGate.SetEvent;
    mStore.WaitIdle;
    Assert.AreEqual(1, FSourceReads, 'der alte Aufbau hört nach der angefangenen Unit auf');
    Assert.AreEqual(0, mStore.Builds, 'der alte Aufbau zählt nicht');
    mNames := Built(mStore, Copy(mFiles, 3, 1));
    Assert.AreEqual(1, Integer(Length(mNames.Units)));
    Assert.AreEqual('L0003', mNames.Units[0].UnitName);
    Assert.AreEqual(1, mStore.Builds);
  finally
    mGate.SetEvent;
    mStore.Free;
    mGate.Free;
    mReading.Free;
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

procedure TLibraryNameStoreTests.OtherPlatformReadsAgain;
var
  mStore: TLibraryNameStore;
  mSource: TLibraryNameSource;
begin
  mSource := SourceOf(AddUnits(1, 0));
  FFiles.AddOrSetValue(mSource.Files[0].FileName, 'unit L0000; interface'#13#10 +
    '{$IFDEF WIN64}procedure Nur64;{$ELSE}procedure Nur32;{$ENDIF}'#13#10'implementation end.');
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    mSource.Defines := ['WIN32'];
    Assert.AreEqual('Nur32', Built(mStore, mSource).Units[0].Names[0].Name);
    mSource.Defines := ['WIN64'];
    mSource.CacheFile := 'C:\Cache\namen-64.atlasnames';
    Assert.AreEqual('Nur64', Built(mStore, mSource).Units[0].Names[0].Name);
    // Zurück zu Win32: aus der Cache-Datei, ohne die Unit zu lesen.
    FSourceReads := 0;
    mSource.Defines := ['WIN32'];
    mSource.CacheFile := cCacheFile;
    Assert.AreEqual('Nur32', Built(mStore, mSource).Units[0].Names[0].Name);
    Assert.AreEqual(0, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.ForgetReadsEverythingAgain;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(3, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, mFiles);
    FSourceReads := 0;
    FFiles.Remove(cCacheFile);
    mStore.Forget;
    Assert.AreEqual(6, Integer(Length(mStore.Current(SourceOf(mFiles), False).Entries)), 'alter Stand');
    Assert.AreEqual(6, Integer(Length(Built(mStore, mFiles).Entries)));
    Assert.AreEqual(3, FSourceReads);
    Assert.IsTrue(FFiles.ContainsKey(cCacheFile));
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.ForgetIgnoresLeftoverCache;
var
  mStore: TLibraryNameStore;
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := AddUnits(3, 1);
  mStore := TLibraryNameStore.Create(SetupOf);
  try
    Built(mStore, mFiles);
    FSourceReads := 0;
    mStore.Forget;
    Built(mStore, mFiles);
    Assert.AreEqual(3, FSourceReads);
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.ForgetDuringBuildWritesNoCache;
var
  mStore: TLibraryNameStore;
  mSetup: TLibraryNameStoreSetup;
  mFiles: TArray<TLibraryNameFile>;
  mReadText: TDocumentReadText;
begin
  mFiles := AddUnits(3, 1);
  mStore := nil;
  mSetup := SetupOf;
  mReadText := mSetup.Io.ReadText;
  mSetup.Io.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mReadText(AFileName, AText);
      if AFileName = mFiles[2].FileName then
      begin
        mStore.Forget;
      end;
    end;
  mStore := TLibraryNameStore.Create(mSetup);
  try
    mStore.Current(SourceOf(mFiles), True);
    mStore.WaitIdle;
    Assert.IsFalse(FFiles.ContainsKey(cCacheFile));
  finally
    mStore.Free;
  end;
end;

procedure TLibraryNameStoreTests.ForgetDuringWriteLeavesNoValidCache;
var
  mStore: TLibraryNameStore;
  mSetup: TLibraryNameStoreSetup;
  mFiles: TArray<TLibraryNameFile>;
  mWriteText: TLibraryNameWriteText;
  mForget: Boolean;
  mUnits: TArray<TLibraryNameUnit>;
begin
  mFiles := AddUnits(3, 1);
  mStore := nil;
  mForget := True;
  mSetup := SetupOf;
  mWriteText := mSetup.WriteText;
  mSetup.WriteText :=
    function(const AFileName, AText: string): Boolean
    begin
      if mForget then
      begin
        mForget := False;
        mStore.Forget;
      end;
      Result := mWriteText(AFileName, AText);
    end;
  mStore := TLibraryNameStore.Create(mSetup);
  try
    mStore.Current(SourceOf(mFiles), True);
    mStore.WaitIdle;
    Assert.IsFalse(TLibraryNameCache.Read(FFiles[cCacheFile], mUnits), 'alte Datei');
    Built(mStore, mFiles);
    Assert.IsTrue(TLibraryNameCache.Read(FFiles[cCacheFile], mUnits), 'neu geschrieben');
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
