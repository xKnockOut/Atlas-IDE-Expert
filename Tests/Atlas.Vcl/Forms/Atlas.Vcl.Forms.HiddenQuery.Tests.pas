unit Atlas.Vcl.Forms.HiddenQuery.Tests;

// Verdeckte Abfrage (#3988): Die Beschriftung beginnt mit dem Steuerzeichen, an dem InputQuery das Feld verdeckt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHiddenQueryTests = class
  public
    [Test]
    procedure PromptStartsWithHiddenMarker;
  end;

implementation

uses
  Atlas.Vcl.Forms.HiddenQuery;

{ TAtlasHiddenQueryTests }

procedure TAtlasHiddenQueryTests.PromptStartsWithHiddenMarker;
begin
  Assert.AreEqual(#31'Token', TAtlasHiddenQuery.Prompt('Token'));
  Assert.AreEqual(#31, TAtlasHiddenQuery.Prompt(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHiddenQueryTests);

end.
