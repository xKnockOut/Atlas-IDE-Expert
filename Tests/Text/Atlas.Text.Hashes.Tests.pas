unit Atlas.Text.Hashes.Tests;

// Tests der Hashwerte (#4005): SHA-256 gegen die Beispiele aus FIPS 180-4 und für leere Bytes.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextHashesTests = class
  public
    [Test]
    procedure Sha256OfKnownBytes;
    [Test]
    procedure Sha256OfNoBytes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Hashes;

procedure TTextHashesTests.Sha256OfKnownBytes;
begin
  Assert.AreEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    TTextHashes.Sha256(TEncoding.ASCII.GetBytes('abc')));
  Assert.AreEqual('248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    TTextHashes.Sha256(TEncoding.ASCII.GetBytes('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')));
end;

procedure TTextHashesTests.Sha256OfNoBytes;
begin
  Assert.AreEqual('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', TTextHashes.Sha256(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHashesTests);

end.
