unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.StepOverview.Tests;

// Tests des Teilnehmers, der nach einem Abbruch vor dem Compile den Ablauf zeigt (#2302).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasStepOverviewParticipantTests = class
  public
    /// <summary>Die Ausgabe kommt erst nach dem Ereignis (Base schreibt seine Meldung davor) und auch dann, wenn der
    /// Teilnehmer inzwischen abgemeldet ist.</summary>
    [Test]
    procedure ShowsTheRunAfterTheEvent;
    /// <summary>Eine Ansicht, die nicht gezeigt werden soll, wird nicht ausgegeben.</summary>
    [Test]
    procedure HiddenViewIsNotShown;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.StepOverview;

/// <summary>Ansicht mit der Projektdatei als einziger Zeile; gezeigt nach AShown.</summary>
function ViewOf(AShown: Boolean): TAtlasStepViewOfFunc;
var
  mShown: Boolean;
begin
  mShown := AShown;
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasStepView
    begin
      Result := Default(TAtlasStepView);
      Result.Shown := mShown;
      SetLength(Result.Rows, 1);
      Result.Rows[0] := Default(TAtlasStepRow);
      Result.Rows[0].Name := AProject.FileName;
    end;
end;

/// <summary>Meldet AParticipant den Abbruch des Builds von Kasse und gibt ihn frei.</summary>
procedure CancelAndFree(AParticipant: TAtlasStepOverviewParticipant);
var
  mProject: TAtlasCompileProject;
begin
  try
    mProject := Default(TAtlasCompileProject);
    mProject.FileName := 'Kasse.dproj';
    AParticipant.CompileCancelled(mProject, 'Grund');
  finally
    AParticipant.Free;
  end;
end;

procedure TAtlasStepOverviewParticipantTests.ShowsTheRunAfterTheEvent;
var
  mText: string;
begin
  mText := '';
  CancelAndFree(TAtlasStepOverviewParticipant.Create(ViewOf(True),
    procedure(const AView: TAtlasStepView)
    begin
      mText := mText + AView.Rows[0].Name;
    end));
  Assert.AreEqual('', mText, 'noch im Ereignis');
  CheckSynchronize;
  Assert.AreEqual('Kasse.dproj', mText);
end;

procedure TAtlasStepOverviewParticipantTests.HiddenViewIsNotShown;
var
  mCalls: Integer;
begin
  mCalls := 0;
  CancelAndFree(TAtlasStepOverviewParticipant.Create(ViewOf(False),
    procedure(const AView: TAtlasStepView)
    begin
      Inc(mCalls);
    end));
  CheckSynchronize;
  Assert.AreEqual(0, mCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStepOverviewParticipantTests);

end.
