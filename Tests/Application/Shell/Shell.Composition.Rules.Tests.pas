unit Shell.Composition.Rules.Tests;

// Anbieter der Prüfregeln: Die Fabrik verbindet Regelauswahl, Katalog und Compilermeldungen mit den eingebauten Regeln.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellRulesTests = class
  public
    /// <summary>Die Auswahl enthält die eingebauten Regeln, jeder Aufruf liefert einen eigenen Anbieter.</summary>
    [Test]
    procedure SelectionOffersBuiltinRules;
    /// <summary>E2003 führt zur Regel unresolved-identifier; eine unbekannte Meldung zu keiner.</summary>
    [Test]
    procedure CompilerRulesUseTheCatalog;
    /// <summary>Die Anweisungsdateien lesen über die gereichte Funktion.</summary>
    [Test]
    procedure InstructionFilesReadThroughTheGivenFunction;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Configuration.Contract,
  Rules.Contract.Checks,
  Rules.Contract.Instructions,
  Shell.Composition.Rules;

{ TShellRulesTests }

procedure TShellRulesTests.SelectionOffersBuiltinRules;
var
  mFirst, mSecond: IRuleSelection;
begin
  mFirst := TShellRules.Selection;
  mSecond := TShellRules.Selection;
  Assert.IsTrue(Length(mFirst.Builtin) > 100);
  Assert.IsFalse(mFirst = mSecond);
end;

procedure TShellRulesTests.CompilerRulesUseTheCatalog;
var
  mRules: TCompilerExplainRules;
begin
  mRules := TShellRules.CompilerRules();
  Assert.Contains(string.Join(',', mRules('E2003')), 'unresolved-identifier');
  Assert.AreEqual(0, Integer(Length(mRules('E9999'))));
end;

procedure TShellRulesTests.InstructionFilesReadThroughTheGivenFunction;
var
  mFiles: IRuleInstructionFiles;
  mReads: Integer;
begin
  mReads := 0;
  mFiles := TShellRules.InstructionFiles(
    function(const AFileName: string; out ABytes: TBytes): Boolean
    begin
      Inc(mReads);
      ABytes := nil;
      Result := False;
    end,
    function(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean
    begin
      AError := '';
      Result := False;
    end);
  mFiles.Run('Projekt', TServerSettings.Default, 'de', False);
  Assert.IsTrue(mReads > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellRulesTests);

end.
