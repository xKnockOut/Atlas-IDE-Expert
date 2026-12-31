unit Atlas.IDE.Build.ProjectOptions.Internals.Values.Tests;

// Projektoptionen bearbeiten (#3875), Kern: Werteart einer Option, Normalisieren und Prüfen der Eingabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionValuesTests = class
  public
    [Test]
    procedure TrueFalseIsYesNo;
    [Test]
    procedure KnownEnumIsChoiceWithValues;
    [Test]
    procedure SearchPathIsPath;
    [Test]
    procedure ListNormalizeDropsEmptyAndTrims;
    [Test]
    procedure YesNoRejectsOtherText;
    [Test]
    procedure ChoiceRejectsUnknownValue;
    [Test]
    procedure EmptyTextIsValid;
    [Test]
    procedure PlainNameIsText;
    [Test]
    procedure WarningOptionAcceptsError;
    [Test]
    procedure AlignmentAndBuildTypeAreChoices;
    [Test]
    procedure SinglePathIsOnlyTrimmed;
    [Test]
    procedure SingleLetterSwitchIsYesNo;
    [Test]
    procedure ChoiceNormalizesToTableSpelling;
    [Test]
    procedure YesNoNormalizesToLowerCase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Internals.Values;

{ TAtlasProjectOptionValuesTests }

procedure TAtlasProjectOptionValuesTests.TrueFalseIsYesNo;
begin
  Assert.AreEqual(Ord(TAtlasOptionValueKind.YesNo),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_Optimize', False, 'True')));
  Assert.AreEqual(Ord(TAtlasOptionValueKind.YesNo),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_Optimize', False, 'false')));
end;

procedure TAtlasProjectOptionValuesTests.KnownEnumIsChoiceWithValues;
var
  mChoices: TArray<string>;
begin
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Choice),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_DebugInformation', False, '2')));
  mChoices := TAtlasProjectOptionValues.Choices('DCC_DebugInformation');
  Assert.AreEqual('0,1,2', string.Join(',', mChoices));
end;

procedure TAtlasProjectOptionValuesTests.SearchPathIsPath;
begin
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Path),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_UnitSearchPath', True, 'a;b')));
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Path),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_DcuOutput', False, '.\$(Platform)')));
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Path),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_BplOutputDir', False, '')));
end;

procedure TAtlasProjectOptionValuesTests.ListNormalizeDropsEmptyAndTrims;
begin
  Assert.AreEqual(Ord(TAtlasOptionValueKind.List),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_Define', True, 'DEBUG;X')));
  Assert.AreEqual('a;b', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.List, ' a; ;b '));
  Assert.AreEqual('a;b', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.Path, ' a; ;b '));
end;

procedure TAtlasProjectOptionValuesTests.YesNoRejectsOtherText;
var
  mError: string;
begin
  Assert.IsFalse(TAtlasProjectOptionValues.Validate(TAtlasOptionValueKind.YesNo, 'DCC_Optimize', 'vielleicht',
    mError));
  Assert.AreEqual('true; false', mError);
  Assert.IsTrue(TAtlasProjectOptionValues.Validate(TAtlasOptionValueKind.YesNo, 'DCC_Optimize', 'TRUE', mError));
  Assert.AreEqual('', mError);
end;

procedure TAtlasProjectOptionValuesTests.ChoiceRejectsUnknownValue;
var
  mError: string;
begin
  Assert.IsFalse(TAtlasProjectOptionValues.Validate(TAtlasOptionValueKind.Choice, 'DCC_DebugInformation', '7',
    mError));
  Assert.AreEqual('0; 1; 2', mError);
  Assert.IsTrue(TAtlasProjectOptionValues.Validate(TAtlasOptionValueKind.Choice, 'DCC_DebugInformation', '1',
    mError));
end;

procedure TAtlasProjectOptionValuesTests.EmptyTextIsValid;
var
  mError: string;
  mKind: TAtlasOptionValueKind;
begin
  for mKind := Low(TAtlasOptionValueKind) to High(TAtlasOptionValueKind) do
  begin
    Assert.IsTrue(TAtlasProjectOptionValues.Validate(mKind, 'DCC_DebugInformation', '', mError));
    Assert.AreEqual('', TAtlasProjectOptionValues.Normalize(mKind, ''));
  end;
end;

procedure TAtlasProjectOptionValuesTests.PlainNameIsText;
begin
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Text),
    Ord(TAtlasProjectOptionValues.KindOf('VerInfo_Keys', False, 'CompanyName=')));
  Assert.AreEqual('  x ', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.Text, '  x '));
end;

procedure TAtlasProjectOptionValuesTests.WarningOptionAcceptsError;
var
  mError: string;
begin
  // Vor der Ja/Nein-Erkennung: Der Beispielwert true macht eine Warnungsoption nicht zu Ja/Nein.
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Choice),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_SYMBOL_PLATFORM', False, 'true')));
  Assert.AreEqual('true,false,error', string.Join(',', TAtlasProjectOptionValues.Choices('DCC_IMPLICIT_STRING_CAST')));
  Assert.IsTrue(TAtlasProjectOptionValues.Validate(TAtlasOptionValueKind.Choice, 'DCC_SYMBOL_PLATFORM', 'error',
    mError));
  Assert.AreEqual(0, Integer(Length(TAtlasProjectOptionValues.Choices('DCC_Optimize'))));
end;

procedure TAtlasProjectOptionValuesTests.AlignmentAndBuildTypeAreChoices;
begin
  Assert.AreEqual('1,2,4,8,16', string.Join(',', TAtlasProjectOptionValues.Choices('DCC_Alignment')));
  Assert.AreEqual('Debug,Release', string.Join(',', TAtlasProjectOptionValues.Choices('BT_BuildType')));
end;

procedure TAtlasProjectOptionValuesTests.SingleLetterSwitchIsYesNo;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasProjectOptionValues.Choices('DCC_E'))));
  Assert.AreEqual(Ord(TAtlasOptionValueKind.YesNo),
    Ord(TAtlasProjectOptionValues.KindOf('DCC_E', False, 'false')));
end;

procedure TAtlasProjectOptionValuesTests.ChoiceNormalizesToTableSpelling;
begin
  Assert.AreEqual('error', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.Choice, ' ERROR ',
    'DCC_SYMBOL_PLATFORM'));
  Assert.AreEqual('Release', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.Choice, 'release',
    'BT_BuildType'));
end;

procedure TAtlasProjectOptionValuesTests.SinglePathIsOnlyTrimmed;
begin
  Assert.AreEqual('.\$(Platform)\out', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.Path,
    ' .\$(Platform)\out '));
end;

procedure TAtlasProjectOptionValuesTests.YesNoNormalizesToLowerCase;
begin
  Assert.AreEqual('true', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.YesNo, ' True '));
  Assert.AreEqual('false', TAtlasProjectOptionValues.Normalize(TAtlasOptionValueKind.YesNo, 'FALSE'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectOptionValuesTests);

end.
