unit Atlas.IDE.Build.Rebuild.Adapters.Participant.Tests;

// Teilnehmer des sauberen Neubaus (#569): Jedes Ereignis erreicht den Ablauf mit dem ergänzten Projekt, und seine
// Antwort (Abbruch, Grund) kommt unverändert zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRebuildParticipantTests = class
  public
    [Test]
    procedure CancelReturnsAnswerAndReasonOfTheFlow;
    [Test]
    procedure EveryEventCarriesTheResolvedProject;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.IDE.Build.Rebuild.Contract,
  Atlas.IDE.Build.Rebuild.Adapters.Participant;

type
  /// <summary>Ablauf, der seine Aufrufe als Text mitschreibt.</summary>
  TFakeRebuild = class(TInterfacedObject, IAtlasRebuild)
  public
    Log: string;
    Cancel: Boolean;
    procedure Poll(const AProject: TAtlasCompileProject);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    procedure CompileCancelled(const AProject: TAtlasCompileProject);
    procedure Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
  end;

procedure TFakeRebuild.Poll(const AProject: TAtlasCompileProject);
begin
  Log := Log + 'poll:' + AProject.Platform + ';';
end;

function TFakeRebuild.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  Log := Log + 'cancel:' + AProject.Platform + ';';
  AReason := 'Grund';
  Result := Cancel;
end;

procedure TFakeRebuild.CompileCancelled(const AProject: TAtlasCompileProject);
begin
  Log := Log + 'cancelled:' + AProject.Platform + ';';
end;

procedure TFakeRebuild.Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  if ASucceeded then
  begin
    Log := Log + 'ok:' + AProject.Platform + ';';
  end
  else
  begin
    Log := Log + 'failed:' + AProject.Platform + ';';
  end;
end;

function Resolved(const AProject: TAtlasCompileProject): TAtlasCompileProject;
begin
  Result := AProject;
  Result.Platform := 'Win64';
end;

{ TAtlasRebuildParticipantTests }

procedure TAtlasRebuildParticipantTests.CancelReturnsAnswerAndReasonOfTheFlow;
var
  mFake: TFakeRebuild;
  mRebuild: IAtlasRebuild;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
begin
  mFake := TFakeRebuild.Create;
  mRebuild := mFake;
  mParticipant := TAtlasRebuildParticipant.Create(mRebuild, Resolved);
  Assert.IsFalse(mParticipant.CancelCompile(Default(TAtlasCompileProject), mReason));
  mFake.Cancel := True;
  Assert.IsTrue(mParticipant.CancelCompile(Default(TAtlasCompileProject), mReason));
  Assert.AreEqual('Grund', mReason);
end;

procedure TAtlasRebuildParticipantTests.EveryEventCarriesTheResolvedProject;
var
  mFake: TFakeRebuild;
  mRebuild: IAtlasRebuild;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
begin
  mFake := TFakeRebuild.Create;
  mRebuild := mFake;
  mParticipant := TAtlasRebuildParticipant.Create(mRebuild, Resolved);
  mParticipant.CancelCompile(Default(TAtlasCompileProject), mReason);
  mParticipant.CompileCancelled(Default(TAtlasCompileProject), '');
  mParticipant.ProjectFinished(Default(TAtlasCompileProject), True, 0);
  mParticipant.ProjectFinished(Default(TAtlasCompileProject), False, 0);
  Assert.AreEqual('cancel:Win64;cancelled:Win64;ok:Win64;failed:Win64;', mFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRebuildParticipantTests);

end.
