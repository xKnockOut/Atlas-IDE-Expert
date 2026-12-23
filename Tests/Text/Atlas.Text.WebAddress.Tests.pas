/// <summary>Tests der Prüfung von Webadressen: Schema, Host, verbotene Zeichen.</summary>
unit Atlas.Text.WebAddress.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWebAddressTests = class
  public
    [Test]
    procedure AcceptsHttpAndHttps;
    [Test]
    procedure NeedsAHost;
    [Test]
    procedure RejectsOtherTargets;
    [Test]
    procedure RejectsUnsafeCharacters;
  end;

implementation

uses
  Atlas.Text.WebAddress;

{ TWebAddressTests }

procedure TWebAddressTests.AcceptsHttpAndHttps;
begin
  Assert.IsTrue(TWebAddress.IsValid('https://wiki.example.com/Seite?x=1#oben'));
  Assert.IsTrue(TWebAddress.IsValid('HTTP://intranet'));
end;

procedure TWebAddressTests.NeedsAHost;
begin
  Assert.IsFalse(TWebAddress.IsValid(''));
  Assert.IsFalse(TWebAddress.IsValid('https://'));
  Assert.IsFalse(TWebAddress.IsValid('https:///pfad'));
end;

procedure TWebAddressTests.RejectsOtherTargets;
begin
  Assert.IsFalse(TWebAddress.IsValid('file:///C:/Windows/System32/cmd.exe'));
  Assert.IsFalse(TWebAddress.IsValid('C:\Windows\System32\cmd.exe'));
  Assert.IsFalse(TWebAddress.IsValid('javascript:alert(1)'));
end;

procedure TWebAddressTests.RejectsUnsafeCharacters;
begin
  Assert.IsFalse(TWebAddress.IsValid('https://example.org/a b'));
  Assert.IsFalse(TWebAddress.IsValid('https://example.org/"&calc'));
  Assert.IsFalse(TWebAddress.IsValid('https://example.org/a'#10'b'));
  Assert.IsFalse(TWebAddress.IsValid('https://example.org\pfad'));
end;

initialization
  TDUnitX.RegisterTestFixture(TWebAddressTests);

end.
