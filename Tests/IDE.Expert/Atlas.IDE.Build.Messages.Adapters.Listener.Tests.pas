unit Atlas.IDE.Build.Messages.Adapters.Listener.Tests;

// Hörer auf bewertete Builds (#518): reicht Meldungen, Projekt und Bewertung an den Verlauf weiter und verträgt eine
// fehlende Senke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasBuildMessagesListenerTests = class
  public
    [Test]
    procedure ForwardsTheBuildToTheSink;
    [Test]
    procedure WithoutSinkItDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.IDE.Build.Messages.Adapters.Listener;

{ TAtlasBuildMessagesListenerTests }

procedure TAtlasBuildMessagesListenerTests.ForwardsTheBuildToTheSink;
var
  mListener: IAtlasBuildVerdictListener;
  mSink: TAtlasBuildMessagesSink;
  mCount: Integer;
  mProjectFile: string;
  mSucceeded: Boolean;
  mMessage: TAtlasCompilerMessage;
  mProject: TAtlasCompileProject;
  mVerdict: TAtlasBuildVerdict;
begin
  mCount := 0;
  mProjectFile := '';
  mSucceeded := True;
  mSink :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict)
    begin
      mCount := Length(AMessages);
      mProjectFile := AProject.FileName;
      mSucceeded := AVerdict.Effective;
    end;
  mListener := TAtlasBuildMessagesListener.Create(mSink);
  mMessage := Default(TAtlasCompilerMessage);
  mMessage.Code := 'W1036';
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\App.dproj';
  mVerdict := Default(TAtlasBuildVerdict);
  mVerdict.Reason := TAtlasBuildVerdictReason.WarningsAsErrors;
  mListener.BuildEvaluated([mMessage], mProject, mVerdict);
  Assert.AreEqual(1, mCount);
  Assert.AreEqual('C:\P\App.dproj', mProjectFile);
  Assert.IsFalse(mSucceeded, 'die Bewertung kommt an');
end;

procedure TAtlasBuildMessagesListenerTests.WithoutSinkItDoesNothing;
var
  mListener: IAtlasBuildVerdictListener;
  mSink: TAtlasBuildMessagesSink;
begin
  mSink := nil;
  mListener := TAtlasBuildMessagesListener.Create(mSink);
  mListener.BuildEvaluated(nil, Default(TAtlasCompileProject), Default(TAtlasBuildVerdict));
  Assert.IsNotNull(mListener);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildMessagesListenerTests);

end.
