unit Core.CodeActions.Forms.Tests;

// Code-Aktion „Formular in Text umwandeln“ nur bei binär gespeicherten Formularen (#122).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreFormActionsTests = class
  public
    [Test]
    procedure BinaryFormOffersCommand;
    [Test]
    procedure TextFormOffersNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CodeActions.Contract,
  Core.CodeActions.Forms;

const
  cUri = 'file:///p/A.dfm';

{ TCoreFormActionsTests }

procedure TCoreFormActionsTests.BinaryFormOffersCommand;
var
  mActions: TArray<TCodeAction>;
begin
  mActions := TCoreFormActions.ActionsFor(cUri, 'TPF0'#5'TForm', 'atlas.umwandeln');
  Assert.AreEqual(1, Integer(Length(mActions)));
  Assert.AreEqual('atlas.umwandeln', mActions[0].Command);
  Assert.AreEqual(cUri, string.Join(',', mActions[0].CommandArguments));
  Assert.IsTrue(mActions[0].IsPreferred);
end;

procedure TCoreFormActionsTests.TextFormOffersNothing;
begin
  Assert.AreEqual(0, Integer(Length(TCoreFormActions.ActionsFor(cUri, 'object F: TF'#10'end', 'atlas.umwandeln'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreFormActionsTests);

end.
