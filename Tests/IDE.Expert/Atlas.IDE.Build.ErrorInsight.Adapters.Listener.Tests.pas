unit Atlas.IDE.Build.ErrorInsight.Adapters.Listener.Tests;

// Hörer auf beendete Compilerläufe (#567): reicht Meldungen, Projekt und das Ergebnis des Compilers an den Vergleich
// mit der Error Insight weiter, auch bei einem Lauf ohne Erfolg, und verträgt eine fehlende Senke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInsightFinishedListenerTests = class
  public
    [Test]
    procedure ForwardsTheRunToTheSink;
    [Test]
    procedure ForwardsAFailedRunWithItsResult;
    [Test]
    procedure WithoutSinkItDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ErrorInsight.Contract,
  Atlas.IDE.Build.ErrorInsight.Adapters.Listener;

{ TAtlasInsightFinishedListenerTests }

procedure TAtlasInsightFinishedListenerTests.ForwardsTheRunToTheSink;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasInsightFinishedSink;
  mCount: Integer;
  mProjectFile: string;
  mSucceeded: Boolean;
  mMessage: TAtlasCompilerMessage;
  mProject: TAtlasCompileProject;
begin
  mCount := 0;
  mProjectFile := '';
  mSucceeded := False;
  mSink :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      mCount := Length(AMessages);
      mProjectFile := AProject.FileName;
      mSucceeded := ASucceeded;
    end;
  mListener := TAtlasInsightFinishedListener.Create(mSink);
  mMessage := Default(TAtlasCompilerMessage);
  mMessage.Code := 'H2443';
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\App.dproj';
  mListener.CompileFinished([mMessage], mProject, True);
  Assert.AreEqual(1, mCount);
  Assert.AreEqual('C:\P\App.dproj', mProjectFile);
  Assert.IsTrue(mSucceeded, 'das Ergebnis des Compilers kommt an');
end;

procedure TAtlasInsightFinishedListenerTests.ForwardsAFailedRunWithItsResult;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasInsightFinishedSink;
  mSucceeded: Boolean;
  mCalls: Integer;
begin
  mSucceeded := True;
  mCalls := 0;
  mSink :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      Inc(mCalls);
      mSucceeded := ASucceeded;
    end;
  mListener := TAtlasInsightFinishedListener.Create(mSink);
  mListener.CompileFinished(nil, Default(TAtlasCompileProject), False);
  Assert.AreEqual(1, mCalls);
  Assert.IsFalse(mSucceeded, 'ein fehlgeschlagener Lauf kommt als solcher an');
end;

procedure TAtlasInsightFinishedListenerTests.WithoutSinkItDoesNothing;
var
  mListener: IAtlasCompileFinishedListener;
  mSink: TAtlasInsightFinishedSink;
begin
  mSink := nil;
  mListener := TAtlasInsightFinishedListener.Create(mSink);
  mListener.CompileFinished(nil, Default(TAtlasCompileProject), True);
  Assert.IsNotNull(mListener);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInsightFinishedListenerTests);

end.
