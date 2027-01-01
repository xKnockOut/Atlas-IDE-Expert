unit Atlas.Plugin.Dialogs.Flow.Tests;

// Lebensdauer der Dienste hinter einem modalen Dialog: Nach dem Abmelden gilt keine Anfrage mehr, und das Objekt lebt,
// bis der letzte Aufruf und der letzte Eintrag im Hauptthread es losgelassen haben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasDialogFlowTests = class
  public
    [Test]
    procedure OnlyTheNewestRequestCounts;
    [Test]
    procedure BusyFlowIsNotReady;
    [Test]
    procedure TakingAnOutdatedRequestFreesTheFlow;
    [Test]
    procedure CloseForgetsTheServicesOnce;
    [Test]
    procedure NothingCountsAfterClose;
    [Test]
    procedure ObjectOutlivesItsOwnerWhileACallRuns;
    [Test]
    procedure QueuedEntryKeepsTheObjectAndDoesNothingAfterClose;
    [Test]
    procedure OwnerRunsAndClosesItsService;
    [Test]
    procedure OwnerWithoutServiceDoesNothing;
    [Test]
    procedure MessageIsSilentWithoutTextOrReceiver;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow;

type
  /// <summary>Was mit dem Dienst der Tests geschah; überlebt ihn.</summary>
  TFlowLog = class
  public
    Forgotten: Integer;
    Shown: Integer;
    Freed: Boolean;
  end;

  /// <summary>Dienst wie in der IDE, der Dialog ist eine Methode.</summary>
  TTestFlow = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FLog: TFlowLog;
    FDuring: TProc;
  protected
    procedure Forget; override;
  public
    /// <summary>ADuring läuft, solange der Dialog „offen“ ist.</summary>
    constructor Create(ALog: TFlowLog; const ADuring: TProc);
    destructor Destroy; override;
    procedure Execute;
    /// <summary>Reiht das Zeigen ein wie nach einer Serverantwort.</summary>
    procedure ShowLater;
    function IsReady: Boolean;
    function Ask: Integer;
    procedure Occupy;
  end;

{ TTestFlow }

constructor TTestFlow.Create(ALog: TFlowLog; const ADuring: TProc);
begin
  inherited Create;
  FLog := ALog;
  FDuring := ADuring;
end;

destructor TTestFlow.Destroy;
begin
  FLog.Freed := True;
  inherited;
end;

procedure TTestFlow.Forget;
begin
  Inc(FLog.Forgotten);
end;

procedure TTestFlow.Execute;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Busy := True;
  try
    Inc(FLog.Shown);
    if Assigned(FDuring) then
    begin
      FDuring();
    end;
  finally
    Busy := False;
  end;
end;

procedure TTestFlow.ShowLater;
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mSelf := Self;
  mRequest := NewRequest;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(mRequest) then
      begin
        Execute;
      end;
    end);
end;

function TTestFlow.IsReady: Boolean;
begin
  Result := Ready;
end;

function TTestFlow.Ask: Integer;
begin
  Result := NewRequest;
end;

procedure TTestFlow.Occupy;
begin
  Busy := True;
end;

{ TAtlasDialogFlowTests }

procedure TAtlasDialogFlowTests.OnlyTheNewestRequestCounts;
var
  mLog: TFlowLog;
  mFlow: TTestFlow;
  mOwner: IAtlasDialogFlow;
  mFirst, mSecond: Integer;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    mOwner := mFlow;
    mFirst := mFlow.Ask;
    Assert.IsTrue(mOwner.IsCurrent(mFirst));
    mSecond := mFlow.Ask;
    Assert.IsFalse(mOwner.IsCurrent(mFirst));
    Assert.IsTrue(mOwner.IsCurrent(mSecond));
    mOwner := nil;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.BusyFlowIsNotReady;
var
  mLog: TFlowLog;
  mFlow: TTestFlow;
  mOwner: IAtlasDialogFlow;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    mOwner := mFlow;
    Assert.IsTrue(mFlow.IsReady);
    mFlow.Occupy;
    Assert.IsFalse(mFlow.IsReady);
    mOwner := nil;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.TakingAnOutdatedRequestFreesTheFlow;
var
  mLog: TFlowLog;
  mFlow: TTestFlow;
  mOwner: IAtlasDialogFlow;
  mOld, mNew: Integer;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    mOwner := mFlow;
    mOld := mFlow.Ask;
    mNew := mFlow.Ask;
    mFlow.Occupy;
    Assert.IsTrue(mOwner.Take(mNew));
    Assert.IsFalse(mFlow.IsReady, 'die gültige Anfrage läuft weiter');
    Assert.IsFalse(mOwner.Take(mOld));
    Assert.IsTrue(mFlow.IsReady);
    mOwner := nil;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.CloseForgetsTheServicesOnce;
var
  mLog: TFlowLog;
  mOwner: IAtlasDialogFlow;
begin
  mLog := TFlowLog.Create;
  try
    mOwner := TTestFlow.Create(mLog, nil);
    mOwner.Close;
    mOwner.Close;
    Assert.AreEqual(1, mLog.Forgotten);
    mOwner := nil;
    Assert.IsTrue(mLog.Freed);
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.NothingCountsAfterClose;
var
  mLog: TFlowLog;
  mFlow: TTestFlow;
  mOwner: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    mOwner := mFlow;
    mRequest := mFlow.Ask;
    mOwner.Close;
    Assert.IsTrue(mOwner.Closed);
    Assert.IsFalse(mOwner.IsCurrent(mRequest));
    Assert.IsFalse(mOwner.IsCurrent(mFlow.Ask), 'auch eine neue Anfrage gilt nicht mehr');
    Assert.IsFalse(mFlow.IsReady);
    mOwner := nil;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.ObjectOutlivesItsOwnerWhileACallRuns;
var
  mLog: TFlowLog;
  mOwner: IAtlasDialogCommand;
begin
  mLog := TFlowLog.Create;
  try
    // Das Modul geht, während der Dialog offen ist: Der Besitzer meldet ab und lässt los.
    mOwner := TTestFlow.Create(mLog,
      procedure
      begin
        mOwner.Close;
        mOwner := nil;
        Assert.IsFalse(mLog.Freed, 'der Aufruf ist noch nicht zurück');
      end);
    mOwner.Execute;
    Assert.AreEqual(1, mLog.Forgotten);
    Assert.IsTrue(mLog.Freed);
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.QueuedEntryKeepsTheObjectAndDoesNothingAfterClose;
var
  mLog: TFlowLog;
  mFlow: TTestFlow;
  mOwner: IAtlasDialogFlow;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    mOwner := mFlow;
    mFlow.ShowLater;
    mOwner.Close;
    mOwner := nil;
    Assert.IsFalse(mLog.Freed, 'der Eintrag hält das Objekt');
    CheckSynchronize;
    Assert.AreEqual(0, mLog.Shown);
    Assert.IsTrue(mLog.Freed);
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.OwnerRunsAndClosesItsService;
var
  mLog: TFlowLog;
  mFlow: IAtlasDialogCommand;
begin
  mLog := TFlowLog.Create;
  try
    mFlow := TTestFlow.Create(mLog, nil);
    TAtlasDialogs.Execute(mFlow);
    Assert.AreEqual(1, mLog.Shown, 'gezeigt');
    TAtlasDialogs.Close(mFlow);
    Assert.IsTrue(mFlow.Closed, 'abgemeldet');
    Assert.AreEqual(1, mLog.Forgotten, 'Dienste vergessen');
    mFlow := nil;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasDialogFlowTests.OwnerWithoutServiceDoesNothing;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasDialogs.Execute(nil);
      TAtlasDialogs.Close(nil);
    end);
end;

procedure TAtlasDialogFlowTests.MessageIsSilentWithoutTextOrReceiver;
var
  mSaid: string;
  mMessage: TProc<string>;
begin
  mSaid := '';
  mMessage :=
    procedure(AText: string)
    begin
      mSaid := mSaid + '[' + AText + ']';
    end;
  TAtlasDialogs.Say(mMessage, 'gespeichert');
  TAtlasDialogs.Say(mMessage, '');
  TAtlasDialogs.Say(nil, 'niemand hört zu');
  Assert.AreEqual('[gespeichert]', mSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDialogFlowTests);

end.
