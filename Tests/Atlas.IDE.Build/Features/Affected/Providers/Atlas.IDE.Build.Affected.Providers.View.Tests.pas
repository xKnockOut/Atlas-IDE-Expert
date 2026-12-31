unit Atlas.IDE.Build.Affected.Providers.View.Tests;

// „Betroffene bauen“ (#565), Kern: Argumente von atlas.server.groupAffected und Lesen der Antwort (Reihenfolge, Gründe,
// offene Projekte, unlesbarer Text).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasAffectedReaderTests = class
  public
    [Test]
    procedure ReadsProjectsInServerOrder;
    [Test]
    procedure ReadsEveryReason;
    [Test]
    procedure ReadsPendingAndTotal;
    [Test]
    procedure UnreadableTextIsNoAnswer;
    [Test]
    procedure ArgumentsQuotePathsAndKeepTargets;
  end;

implementation

uses
  Atlas.IDE.Build.Affected.Contract,
  Atlas.IDE.Build.Affected.Providers.View;

function Logic: IAtlasAffectedLogic;
begin
  Result := TAtlasAffectedReader.Create;
end;

function ReasonOf(const AName: string): TAtlasAffectedReason;
var
  mAnswer: TAtlasAffectedAnswer;
begin
  Assert.IsTrue(Logic.Read('{"affected":[{"reason":"' + AName + '"}]}', mAnswer), AName);
  Result := mAnswer.Projects[0].Reason;
end;

{ TAtlasAffectedReaderTests }

procedure TAtlasAffectedReaderTests.ReadsProjectsInServerOrder;
var
  mAnswer: TAtlasAffectedAnswer;
begin
  Assert.IsTrue(Logic.Read('{"affected":[{"file":"C:\\G\\Core.dproj","name":"Core","reason":"units",' +
    '"detail":"Core.Utils"},{"file":"C:\\G\\App.dproj","name":"App","reason":"dependsOn","detail":"Core"}]}',
    mAnswer));
  Assert.AreEqual(2, Integer(Length(mAnswer.Projects)));
  Assert.AreEqual('C:\G\Core.dproj', mAnswer.Projects[0].FileName);
  Assert.AreEqual('Core.Utils', mAnswer.Projects[0].Detail);
  Assert.AreEqual('App', mAnswer.Projects[1].Name);
end;

procedure TAtlasAffectedReaderTests.ReadsEveryReason;
begin
  Assert.IsTrue(ReasonOf('units') = TAtlasAffectedReason.UnitsChanged, 'units');
  Assert.IsTrue(ReasonOf('options') = TAtlasAffectedReason.OptionsChanged, 'options');
  Assert.IsTrue(ReasonOf('never') = TAtlasAffectedReason.NeverBuilt, 'never');
  Assert.IsTrue(ReasonOf('DEPENDSON') = TAtlasAffectedReason.DependsOn, 'ohne Groß-/Kleinschreibung');
  Assert.IsTrue(ReasonOf('neu') = TAtlasAffectedReason.UnitsChanged, 'unbekannt');
end;

procedure TAtlasAffectedReaderTests.ReadsPendingAndTotal;
var
  mAnswer: TAtlasAffectedAnswer;
begin
  Assert.IsTrue(Logic.Read('{"total":3,"pending":["Core","App"],"affected":[]}', mAnswer));
  Assert.AreEqual(3, mAnswer.Total);
  Assert.AreEqual(2, Integer(Length(mAnswer.Pending)));
  Assert.AreEqual('App', mAnswer.Pending[1]);
  Assert.AreEqual(0, Integer(Length(mAnswer.Projects)));
end;

procedure TAtlasAffectedReaderTests.UnreadableTextIsNoAnswer;
var
  mAnswer: TAtlasAffectedAnswer;
begin
  Assert.IsFalse(Logic.Read('', mAnswer));
  Assert.IsFalse(Logic.Read('kein json', mAnswer));
  Assert.IsFalse(Logic.Read('[1]', mAnswer));
end;

procedure TAtlasAffectedReaderTests.ArgumentsQuotePathsAndKeepTargets;
begin
  Assert.AreEqual('[{"groupFile":"C:\\G\\G.groupproj","compiler":"37.0","projects":[{"file":"A"}]}]',
    Logic.Arguments('C:\G\G.groupproj', '37.0', '[{"file":"A"}]'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAffectedReaderTests);

end.
