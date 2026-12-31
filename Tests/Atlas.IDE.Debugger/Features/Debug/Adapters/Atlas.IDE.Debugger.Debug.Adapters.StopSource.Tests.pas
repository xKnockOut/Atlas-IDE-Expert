unit Atlas.IDE.Debugger.Debug.Adapters.StopSource.Tests;

// Tests für den Halt an andere Module (#1873) ohne IDE: Rahmenwahl, Pfad, Exception und Stufe der Auswertung. Den
// nachgestellten Halt nutzen auch die Tests der Steuerung für KI-Assistenten.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess;

type
  /// <summary>Nachgestellter Halt; die Felder geben die Antworten vor bzw. halten den letzten Aufruf fest.</summary>
  TFakeStopAccess = class(TInterfacedObject, IAtlasDebugStopAccess)
  public
    IsStopped: Boolean;
    Count: Integer;
    Frames: TAtlasDebugFrames;
    MaxFrames: Integer;
    Resolved: string;
    ExceptionClass: string;
    ExceptionMessage: string;
    Value: string;
    ValueFails: Boolean;
    Evaluation: TAtlasVisualizerEvaluation;
    function Stopped: Boolean;
    function StopCount: Integer;
    function ReadFrames(AMax: Integer; out AFrames: TAtlasDebugFrames): Boolean;
    function Resolve(const AFileName: string): string;
    function StopException(out AExceptionClass, AMessage: string): Boolean;
    function Evaluate(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
      out AText: string): Boolean;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugStopSourceAdapterTests = class
  private
    FFake: TFakeStopAccess;
    FAccess: IAtlasDebugStopAccess;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutStopNoFrame;
    [Test]
    procedure OwnTopFrameIsCurrent;
    [Test]
    procedure FirstOwnFrameBelowLibraryIsNotCurrent;
    [Test]
    procedure KeepsFileNameWhenNotResolved;
    [Test]
    procedure NamesExceptionOfStop;
    [Test]
    procedure EvaluatesGettersOnlyOnRequest;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Debugger.Debug.Providers.CallStack,
  Atlas.IDE.Debugger.Debug.Adapters.StopSource;

function OwnFrame(const AHeader, AFileName: string; ALine: Integer): TAtlasDebugFrame;
begin
  Result := TAtlasDebugFrame.Create(AHeader, AFileName, ALine);
  Result.Own := True;
end;

function SourceOf(const AAccess: IAtlasDebugStopAccess): IAtlasDebugStopSource;
var
  mStack: IAtlasDebugCallStackLogic;
begin
  mStack := TAtlasDebugCallStackLogic.Create;
  Result := TAtlasDebugStopSourceAdapter.Create(AAccess, mStack);
end;

{ TFakeStopAccess }

function TFakeStopAccess.Stopped: Boolean;
begin
  Result := IsStopped;
end;

function TFakeStopAccess.StopCount: Integer;
begin
  Result := Count;
end;

function TFakeStopAccess.ReadFrames(AMax: Integer; out AFrames: TAtlasDebugFrames): Boolean;
begin
  MaxFrames := AMax;
  AFrames := Copy(Frames);
  Result := IsStopped and (Length(Frames) > 0);
end;

function TFakeStopAccess.Resolve(const AFileName: string): string;
begin
  Result := Resolved;
end;

function TFakeStopAccess.StopException(out AExceptionClass, AMessage: string): Boolean;
begin
  AExceptionClass := ExceptionClass;
  AMessage := ExceptionMessage;
  Result := ExceptionClass <> '';
end;

function TFakeStopAccess.Evaluate(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
  out AText: string): Boolean;
begin
  Evaluation := AEvaluation;
  AText := Value;
  Result := not ValueFails;
end;

{ TAtlasDebugStopSourceAdapterTests }

procedure TAtlasDebugStopSourceAdapterTests.Setup;
begin
  FFake := TFakeStopAccess.Create;
  FAccess := FFake;
  FFake.IsStopped := True;
end;

procedure TAtlasDebugStopSourceAdapterTests.TearDown;
begin
  FAccess := nil;
  FFake := nil;
end;

procedure TAtlasDebugStopSourceAdapterTests.WithoutStopNoFrame;
var
  mFrame: TAtlasDebugStopFrame;
begin
  FFake.IsStopped := False;
  FFake.Frames := TAtlasDebugFrames.Create(OwnFrame('Main.Run', 'Main.pas', 3));
  Assert.IsFalse(SourceOf(FAccess).StopFrame(mFrame));
end;

procedure TAtlasDebugStopSourceAdapterTests.OwnTopFrameIsCurrent;
var
  mFrame: TAtlasDebugStopFrame;
begin
  FFake.Frames := TAtlasDebugFrames.Create(OwnFrame('Main.TForm1.Save(1)', 'Main.pas', 42));
  FFake.Resolved := 'C:\P\Main.pas';
  Assert.IsTrue(SourceOf(FAccess).StopFrame(mFrame));
  Assert.IsTrue(mFrame.Current);
  Assert.AreEqual('C:\P\Main.pas', mFrame.FileName);
  Assert.AreEqual(42, mFrame.Line);
  Assert.AreEqual('Main.TForm1.Save(1)', mFrame.Header);
  Assert.AreEqual('', mFrame.ExceptionClass);
end;

procedure TAtlasDebugStopSourceAdapterTests.FirstOwnFrameBelowLibraryIsNotCurrent;
var
  mFrame: TAtlasDebugStopFrame;
begin
  FFake.Frames := TAtlasDebugFrames.Create(TAtlasDebugFrame.Create('System.SysUtils.StrToInt', 'SysUtils.pas', 7),
    OwnFrame('Main.Parse', 'Main.pas', 12));
  Assert.IsTrue(SourceOf(FAccess).StopFrame(mFrame));
  Assert.IsFalse(mFrame.Current);
  Assert.AreEqual(12, mFrame.Line);
end;

procedure TAtlasDebugStopSourceAdapterTests.KeepsFileNameWhenNotResolved;
var
  mFrame: TAtlasDebugStopFrame;
begin
  FFake.Frames := TAtlasDebugFrames.Create(OwnFrame('Main.Parse', 'Main.pas', 12));
  Assert.IsTrue(SourceOf(FAccess).StopFrame(mFrame));
  Assert.AreEqual('Main.pas', mFrame.FileName);
end;

procedure TAtlasDebugStopSourceAdapterTests.NamesExceptionOfStop;
var
  mFrame: TAtlasDebugStopFrame;
begin
  FFake.Frames := TAtlasDebugFrames.Create(OwnFrame('Main.Parse', 'Main.pas', 12));
  FFake.ExceptionClass := 'EConvertError';
  FFake.ExceptionMessage := 'keine Zahl';
  Assert.IsTrue(SourceOf(FAccess).StopFrame(mFrame));
  Assert.AreEqual('EConvertError', mFrame.ExceptionClass);
  Assert.AreEqual('keine Zahl', mFrame.ExceptionMessage);
end;

procedure TAtlasDebugStopSourceAdapterTests.EvaluatesGettersOnlyOnRequest;
var
  mText: string;
begin
  FFake.Value := '5';
  Assert.IsTrue(SourceOf(FAccess).Evaluate('FCount', False, mText));
  Assert.AreEqual('5', mText);
  Assert.IsTrue(FFake.Evaluation = TAtlasVisualizerEvaluation.Fields);
  Assert.IsTrue(SourceOf(FAccess).Evaluate('Count', True, mText));
  Assert.IsTrue(FFake.Evaluation = TAtlasVisualizerEvaluation.Properties);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugStopSourceAdapterTests);

end.
