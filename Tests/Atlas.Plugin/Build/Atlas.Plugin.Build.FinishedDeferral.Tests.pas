unit Atlas.Plugin.Build.FinishedDeferral.Tests;

// Verschobene Senke für das Ende eines Compilerlaufs (#566): läuft erst nach dem Ereignis (CheckSynchronize), genau
// einmal und mit den Werten von damals, auch wenn der Aufrufer sie danach ändert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCompileFinishedDeferralTests = class
  public
    [Test]
    procedure TargetRunsOnlyAfterTheEvent;
    [Test]
    procedure TargetGetsTheValuesOfTheEvent;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Build.FinishedDeferral;

{ TAtlasCompileFinishedDeferralTests }

procedure TAtlasCompileFinishedDeferralTests.TargetRunsOnlyAfterTheEvent;
var
  mTarget, mSink: TAtlasCompileFinishedSink;
  mCalls: Integer;
begin
  mCalls := 0;
  mTarget :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      Inc(mCalls);
    end;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Completion, mTarget);
  mSink(nil, Default(TAtlasCompileProject), True);
  Assert.AreEqual(0, mCalls, 'im Ereignis läuft die Senke noch nicht');
  CheckSynchronize;
  Assert.AreEqual(1, mCalls);
  CheckSynchronize;
  Assert.AreEqual(1, mCalls, 'genau einmal');
end;

procedure TAtlasCompileFinishedDeferralTests.TargetGetsTheValuesOfTheEvent;
var
  mTarget, mSink: TAtlasCompileFinishedSink;
  mMessages: TArray<TAtlasCompilerMessage>;
  mProject: TAtlasCompileProject;
  mCode, mFile: string;
  mSucceeded: Boolean;
begin
  mCode := '';
  mFile := '';
  mSucceeded := True;
  mTarget :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      mCode := AMessages[0].Code;
      mFile := AProject.FileName;
      mSucceeded := ASucceeded;
    end;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Completion, mTarget);
  SetLength(mMessages, 1);
  mMessages[0] := Default(TAtlasCompilerMessage);
  mMessages[0].Code := 'F2084';
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\App.dproj';
  mSink(mMessages, mProject, False);
  mMessages := nil;
  mProject.FileName := 'C:\Q\Other.dproj';
  CheckSynchronize;
  Assert.AreEqual('F2084', mCode, 'die Meldungen von damals');
  Assert.AreEqual('C:\P\App.dproj', mFile, 'das Projekt von damals');
  Assert.IsFalse(mSucceeded, 'das Ergebnis von damals');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompileFinishedDeferralTests);

end.
