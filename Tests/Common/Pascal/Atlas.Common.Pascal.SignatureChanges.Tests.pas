unit Atlas.Common.Pascal.SignatureChanges.Tests;

// Tests für die Textbausteine von „Signatur ändern“ (#100).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TChangeSignatureTests = class
  public
    [Test]
    procedure BuildsForwardCallAndDirectives;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.TestSupport,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.SignatureChanges;

{ TChangeSignatureTests }

procedure TChangeSignatureTests.BuildsForwardCallAndDirectives;
const
  cText = 'function TFoo.Teile(A, B: Integer): Integer; overload; virtual; stdcall;';
var
  mTokens: TArray<TPascalToken>;
  mHeader: TSignatureHeader;
begin
  mTokens := TPascalLexer.Tokenize(cText);
  Assert.IsTrue(TPascalSignatures.ReadHeader(cText, mTokens, TPascalTest.TokenOf(mTokens, 'Teile', 1), mHeader));
  Assert.AreEqual('Result := Teile(B, A, 0);', TChangeSignature.ForwardCall(mHeader, mHeader.Parameters,
    [TParameterChange.Kept(1, 'B'), TParameterChange.Kept(0, 'A'), TParameterChange.Added('C', 'Integer', '', '0')]));
  Assert.AreEqual(' overload; stdcall;', TPascalSignatures.OverloadDirectives(mHeader, False));
  Assert.AreEqual(' overload; stdcall; virtual;', TPascalSignatures.OverloadDirectives(mHeader, True));
  Assert.AreEqual('function TFoo.Teile(A, B: Integer): Integer;', TPascalSignatures.HeaderText(mHeader, 'TFoo.Teile',
    mHeader.Parameters, False));
end;

end.
