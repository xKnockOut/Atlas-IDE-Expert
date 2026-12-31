unit Atlas.Plugin.Lsp.ProblemJson.Tests;

// Befunde aus den Diagnosen des Servers lesen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProblemJsonTests = class
  public
    [Test]
    procedure ReadsProblem;
    /// <summary>relatedInformation (#896): Stellen eines Unit-Zyklus.</summary>
    [Test]
    procedure RelatedFromJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.ProblemJson;

{ TAtlasProblemJsonTests }

procedure TAtlasProblemJsonTests.ReadsProblem;
var
  mJson: TJSONObject;
  mProblem: TAtlasProblem;
begin
  mJson := TJSONObject.ParseJSONValue('{"range":{"start":{"line":2,"character":4},"end":{"line":2,' +
    '"character":9}},"severity":2,"code":"W1000","source":"Atlas","message":"Achtung"}') as TJSONObject;
  try
    mProblem := TAtlasProblemJson.Problem(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual(2, mProblem.StartLine);
  Assert.AreEqual(9, mProblem.EndCharacter);
  Assert.AreEqual<TAtlasProblemSeverity>(TAtlasProblemSeverity.Warning,
    mProblem.Severity);
  Assert.AreEqual('Achtung (W1000)', mProblem.Caption);
end;

procedure TAtlasProblemJsonTests.RelatedFromJson;
var
  mJson: TJSONObject;
  mProblem: TAtlasProblem;
begin
  mJson := TJSONObject.ParseJSONValue('{"range":{"start":{"line":3,"character":2},"end":{"line":3,"character":4}},' +
    '"severity":1,"code":"uses-cycle","source":"Atlas","message":"Zyklus","relatedInformation":[' +
    '{"location":{"uri":"file:///c%3A/p/B.pas","range":{"start":{"line":5,"character":2},"end":{"line":5,' +
    '"character":4}}},"message":"uC"},{"location":{"uri":"","range":{}},"message":"leer"},' +
    '{"location":{"uri":"file:///c%3A/p/C.pas","range":{"start":{"line":3,"character":2},"end":{"line":3,' +
    '"character":4}}},"message":"uA"}]}') as TJSONObject;
  try
    mProblem := TAtlasProblemJson.Problem(mJson);
  finally
    mJson.Free;
  end;
  // Einträge ohne URI fallen weg.
  Assert.AreEqual(2, Integer(Length(mProblem.Related)));
  Assert.AreEqual('uC', mProblem.Related[0].Message);
  Assert.AreEqual('file:///c%3A/p/B.pas', mProblem.Related[0].Uri);
  Assert.AreEqual(5, mProblem.Related[0].Line);
  Assert.AreEqual(2, mProblem.Related[0].Character);
  Assert.AreEqual('uA', mProblem.Related[1].Message);
  mProblem.Related := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProblemJsonTests);

end.
