unit Atlas.IDE.Debugger.Debug.Hosting.ActionMessage.Tests;

// Zeile „Issue anlegen …“ der Meldungsansicht (#2643): Der Doppelklick führt die Aktion erst aus, wenn die
// Meldungsansicht ihn verarbeitet hat; eine Aktion, die die Zeile selbst entfernt, darf das.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugActionMessageTests = class
  public
    [Test]
    procedure ActionRunsAfterTheDoubleClick;
    [Test]
    procedure ActionMayRemoveItsLine;
    [Test]
    procedure SingleClickDoesNothing;
    [Test]
    procedure NothingRunsAfterTheModuleEnded;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.ActionMessage,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

{ TAtlasDebugActionMessageTests }

procedure TAtlasDebugActionMessageTests.ActionRunsAfterTheDoubleClick;
var
  mMark: IAtlasDebugLifeMark;
  mLine: IOTACustomMessage100;
  mCount: Integer;
  mDefault: Boolean;
begin
  mCount := 0;
  mMark := TAtlasDebugLifeMark.Create;
  mLine := TAtlasDebugActionMessage.Create(mMark, 'Issue anlegen …',
    procedure
    begin
      Inc(mCount);
    end);
  mDefault := True;
  mLine.GotoSource(mDefault);
  Assert.IsFalse(mDefault, 'die IDE öffnet nichts selbst');
  Assert.AreEqual(0, mCount, 'die Meldungsansicht ist noch im Doppelklick');
  CheckSynchronize;
  Assert.AreEqual(1, mCount);
end;

procedure TAtlasDebugActionMessageTests.ActionMayRemoveItsLine;
var
  mMark: IAtlasDebugLifeMark;
  mLine: IOTACustomMessage100;
  mDefault: Boolean;
begin
  mMark := TAtlasDebugLifeMark.Create;
  mLine := TAtlasDebugActionMessage.Create(mMark, 'Issue anlegen …',
    procedure
    begin
      mLine := nil;
    end);
  mDefault := True;
  mLine.GotoSource(mDefault);
  Assert.IsTrue(mLine <> nil, 'die Zeile lebt noch, solange die Meldungsansicht sie benutzt');
  CheckSynchronize;
  Assert.IsTrue(mLine = nil);
end;

procedure TAtlasDebugActionMessageTests.SingleClickDoesNothing;
var
  mMark: IAtlasDebugLifeMark;
  mLine: IOTACustomMessage100;
  mCount: Integer;
  mDefault: Boolean;
begin
  mCount := 0;
  mMark := TAtlasDebugLifeMark.Create;
  mLine := TAtlasDebugActionMessage.Create(mMark, 'Issue anlegen …',
    procedure
    begin
      Inc(mCount);
    end);
  mDefault := True;
  mLine.TrackSource(mDefault);
  CheckSynchronize;
  Assert.IsFalse(mDefault);
  Assert.AreEqual(0, mCount);
end;

procedure TAtlasDebugActionMessageTests.NothingRunsAfterTheModuleEnded;
var
  mMark: IAtlasDebugLifeMark;
  mLine: IOTACustomMessage100;
  mCount: Integer;
  mDefault: Boolean;
begin
  mCount := 0;
  mMark := TAtlasDebugLifeMark.Create;
  mLine := TAtlasDebugActionMessage.Create(mMark, 'Issue anlegen …',
    procedure
    begin
      Inc(mCount);
    end);
  mDefault := True;
  mLine.GotoSource(mDefault);
  mMark.Finish;
  CheckSynchronize;
  Assert.AreEqual(0, mCount, 'die Zeile überlebt das Modul, ihre Aktion nicht');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugActionMessageTests);

end.
