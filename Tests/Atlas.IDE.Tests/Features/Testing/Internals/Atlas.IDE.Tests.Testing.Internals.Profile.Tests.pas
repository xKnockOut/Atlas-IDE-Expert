unit Atlas.IDE.Tests.Testing.Internals.Profile.Tests;

// Abschnitt „Tests“ des Reiters „Atlas“ (#2654): Titel mit getesteten Methoden, je Methode Zahl und Stand der
// Tests mit Zeichen und Sprungziel, Knopf nur mit Tests; Hinweise für Testunits, ohne Methoden und ohne Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsProfileTests = class
  public
    [Test]
    procedure ItemsPerMethod;
    [Test]
    procedure MarksFollowTally;
    [Test]
    procedure TestUnitOnlyANote;
    [Test]
    procedure WithoutAnswerANote;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy,
  Atlas.IDE.Tests.Testing.Internals.Profile;

function Tally(ATotal, APassed, AFailed: Integer): TAtlasTestTally;
begin
  Result := Default(TAtlasTestTally);
  Result.Total := ATotal;
  Result.Ran := APassed + AFailed;
  Result.Passed := APassed;
  Result.Failed := AFailed;
end;

function Method(const AName: string; ALine, ATests: Integer): TAtlasCoveredMethod;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasCoveredMethod);
  Result.Name := AName;
  Result.Line := ALine;
  Result.Character := 2;
  SetLength(Result.Tests, ATests);
  for mIndex := 0 to ATests - 1 do
  begin
    Result.Tests[mIndex] := Default(TAtlasCoveredTest);
    Result.Tests[mIndex].Name := 'Demo.Tests.TFooTests.Case' + Char(Ord('A') + mIndex);
    Result.Tests[mIndex].FileName := 'Demo.Tests.pas';
  end;
end;

{ TAtlasTestsProfileTests }

procedure TAtlasTestsProfileTests.ItemsPerMethod;
var
  mSaved: TAtlasLanguage;
  mUnit: TAtlasCoveredUnit;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mUnit := Default(TAtlasCoveredUnit);
    mUnit.Methods := TArray<TAtlasCoveredMethod>.Create(Method('TFoo.Load', 40, 3), Method('TFoo.Save', 80, 0));
    mBlock := TAtlasTestsProfile.Block(mUnit, TArray<TAtlasTestTally>.Create(Tally(3, 3, 0), Tally(0, 0, 0)), True);
    Assert.AreEqual('Tests (1 of 2 methods tested)', mBlock.Title);
    Assert.AreEqual(2, Integer(Length(mBlock.Items)));
    Assert.AreEqual('TFoo.Load', mBlock.Items[0].Text);
    Assert.AreEqual('3 tests · passed', mBlock.Items[0].Detail);
    Assert.AreEqual(40, mBlock.Items[0].Line);
    Assert.AreEqual(2, mBlock.Items[0].Character);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Passed, mBlock.Items[0].Mark);
    Assert.AreEqual('no test', mBlock.Items[1].Detail);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Hint, mBlock.Items[1].Mark);
    Assert.AreEqual('Run the unit''s tests', mBlock.ActionCaption);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasTestsProfileTests.MarksFollowTally;
var
  mStale: TAtlasTestTally;
begin
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Failed, TAtlasTestsProfile.MarkOf(Tally(2, 1, 1)));
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.None, TAtlasTestsProfile.MarkOf(Tally(2, 0, 0)));
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Passed, TAtlasTestsProfile.MarkOf(Tally(1, 1, 0)));
  mStale := Tally(1, 1, 0);
  mStale.Stale := 1;
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.None, TAtlasTestsProfile.MarkOf(mStale));
end;

procedure TAtlasTestsProfileTests.TestUnitOnlyANote;
var
  mUnit: TAtlasCoveredUnit;
  mBlock: TAtlasUnitProfileBlock;
begin
  mUnit := Default(TAtlasCoveredUnit);
  mUnit.IsTestUnit := True;
  mBlock := TAtlasTestsProfile.Block(mUnit, nil, True);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
  Assert.AreNotEqual('', mBlock.Summary);
  Assert.AreEqual('', mBlock.ActionCaption);
end;

procedure TAtlasTestsProfileTests.WithoutAnswerANote;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.German;
    mBlock := TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, False);
    Assert.AreEqual('Keine Antwort des Atlas-Servers.', mBlock.Summary);
    mBlock := TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, True);
    Assert.AreEqual('Keine Methoden.', mBlock.Summary);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsProfileTests);

end.
