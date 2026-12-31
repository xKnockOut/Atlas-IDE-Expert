unit Atlas.IDE.Build.GroupOrder.Adapters.Participant.Tests;

// Teilnehmer „Kompilierreihenfolge“ (#557), ohne IDE: prüft nur bei Make und Build der Gruppe und nur mit
// eingeschalteter Einstellung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasGroupOrderParticipantTests = class
  private
    /// <summary>Wie oft der Beginn eines Gruppenlaufs der Art AKind die Prüfung anstößt.</summary>
    function ChecksFor(AWanted: Boolean; AKind: TAtlasCompileKind): Integer;
  public
    /// <summary>Make und Build der Gruppe stoßen je eine Prüfung an.</summary>
    [Test]
    procedure MakeAndBuildAreChecked;
    /// <summary>Prüfläufe und Bereinigen bauen nichts: keine Prüfung.</summary>
    [Test]
    procedure OtherKindsAreIgnored;
    /// <summary>Ausgeschaltete Einstellung: keine Prüfung.</summary>
    [Test]
    procedure SwitchedOffChecksNothing;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.IDE.Build.GroupOrder.Adapters.Participant;

function TAtlasGroupOrderParticipantTests.ChecksFor(AWanted: Boolean; AKind: TAtlasCompileKind): Integer;
var
  mParticipant: IAtlasCompileParticipant;
  mCount: Integer;
begin
  mCount := 0;
  mParticipant := TAtlasGroupOrderParticipant.Create(
    function: Boolean
    begin
      Result := AWanted;
    end,
    procedure
    begin
      Inc(mCount);
    end);
  mParticipant.GroupStarted(AKind);
  Result := mCount;
end;

procedure TAtlasGroupOrderParticipantTests.MakeAndBuildAreChecked;
begin
  Assert.AreEqual(1, ChecksFor(True, TAtlasCompileKind.Make));
  Assert.AreEqual(1, ChecksFor(True, TAtlasCompileKind.Build));
end;

procedure TAtlasGroupOrderParticipantTests.OtherKindsAreIgnored;
begin
  Assert.AreEqual(0, ChecksFor(True, TAtlasCompileKind.Check));
  Assert.AreEqual(0, ChecksFor(True, TAtlasCompileKind.Clean));
end;

procedure TAtlasGroupOrderParticipantTests.SwitchedOffChecksNothing;
begin
  Assert.AreEqual(0, ChecksFor(False, TAtlasCompileKind.Make));
end;

end.
