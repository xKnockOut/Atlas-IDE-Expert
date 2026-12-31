/// <summary>Austausch des Strukturvergleichs mit dem Server (#3954): Argumente und Antwort.</summary>
unit Atlas.IDE.VersionControl.StructureView.Providers.Comparison.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.StructureView.Contract;

const
  /// <summary>Beispielantwort des Servers, auch für die Tests der Darstellung.</summary>
  cStructureComparisonAnswer = '{"parsed":true,"unchanged":18,"changes":[' +
    '{"kind":"changed","name":"TKasse.Buchen","added":12,"removed":4,"oldFrom":2,"oldTo":4,"old":[1,1,2,4],' +
    '"newFrom":2,"newTo":4,"new":[1,1,2,4]},' +
    '{"kind":"added","name":"TKasse.Storno","newFrom":3,"newTo":3,"new":[3,3]},' +
    '{"kind":"removed","name":"TKasse.Alt","oldFrom":3,"oldTo":3,"old":[3,3]},' +
    '{"kind":"moved","name":"TKasse.Free"},' +
    '{"kind":"movedToUnit","name":"TKasse.ParseBon","targetUnit":"Kasse.Bon.pas","targetName":"TBon.Parse",' +
    '"targetLine":12,"bodyChanged":true},' +
    '{"kind":"renamed","name":"TKasse.Neu","oldName":"TKasse.Create2","added":1,"removed":1},' +
    '{"kind":"identifierRenamed","name":"FTimeout","oldName":"FTimeout","newName":"FTimeoutMs","places":7}]}';

type
  /// <summary>TAtlasStructureComparison über IAtlasStructureComparison.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasStructureComparisonTests = class
  private
    FComparison: IAtlasStructureComparison;
  public
    /// <summary>Neuer Austausch je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt ihn frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Befehl, den der Server kennt.</summary>
    [Test]
    procedure NamesTheCommand;
    /// <summary>Beide Stände und die anderen Units gehen als Base64 mit BOM an den Server.</summary>
    [Test]
    procedure ArgumentsCarryBothVersionsAndUnits;
    /// <summary>Jede Art der Antwort findet ihren Wert, mit Zeilen und Zahlen.</summary>
    [Test]
    procedure ParsesEveryKind;
    /// <summary>Syntaxfehler ist eine Antwort, Leeres und Fehler sind keine.</summary>
    [Test]
    procedure ReportsSyntaxErrorAndBrokenAnswer;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.IDE.VersionControl.StructureView.Providers.Comparison;

{ TAtlasStructureComparisonTests }

procedure TAtlasStructureComparisonTests.Setup;
begin
  FComparison := TAtlasStructureComparison.Create;
end;

procedure TAtlasStructureComparisonTests.TearDown;
begin
  FComparison := nil;
end;

procedure TAtlasStructureComparisonTests.NamesTheCommand;
begin
  Assert.AreEqual('atlas.server.compareUnits', FComparison.Command);
end;

procedure TAtlasStructureComparisonTests.ArgumentsCarryBothVersionsAndUnits;
var
  mVersions: TAtlasStructureVersions;
  mUnit: TAtlasStructureUnit;
  mList: TJSONArray;
  mItem: TJSONObject;
  mUnits: TArray<TJSONObject>;
begin
  mVersions.Old.Text := 'Größe';
  mVersions.New.Text := 'neu';
  mUnit.FileName := 'Kasse.Bon.pas';
  mUnit.OldText := '';
  mUnit.NewText := 'unit Bon;';
  mList := TJSONObject.ParseJSONValue(FComparison.Arguments(mVersions, [mUnit])) as
    TJSONArray;
  try
    mItem := mList.Items[0] as TJSONObject;
    Assert.AreEqual(#$FEFF + 'Größe',
      TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(TJsonRead.Text(mItem, 'old'))));
    mUnits := TJsonRead.Objects(mItem, 'units');
    Assert.AreEqual(1, Integer(Length(mUnits)));
    Assert.AreEqual('Kasse.Bon.pas', TJsonRead.Text(mUnits[0], 'file'));
    Assert.AreEqual(#$FEFF + 'unit Bon;',
      TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(TJsonRead.Text(mUnits[0], 'new'))));
  finally
    mList.Free;
  end;
end;

procedure TAtlasStructureComparisonTests.ParsesEveryKind;
var
  mAnswer: TAtlasStructureAnswer;
  mIndex: Integer;
begin
  Assert.IsTrue(FComparison.Parse(cStructureComparisonAnswer, mAnswer));
  Assert.IsTrue(mAnswer.Parsed);
  Assert.AreEqual(18, mAnswer.Unchanged);
  Assert.AreEqual(Ord(High(TAtlasStructureChangeKind)), Integer(High(mAnswer.Changes)));
  for mIndex := 0 to High(mAnswer.Changes) do
  begin
    Assert.AreEqual(mIndex, Integer(Ord(mAnswer.Changes[mIndex].Kind)));
  end;
  Assert.AreEqual(12, mAnswer.Changes[0].AddedLines);
  Assert.AreEqual(4, mAnswer.Changes[0].RemovedLines);
  Assert.AreEqual(2, Integer(Length(mAnswer.Changes[0].OldLines)));
  Assert.AreEqual(2, mAnswer.Changes[0].OldLines[1].First);
  Assert.AreEqual(4, mAnswer.Changes[0].NewLines[1].Last);
  Assert.AreEqual(2, mAnswer.Changes[0].NewLine);
end;

procedure TAtlasStructureComparisonTests.ReportsSyntaxErrorAndBrokenAnswer;
var
  mAnswer: TAtlasStructureAnswer;
begin
  Assert.IsTrue(FComparison.Parse('{"parsed":false,"unchanged":0,"changes":[]}', mAnswer));
  Assert.IsFalse(mAnswer.Parsed);
  Assert.IsFalse(FComparison.Parse('', mAnswer));
  Assert.IsFalse(FComparison.Parse('{"error":"x"}', mAnswer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStructureComparisonTests);

end.
