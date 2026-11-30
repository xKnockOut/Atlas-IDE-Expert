unit Atlas.Common.Pascal.PropertyAccessors.Tests;

// Tests für TPropertyAccessors: read und write im Kopf einer Property.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPropertyAccessorsTests = class
  public
    [Test]
    procedure ReadsGetterAndSetter;
    [Test]
    procedure MissingKeywordGivesEmpty;
    [Test]
    procedure NamesCutRecordFieldPath;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.PropertyAccessors;

procedure TPropertyAccessorsTests.ReadsGetterAndSetter;
const
  cSignature = 'property Enabled: Boolean read GetEnabled write SetEnabled stored IsEnabledStored default True;';
begin
  Assert.AreEqual('GetEnabled', TPropertyAccessors.Accessor(cSignature, 'read'));
  Assert.AreEqual('SetEnabled', TPropertyAccessors.Accessor(cSignature, 'WRITE'));
  Assert.AreEqual('GetEnabled SetEnabled', string.Join(' ', TPropertyAccessors.Names(cSignature)));
end;

procedure TPropertyAccessorsTests.MissingKeywordGivesEmpty;
begin
  Assert.AreEqual('', TPropertyAccessors.Accessor('property Enabled;', 'read'));
  Assert.AreEqual('', TPropertyAccessors.Accessor('property Count: Integer read FCount;', 'write'));
  // Am Ende ohne Namen dahinter.
  Assert.AreEqual('', TPropertyAccessors.Accessor('property X: Integer read', 'read'));
  Assert.AreEqual(0, Integer(Length(TPropertyAccessors.Names('property Enabled;'))));
end;

procedure TPropertyAccessorsTests.NamesCutRecordFieldPath;
begin
  Assert.AreEqual('FPunkt FPunkt', string.Join(' ',
    TPropertyAccessors.Names('property X: Integer read FPunkt.X write FPunkt.X;')));
end;

initialization
  TDUnitX.RegisterTestFixture(TPropertyAccessorsTests);

end.
