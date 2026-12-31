unit Rules.Internals.Builtin.Testing.UnitWithoutTest.Tests;

// Tests der Regel unit-without-test (#2748): Unit mit Logik ohne Testunit (Name <Unit>.Tests oder uses einer Unit unter
// "tests"), Verträge und Zugriffe ohne Logik, Ausnahmen mit Begründung samt überflüssiger Ausnahme, Testunit außerhalb
// des Testprogramms (.dpr und .dproj) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnitWithoutTestTests = class
  public
    [Test]
    procedure ReportsUnitWithoutTest;
    [Test]
    procedure TestUnitByNameIsEnough;
    [Test]
    procedure UsesFromTestUnitIsEnough;
    [Test]
    procedure TestProgramIsNoTest;
    [Test]
    procedure ContractsAndAccessorsHaveNoLogic;
    [Test]
    procedure NoOptionIsSilent;
    [Test]
    procedure UnitOutsideSourcesIsSilent;
    [Test]
    procedure ExceptionIsSilent;
    [Test]
    procedure ExceptionWithTestsIsUseless;
    [Test]
    procedure WithoutIndexIsSilent;
    [Test]
    procedure ReportsTestUnitNotInProgram;
    [Test]
    procedure TestUnitInProgramIsSilent;
    [Test]
    procedure TestUnitInProjectFile;
    [Test]
    procedure NoTestProjectIsSilent;
    [Test]
    procedure UnreadableTestProgramIsSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Testing.UnitWithoutTest,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cOptions = '{"rules": {"unit-without-test": {"sources": ["Src/**"], "tests": ["Tests/**"], ' +
    '"testProject": ["Tests/Atlas.Tests.dpr", "Tests/Atlas.Plugin.Tests.dpr"], ' +
    '"exceptions": [{"unit": "Shell.Monitor", "reason": "Einstieg der Anwendung"}]}}}';
  cWork = 'C:\Work\';
  cLogicSource = 'unit Core.Strings;'#10'interface'#10'procedure Trim;'#10'implementation'#10'procedure Trim;'#10 +
    'begin'#10'  WriteLn(1);'#10'end;'#10'end.';

function TestUnitSource(const AName, AUses: string): string;
begin
  Result := 'unit ' + AName + ';'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  [TestFixture]'#10 +
    '  TFall = class'#10'  public'#10'    [Test]'#10'    procedure Pruefe;'#10'  end;'#10'implementation'#10 +
    'procedure TFall.Pruefe;'#10'begin'#10'  Assert.IsTrue(True);'#10'end;'#10'end.';
end;

function IndexOf(const AUnits: array of string): ISymbolIndex;
var
  mIndex: Integer;
begin
  Result := TSymbolIndex.Create;
  mIndex := 0;
  while mIndex < Length(AUnits) do
  begin
    // Je Unit zwei Angaben: relativer Pfad und Text.
    Result.AddUnit(TIndexExtractor.ExtractText(AUnits[mIndex + 1], cWork + StringReplace(AUnits[mIndex], '/', '\',
      [rfReplaceAll]), nil));
    Inc(mIndex, 2);
  end;
end;

function Check(const ASource, ARelative, AOptions: string; const AIndex: ISymbolIndex;
  const AProject: string = ''): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := TRuleAssert.EmptyContext;
  mContext.Text := ASource;
  mContext.RelativePath := ARelative;
  mContext.FileName := cWork + StringReplace(ARelative, '/', '\', [rfReplaceAll]);
  mContext.UnitName := ChangeFileExt(Copy(ARelative, LastDelimiter('/', ARelative) + 1, MaxInt), '');
  mContext.Index := AIndex;
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    begin
      Result := (AProject <> '') and EndsText('Tests/Atlas.Tests.dpr', StringReplace(AName, '\', '/', [rfReplaceAll]));
      AData := TEncoding.UTF8.GetBytes(AProject);
    end;
  Result := TRuleAssert.ContextFindings(TUnitWithoutTestRule.Create, mContext, AOptions);
end;

{ TUnitWithoutTestTests }

procedure TUnitWithoutTestTests.ReportsUnitWithoutTest;
var
  mFound: TArray<TRuleFinding>;
  mMessage: string;
begin
  mFound := Check(cLogicSource, 'Src/Core.Strings.pas', cOptions, IndexOf(['Src/Core.Strings.pas', cLogicSource]));
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('Core.Strings hat Logik, aber keine Testunit', mMessage) > 0, mMessage);
  Assert.IsTrue(Pos('Core.Strings.Tests', mMessage) > 0, mMessage);
  Assert.AreEqual(0, Integer(mFound[0].Range.StartPos.Line));
  mFound := nil;
end;

procedure TUnitWithoutTestTests.TestUnitByNameIsEnough;
begin
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', cOptions,
    IndexOf(['Src/Core.Strings.pas', cLogicSource,
      'Tests/Core.Strings.Tests.pas', TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework')])))));
end;

procedure TUnitWithoutTestTests.UsesFromTestUnitIsEnough;
begin
  // Der Name der Testunit folgt nicht dem Muster, sie bindet die Unit aber ein.
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', cOptions,
    IndexOf(['Src/Core.Strings.pas', cLogicSource,
      'Tests/Texte.pas', TestUnitSource('Texte', 'DUnitX.TestFramework, Core.Strings')])))));
  // Eine Unit außerhalb von "tests", die sie einbindet, zählt nicht.
  Assert.AreEqual(1, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', cOptions,
    IndexOf(['Src/Core.Strings.pas', cLogicSource,
      'Src/Texte.pas', 'unit Texte;'#10'interface'#10'uses'#10'  Core.Strings;'#10'implementation'#10'end.'])))));
end;

procedure TUnitWithoutTestTests.TestProgramIsNoTest;
begin
  // Das Testprogramm nennt jede Unit in uses; das ist kein Test.
  Assert.AreEqual(1, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', cOptions,
    IndexOf(['Src/Core.Strings.pas', cLogicSource,
      'Tests/Atlas.Tests.dpr', 'program Tests;'#10'uses'#10'  Core.Strings in ''..\Src\Core.Strings.pas'';'#10'begin'#10'end.'])))));
end;

procedure TUnitWithoutTestTests.ContractsAndAccessorsHaveNoLogic;
const
  cContract = 'unit Core.Vertrag;'#10'interface'#10'type'#10'  IMachbar = interface'#10'    procedure Mach;'#10 +
    '  end;'#10'const'#10'  cName = ''x'';'#10'implementation'#10'end.';
  cAccessor = 'unit Core.Zugriff;'#10'interface'#10'type'#10'  TBox = class'#10'  private'#10'    FName: string;'#10 +
    '    function GetName: string;'#10'  public'#10'    property Name: string read GetName;'#10'  end;'#10 +
    'implementation'#10'function TBox.GetName: string;'#10'begin'#10'  Result := FName;'#10'end;'#10'end.';
begin
  Assert.AreEqual(0, Integer(Length(Check(cContract, 'Src/Core.Vertrag.pas', cOptions,
    IndexOf(['Src/Core.Vertrag.pas', cContract])))));
  Assert.AreEqual(0, Integer(Length(Check(cAccessor, 'Src/Core.Zugriff.pas', cOptions,
    IndexOf(['Src/Core.Zugriff.pas', cAccessor])))));
end;

procedure TUnitWithoutTestTests.NoOptionIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', '',
    IndexOf(['Src/Core.Strings.pas', cLogicSource])))));
  // Ohne "sources" schweigt die Regel auch mit anderen Optionen.
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas',
    '{"rules": {"unit-without-test": {"tests": ["Tests/**"]}}}', IndexOf(['Src/Core.Strings.pas', cLogicSource])))));
end;

procedure TUnitWithoutTestTests.UnitOutsideSourcesIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Tools/Core.Strings.pas', cOptions,
    IndexOf(['Tools/Core.Strings.pas', cLogicSource])))));
end;

procedure TUnitWithoutTestTests.ExceptionIsSilent;
const
  cSource = 'unit Shell.Monitor;'#10'interface'#10'procedure Start;'#10'implementation'#10'procedure Start;'#10 +
    'begin'#10'  WriteLn(1);'#10'end;'#10'end.';
begin
  Assert.AreEqual(0, Integer(Length(Check(cSource, 'Src/Shell.Monitor.pas', cOptions,
    IndexOf(['Src/Shell.Monitor.pas', cSource])))));
end;

procedure TUnitWithoutTestTests.ExceptionWithTestsIsUseless;
const
  cSource = 'unit Shell.Monitor;'#10'interface'#10'procedure Start;'#10'implementation'#10'procedure Start;'#10 +
    'begin'#10'  WriteLn(1);'#10'end;'#10'end.';
var
  mFound: TArray<TRuleFinding>;
  mMessage: string;
begin
  mFound := Check(cSource, 'Src/Shell.Monitor.pas', cOptions, IndexOf(['Src/Shell.Monitor.pas', cSource,
    'Tests/Shell.Monitor.Tests.pas', TestUnitSource('Shell.Monitor.Tests', 'DUnitX.TestFramework')]));
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('Ausnahme für Shell.Monitor ist überflüssig', mMessage) > 0, mMessage);
  mFound := nil;
end;

procedure TUnitWithoutTestTests.WithoutIndexIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Check(cLogicSource, 'Src/Core.Strings.pas', cOptions, nil))));
end;

procedure TUnitWithoutTestTests.ReportsTestUnitNotInProgram;
var
  mFound: TArray<TRuleFinding>;
  mSource, mMessage: string;
begin
  mSource := TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework');
  mFound := Check(mSource, 'Tests/Core.Strings.Tests.pas', cOptions, IndexOf(['Tests/Core.Strings.Tests.pas', mSource]),
    'program Tests;'#10'uses'#10'  Core.Anderes.Tests in ''Core.Anderes.Tests.pas'';'#10'begin'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('Core.Strings.Tests steht nicht in Tests/Atlas.Tests.dpr', mMessage) > 0, mMessage);
  mFound := nil;
end;

procedure TUnitWithoutTestTests.TestUnitInProgramIsSilent;
var
  mSource: string;
begin
  mSource := TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework');
  Assert.AreEqual(0, Integer(Length(Check(mSource, 'Tests/Core.Strings.Tests.pas', cOptions,
    IndexOf(['Tests/Core.Strings.Tests.pas', mSource]),
    'program Tests;'#10'uses'#10'  Core.Strings.Tests in ''Core\Core.Strings.Tests.pas'';'#10'begin'#10'end.'))));
  // Ein längerer Name, der mit dem gesuchten endet, zählt nicht.
  Assert.AreEqual(1, Integer(Length(Check(mSource, 'Tests/Core.Strings.Tests.pas', cOptions,
    IndexOf(['Tests/Core.Strings.Tests.pas', mSource]),
    'program Tests;'#10'uses'#10'  Alt.Core.Strings.Tests in ''Alt.pas'';'#10'begin'#10'end.'))));
end;

procedure TUnitWithoutTestTests.TestUnitInProjectFile;
var
  mSource, mOptions: string;
begin
  mSource := TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework');
  mOptions := StringReplace(cOptions, 'Atlas.Tests.dpr', 'Atlas.Tests.dproj', []);
  // Die .dproj nennt Dateien als DCCReference.
  Assert.AreEqual(0, Integer(Length(Check(mSource, 'Tests/Core.Strings.Tests.pas', mOptions,
    IndexOf(['Tests/Core.Strings.Tests.pas', mSource]),
    '<DCCReference Include="Core\Core.Strings.Tests.pas"/>'))));
end;

procedure TUnitWithoutTestTests.NoTestProjectIsSilent;
var
  mSource: string;
begin
  mSource := TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework');
  Assert.AreEqual(0, Integer(Length(Check(mSource, 'Tests/Core.Strings.Tests.pas',
    '{"rules": {"unit-without-test": {"sources": ["Src/**"]}}}', IndexOf(['Tests/Core.Strings.Tests.pas', mSource])))));
end;

procedure TUnitWithoutTestTests.UnreadableTestProgramIsSilent;
var
  mSource: string;
begin
  mSource := TestUnitSource('Core.Strings.Tests', 'DUnitX.TestFramework');
  // Ein Testprogramm, das sich nicht lesen lässt, sagt nichts.
  Assert.AreEqual(0, Integer(Length(Check(mSource, 'Tests/Core.Strings.Tests.pas',
    '{"rules": {"unit-without-test": {"sources": ["Src/**"], "testProject": ["Tests/Fehlt.dpr"]}}}',
    IndexOf(['Tests/Core.Strings.Tests.pas', mSource]), 'program Tests;'#10'begin'#10'end.'))));
end;

procedure TUnitWithoutTestTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cUnitWithoutTestRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitWithoutTestTests);

end.
