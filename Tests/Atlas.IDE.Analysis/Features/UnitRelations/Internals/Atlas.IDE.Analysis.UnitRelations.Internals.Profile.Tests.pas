unit Atlas.IDE.Analysis.UnitRelations.Internals.Profile.Tests;

// Abschnitt „Abhängigkeiten“ des Reiters „Atlas“ (#2654): Zeichen und Sprungziele der eingebundenen und
// verwendenden Units, Zyklus in der Zusammenfassung; nicht im Index bzw. ohne Antwort ein Hinweis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasUnitRelationsProfileTests = class
  public
    [Test]
    procedure DependenciesMarksAndTargets;
    [Test]
    procedure DependenciesNotIndexed;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Analysis.UnitRelations.Contract,
  Atlas.IDE.Analysis.UnitRelations.Internals.Profile;

function Relation(const AName, AFileName: string; ALine: Integer): TAtlasUnitRelation;
begin
  Result := Default(TAtlasUnitRelation);
  Result.Name := AName;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

{ TAtlasUnitRelationsProfileTests }

procedure TAtlasUnitRelationsProfileTests.DependenciesMarksAndTargets;
var
  mSaved: TAtlasLanguage;
  mRelations: TAtlasUnitRelations;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mRelations := Default(TAtlasUnitRelations);
    mRelations.Found := True;
    mRelations.InCycle := True;
    mRelations.CyclePath := 'A → B → A';
    mRelations.Uses_ := TAtlasUnitRelationList.Create(Relation('B', 'B.pas', 3), Relation('C', 'C.pas', 4),
      Relation('D', 'D.pas', 5));
    mRelations.Uses_[0].Cycle := True;
    mRelations.Uses_[0].InInterface := True;
    mRelations.Uses_[0].LocationFile := 'A.pas';
    mRelations.Uses_[1].Unused := True;
    mRelations.UsedBy := TAtlasUnitRelationList.Create(Relation('E', 'E.pas', -1), Relation('F', '', -1));
    mBlock := TAtlasUnitRelationsProfile.Block(mRelations, True);
    Assert.AreEqual('Dependencies', mBlock.Title);
    Assert.AreEqual('uses 3 · used by 2' + sLineBreak + 'Cycle: A → B → A', mBlock.Summary);
    Assert.AreEqual(5, Integer(Length(mBlock.Items)));
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Cycle, mBlock.Items[0].Mark);
    Assert.AreEqual('interface', mBlock.Items[0].Detail);
    Assert.AreEqual('A.pas', mBlock.Items[0].FileName);
    Assert.AreEqual(3, mBlock.Items[0].Line);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Hint, mBlock.Items[1].Mark);
    Assert.AreEqual('unused', mBlock.Items[1].Detail);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.None, mBlock.Items[2].Mark);
    Assert.AreEqual('implementation', mBlock.Items[2].Detail);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Info, mBlock.Items[3].Mark);
    Assert.AreEqual('E.pas', mBlock.Items[3].FileName);
    Assert.AreEqual(0, mBlock.Items[3].Line);
    Assert.AreEqual('', mBlock.Items[4].FileName);
    Assert.AreEqual(-1, mBlock.Items[4].Line);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasUnitRelationsProfileTests.DependenciesNotIndexed;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mBlock := TAtlasUnitRelationsProfile.Block(Default(TAtlasUnitRelations), True);
    Assert.AreEqual('The unit is not in the server index.', mBlock.Summary);
    mBlock := TAtlasUnitRelationsProfile.Block(Default(TAtlasUnitRelations), False);
    Assert.AreEqual('No answer from the Atlas server.', mBlock.Summary);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitRelationsProfileTests);

end.
