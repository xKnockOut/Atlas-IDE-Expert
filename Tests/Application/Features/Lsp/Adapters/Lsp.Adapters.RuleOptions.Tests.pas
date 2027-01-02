unit Lsp.Adapters.RuleOptions.Tests;

// Tests des Befehls atlas.server.ruleOptions (#4320): Projekt und Regel an den Dienst der Komposition, Optionen als
// JSON-Objekt, leeres Objekt ohne Optionen und Fehler ohne Angaben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRuleOptionsTests = class
  public
    /// <summary>Die Optionen stehen unverändert in der Antwort.</summary>
    [Test]
    procedure AnswersTheOptions;
    /// <summary>Ohne Optionen, mit unlesbarem Text und ohne Dienst: leeres Objekt.</summary>
    [Test]
    procedure WithoutOptionsTheObjectIsEmpty;
    /// <summary>Fehlt Projekt oder Regel, wird nichts gefragt.</summary>
    [Test]
    procedure MissingProjectOrRuleIsAnError;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Lsp.Adapters.RuleOptions;

/// <summary>Antwort auf AArguments als JSON-Text; der Dienst ergibt AOptions mit eingesetztem Projekt (%0:s) und
/// eingesetzter Regel (%1:s).</summary>
function Run(const AArguments, AOptions: string): string;
var
  mCommand: TLspRuleOptions;
  mArguments: TJSONArray;
  mResult: TJSONValue;
  mOptions: string;
begin
  mOptions := AOptions;
  mArguments := nil;
  mCommand := TLspRuleOptions.Create(
    function(const AProjectFile, ARuleId: string): string
    begin
      Result := Format(mOptions, [AProjectFile, ARuleId]);
    end);
  try
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
    mResult := mCommand.Execute(mArguments);
    try
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

{ TLspRuleOptionsTests }

procedure TLspRuleOptionsTests.AnswersTheOptions;
begin
  Assert.AreEqual('{"options":{"ignore":["K.dproj"],"cases":["r1"]}}',
    Run('[{"project":"K.dproj","rule":"r1"}]', '{"ignore":["%0:s"],"cases":["%1:s"]}'));
end;

procedure TLspRuleOptionsTests.WithoutOptionsTheObjectIsEmpty;
var
  mCommand: TLspRuleOptions;
  mResult: TJSONValue;
begin
  Assert.AreEqual('{"options":{}}', Run('[{"project":"K.dproj","rule":"r1"}]', ''));
  Assert.AreEqual('{"options":{}}', Run('[{"project":"K.dproj","rule":"r1"}]', 'kaputt'));
  mCommand := TLspRuleOptions.Create(nil);
  try
    mResult := mCommand.Execute(nil);
    try
      Assert.Contains(mResult.ToJSON, '"error"');
    finally
      mResult.Free;
    end;
  finally
    mCommand.Free;
  end;
end;

procedure TLspRuleOptionsTests.MissingProjectOrRuleIsAnError;
begin
  Assert.Contains(Run('[]', '{}'), '"error"');
  Assert.Contains(Run('[{"project":"K.dproj"}]', '{}'), '"error"');
  Assert.Contains(Run('[{"rule":"r1"}]', '{}'), '"error"');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspRuleOptionsTests);

end.
