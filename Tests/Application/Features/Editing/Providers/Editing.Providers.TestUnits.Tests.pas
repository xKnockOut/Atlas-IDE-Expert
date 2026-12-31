unit Editing.Providers.TestUnits.Tests;

// Testunits über IEditingTestUnits: Testprogramm, Ziel für /test mit Grund und Antworten der Befehle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEditingTestUnitsProviderTests = class
  public
    [Test]
    procedure TestProgramNamesFileAndPattern;
    [Test]
    procedure SlashTargetExplainsMissingTarget;
    [Test]
    procedure WithoutWorkspaceNoActions;
    /// <summary>Alle drei Befehle lehnen fehlende Argumente ab.</summary>
    [Test]
    procedure MissingArgumentsAreErrors;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Testing.TestUnits.Settings,
  Atlas.Tests.EditingTestUnits,
  Editing.Contract,
  Editing.Contract.TestUnits,
  Editing.Providers.TestUnits;

const
  cUri = 'file:///C:/P/A.pas';

{ TEditingTestUnitsProviderTests }

procedure TEditingTestUnitsProviderTests.TestProgramNamesFileAndPattern;
var
  mTestUnits: IEditingTestUnits;
  mProgram: TEditingTestProgram;
begin
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(True));
  Assert.IsTrue(mTestUnits.TestProgram(cUri, mProgram));
  Assert.AreEqual(cTestProgramFile, mProgram.FileName);
  Assert.AreEqual(TTestUnitSettings.Default.Pattern, mProgram.Pattern);
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(False));
  Assert.IsFalse(mTestUnits.TestProgram(cUri, mProgram));
  Assert.AreEqual('', mProgram.FileName);
end;

procedure TEditingTestUnitsProviderTests.SlashTargetExplainsMissingTarget;
var
  mTestUnits: IEditingTestUnits;
  mTarget: TSlashTestUnit;
begin
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(False));
  Assert.IsFalse(mTestUnits.SlashTarget(cUri, 'unit A;', mTarget));
  Assert.AreEqual('Datei gehört zu keinem Arbeitsbereich', mTarget.Reason);
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(True));
  Assert.IsFalse(mTestUnits.SlashTarget(cUri, 'program A;'#10'begin'#10'end.', mTarget));
  Assert.AreEqual('Die Datei ist keine Unit', mTarget.Reason);
  Assert.IsFalse(mTestUnits.SlashTarget('file:///C:/P/Tests/A.Tests.pas',
    'unit A.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10'implementation'#10'end.', mTarget));
  Assert.AreEqual('Die Datei ist selbst eine Testunit', mTarget.Reason);
  Assert.IsTrue(mTestUnits.SlashTarget(cUri, 'unit A;'#10'interface'#10'type'#10'  TA = class'#10'  public'#10'    procedure Tu;'#10 +
    '  end;'#10'implementation'#10'procedure TA.Tu;'#10'begin'#10'end;'#10'end.', mTarget),
    mTarget.Reason);
  Assert.AreEqual(cTestProgramFile, mTarget.TestProgram);
  Assert.IsFalse(mTarget.Exists);
  Assert.IsTrue(mTarget.FileName.EndsWith('.pas'), mTarget.FileName);
end;

procedure TEditingTestUnitsProviderTests.WithoutWorkspaceNoActions;
var
  mTestUnits: IEditingTestUnits;
begin
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(False));
  Assert.AreEqual(0, Integer(Length(mTestUnits.Actions(cUri, 0))));
end;

procedure TEditingTestUnitsProviderTests.MissingArgumentsAreErrors;
var
  mTestUnits: IEditingTestUnits;
  mArguments: TJSONArray;
begin
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(True));
  mArguments := TJSONArray.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        mTestUnits.Counterpart(mArguments).Free;
      end, EArgumentException, 'testUnit');
    Assert.WillRaise(
      procedure
      begin
        mTestUnits.TestFromDebugStop(mArguments).Free;
      end, EArgumentException, 'testFromDebugStop');
    Assert.WillRaise(
      procedure
      begin
        mTestUnits.BoundaryTests(mArguments).Free;
      end, EJsonRpcError, 'boundaryTests');
  finally
    mArguments.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingTestUnitsProviderTests);

end.
