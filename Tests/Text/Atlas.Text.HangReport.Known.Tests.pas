unit Atlas.Text.HangReport.Known.Tests;

// Tests für Atlas.Text.HangReport.Known (#3636): known-hangs.json (Format 1) laden und prüfen. Eine kaputte Datei
// ergibt keine Ausnahme, sondern Valid = False mit einem Grund; die Auswertung läuft dann ohne Urteile.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangKnownTests = class
  public
    [Test]
    procedure ReadsAllFields;
    [Test]
    procedure OriginDefaultsToAtlas;
    [Test]
    procedure ReadsIdeEntryWithModule;
    [Test]
    procedure ModuleKeyDropsExtensionVersionAndCase;
    [Test]
    procedure IgnoresUnknownKeys;
    [Test]
    procedure EmptyTextIsMissingFile;
    [Test]
    procedure BrokenJsonIsInvalid;
    [Test]
    procedure WrongFormatIsInvalid;
    [Test]
    procedure MissingListIsInvalid;
    [Test]
    procedure MissingIdIsInvalid;
    [Test]
    procedure DuplicateIdIsInvalid;
    [Test]
    procedure EntryWithoutCriteriaIsInvalid;
    [Test]
    procedure UnknownOriginIsInvalid;
    [Test]
    procedure InvalidFixedInIsInvalid;
    [Test]
    procedure FixedInOnlyForAtlasEntries;
    [Test]
    procedure InvalidIssueIsInvalid;
    [Test]
    procedure MissingTextIsInvalid;
    [Test]
    procedure RoutinesMustBeStrings;
    [Test]
    procedure ProblemNamesTheEntry;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Known;

const
  cEntry =
    '{"id":"unit-relations","origin":"atlas","activity":"Unit-Beziehungen","routines":["TUnitRelations.Expand",' +
    '"TUnitRelations.Build"],"issue":3603,"fixedIn":"2.4.0","title":"Unit-Beziehungen","titleEn":"Unit relations",' +
    '"explanation":"Legte alle Ebenen auf einmal an.","explanationEn":"Created all levels at once."}';
  cIdeEntry =
    '{"id":"ide-menu","origin":"ide","module":"VclActnBand290.bpl","title":"Menü","titleEn":"Menu",' +
    '"explanation":"Ein offenes Menü.","explanationEn":"An open menu."}';

function File_(const AEntries: string; AFormat: Integer = 1): string;
begin
  Result := '{"format":' + IntToStr(AFormat) + ',"hangs":[' + AEntries + ']}';
end;

/// <summary>Ein Eintrag mit AKey durch AReplacement ersetzt (Text-Ersetzung im Beispieleintrag).</summary>
function Entry(const AFrom, ATo: string): string;
begin
  Result := StringReplace(cEntry, AFrom, ATo, []);
end;

procedure THangKnownTests.ReadsAllFields;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse(File_(cEntry));
  Assert.IsTrue(mKnown.Valid, mKnown.Problem);
  Assert.AreEqual('', mKnown.Problem);
  Assert.AreEqual(1, Integer(Length(mKnown.Items)));
  Assert.AreEqual('unit-relations', mKnown.Items[0].Id);
  Assert.AreEqual<THangOrigin>(THangOrigin.Atlas, mKnown.Items[0].Origin);
  Assert.AreEqual('Unit-Beziehungen', mKnown.Items[0].Activity);
  Assert.AreEqual(2, Integer(Length(mKnown.Items[0].Routines)));
  Assert.AreEqual('TUnitRelations.Build', mKnown.Items[0].Routines[1]);
  Assert.AreEqual(3603, mKnown.Items[0].Issue);
  Assert.AreEqual('2.4.0', mKnown.Items[0].FixedIn);
  Assert.AreEqual('Unit relations', mKnown.Items[0].TitleEn);
  Assert.AreEqual('Legte alle Ebenen auf einmal an.', mKnown.Items[0].ExplanationDe);
  Assert.AreEqual('Created all levels at once.', mKnown.Items[0].ExplanationEn);
end;

procedure THangKnownTests.OriginDefaultsToAtlas;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse(File_(Entry('"origin":"atlas",', '')));
  Assert.IsTrue(mKnown.Valid, mKnown.Problem);
  Assert.AreEqual<THangOrigin>(THangOrigin.Atlas, mKnown.Items[0].Origin);
end;

procedure THangKnownTests.ReadsIdeEntryWithModule;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse(File_(cIdeEntry));
  Assert.IsTrue(mKnown.Valid, mKnown.Problem);
  Assert.AreEqual<THangOrigin>(THangOrigin.Ide, mKnown.Items[0].Origin);
  Assert.AreEqual('vclactnband', mKnown.Items[0].Module);
  Assert.AreEqual(0, mKnown.Items[0].Issue);
  Assert.AreEqual('', mKnown.Items[0].FixedIn);
end;

procedure THangKnownTests.ModuleKeyDropsExtensionVersionAndCase;
begin
  Assert.AreEqual('vclactnband', TKnownHangsFile.ModuleKey('vclactnband290.bpl'));
  Assert.AreEqual('vclactnband', TKnownHangsFile.ModuleKey('VclActnBand'));
  Assert.AreEqual('user32', TKnownHangsFile.ModuleKey('user32.dll'));
  Assert.AreEqual('atlas.ide.base', TKnownHangsFile.ModuleKey('Atlas.IDE.Base370.bpl'));
  Assert.AreEqual('<modul>', TKnownHangsFile.ModuleKey('<modul>'));
  Assert.AreEqual('', TKnownHangsFile.ModuleKey(''));
end;

procedure THangKnownTests.IgnoresUnknownKeys;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse('{"format":1,"zusatz":true,"hangs":[' +
    Entry('"issue":3603', '"issue":3603,"x":1') + ']}');
  Assert.IsTrue(mKnown.Valid, mKnown.Problem);
end;

procedure THangKnownTests.EmptyTextIsMissingFile;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse('');
  Assert.IsFalse(mKnown.Valid);
  Assert.AreNotEqual('', mKnown.Problem);
  Assert.AreEqual(0, Integer(Length(mKnown.Items)));
end;

procedure THangKnownTests.BrokenJsonIsInvalid;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse('{"format":1,"hangs":[');
  Assert.IsFalse(mKnown.Valid);
  Assert.AreNotEqual('', mKnown.Problem);
end;

procedure THangKnownTests.WrongFormatIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(cEntry, 2)).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse('{"hangs":[' + cEntry + ']}').Valid);
end;

procedure THangKnownTests.MissingListIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse('{"format":1}').Valid);
  Assert.IsFalse(TKnownHangsFile.Parse('{"format":1,"hangs":"x"}').Valid);
end;

procedure THangKnownTests.MissingIdIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"id":"unit-relations",', ''))).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('unit-relations', 'Hat Leerzeichen'))).Valid);
end;

procedure THangKnownTests.DuplicateIdIsInvalid;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse(File_(cEntry + ',' + cEntry));
  Assert.IsFalse(mKnown.Valid);
  Assert.Contains(mKnown.Problem, 'unit-relations');
end;

procedure THangKnownTests.EntryWithoutCriteriaIsInvalid;
var
  mText: string;
begin
  mText := Entry('"activity":"Unit-Beziehungen","routines":["TUnitRelations.Expand",' +
    '"TUnitRelations.Build"],', '');
  Assert.IsFalse(TKnownHangsFile.Parse(File_(mText)).Valid);
end;

procedure THangKnownTests.UnknownOriginIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"origin":"atlas"', '"origin":"sonstwo"'))).Valid);
end;

procedure THangKnownTests.InvalidFixedInIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"fixedIn":"2.4.0"', '"fixedIn":"bald"'))).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"fixedIn":"2.4.0"', '"fixedIn":240'))).Valid);
end;

procedure THangKnownTests.FixedInOnlyForAtlasEntries;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"origin":"atlas"', '"origin":"ide"'))).Valid);
end;

procedure THangKnownTests.InvalidIssueIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"issue":3603', '"issue":-4'))).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"issue":3603', '"issue":"drei"'))).Valid);
end;

procedure THangKnownTests.MissingTextIsInvalid;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"titleEn":"Unit relations",', ''))).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"explanation":"Legte alle Ebenen auf einmal an.",',
    ''))).Valid);
end;

procedure THangKnownTests.RoutinesMustBeStrings;
begin
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"TUnitRelations.Build"', '7'))).Valid);
  Assert.IsFalse(TKnownHangsFile.Parse(File_(Entry('"routines":["TUnitRelations.Expand",' +
    '"TUnitRelations.Build"]', '"routines":"TUnitRelations.Expand"'))).Valid);
end;

procedure THangKnownTests.ProblemNamesTheEntry;
var
  mKnown: TKnownHangs;
begin
  mKnown := TKnownHangsFile.Parse(File_(cIdeEntry + ',' + Entry('"origin":"atlas"', '"origin":"x"')));
  Assert.IsFalse(mKnown.Valid);
  Assert.Contains(mKnown.Problem, 'hangs[1]');
end;

initialization
  TDUnitX.RegisterTestFixture(THangKnownTests);

end.
