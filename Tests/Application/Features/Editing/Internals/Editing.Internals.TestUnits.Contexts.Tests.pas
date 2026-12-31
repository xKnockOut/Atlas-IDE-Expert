unit Editing.Internals.TestUnits.Contexts.Tests;

// Umfeld der Testunits: Arbeitsbereich, gefundenes und eingestelltes Testprogramm.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestUnitContextsTests = class
  public
    [Test]
    procedure WithoutWorkspaceNoContext;
    [Test]
    procedure FindsTestProgramAmongMainSources;
    /// <summary>testUnits.project gilt vor der Suche, relativ zur Wurzel.</summary>
    [Test]
    procedure ConfiguredProjectWins;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.EditingTestUnits,
  Editing.Internals.TestUnits.Contexts,
  Editing.Internals.TestUnits.Protocol;

const
  cUri = 'file:///C:/P/A.pas';

{ TTestUnitContextsTests }

procedure TTestUnitContextsTests.WithoutWorkspaceNoContext;
var
  mContexts: TTestUnitContexts;
  mContext: TTestUnitContext;
begin
  mContexts := TTestUnitContexts.Create(TEditingTestUnitBench.Services(False));
  try
    Assert.IsFalse(mContexts.ContextFor(cUri, mContext));
    Assert.AreEqual('', mContext.Root);
  finally
    mContexts.Free;
  end;
end;

procedure TTestUnitContextsTests.FindsTestProgramAmongMainSources;
var
  mContexts: TTestUnitContexts;
  mContext: TTestUnitContext;
begin
  mContexts := TTestUnitContexts.Create(TEditingTestUnitBench.Services(True));
  try
    Assert.IsTrue(mContexts.ContextFor(cUri, mContext));
    Assert.AreEqual('C:\P', mContext.Root);
    Assert.AreEqual(cTestProgramFile, mContext.TestProgram);
    Assert.AreEqual('', mContext.FindUnit('Fehlt'));
    Assert.IsFalse(mContext.Exists('C:\P\Fehlt.pas'));
    Assert.IsTrue(mContexts.ContextFor(cUri, mContext), 'gemerkt');
    Assert.AreEqual(cTestProgramFile, mContext.TestProgram);
  finally
    mContexts.Free;
  end;
end;

procedure TTestUnitContextsTests.ConfiguredProjectWins;
var
  mContexts: TTestUnitContexts;
  mContext: TTestUnitContext;
begin
  mContexts := TTestUnitContexts.Create(TEditingTestUnitBench.Services(True, 'Eigene.dproj'));
  try
    Assert.IsTrue(mContexts.ContextFor(cUri, mContext));
    Assert.IsTrue(mContext.TestProgram.EndsWith('Eigene.dpr'), mContext.TestProgram);
  finally
    mContexts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestUnitContextsTests);

end.
