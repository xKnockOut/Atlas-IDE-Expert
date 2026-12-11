unit Atlas.Common.Semantics.DocJson.Tests;

// Tests von TDocJson (#2429): Abschnitte und Teilstücke als JSON, Fundort der Verweise, ohne Datei kein Fundort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocJsonTests = class
  public
    /// <summary>Verweis mit Datei trägt Name, Unit und Fundort; Exception ohne Ziel kein "ref".</summary>
    [Test]
    procedure WritesSectionsAndLocations;
    /// <summary>Ziel ohne Datei (etwa Ersatz-Units der IDE): Name und Unit, aber kein Sprungziel.</summary>
    [Test]
    procedure TargetWithoutFileHasNoLocation;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Semantics.DocJson;

function Target(const AFileName: string): TDocTarget;
begin
  Result := Default(TDocTarget);
  Result.Cref := 'TBasis';
  Result.Name := 'TBasis';
  Result.UnitName := 'Basis';
  Result.FileName := AFileName;
  Result.Line := 10;
  Result.Character := 2;
end;

procedure TDocJsonTests.WritesSectionsAndLocations;
var
  mJson: TJSONObject;
  mText: string;
begin
  mJson := TDocJson.ToJson(TXmlDoc.Parse('<summary><b>Fett</b> und <see cref="TBasis"/></summary>' +
    '<param name="A">Wert</param><exception cref="ELaufFehler">kaputt</exception>'), [Target('C:\P\Basis.pas')]);
  try
    mText := mJson.ToJSON;
    Assert.AreEqual(3, (mJson.GetValue('sections') as TJSONArray).Count);
    Assert.Contains(mText, '"bold":true');
    Assert.Contains(mText, '"target":"TBasis","name":"TBasis","unit":"Basis"');
    Assert.Contains(mText, '"line":10,"character":2');
    Assert.IsFalse(Pos('"ref":{', mText) > 0, mText);
  finally
    mJson.Free;
  end;
end;

procedure TDocJsonTests.TargetWithoutFileHasNoLocation;
var
  mJson: TJSONObject;
  mText: string;
begin
  mJson := TDocJson.ToJson(TXmlDoc.Parse('<summary><see cref="TBasis"/></summary>'), [Target('')]);
  try
    mText := mJson.ToJSON;
    Assert.Contains(mText, '"name":"TBasis","unit":"Basis"');
    Assert.IsFalse(Pos('"line"', mText) > 0, mText);
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDocJsonTests);

end.
