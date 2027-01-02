unit Atlas.IDE.Base.Adapters.SettingsLock.Tests;

// Sperre beim Speichern der Einstellungen (#4347): Ein zweiter Thread steht für die andere IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSettingsMutexTests = class
  public
    /// <summary>Solange die andere Seite die Sperre hält, wartet die Arbeit.</summary>
    [Test]
    procedure WaitsForTheOtherIde;
    /// <summary>Nach der Geduld läuft die Arbeit trotzdem.</summary>
    [Test]
    procedure RunsAnywayAfterTheTimeout;
    /// <summary>Auch nach einer Ausnahme ist die Sperre wieder frei, und derselbe Thread darf verschachteln.</summary>
    [Test]
    procedure ReleasesAfterAnException;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.SysUtils,
  Atlas.IDE.Base.Adapters.SettingsLock;

const
  /// <summary>Reicht für jeden Rechner; im Erfolgsfall wartet niemand so lange.</summary>
  cLongMs = 20000;
  cShortMs = 50;

/// <summary>Eigener Name je Test, damit eine laufende IDE nicht stört.</summary>
function NewName: string;
begin
  Result := 'Local\AtlasTests-' + TGUID.NewGuid.ToString;
end;

/// <summary>Zweiter Thread, der die Sperre AName hält, von AHeld (gemeldet) bis ARelease; ADone läuft noch darin.
/// </summary>
function OtherIde(const AName: string; AHeld, ARelease: TEvent; const ADone: TProc): TThread;
begin
  Result := TThread.CreateAnonymousThread(
    procedure
    begin
      TAtlasSettingsMutex.Run(AName, cLongMs,
        procedure
        begin
          AHeld.SetEvent;
          ARelease.WaitFor(cLongMs);
          ADone();
        end);
    end);
  Result.FreeOnTerminate := False;
  Result.Start;
end;

{ TAtlasSettingsMutexTests }

procedure TAtlasSettingsMutexTests.WaitsForTheOtherIde;
var
  mHeld, mRelease: TEvent;
  mThread: TThread;
  mName: string;
  mOtherDone, mSeen: Boolean;
begin
  mName := NewName;
  mOtherDone := False;
  mSeen := False;
  mHeld := TEvent.Create(nil, True, False, '');
  mRelease := TEvent.Create(nil, True, False, '');
  try
    mThread := OtherIde(mName, mHeld, mRelease,
      procedure
      begin
        // Die wartende Seite bekäme ohne Sperre hier Zeit, vorher zu laufen.
        TThread.Sleep(cShortMs);
        mOtherDone := True;
      end);
    try
      Assert.IsTrue(mHeld.WaitFor(cLongMs) = TWaitResult.wrSignaled);
      mRelease.SetEvent;
      TAtlasSettingsMutex.Run(mName, cLongMs,
        procedure
        begin
          mSeen := mOtherDone;
        end);
      Assert.IsTrue(mSeen, 'erst nach der anderen IDE');
    finally
      mRelease.SetEvent;
      mThread.WaitFor;
      mThread.Free;
    end;
  finally
    mRelease.Free;
    mHeld.Free;
  end;
end;

procedure TAtlasSettingsMutexTests.RunsAnywayAfterTheTimeout;
var
  mHeld, mRelease: TEvent;
  mThread: TThread;
  mName: string;
  mRun: Boolean;
begin
  mName := NewName;
  mRun := False;
  mHeld := TEvent.Create(nil, True, False, '');
  mRelease := TEvent.Create(nil, True, False, '');
  try
    mThread := OtherIde(mName, mHeld, mRelease,
      procedure
      begin
      end);
    try
      Assert.IsTrue(mHeld.WaitFor(cLongMs) = TWaitResult.wrSignaled);
      TAtlasSettingsMutex.Run(mName, cShortMs,
        procedure
        begin
          mRun := True;
        end);
      Assert.IsTrue(mRun);
    finally
      mRelease.SetEvent;
      mThread.WaitFor;
      mThread.Free;
    end;
  finally
    mRelease.Free;
    mHeld.Free;
  end;
end;

procedure TAtlasSettingsMutexTests.ReleasesAfterAnException;
var
  mHeld, mRelease: TEvent;
  mThread: TThread;
  mName: string;
begin
  mName := NewName;
  Assert.WillRaise(
    procedure
    begin
      TAtlasSettingsMutex.Run(mName, cLongMs,
        procedure
        begin
          TAtlasSettingsMutex.Run(mName, cLongMs,
            procedure
            begin
              raise EInvalidOpException.Create('Test');
            end);
        end);
    end, EInvalidOpException);
  mHeld := TEvent.Create(nil, True, False, '');
  mRelease := TEvent.Create(nil, True, True, '');
  try
    mThread := OtherIde(mName, mHeld, mRelease,
      procedure
      begin
      end);
    try
      Assert.IsTrue(mHeld.WaitFor(cLongMs) = TWaitResult.wrSignaled, 'ein anderer Thread bekommt die Sperre');
    finally
      mThread.WaitFor;
      mThread.Free;
    end;
  finally
    mRelease.Free;
    mHeld.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsMutexTests);

end.
