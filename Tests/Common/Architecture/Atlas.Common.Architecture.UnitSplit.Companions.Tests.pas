unit Atlas.Common.Architecture.UnitSplit.Companions.Tests;

// Tests der Begleitdateien von „Unit aufteilen“ (#3851): Einträge der Ausgangsunit in anderen Projekt- und
// Listendateien werden für jede neue Unit nachgebildet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnitSplitCompanionsTests = class
  private
    FNew: TArray<string>;
    function Apply(const AFileName, AText: string; out AResult: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CopiesDprlineForEachNewUnit;
    [Test]
    procedure KeepsSemicolonOnLastCopy;
    [Test]
    procedure CopiesDccReferenceInDproj;
    [Test]
    procedure CopiesExactLineInTextList;
    [Test]
    procedure IgnoresLongerUnitNames;
    [Test]
    procedure IgnoresTextListLinesWithMoreContent;
    [Test]
    procedure KeepsLineBreakOfFile;
    [Test]
    procedure SkipsFileThatAlreadyHasNewUnit;
    [Test]
    procedure IsEditableOnlyForProjectAndListFiles;
    [Test]
    procedure CountsMentionsInOtherFiles;
    [Test]
    procedure ReferenceWithFormGetsPlainCopies;
    [Test]
    procedure FormCommentStaysWithSourceUnit;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Architecture.UnitSplit.Companions;

const
  cBreak = #13#10;

procedure TUnitSplitCompanionsTests.Setup;
begin
  FNew := ['Probe.Beta', 'Probe.Gamma'];
end;

procedure TUnitSplitCompanionsTests.TearDown;
begin
  FNew := nil;
end;

function TUnitSplitCompanionsTests.Apply(const AFileName, AText: string; out AResult: string): Boolean;
var
  mEdits: TArray<TTextEdit>;
begin
  Result := TUnitSplitCompanions.Edits(AFileName, AText, 'Probe', FNew, mEdits);
  AResult := TTextChanges.Apply(AText, mEdits);
end;

procedure TUnitSplitCompanionsTests.CopiesDprlineForEachNewUnit;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Tests.dpr', 'uses' + cBreak + '  Probe in ''..\Src\Probe.pas'',' + cBreak +
    '  Other in ''Other.pas'',' + cBreak + '  Last in ''Last.pas'';' + cBreak, mText));
  Assert.AreEqual('uses' + cBreak + '  Probe in ''..\Src\Probe.pas'',' + cBreak +
    '  Probe.Beta in ''..\Src\Probe.Beta.pas'',' + cBreak + '  Probe.Gamma in ''..\Src\Probe.Gamma.pas'',' + cBreak +
    '  Other in ''Other.pas'',' + cBreak + '  Last in ''Last.pas'';' + cBreak, mText);
end;

procedure TUnitSplitCompanionsTests.KeepsSemicolonOnLastCopy;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Tests.dpr', 'uses' + cBreak + '  Probe in ''Probe.pas'';' + cBreak, mText));
  Assert.AreEqual('uses' + cBreak + '  Probe in ''Probe.pas'',' + cBreak + '  Probe.Beta in ''Probe.Beta.pas'',' +
    cBreak + '  Probe.Gamma in ''Probe.Gamma.pas'';' + cBreak, mText);
end;

procedure TUnitSplitCompanionsTests.CopiesDccReferenceInDproj;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Tests.dproj', '    <DCCReference Include="Src\Probe.pas"/>' + cBreak +
    '    <DCCReference Include="Src\Other.pas"/>' + cBreak, mText));
  Assert.AreEqual('    <DCCReference Include="Src\Probe.pas"/>' + cBreak +
    '    <DCCReference Include="Src\Probe.Beta.pas"/>' + cBreak + '    <DCCReference Include="Src\Probe.Gamma.pas"/>' +
    cBreak + '    <DCCReference Include="Src\Other.pas"/>' + cBreak, mText);
end;

procedure TUnitSplitCompanionsTests.CopiesExactLineInTextList;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Liste.txt', '# Kopf' + cBreak + 'Probe' + cBreak + 'Other' + cBreak, mText));
  Assert.AreEqual('# Kopf' + cBreak + 'Probe' + cBreak + 'Probe.Beta' + cBreak + 'Probe.Gamma' + cBreak + 'Other' +
    cBreak, mText);
end;

procedure TUnitSplitCompanionsTests.IgnoresLongerUnitNames;
var
  mText: string;
begin
  Assert.IsFalse(Apply('Tests.dpr', '  Probe.Tests in ''Probe.Tests.pas'',' + cBreak + '  ProbeX in ''ProbeX.pas'';' +
    cBreak, mText));
end;

procedure TUnitSplitCompanionsTests.IgnoresTextListLinesWithMoreContent;
var
  mText: string;
begin
  Assert.IsFalse(Apply('Liste.txt', '# Probe steht hier nicht' + cBreak + 'Probe.Tests' + cBreak, mText));
end;

procedure TUnitSplitCompanionsTests.KeepsLineBreakOfFile;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Liste.txt', 'Probe'#10'Other'#10, mText));
  Assert.AreEqual('Probe'#10'Probe.Beta'#10'Probe.Gamma'#10'Other'#10, mText);
end;

procedure TUnitSplitCompanionsTests.SkipsFileThatAlreadyHasNewUnit;
var
  mText: string;
begin
  Assert.IsFalse(Apply('Liste.txt', 'Probe' + cBreak + 'Probe.Beta' + cBreak, mText));
end;

procedure TUnitSplitCompanionsTests.IsEditableOnlyForProjectAndListFiles;
begin
  Assert.IsTrue(TUnitSplitCompanions.IsEditable('A.dpr'));
  Assert.IsTrue(TUnitSplitCompanions.IsEditable('A.DPROJ'));
  Assert.IsTrue(TUnitSplitCompanions.IsEditable('A.dpk'));
  Assert.IsTrue(TUnitSplitCompanions.IsEditable('A.txt'));
  Assert.IsTrue(TUnitSplitCompanions.IsEditable('A.tsv'));
  Assert.IsFalse(TUnitSplitCompanions.IsEditable('A.md'));
  Assert.IsFalse(TUnitSplitCompanions.IsEditable('A.pas'));
end;

procedure TUnitSplitCompanionsTests.CountsMentionsInOtherFiles;
begin
  Assert.AreEqual(2, TUnitSplitCompanions.Mentions('Die Unit Probe (siehe Probe.pas) und Probe.Beta, ProbeX.', 'Probe'));
  Assert.AreEqual(0, TUnitSplitCompanions.Mentions('ProbeX und Probe.Tests', 'Probe'));
end;

procedure TUnitSplitCompanionsTests.ReferenceWithFormGetsPlainCopies;
var
  mText: string;
begin
  // Das Formular bleibt bei der Ausgangsunit; die neuen Einträge stehen hinter ihrem schließenden Tag (#4547).
  Assert.IsTrue(Apply('Tests.dproj', '    <DCCReference Include="Src\Probe.pas">' + cBreak +
    '        <Form>Probe</Form>' + cBreak + '    </DCCReference>' + cBreak +
    '    <DCCReference Include="Src\Other.pas"/>' + cBreak, mText));
  Assert.AreEqual('    <DCCReference Include="Src\Probe.pas">' + cBreak + '        <Form>Probe</Form>' + cBreak +
    '    </DCCReference>' + cBreak + '    <DCCReference Include="Src\Probe.Beta.pas"/>' + cBreak +
    '    <DCCReference Include="Src\Probe.Gamma.pas"/>' + cBreak + '    <DCCReference Include="Src\Other.pas"/>' +
    cBreak, mText);
end;

procedure TUnitSplitCompanionsTests.FormCommentStaysWithSourceUnit;
var
  mText: string;
begin
  Assert.IsTrue(Apply('Tests.dpr', '  Probe in ''Probe.pas'' {frmProbe},' + cBreak + '  Last in ''Last.pas'';' +
    cBreak, mText));
  Assert.AreEqual('  Probe in ''Probe.pas'' {frmProbe},' + cBreak + '  Probe.Beta in ''Probe.Beta.pas'',' + cBreak +
    '  Probe.Gamma in ''Probe.Gamma.pas'',' + cBreak + '  Last in ''Last.pas'';' + cBreak, mText);
  Assert.IsTrue(Apply('Tests.dpr', '  Probe in ''Probe.pas'' {DM: TDataModule};' + cBreak, mText));
  Assert.AreEqual('  Probe in ''Probe.pas'' {DM: TDataModule},' + cBreak + '  Probe.Beta in ''Probe.Beta.pas'',' +
    cBreak + '  Probe.Gamma in ''Probe.Gamma.pas'';' + cBreak, mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitCompanionsTests);

end.
