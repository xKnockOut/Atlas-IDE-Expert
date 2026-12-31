unit Rules.Internals.OwnedFieldText.Tests;

// Text zum Grund, warum die Freigabe eines Felds unklar ist (owned-field-free-unclear, Besitz-Übersicht).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOwnedFieldTextTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryReasonHasItsText;
    [Test]
    procedure EnglishTextSwapsMethodAndTarget;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.OwnedFields,
  Rules.Internals.OwnedFieldText;

function TextOf(AReason: TOwnedFieldReason; const AMethod, ATarget: string): string;
var
  mField: TOwnedField;
begin
  mField := Default(TOwnedField);
  mField.Reason := AReason;
  mField.ReasonMethod := AMethod;
  mField.ReasonTarget := ATarget;
  Result := TOwnedFieldText.Reason(mField);
end;

{ TOwnedFieldTextTests }

procedure TOwnedFieldTextTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TOwnedFieldTextTests.EveryReasonHasItsText;
begin
  Assert.AreEqual('wird von TFoo.TakeA zurückgegeben', TextOf(TOwnedFieldReason.Returned, 'TFoo.TakeA', ''));
  Assert.AreEqual('wird in TFoo.Hand an AOther.Items übergeben',
    TextOf(TOwnedFieldReason.HandedOver, 'TFoo.Hand', 'AOther.Items'));
  Assert.AreEqual('wird in TFoo.SetD auch ohne Create zugewiesen',
    TextOf(TOwnedFieldReason.AssignedWithoutCreate, 'TFoo.SetD', ''));
  Assert.AreEqual('kann über die Property A von außen gesetzt werden',
    TextOf(TOwnedFieldReason.WritableProperty, '', 'A'));
  Assert.AreEqual('', TextOf(TOwnedFieldReason.None, '', ''));
end;

procedure TOwnedFieldTextTests.EnglishTextSwapsMethodAndTarget;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  Assert.AreEqual('is passed to AOther.Items in TFoo.Hand',
    TextOf(TOwnedFieldReason.HandedOver, 'TFoo.Hand', 'AOther.Items'));
end;

initialization
  TDUnitX.RegisterTestFixture(TOwnedFieldTextTests);

end.
