unit Atlas.IDE.Base.Core.Modules.Answer.Tests;

// Tests zu TAtlasModuleAnswer (#1455, Regel 3): Eine späte Antwort erreicht
// das Modul höchstens einmal und nach seinem Abmelden gar nicht; der
// Rückruf wird beim Abmelden freigegeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModuleAnswerTests = class
  public
    [Test]
    procedure DeliversOnce;
    [Test]
    procedure UnregisteredModuleGetsNothing;
    [Test]
    procedure UnregisterReleasesCallback;
    [Test]
    procedure WithoutScopeRevokedAtOnce;
    /// <summary>Der Faden von Base fragt nach dem Abmelden weiter, aber nicht mehr das Modul: abgebrochen, ohne den
    /// Rückruf zu rufen, und der ist freigegeben.</summary>
    [Test]
    procedure UnregisterCancelsWithoutAskingTheModule;
    /// <summary>Nach der Antwort hält der beendete Faden nichts mehr vom Modul.</summary>
    [Test]
    procedure DeliverReleasesTheCancelCallback;
    [Test]
    procedure WithoutCancelCallbackOnlyRevokeCancels;
    /// <summary>Hauptthread-Zeit je Modul (#3925): Die Antwort zählt für das Modul des Rückrufs, auch nach einem
    /// Fehler ist die Klammer zu.</summary>
    [Test]
    procedure DeliverIsAnEntryOfTheModule;
    /// <summary>Kommt eine Antwort trotz Abmeldung an, zählt sie als später Aufruf (#3926).</summary>
    [Test]
    procedure DeliverToWatchedModuleIsALateCall;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Internals.CodeOwner,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Answer;

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  private
    FId: string;
  public
    constructor Create(const AId: string);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  /// <summary>Meldet seine Freigabe über AFreed.</summary>
  TFreeFlag = class(TInterfacedObject)
  private
    FFreed: PBoolean;
  public
    constructor Create(AFreed: PBoolean);
    destructor Destroy; override;
  end;

{ TFakeModule }

constructor TFakeModule.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
end;

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := FId;
end;

procedure TFakeModule.Start;
begin
end;

procedure TFakeModule.Stop;
begin
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TFreeFlag }

constructor TFreeFlag.Create(AFreed: PBoolean);
begin
  inherited Create;
  FFreed := AFreed;
end;

destructor TFreeFlag.Destroy;
begin
  FFreed^ := True;
  inherited;
end;

/// <summary>Rückruf, der AFlag festhält (eigene Routine, damit kein anderer Rahmen ihn hält).</summary>
function HoldingCallback(const AFlag: IInterface): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      if AFlag = nil then
      begin
        raise Exception.Create('Flagge fehlt');
      end;
    end;
end;

/// <summary>Antwort mit HoldingCallback in eigener Routine: Sonst hielte ein Zwischenwert im Rahmen des Tests den
/// Rückruf bis zum Ende fest.</summary>
function OpenHolding(const AScope: IAtlasModuleScope; AFreed: PBoolean): IAtlasModuleAnswer;
begin
  Result := TAtlasModuleAnswer.Open(AScope, HoldingCallback(TFreeFlag.Create(AFreed)));
end;

/// <summary>Abbruch-Rückruf, der AFlag festhält, seine Aufrufe in ACalls^ zählt und ACancelled^ liefert.</summary>
function HoldingQuestion(const AFlag: IInterface; ACalls: PInteger; ACancelled: PBoolean): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Inc(ACalls^);
      Result := ACancelled^ or (AFlag = nil);
    end;
end;

/// <summary>Abbrechbare Antwort mit HoldingQuestion, in eigener Routine wie OpenHolding.</summary>
function OpenCancellable(const AScope: IAtlasModuleScope; AFreed: PBoolean; ACalls: PInteger;
  ACancelled: PBoolean): IAtlasModuleAnswer;
begin
  Result := TAtlasModuleAnswer.OpenCancellable(AScope, HoldingCallback(nil),
    HoldingQuestion(TFreeFlag.Create(AFreed), ACalls, ACancelled));
end;

{ TModuleAnswerTests }

procedure TModuleAnswerTests.UnregisterCancelsWithoutAskingTheModule;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAnswer: IAtlasModuleAnswer;
  mFreed, mCancelled: Boolean;
  mCalls: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mFreed := False;
  mCancelled := False;
  mCalls := 0;
  mAnswer := OpenCancellable(mScope, @mFreed, @mCalls, @mCancelled);
  Assert.IsFalse(mAnswer.Cancelled, 'läuft');
  mCancelled := True;
  Assert.IsTrue(mAnswer.Cancelled, 'das Modul bricht ab');
  mCancelled := False;
  Assert.AreEqual(2, mCalls);
  Assert.IsFalse(mFreed);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.a');
  Assert.IsTrue(mFreed, 'freigegeben, solange das Modul geladen ist');
  Assert.IsTrue(mAnswer.Cancelled, 'abgemeldet = abgebrochen');
  Assert.AreEqual(2, mCalls, 'das Modul nicht mehr gefragt');
  mAnswer := nil;
  mRegistry := nil;
end;

procedure TModuleAnswerTests.DeliverReleasesTheCancelCallback;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAnswer: IAtlasModuleAnswer;
  mFreed, mCancelled: Boolean;
  mCalls: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mFreed := False;
  mCancelled := False;
  mCalls := 0;
  mAnswer := OpenCancellable(mScope, @mFreed, @mCalls, @mCancelled);
  mScope := nil;
  Assert.WillRaise(
    procedure
    begin
      // HoldingCallback ohne Flagge löst aus: Freigegeben ist auch dann.
      mAnswer.Deliver('Antwort');
    end, Exception);
  Assert.IsTrue(mFreed);
  Assert.AreEqual(0, mCalls);
  mAnswer := nil;
  mRegistry.UnregisterModule('atlas.a');
  mRegistry := nil;
end;

procedure TModuleAnswerTests.WithoutCancelCallbackOnlyRevokeCancels;
var
  mAnswer: IAtlasModuleAnswer;
begin
  mAnswer := TAtlasModuleAnswer.Create(HoldingCallback(nil));
  Assert.IsFalse(mAnswer.Cancelled);
  mAnswer.Revoke;
  Assert.IsTrue(mAnswer.Cancelled);
end;

procedure TModuleAnswerTests.DeliversOnce;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAnswer: IAtlasModuleAnswer;
  mGot: string;
  mCount: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mCount := 0;
  mAnswer := TAtlasModuleAnswer.Open(mScope,
    procedure(AText: string)
    begin
      Inc(mCount);
      mGot := AText;
    end);
  Assert.IsFalse(mAnswer.IsRevoked);
  Assert.IsTrue(mAnswer.Deliver('eins'));
  Assert.IsFalse(mAnswer.Deliver('zwei'), 'nur einmal');
  Assert.AreEqual(1, mCount);
  Assert.AreEqual('eins', mGot);
  Assert.IsTrue(mAnswer.IsRevoked, 'geliefert = gelöst');
  mAnswer := nil;
  mScope := nil;
  mRegistry.UnregisterModule('atlas.a');
  mRegistry := nil;
  mGot := '';
end;

procedure TModuleAnswerTests.UnregisteredModuleGetsNothing;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAnswer: IAtlasModuleAnswer;
  mCount: Integer;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mCount := 0;
  mAnswer := TAtlasModuleAnswer.Open(mScope,
    procedure(AText: string)
    begin
      Inc(mCount);
    end);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.a');
  Assert.IsTrue(mAnswer.IsRevoked);
  Assert.IsFalse(mAnswer.Deliver('spät'));
  Assert.AreEqual(0, mCount);
  mAnswer := nil;
  mRegistry := nil;
end;

procedure TModuleAnswerTests.UnregisterReleasesCallback;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAnswer: IAtlasModuleAnswer;
  mFreed: Boolean;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mFreed := False;
  mAnswer := OpenHolding(mScope, @mFreed);
  Assert.IsFalse(mFreed);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.a');
  // Die Antwort selbst lebt noch (etwa in einem wartenden Hintergrundlauf), der Rückruf des Moduls nicht mehr.
  Assert.IsTrue(mFreed);
  mAnswer := nil;
  mRegistry := nil;
end;

procedure TModuleAnswerTests.WithoutScopeRevokedAtOnce;
var
  mAnswer: IAtlasModuleAnswer;
  mCount: Integer;
begin
  mCount := 0;
  mAnswer := TAtlasModuleAnswer.Open(nil,
    procedure(AText: string)
    begin
      Inc(mCount);
    end);
  Assert.IsTrue(mAnswer.IsRevoked);
  Assert.IsFalse(mAnswer.Deliver('x'));
  Assert.AreEqual(0, mCount);
end;

type
  /// <summary>Eigener Zeigertyp: PString zeigt unter FPC auf AnsiString.</summary>
  PText = ^string;

/// <summary>Rückruf, der AText in ATarget^ ablegt; bei „Fehler“ löst er eine Exception aus.</summary>
function Receiver(ATarget: PText): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      ATarget^ := AText;
      if AText = 'Fehler' then
      begin
        raise EInvalidOpException.Create(AText);
      end;
    end;
end;

procedure TModuleAnswerTests.DeliverIsAnEntryOfTheModule;
var
  mText: string;
  mDone: TProc<string>;
  mAnswer: IAtlasModuleAnswer;
  mRows: TArray<TAtlasModuleLoadRow>;
  mEntry: string;
begin
  mText := '';
  mDone := Receiver(@mText);
  TAtlasModuleTime.Enabled := True;
  try
    mAnswer := TAtlasModuleAnswer.Create(mDone);
    Assert.IsTrue(mAnswer.Deliver('Antwort'));
    Assert.AreEqual('Antwort', mText);
    mAnswer := TAtlasModuleAnswer.Create(mDone);
    Assert.WillRaise(
      procedure
      begin
        mAnswer.Deliver('Fehler');
      end, EInvalidOpException);
    mRows := TAtlasModuleTime.Snapshot.Rows;
    Assert.AreEqual(1, Integer(Length(mRows)));
    Assert.AreEqual(2, mRows[0].Total.Calls);
    mEntry := TAtlasCodeOwner.EntryName(mDone);
    if mEntry = '' then
    begin
      // Unter FPC heißt die Klasse einer anonymen Methode nicht nach ihrer Routine.
      mEntry := TAtlasModuleLoad.cUnnamedEntry;
    end;
    Assert.AreEqual(mEntry, mRows[0].Frequent.Name);
  finally
    TAtlasModuleTime.Enabled := False;
  end;
end;

procedure TModuleAnswerTests.DeliverToWatchedModuleIsALateCall;
var
  mAnswer: IAtlasModuleAnswer;
  mDone: TProc<string>;
  mModule: NativeUInt;
  mCalls: TArray<TAtlasLateCall>;
begin
  mDone := HoldingCallback(TInterfacedObject.Create);
  mModule := TAtlasCodeOwner.ModuleOf(mDone);
  mAnswer := TAtlasModuleAnswer.Create(mDone);
  TAtlasLateCalls.Watch(mModule);
  try
    Assert.IsTrue(mAnswer.Deliver('spät'));
  finally
    mCalls := TAtlasLateCalls.Unwatch(mModule);
  end;
  Assert.AreEqual(1, Integer(Length(mCalls)));
  Assert.AreEqual(Ord(TAtlasLateCallKind.Answer), Ord(mCalls[0].Kind));
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleAnswerTests);

end.
