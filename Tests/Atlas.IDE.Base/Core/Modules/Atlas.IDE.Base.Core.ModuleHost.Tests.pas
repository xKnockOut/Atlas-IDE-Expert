unit Atlas.IDE.Base.Core.ModuleHost.Tests;

// Tests zu TAtlasModuleHost (#1455): Beschreibung eines Moduls, Zulassung und die
// gemeinsame Abmeldung mit ihrer Reihenfolge (stoppen und Anmeldungen lösen,
// dann die Schritte des Moduls, dann löst Base, was es vom Modul hält, zuletzt
// überfällige Threads des Packages).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModuleHostTests = class
  public
    [Test]
    procedure InfoCarriesAllFields;
    /// <summary>#3569: Kein Modul gibt seinen Namen als festes Wort an, das sich zwischen Deutsch und Englisch
    /// unterscheidet; der Name kommt aus den Texten des Moduls (Seite unter Optionen › Atlas › Module).</summary>
    [Test]
    procedure ModuleNamesFollowLanguage;
    [Test]
    procedure AdmitOnlyWithMatchingContract;
    [Test]
    procedure AdmitNotTwiceNorWithoutBase;
    [Test]
    procedure UnregisterStopsBeforeRelease;
    [Test]
    procedure UnregisterWithoutScopeDoesNothing;
    [Test]
    procedure UnregisterWithoutRegistryStillReleases;
    [Test]
    procedure UnregisterLogsFailures;
    /// <summary>Withdraw (#3926) nimmt das Modul aus der Registry, auch wenn sein Stoppen scheitert; ein zweites Mal
    /// geschieht nichts.</summary>
    [Test]
    procedure WithdrawRemovesTheModuleDespiteAFailure;
    /// <summary>Auch ohne Scope: Läuft im Package des Moduls noch ein überfälliger Thread, hält die Abmeldung das
    /// Package fest, bevor es entladen wird.</summary>
    [Test]
    procedure UnregisterPinsPackageWithOverdueThread;
    /// <summary>Schritt 4: Nach den Schritten des Moduls bekommt Base das HInstance, solange der Code geladen ist;
    /// ohne Package (0) nicht.</summary>
    [Test]
    procedure UnregisterReleasesModuleCodeAfterRelease;
    /// <summary>Scheitert Schritt 4, steht es im Protokoll und die Abmeldung geht weiter.</summary>
    [Test]
    procedure ReleaseFailureIsLogged;
    /// <summary>Mit ConnectRegistry verwirft das Abmelden eingereihte Einträge aus dem Code des Moduls; nach
    /// erneutem Anmelden nimmt die Hauptthread-Schlange sie wieder an.</summary>
    [Test]
    procedure UnregisterDropsQueuedEntriesOfModule;
    /// <summary>Ein Zeitlimit-Arbeiter, der beim Abmelden noch im Code des Moduls hängt, zählt danach für dessen
    /// Package (Schritt 4 von TAtlasModuleHost.Unregister wartet auf ihn bzw. hält es fest).</summary>
    [Test]
    procedure UnregisterHandsOverHangingWorkersOfModule;
    /// <summary>Zulassen und Abmelden melden das Modul an die Handle-Beobachtung (#4010); ein abgelehntes Modul
    /// und ein zweites Abmelden nicht.</summary>
    [Test]
    procedure LoadingAndUnloadingAreReported;
    /// <summary>Scheitert die Anmeldung eines Moduls, nennt das Protokoll Modul und Fehler; die Ausnahme geht weiter
    /// an die IDE, und das Modul zählt nicht als geladen.</summary>
    [Test]
    procedure FailedRegistrationIsLoggedAndRaised;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.Plugin.Diagnostics.UnloadSafety,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Entries,
  Atlas.IDE.Base.Core.Modules.Handshake,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.Tests.Lists,
  Atlas.Tests.Files;

type
  TLog = class
  public
    Text: string;
    procedure Add(const AEntry: string);
  end;

  TFakeModule = class(TInterfacedObject, IAtlasModule)
  private
    FLog: TLog;
    FActive: Boolean;
    FFailStop: Boolean;
    FHandle: NativeUInt;
  public
    /// <summary>AHandle: Package des Moduls (Info.Handle); 0 ohne.</summary>
    constructor Create(ALog: TLog; AFailStop: Boolean; AHandle: NativeUInt = 0);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

const
  cId = 'test.host';
  /// <summary>Erfundenes Package: Der Test entlädt nichts und hält nichts im Speicher fest.</summary>
  cInstance = $5A5B0000;

{ TLog }

procedure TLog.Add(const AEntry: string);
begin
  TTestLists.Append(Text, AEntry, ',');
end;

{ TFakeModule }

constructor TFakeModule.Create(ALog: TLog; AFailStop: Boolean; AHandle: NativeUInt);
begin
  inherited Create;
  FLog := ALog;
  FFailStop := AFailStop;
  FHandle := AHandle;
end;

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := TAtlasModuleHost.Info(cId, 'Test', '1.0', FHandle, TAtlasSafeLevel.Normal, '');
end;

procedure TFakeModule.Start;
begin
  FActive := True;
end;

procedure TFakeModule.Stop;
begin
  FActive := False;
  FLog.Add('stop');
  if FFailStop then
  begin
    raise EInvalidOp.Create('Stop gescheitert');
  end;
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := FActive;
end;

/// <summary>Rückruf, der AName in ALog schreibt.</summary>
function Logged(ALog: TLog; const AName: string): TProc;
begin
  Result :=
    procedure
    begin
      ALog.Add(AName);
    end;
end;

/// <summary>Protokoll des Abbaus in ALog, mit Vorsilbe „log:“.</summary>
function LogSink(ALog: TLog): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      ALog.Add('log:' + AText);
    end;
end;

/// <summary>Registriert ein aktives Testmodul in ARegistry und liefert seinen Scope.</summary>
function RegisterActive(const ARegistry: IAtlasModuleRegistry; ALog: TLog; AFailStop: Boolean): IAtlasModuleScope;
var
  mModule: IAtlasModule;
begin
  mModule := TFakeModule.Create(ALog, AFailStop);
  mModule.Start;
  Result := ARegistry.RegisterModule(mModule);
end;

const
  cInfoCall = 'TAtlasModuleHost.Info(';
  /// <summary>Modulnamen, die auf Deutsch und Englisch gleich lauten.</summary>
  cNeutralModuleNames: array[0..4] of string = ('Build-Pipeline', 'Debugger', 'Designer', 'Editor', 'Tests');

/// <summary>Zweites Argument des Aufrufs, der bei AStart (hinter der Klammer) beginnt, wenn es ein
/// Zeichenkettenliteral ist; sonst ''.</summary>
function NameLiteral(const AText: string; AStart: Integer): string;
var
  mPos: Integer;
  mEnd: Integer;
begin
  Result := '';
  mPos := PosEx(',', AText, AStart);
  if mPos = 0 then
  begin
    Exit;
  end;
  Inc(mPos);
  while (mPos <= Length(AText)) and CharInSet(AText[mPos], [' ', #9, #13, #10]) do
  begin
    Inc(mPos);
  end;
  if (mPos > Length(AText)) or (AText[mPos] <> '''') then
  begin
    Exit;
  end;
  mEnd := PosEx('''', AText, mPos + 1);
  if mEnd > 0 then
  begin
    Result := Copy(AText, mPos + 1, mEnd - mPos - 1);
  end;
end;

/// <summary>Units unter AFolder, die TAtlasModuleHost.Info einen festen Namen geben, der nicht in beiden
/// Sprachen gleich lautet; je Fund " Unit: Name".</summary>
function FixedModuleNames(const AFolder: string): string;
var
  mFileName: string;
  mText: string;
  mName: string;
  mPos: Integer;
begin
  Result := '';
  for mFileName in TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    mText := TFile.ReadAllText(mFileName, TEncoding.UTF8);
    mPos := Pos(cInfoCall, mText);
    while mPos > 0 do
    begin
      mName := NameLiteral(mText, mPos + Length(cInfoCall));
      if (mName <> '') and not MatchText(mName, cNeutralModuleNames) then
      begin
        Result := Result + ' ' + ExtractFileName(mFileName) + ': ' + mName;
      end;
      mPos := PosEx(cInfoCall, mText, mPos + 1);
    end;
  end;
end;

{ TModuleHostTests }

procedure TModuleHostTests.InfoCarriesAllFields;
var
  mInfo: TAtlasModuleInfo;
begin
  mInfo := TAtlasModuleHost.Info('a.b', 'Name', '2.1.0', 42, TAtlasSafeLevel.Safe, 'schalter');
  Assert.AreEqual('a.b', mInfo.Id);
  Assert.AreEqual('Name', mInfo.Name);
  Assert.AreEqual('2.1.0', mInfo.Version);
  Assert.AreEqual(UInt64(42), UInt64(mInfo.Handle));
  Assert.AreEqual<TAtlasSafeLevel>(TAtlasSafeLevel.Safe, mInfo.MinLevel);
  Assert.AreEqual('schalter', mInfo.Switch);
end;

procedure TModuleHostTests.ModuleNamesFollowLanguage;
var
  mFolder: string;
begin
  mFolder := TTestData.Path(TPath.Combine('..', 'Packages'));
  Assert.AreNotEqual('', mFolder, 'Quelltexte nicht gefunden');
  Assert.AreEqual('', FixedModuleNames(mFolder), 'Modulname fest statt aus den Texten des Moduls');
end;

procedure TModuleHostTests.AdmitOnlyWithMatchingContract;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    Assert.IsTrue(TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMatch, nil, LogSink(mLog)));
    Assert.AreEqual('', mLog.Text);
    Assert.IsFalse(TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMismatch, nil, LogSink(mLog)));
    Assert.AreEqual('log:Module ' + cId + ': contract version of Base does not match, not registered', mLog.Text);
    mLog.Text := '';
    Assert.IsFalse(TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMissing, nil, LogSink(mLog)));
    Assert.AreNotEqual('', mLog.Text);
    // #2372: Modul aus einem anderen Bau als Base.
    mLog.Text := '';
    Assert.IsFalse(TAtlasModuleHost.AdmitTo(mRegistry, cId, ccProductMismatch, nil, LogSink(mLog)));
    Assert.AreEqual('log:Module ' + cId + ': built for another Atlas version than Base, not registered', mLog.Text);
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.AdmitNotTwiceNorWithoutBase;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    // Regel 5: Ohne Registry ist Base abgebaut; das Modul meldet sich nicht an und protokolliert nichts.
    Assert.IsFalse(TAtlasModuleHost.AdmitTo(nil, cId, ccMatch, nil, LogSink(mLog)));
    mScope := RegisterActive(mRegistry, mLog, False);
    Assert.IsFalse(TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMatch, mScope, LogSink(mLog)));
    Assert.AreEqual('', mLog.Text);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0, TAtlasModuleRelease.Create(nil, nil), LogSink(mLog));
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterStopsBeforeRelease;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mModule: IAtlasModule;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := RegisterActive(mRegistry, mLog, False);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), nil), LogSink(mLog));
    Assert.IsNull(mScope);
    Assert.AreEqual('stop,release', mLog.Text);
    Assert.IsFalse(mRegistry.FindModule(cId, mModule));
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.LoadingAndUnloadingAreReported;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    TAtlasHandleEvents.OnEvent :=
      procedure(AOwner: TAtlasHandleOwner; AName: string; AOpening: Boolean)
      begin
        mLog.Add(Format('%d %s %d', [Ord(AOwner), AName, Ord(AOpening)]));
      end;
    mRegistry := TAtlasModuleRegistry.Create;
    TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMismatch, nil, LogSink(mLog));
    Assert.DoesNotContain(mLog.Text, '1 test.host');
    mLog.Text := '';
    TAtlasModuleHost.AdmitTo(mRegistry, cId, ccMatch, nil, LogSink(mLog));
    Assert.AreEqual('1 test.host 1', mLog.Text);
    mScope := RegisterActive(mRegistry, mLog, False);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), nil), LogSink(mLog));
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0, TAtlasModuleRelease.Create(nil, nil), LogSink(mLog));
    Assert.AreEqual('1 test.host 1,stop,release,1 test.host 0', mLog.Text);
  finally
    TAtlasHandleEvents.OnEvent := nil;
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterWithoutScopeDoesNothing;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mModule: IAtlasModule;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    RegisterActive(mRegistry, mLog, False);
    mScope := nil;
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), nil), LogSink(mLog));
    Assert.AreEqual('', mLog.Text);
    Assert.IsTrue(mRegistry.FindModule(cId, mModule));
    mModule := nil;
    mRegistry.UnregisterModule(cId);
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterWithoutRegistryStillReleases;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := RegisterActive(mRegistry, mLog, False);
    // Regel 5: Base hat das Modul schon abgemeldet und die Registry abgebaut.
    mRegistry.UnregisterModule(cId);
    mLog.Text := '';
    TAtlasModuleHost.UnregisterFrom(nil, mScope, cId, 0,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), nil), LogSink(mLog));
    Assert.IsNull(mScope);
    Assert.AreEqual('release', mLog.Text);
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterLogsFailures;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := RegisterActive(mRegistry, mLog, True);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0, TAtlasModuleRelease.Create(nil, nil), LogSink(mLog));
    Assert.StartsWith('stop,log:Module ' + cId + ' not unregistered cleanly: ', mLog.Text);
    Assert.Contains(mLog.Text, 'Stop gescheitert');
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.WithdrawRemovesTheModuleDespiteAFailure;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mModule: IAtlasModule;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    RegisterActive(mRegistry, mLog, True);
    TAtlasModuleHost.Withdraw(mRegistry, cId);
    TAtlasModuleHost.Withdraw(mRegistry, cId);
    Assert.AreEqual('stop', mLog.Text);
    Assert.IsFalse(mRegistry.FindModule(cId, mModule));
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterPinsPackageWithOverdueThread;
var
  mRelease: TEvent;
  mPinned: TArray<HMODULE>;
  mSlot: TAtlasWorkerSlot;
  mScope: IAtlasModuleScope;
  mLog: TLog;
begin
  mPinned := nil;
  mScope := nil;
  mLog := nil;
  mRelease := nil;
  mSlot := nil;
  try
    mLog := TLog.Create;
    mRelease := TEvent.Create(nil, True, False, '');
    mSlot := TAtlasWorkerSlot.Create(cInstance);
    TAtlasUnloadSafety.ResetForTests(
      procedure(AModule: HMODULE)
      begin
        mPinned := mPinned + [AModule];
      end);
    mSlot.Start(TThread.CreateAnonymousThread(
      procedure
      begin
        mRelease.WaitFor(10000);
      end));
    mSlot.Stop(20);
    TAtlasModuleHost.UnregisterFrom(nil, mScope, cId, cInstance,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), nil), LogSink(mLog));
    Assert.AreEqual('', mLog.Text, 'Ohne Scope keine Schritte 1 bis 3');
    Assert.IsFalse(TAtlasUnloadSafety.IsSafe(cInstance));
    Assert.AreEqual(1, Integer(Length(mPinned)));
  finally
    mRelease.SetEvent;
    TAtlasOverdueThreads.Settle(cInstance, 2000);
    TAtlasUnloadSafety.ResetForTests(nil);
    mSlot.Free;
    mRelease.Free;
    mLog.Free;
    mPinned := nil;
  end;
end;

/// <summary>Haken für Schritt 4, der „base:&lt;HInstance&gt;“ in ALog schreibt.</summary>
function ReleasedInto(ALog: TLog): TProc<NativeUInt>;
begin
  Result :=
    procedure(AInstance: NativeUInt)
    begin
      ALog.Add(Format('base:%x', [AInstance]));
    end;
end;

procedure TModuleHostTests.UnregisterReleasesModuleCodeAfterRelease;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := RegisterActive(mRegistry, mLog, False);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, cInstance,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), ReleasedInto(mLog)), LogSink(mLog));
    Assert.AreEqual('stop,release,base:5A5B0000', mLog.Text);
    mLog.Text := '';
    mScope := RegisterActive(mRegistry, mLog, False);
    TAtlasModuleHost.UnregisterFrom(mRegistry, mScope, cId, 0,
      TAtlasModuleRelease.Create(Logged(mLog, 'release'), ReleasedInto(mLog)), LogSink(mLog));
    Assert.AreEqual('stop,release', mLog.Text, 'ohne Package nichts zu lösen');
  finally
    mLog.Free;
  end;
end;

procedure TModuleHostTests.ReleaseFailureIsLogged;
var
  mLog: TLog;
  mScope: IAtlasModuleScope;
begin
  mLog := TLog.Create;
  try
    mScope := nil;
    TAtlasModuleHost.UnregisterFrom(nil, mScope, cId, cInstance,
      TAtlasModuleRelease.Create(nil,
        procedure(AInstance: NativeUInt)
        begin
          raise EInvalidOp.Create('Lösen gescheitert');
        end), LogSink(mLog));
    Assert.AreEqual('log:Module $5A5B0000: releasing its callbacks in Base failed: EInvalidOp', mLog.Text);
  finally
    mLog.Free;
  end;
end;

/// <summary>Setzt ARan; eigene Routine, damit der Code sicher im Testprogramm liegt.</summary>
function Marker(var ARan: Boolean): TThreadProcedure;
var
  mRan: PBoolean;
begin
  mRan := @ARan;
  Result :=
    procedure
    begin
      mRan^ := True;
    end;
end;

/// <summary>Registry, verbunden wie in der Initialisierung der Komposition.</summary>
function ConnectedRegistry: IAtlasModuleRegistry;
var
  mRegistry: TAtlasModuleRegistry;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  Result := mRegistry;
  TAtlasModuleHost.ConnectRegistry(mRegistry);
end;

procedure TModuleHostTests.UnregisterDropsQueuedEntriesOfModule;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mRan: Boolean;
  mProc: TThreadProcedure;
  mModule: NativeUInt;
begin
  mRan := False;
  mProc := Marker(mRan);
  // Das Testprogramm spielt das Package des Moduls: Info.Handle = Modul des eingereihten Codes.
  mModule := TAtlasMainThread.ModuleOf(mProc);
  mLog := TLog.Create;
  try
    mRegistry := ConnectedRegistry;
    mRegistry.RegisterModule(TFakeModule.Create(mLog, False, mModule) as IAtlasModule);
    TAtlasMainThread.ForceQueue(TAtlasFeature.Completion, mProc);
    mRegistry.UnregisterModule(cId);
    CheckSynchronize;
    Assert.IsFalse(mRan, 'Eintrag des abgemeldeten Moduls läuft nicht nach seinem Entladen');
    mRegistry.RegisterModule(TFakeModule.Create(mLog, False, mModule) as IAtlasModule);
    TAtlasMainThread.ForceQueue(TAtlasFeature.Completion, mProc);
    CheckSynchronize;
    Assert.IsTrue(mRan, 'nach erneutem Anmelden wieder angenommen');
    mRegistry.UnregisterModule(cId);
  finally
    TAtlasMainThread.OpenModule(mModule);
    TAtlasModuleTime.OpenModule(mModule);
    mRegistry := nil;
    mProc := nil;
    mLog.Free;
  end;
end;

procedure TModuleHostTests.UnregisterHandsOverHangingWorkersOfModule;
const
  cModule = $5A5D0000;
  cHangMs = 5000;
var
  mLog: TLog;
  mRegistry: IAtlasModuleRegistry;
  mRelease: TEvent;
  mError: string;
begin
  TAtlasUnloadSafety.ResetForTests(
    procedure(AModule: HMODULE)
    begin
    end);
  mLog := nil;
  mRelease := TEvent.Create(nil, True, False, '');
  try
    mLog := TLog.Create;
    mRegistry := ConnectedRegistry;
    mRegistry.RegisterModule(TFakeModule.Create(mLog, False, cModule) as IAtlasModule);
    // Eine Quelle des Moduls steckt in nicht abbrechbarem Code; der Aufrufer hat aufgegeben.
    Assert.AreEqual<TAtlasTimedOutcome>(TAtlasTimedOutcome.TimedOut, TAtlasTimeLimit.Run(
      procedure
      begin
        mRelease.WaitFor(cHangMs);
      end, mError, 50, cModule));
    mRegistry.UnregisterModule(cId);
    Assert.AreEqual(1, TAtlasOverdueThreads.Pending(cModule), 'überfällig für das Package des Moduls');
    mRelease.SetEvent;
    Assert.IsTrue(TAtlasOverdueThreads.SettleBeforeUnload(cModule, 2000), 'nach seiner Rückkehr beendet');
    Assert.IsTrue(TAtlasUnloadSafety.IsSafe(cModule));
  finally
    mRelease.SetEvent;
    TAtlasOverdueThreads.SettleBeforeUnload(cModule, 2000);
    TAtlasMainThread.OpenModule(cModule);
    TAtlasModuleTime.OpenModule(cModule);
    TAtlasUnloadSafety.ResetForTests(nil);
    mRegistry := nil;
    mLog.Free;
    mRelease.Free;
  end;
end;

/// <summary>Lädt ein Modul, dessen Anmeldung scheitert, wie die Initialisierung seiner Composition.</summary>
procedure LoadFailing;
var
  mEnter: TFunc<Boolean>;
  mLeave: TProc;
begin
  mEnter :=
    function: Boolean
    begin
      raise EInvalidOp.Create('Start gescheitert');
    end;
  mLeave :=
    procedure
    begin
    end;
  TAtlasModuleHost.Load(cId, mEnter, mLeave);
end;

procedure TModuleHostTests.FailedRegistrationIsLoggedAndRaised;
var
  mFolder: string;
  mOldFolder: string;
  mText: string;
  mEntry: TAtlasModuleEntry;
begin
  mOldFolder := TAtlasGuard.RotatingLog.Folder;
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasModuleHostTests' + TGUID.NewGuid.ToString);
  try
    TAtlasGuard.RotatingLog.Folder := mFolder;
    Assert.WillRaise(
      procedure
      begin
        LoadFailing;
      end, EInvalidOp);
    mText := TFile.ReadAllText(TPath.Combine(mFolder, 'atlas.log'), TEncoding.UTF8);
  finally
    TAtlasGuard.RotatingLog.Folder := mOldFolder;
    if TDirectory.Exists(mFolder) then
    begin
      TDirectory.Delete(mFolder, True);
    end;
  end;
  Assert.Contains(mText, 'Module ' + cId + ' not registered');
  Assert.Contains(mText, 'EInvalidOp');
  Assert.IsFalse(TAtlasModuleEntries.Find(cId, mEntry));
end;

end.
