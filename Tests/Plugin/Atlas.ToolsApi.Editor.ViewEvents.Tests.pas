/// <summary>Verteilen der Ereignisse der Editorfenster.</summary>
/// <remarks>Außerhalb der IDE meldet sich kein Notifier an; die Ereignisse ruft der Test.</remarks>
unit Atlas.ToolsApi.Editor.ViewEvents.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Reihenfolge, Ansicht und Sicherung je Empfänger.</summary>
  [TestFixture]
  TAtlasEditorViewEventsTests = class
  public
    /// <summary>Jedes Ereignis erreicht nur seine Empfänger, in ihrer Reihenfolge.</summary>
    [Test]
    procedure EachEventReachesItsHandlers;
    /// <summary>Ein Fehler des einen Empfängers lässt den nächsten nicht aus.</summary>
    [Test]
    procedure FailureDoesNotStopTheNext;
    /// <summary>Die Sicherung bekommt die übergebene Prozedur selbst, nicht eine Hülle aus diesem Package (#3925).
    /// </summary>
    [Test]
    procedure PlainKeepsTheGivenProcedure;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.ViewEvents;

{ TAtlasEditorViewEventsTests }

procedure TAtlasEditorViewEventsTests.EachEventReachesItsHandlers;
var
  mEvents: TAtlasEditorViewEvents;
  mHandlers: TAtlasEditorViewHandlers;
  mSeen: string;
  mFirst, mSecond: TProc;
begin
  mSeen := '';
  mFirst :=
    procedure
    begin
      mSeen := mSeen + '1';
    end;
  mSecond :=
    procedure
    begin
      mSeen := mSeen + '2';
    end;
  mHandlers := Default(TAtlasEditorViewHandlers);
  mHandlers.Shown := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, mFirst));
  mHandlers.Activated := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, mSecond),
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, mFirst));
  mEvents := TAtlasEditorViewEvents.Create(mHandlers);
  try
    mEvents.WindowShown;
    Assert.AreEqual('1', mSeen);
    mEvents.ViewActivated(nil);
    Assert.AreEqual('121', mSeen);
    mEvents.ViewModified(nil);
    Assert.AreEqual('121', mSeen);
  finally
    mEvents.Free;
  end;
end;

procedure TAtlasEditorViewEventsTests.FailureDoesNotStopTheNext;
var
  mEvents: TAtlasEditorViewEvents;
  mHandlers: TAtlasEditorViewHandlers;
  mReached: Boolean;
  mFails: TProc;
  mNext: TFunc<IOTAEditView, TProc>;
begin
  mReached := False;
  mFails :=
    procedure
    begin
      raise EInvalidOp.Create('Absicht');
    end;
  mNext :=
    function(AView: IOTAEditView): TProc
    begin
      Result :=
        procedure
        begin
          mReached := AView = nil;
        end;
    end;
  mHandlers := Default(TAtlasEditorViewHandlers);
  mHandlers.Modified := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, mFails),
    TAtlasEditorViewHandler.ForView(TAtlasFeature.EditorCommands, mNext));
  mEvents := TAtlasEditorViewEvents.Create(mHandlers);
  try
    mEvents.ViewModified(nil);
  finally
    mEvents.Free;
  end;
  Assert.IsTrue(mReached);
end;

procedure TAtlasEditorViewEventsTests.PlainKeepsTheGivenProcedure;
var
  mHandler: TAtlasEditorViewHandler;
  mGiven, mBound: TProc;
  mCalls: Integer;
begin
  mCalls := 0;
  mGiven :=
    procedure
    begin
      Inc(mCalls);
    end;
  mHandler := TAtlasEditorViewHandler.Plain(TAtlasFeature.Unwrap, mGiven);
  mBound := mHandler.Bind(nil);
  Assert.IsTrue(PPointer(@mBound)^ = PPointer(@mGiven)^);
  mBound();
  Assert.AreEqual(1, mCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorViewEventsTests);

end.
