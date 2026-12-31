unit Editing.Internals.PasteAsTypes.Json.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Typen aus JSON (#2558) ohne Erkennen: Wurzel, Arrays, Verschachtelung.</summary>
  [TestFixture]
  TPasteAsJsonTests = class
  private
    /// <summary>Code für AJson; leer, wenn Convert False liefert.</summary>
    function Code(const AJson: string): string;
  public
    [Test]
    procedure ObjectBecomesRecord;
    [Test]
    procedure ArrayOfObjectsBecomesOneType;
    [Test]
    procedure NestedTypesComeFirst;
    [Test]
    procedure RejectsScalarsAndArraysOfScalars;
    /// <summary>Zwei Schlüssel mit demselben Feldnamen ergeben zwei verschiedene Felder (#4591).</summary>
    [Test]
    procedure EqualFieldNamesAreNumbered;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.PasteAsTypes.Json;

{ TPasteAsJsonTests }

function TPasteAsJsonTests.Code(const AJson: string): string;
var
  mValue: TJSONValue;
  mOptions: TPasteAsOptions;
begin
  mOptions := TPasteAsOptions.Default;
  mOptions.LineBreak := #10;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not TPasteAsJson.Convert(mValue, mOptions, Result) then
    begin
      Result := '';
    end;
  finally
    mValue.Free;
  end;
end;

procedure TPasteAsJsonTests.ObjectBecomesRecord;
begin
  Assert.AreEqual('type'#10'  TRoot = record'#10'    Name: string;'#10'  end;'#10, Code('{"name": "x"}'));
end;

procedure TPasteAsJsonTests.ArrayOfObjectsBecomesOneType;
begin
  Assert.AreEqual('type'#10'  TRoot = record'#10'    Id: Integer;'#10'  end;'#10, Code('[{"id": 1}, {"id": 2}]'));
end;

procedure TPasteAsJsonTests.NestedTypesComeFirst;
var
  mCode: string;
begin
  mCode := Code('{"owner": {"name": "x", "tags": ["a"]}}');
  Assert.IsTrue(mCode.IndexOf('TRootOwner = record') < mCode.IndexOf('TRoot = record'), mCode);
  Assert.IsTrue(mCode.Contains('    Tags: TArray<string>;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Owner: TRootOwner;'#10), mCode);
end;

procedure TPasteAsJsonTests.RejectsScalarsAndArraysOfScalars;
begin
  Assert.AreEqual('', Code('42'));
  Assert.AreEqual('', Code('"text"'));
  Assert.AreEqual('', Code('[1, 2, 3]'));
  Assert.AreEqual('', Code('[]'));
end;

procedure TPasteAsJsonTests.EqualFieldNamesAreNumbered;
begin
  Assert.AreEqual('type'#10'  TRoot = record'#10'    UserId: Integer;'#10'    UserId2: string;'#10'  end;'#10,
    Code('{"user_id": 1, "userId": "a"}'));
end;

end.
