unit Atlas.Plugin.Diagnostics.ExitWatch.Tests;

// Wache auf das Zerstören einer Komponente: Grundlage des Abbaus beim Beenden der IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExitWatchTests = class
  public
    [Test]
    procedure RunsWhenTargetIsDestroyed;
    [Test]
    procedure RunsOnlyOnce;
    [Test]
    procedure FreedWatchStaysSilent;
    [Test]
    procedure OtherComponentsDoNotCount;
    /// <summary>Ende der Anwendung: nach Terminate und während das Hauptfenster abgebaut wird, nicht beim Start ohne Hauptfenster.</summary>
    [Test]
    procedure ClosingFollowsTheMainForm;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.ExitWatch;

type
  TOpenWatch = class(TAtlasExitWatch);

  /// <summary>Hauptfenster, das beim Abbau nachfragt, wie die Finalisierung der Module.</summary>
  TAskingForm = class(TComponent)
  public
    Answer: PBoolean;
    destructor Destroy; override;
  end;

{ TAskingForm }

destructor TAskingForm.Destroy;
begin
  Answer^ := TAtlasExitWatch.Closing(False, Self);
  inherited Destroy;
end;

{ TExitWatchTests }

procedure TExitWatchTests.RunsWhenTargetIsDestroyed;
var
  mTarget: TComponent;
  mWatch: TAtlasExitWatch;
  mCalls: Integer;
begin
  mCalls := 0;
  mTarget := TComponent.Create(nil);
  mWatch := TAtlasExitWatch.Create(mTarget,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    Assert.AreEqual(0, mCalls);
    mTarget.Free;
    Assert.AreEqual(1, mCalls);
  finally
    mWatch.Free;
  end;
end;

procedure TExitWatchTests.RunsOnlyOnce;
var
  mTarget: TComponent;
  mWatch: TAtlasExitWatch;
  mCalls: Integer;
begin
  mCalls := 0;
  mTarget := TComponent.Create(nil);
  mWatch := TAtlasExitWatch.Create(mTarget,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    mTarget.Free;
    TOpenWatch(mWatch).Notification(nil, opRemove);
    Assert.AreEqual(1, mCalls);
  finally
    mWatch.Free;
  end;
end;

procedure TExitWatchTests.FreedWatchStaysSilent;
var
  mTarget: TComponent;
  mWatch: TAtlasExitWatch;
  mCalls: Integer;
begin
  mCalls := 0;
  mTarget := TComponent.Create(nil);
  try
    mWatch := TAtlasExitWatch.Create(mTarget,
      procedure
      begin
        Inc(mCalls);
      end);
    mWatch.Free;
  finally
    mTarget.Free;
  end;
  Assert.AreEqual(0, mCalls);
end;

procedure TExitWatchTests.OtherComponentsDoNotCount;
var
  mTarget, mOther: TComponent;
  mWatch: TAtlasExitWatch;
  mCalls: Integer;
begin
  mCalls := 0;
  mTarget := TComponent.Create(nil);
  mOther := TComponent.Create(nil);
  mWatch := TAtlasExitWatch.Create(mTarget,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    mOther.FreeNotification(mWatch);
    mOther.Free;
    Assert.AreEqual(0, mCalls);
  finally
    mWatch.Free;
    mTarget.Free;
  end;
end;

procedure TExitWatchTests.ClosingFollowsTheMainForm;
var
  mForm: TAskingForm;
  mClosing: Boolean;
begin
  mClosing := False;
  mForm := TAskingForm.Create(nil);
  try
    mForm.Answer := @mClosing;
    Assert.IsFalse(TAtlasExitWatch.Closing(False, mForm), 'Fenster steht');
    Assert.IsTrue(TAtlasExitWatch.Closing(True, mForm), 'Terminate');
    Assert.IsFalse(TAtlasExitWatch.Closing(False, nil), 'Start: noch kein Hauptfenster');
    Assert.IsTrue(TAtlasExitWatch.Closing(True, nil), 'Hauptfenster schon weg');
  finally
    mForm.Free;
  end;
  Assert.IsTrue(mClosing, 'im Abbau');
end;

initialization
  TDUnitX.RegisterTestFixture(TExitWatchTests);

end.
