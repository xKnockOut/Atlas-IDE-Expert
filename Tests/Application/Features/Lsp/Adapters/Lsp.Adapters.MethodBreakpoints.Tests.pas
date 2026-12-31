unit Lsp.Adapters.MethodBreakpoints.Tests;

// Befehl für Haltepunkte auf Methoden (#855), wie er nach der Anmeldung läuft: Rümpfe aus dem offenen Dokument oder der
// Datei, Fehler bei falschem Muster und fehlenden Argumenten. Die Suche selbst prüft Lsp.Internals.MethodBreakpoints.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench;

type
  [TestFixture]
  TLspMethodBreakpointCommandsTests = class
  private
    FBench: TShellPartBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsMethodsOfOpenAndClosedFiles;
    [Test]
    procedure InvalidPatternIsNamed;
    [Test]
    procedure MissingPatternIsError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.MethodBreakpoints,
  Lsp.Internals.MethodBreakpoints,
  Shell.Composition.Refactorings.Services;

const
  cText = 'unit %s;'#10'interface'#10'implementation'#10'procedure %s;'#10'begin'#10'  Halt;'#10'end;'#10'end.';

{ TLspMethodBreakpointCommandsTests }

procedure TLspMethodBreakpointCommandsTests.Setup;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit('C:\P\Kasse.pas', Format(cText, ['Kasse', 'Buchen']));
  FBench.AddUnit('C:\P\Lager.pas', Format(cText, ['Lager', 'Laden']));
  FBench.UseFeature(TLspMethodBreakpointCommands.Create(BaseServices(FBench.Services)));
end;

procedure TLspMethodBreakpointCommandsTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TLspMethodBreakpointCommandsTests.FindsMethodsOfOpenAndClosedFiles;
begin
  Assert.Contains(FBench.Answer(TLspMethodBreakpoints.cCommand, '{"pattern": "Kasse.*"}'), '"name":"Buchen"');
  Assert.Contains(FBench.Answer(TLspMethodBreakpoints.cCommand, '{"pattern": "Lager.*"}'), '"name":"Laden"');
end;

procedure TLspMethodBreakpointCommandsTests.InvalidPatternIsNamed;
begin
  Assert.Contains(FBench.Answer(TLspMethodBreakpoints.cCommand, '{"pattern": "a..b"}'), 'a..b');
end;

procedure TLspMethodBreakpointCommandsTests.MissingPatternIsError;
begin
  Assert.AreEqual(FBench.ErrorText(TJsonRpcErrorCode.cInvalidParams), FBench.Answer(TLspMethodBreakpoints.cCommand,
    '{"muster": "Laden"}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMethodBreakpointCommandsTests);

end.
