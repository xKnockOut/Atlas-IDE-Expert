unit Atlas.ToolsApi.Files.OpenWatch.Tests;

// Beobachter „Editor offen“ und „Projekt offen“ (Atlas.ToolsApi.Files.OpenWatch, #3536): Ohne IDE
// (BorlandIDEServices = nil) gibt es weder Editor noch Projekt. Geprüft werden die Anmeldung (Handles), dass eine
// Anmeldung keinen Rückruf auslöst, das Abmelden (auch unbekannter Handles, auch doppelt) und der Zustand ohne IDE.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeOpenWatchTests = class
  private
    FHandles: TArray<Integer>;
    FCalls: Integer;
    function Listener: TProc;
    function Track(AHandle: Integer): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutIdeNothingIsOpen;
    [Test]
    procedure SettleDelayIsThreeHundredMs;
    [Test]
    procedure HandlesGrow;
    [Test]
    procedure ProjectsListenersGetHandlesToo;
    [Test]
    procedure RegisteringCallsNobody;
    [Test]
    procedure StateIsStillClosedWithListeners;
    [Test]
    procedure UnregisterOfAnUnknownHandleIsHarmless;
    [Test]
    procedure UnregisterTwiceIsHarmless;
    [Test]
    procedure UnregisterWithoutAnyListenerIsHarmless;
    [Test]
    procedure RegisterAfterTheLastUnregisterStartsAgain;
    [Test]
    procedure HandlesDoNotRestartAfterTheLastUnregister;
  end;

implementation

uses
  Atlas.ToolsApi.Files.OpenWatch;

{ TIdeOpenWatchTests }

function TIdeOpenWatchTests.Listener: TProc;
begin
  Result :=
    procedure
    begin
      Inc(FCalls);
    end;
end;

function TIdeOpenWatchTests.Track(AHandle: Integer): Integer;
begin
  FHandles := FHandles + [AHandle];
  Result := AHandle;
end;

procedure TIdeOpenWatchTests.Setup;
begin
  FHandles := nil;
  FCalls := 0;
end;

procedure TIdeOpenWatchTests.TearDown;
var
  mHandle: Integer;
begin
  // Alles abmelden, was ein Test angemeldet hat: Der Beobachter ist Zustand der Unit.
  for mHandle in FHandles do
  begin
    TAtlasIdeOpenWatch.Unregister(mHandle);
  end;
  FHandles := nil;
end;

procedure TIdeOpenWatchTests.WithoutIdeNothingIsOpen;
begin
  Assert.IsFalse(TAtlasIdeOpenWatch.EditorOpen, 'Editor');
  Assert.IsFalse(TAtlasIdeOpenWatch.ProjectOpen, 'Projekt');
  Assert.AreEqual('', TAtlasIdeOpenWatch.ProjectsKey, 'Projektschlüssel');
end;

procedure TIdeOpenWatchTests.SettleDelayIsThreeHundredMs;
begin
  Assert.AreEqual(300, TAtlasIdeOpenWatch.cSettleMs);
end;

procedure TIdeOpenWatchTests.HandlesGrow;
var
  mFirst, mSecond: Integer;
begin
  mFirst := Track(TAtlasIdeOpenWatch.Register(Listener()));
  mSecond := Track(TAtlasIdeOpenWatch.Register(Listener()));
  Assert.IsTrue(mFirst > 0, 'positiv');
  Assert.IsTrue(mSecond > mFirst, 'jeder Zuhörer ein eigener Handle');
end;

procedure TIdeOpenWatchTests.ProjectsListenersGetHandlesToo;
var
  mOpen, mProjects: Integer;
begin
  mOpen := Track(TAtlasIdeOpenWatch.Register(Listener()));
  mProjects := Track(TAtlasIdeOpenWatch.RegisterProjects(Listener()));
  Assert.IsTrue(mProjects > mOpen);
end;

procedure TIdeOpenWatchTests.RegisteringCallsNobody;
begin
  Track(TAtlasIdeOpenWatch.Register(Listener()));
  Track(TAtlasIdeOpenWatch.RegisterProjects(Listener()));
  Assert.AreEqual(0, FCalls);
end;

procedure TIdeOpenWatchTests.StateIsStillClosedWithListeners;
begin
  Track(TAtlasIdeOpenWatch.Register(Listener()));
  Assert.IsFalse(TAtlasIdeOpenWatch.EditorOpen);
  Assert.IsFalse(TAtlasIdeOpenWatch.ProjectOpen);
  Assert.AreEqual('', TAtlasIdeOpenWatch.ProjectsKey);
end;

procedure TIdeOpenWatchTests.UnregisterOfAnUnknownHandleIsHarmless;
var
  mHandle: Integer;
begin
  mHandle := Track(TAtlasIdeOpenWatch.Register(Listener()));
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeOpenWatch.Unregister(mHandle + 1000);
    end);
  // Der Zuhörer ist noch da: Eine zweite Anmeldung zählt weiter.
  Assert.IsTrue(Track(TAtlasIdeOpenWatch.Register(Listener())) > mHandle);
end;

procedure TIdeOpenWatchTests.UnregisterTwiceIsHarmless;
var
  mHandle: Integer;
begin
  mHandle := TAtlasIdeOpenWatch.Register(Listener());
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeOpenWatch.Unregister(mHandle);
      TAtlasIdeOpenWatch.Unregister(mHandle);
    end);
end;

procedure TIdeOpenWatchTests.UnregisterWithoutAnyListenerIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeOpenWatch.Unregister(1);
      TAtlasIdeOpenWatch.Unregister(0);
      TAtlasIdeOpenWatch.Unregister(-1);
    end);
end;

procedure TIdeOpenWatchTests.RegisterAfterTheLastUnregisterStartsAgain;
var
  mHandle: Integer;
begin
  mHandle := TAtlasIdeOpenWatch.Register(Listener());
  TAtlasIdeOpenWatch.Unregister(mHandle);
  Track(TAtlasIdeOpenWatch.Register(Listener()));
  Assert.IsFalse(TAtlasIdeOpenWatch.EditorOpen);
  Assert.AreEqual(0, FCalls);
end;

procedure TIdeOpenWatchTests.HandlesDoNotRestartAfterTheLastUnregister;
var
  mOld, mNew: Integer;
begin
  // Ein alter Handle darf nie einen neuen Zuhörer abmelden.
  mOld := TAtlasIdeOpenWatch.Register(Listener());
  TAtlasIdeOpenWatch.Unregister(mOld);
  mNew := Track(TAtlasIdeOpenWatch.Register(Listener()));
  Assert.IsTrue(mNew > mOld);
end;

end.
