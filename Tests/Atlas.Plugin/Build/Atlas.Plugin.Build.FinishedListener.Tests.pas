unit Atlas.Plugin.Build.FinishedListener.Tests;

// Hörer auf beendete Compilerläufe (#566): reicht Meldungen, Projekt und das Ergebnis des Compilers an die Senke
// weiter, auch bei einem Lauf ohne Erfolg, und verträgt eine fehlende Senke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCompileFinishedForwarderTests = class
  public
    [Test]
    procedure ForwardsTheRunToTheSink;
    [Test]
    procedure ForwardsASuccessfulRunWithItsResult;
    [Test]
    procedure WithoutSinkItDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedListener;

{ TAtlasCompileFinishedForwarderTests }

procedure TAtlasCompileFinishedForwarderTests.ForwardsTheRunToTheSink;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasCompileFinishedSink;
  mCount: Integer;
  mProjectFile, mCode: string;
  mSucceeded: Boolean;
  mMessage: TAtlasCompilerMessage;
  mProject: TAtlasCompileProject;
begin
  mCount := 0;
  mProjectFile := '';
  mCode := '';
  mSucceeded := True;
  mSink :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      mCount := Length(AMessages);
      mCode := AMessages[0].Code;
      mProjectFile := AProject.FileName;
      mSucceeded := ASucceeded;
    end;
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  mMessage := Default(TAtlasCompilerMessage);
  mMessage.Code := 'F2084';
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\App.dproj';
  mListener.CompileFinished(TArray<TAtlasCompilerMessage>.Create(mMessage), mProject, False);
  Assert.AreEqual(1, mCount);
  Assert.AreEqual('F2084', mCode);
  Assert.AreEqual('C:\P\App.dproj', mProjectFile);
  Assert.IsFalse(mSucceeded, 'das Ergebnis des Compilers kommt an');
end;

procedure TAtlasCompileFinishedForwarderTests.ForwardsASuccessfulRunWithItsResult;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasCompileFinishedSink;
  mSucceeded: Boolean;
  mCalls: Integer;
begin
  mSucceeded := False;
  mCalls := 0;
  mSink :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      Inc(mCalls);
      mSucceeded := ASucceeded;
    end;
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  mListener.CompileFinished(nil, Default(TAtlasCompileProject), True);
  Assert.AreEqual(1, mCalls);
  Assert.IsTrue(mSucceeded, 'ein erfolgreicher Lauf kommt als solcher an');
end;

procedure TAtlasCompileFinishedForwarderTests.WithoutSinkItDoesNothing;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasCompileFinishedSink;
begin
  mSink := nil;
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  mListener.CompileFinished(nil, Default(TAtlasCompileProject), True);
  Assert.IsNotNull(mListener);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompileFinishedForwarderTests);

end.
