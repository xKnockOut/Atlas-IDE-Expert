/// <summary>Tests des Fortschritts beim Vorschlag rund um den Commit (#2587, #2589).</summary>
unit Atlas.Common.CommitMessage.Progress.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Melden mit und ohne Zuhörer, Teile einer größeren Arbeit.</summary>
  [TestFixture]
  TCommitProgressTests = class
  public
    /// <summary>Ohne Zuhörer geschieht nichts, ein Teil davon bleibt ohne.</summary>
    [Test]
    procedure WithoutListenerNothingHappens;
    /// <summary>Ein Teil zählt zu den schon fertigen Dateien und nennt die Zahl aller.</summary>
    [Test]
    procedure PartCountsIntoWhole;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CommitMessage.Progress;

{ TCommitProgressTests }

procedure TCommitProgressTests.WithoutListenerNothingHappens;
begin
  TCommitProgress.Report(nil, TCommitStage.Reading, 1, 2);
  Assert.IsFalse(Assigned(TCommitProgress.Part(nil, 1, 2)));
end;

procedure TCommitProgressTests.PartCountsIntoWhole;
var
  mHeard: string;
  mStep: TCommitStep;
begin
  mHeard := '';
  mStep :=
    procedure(AStage: TCommitStage; ADone, ATotal: Integer)
    begin
      mHeard := mHeard + Format('%d:%d/%d ', [Ord(AStage), ADone, ATotal]);
    end;
  TCommitProgress.Report(mStep, TCommitStage.Symbols, 1, 2);
  TCommitProgress.Report(TCommitProgress.Part(mStep, 5, 9), TCommitStage.Messages, 1, 4);
  Assert.AreEqual('1:1/2 2:6/9 ', mHeard);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitProgressTests);

end.
