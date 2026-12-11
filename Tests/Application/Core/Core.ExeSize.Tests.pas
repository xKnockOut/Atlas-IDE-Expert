unit Core.ExeSize.Tests;

// Tests der Größe der exe nach Units im Host (#559): Summen aus der Map neben der exe, Herkunft aus der Stückliste,
// kleine Units mit initialization, fehlende und nicht detaillierte Map, Fehler und die JSON-Antwort.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject,
  Core.ExeSize;

type
  [TestFixture]
  TCoreExeSizeTests = class
  private
    FProject: TSbomDiskProject;
    function Evaluate(AThreshold: Int64): TCoreExeSizeEntry;
    procedure WriteMap(const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SumsMatchTheSegments;
    [Test]
    procedure OriginComesFromTheBillOfMaterials;
    [Test]
    procedure SmallUnitWithInitializationIsMarked;
    [Test]
    procedure MissingMapIsNoError;
    [Test]
    procedure MapWithoutSegmentsIsNotDetailed;
    [Test]
    procedure MissingTargetGivesError;
    [Test]
    procedure JsonHasAllFields;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.ExeSize.Contract,
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Files,
  Core.Sbom;

const
  cHeader = 'Detailed map of segments'#13#10;
  cMain = ' 0001:00002000 00000200 C=CODE     S=.text    G=(none)   M=MainForm   ACBP=A9'#13#10;
  cSystem = ' 0001:00001000 00000620 C=CODE     S=.text    G=(none)   M=System   ACBP=A9'#13#10;
  cSystemData = ' 0002:00000000 00000100 C=DATA     S=.data    G=(none)   M=System   ACBP=A9'#13#10;
  cSpring = ' 0001:00003000 00000010 C=CODE     S=.text    G=(none)   M=Spring.Collections   ACBP=A9'#13#10;

function Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files :=
    function: ISbomFiles
    begin
      Result := TSbomDiskFiles.New;
    end;
end;

procedure TCoreExeSizeTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TCoreExeSizeTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TCoreExeSizeTests.WriteMap(const AText: string);
begin
  FProject.Add('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release' + PathDelim + 'Kasse.map',
    AText);
end;

function TCoreExeSizeTests.Evaluate(AThreshold: Int64): TCoreExeSizeEntry;
var
  mRequest: TCoreExeSizeRequest;
  mEntries: TArray<TCoreExeSizeEntry>;
  mError: string;
begin
  mRequest := Default(TCoreExeSizeRequest);
  mRequest.Target := FProject.ProjectFile;
  mRequest.Threshold := AThreshold;
  Assert.IsTrue(TCoreExeSize.Run(mRequest, TServerSettings.Default, Host, mEntries, mError), mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Result := mEntries[0];
end;

function UnitNamed(const AEntry: TCoreExeSizeEntry; const AName: string): TExeSizeUnit;
var
  mUnit: TExeSizeUnit;
begin
  Result := Default(TExeSizeUnit);
  for mUnit in AEntry.Report.Units do
  begin
    if SameText(mUnit.Name, AName) then
    begin
      Result := mUnit;
    end;
  end;
end;

procedure TCoreExeSizeTests.SumsMatchTheSegments;
var
  mEntry: TCoreExeSizeEntry;
begin
  WriteMap(cHeader + cMain + cSystem + cSystemData);
  mEntry := Evaluate(-1);
  Assert.IsTrue(mEntry.MapState = TExeSizeMapState.Ok);
  Assert.AreEqual(Int64($200 + $620 + $100), mEntry.Report.Total);
  Assert.AreEqual(Int64($720), UnitNamed(mEntry, 'System').Total);
  Assert.AreEqual('System', mEntry.Report.Units[0].Name);
end;

procedure TCoreExeSizeTests.OriginComesFromTheBillOfMaterials;
var
  mEntry: TCoreExeSizeEntry;
begin
  WriteMap(cHeader + cMain + cSystem + cSpring);
  mEntry := Evaluate(-1);
  Assert.AreEqual(Ord(TExeSizeOrigin.Project), Ord(UnitNamed(mEntry, 'MainForm').Origin), 'MainForm');
  Assert.AreEqual(Ord(TExeSizeOrigin.Library_), Ord(UnitNamed(mEntry, 'Spring.Collections').Origin), 'Spring');
  Assert.AreEqual(Ord(TExeSizeOrigin.Installation), Ord(UnitNamed(mEntry, 'System').Origin), 'System');
end;

procedure TCoreExeSizeTests.SmallUnitWithInitializationIsMarked;
var
  mEntry: TCoreExeSizeEntry;
begin
  WriteMap(cHeader + cMain + cSpring);
  mEntry := Evaluate(64);
  Assert.IsTrue(UnitNamed(mEntry, 'Spring.Collections').Small);
  Assert.IsFalse(UnitNamed(mEntry, 'MainForm').Small);
  Assert.IsFalse(UnitNamed(mEntry, 'Spring.Collections').InitOnly);
end;

procedure TCoreExeSizeTests.MissingMapIsNoError;
var
  mEntry: TCoreExeSizeEntry;
begin
  mEntry := Evaluate(-1);
  Assert.IsTrue(mEntry.MapState = TExeSizeMapState.NoMap);
  Assert.AreEqual(0, Integer(Length(mEntry.Report.Units)));
end;

procedure TCoreExeSizeTests.MapWithoutSegmentsIsNotDetailed;
var
  mEntry: TCoreExeSizeEntry;
begin
  WriteMap(' Start         Length     Name                   Class'#13#10);
  mEntry := Evaluate(-1);
  Assert.IsTrue(mEntry.MapState = TExeSizeMapState.NotDetailed);
end;

procedure TCoreExeSizeTests.MissingTargetGivesError;
var
  mRequest: TCoreExeSizeRequest;
  mEntries: TArray<TCoreExeSizeEntry>;
  mError: string;
begin
  mRequest := Default(TCoreExeSizeRequest);
  mRequest.Target := FProject.Path('Gibt' + PathDelim + 'Es.dproj');
  Assert.IsFalse(TCoreExeSize.Run(mRequest, TServerSettings.Default, Host, mEntries, mError));
  Assert.AreNotEqual('', mError);
end;

procedure TCoreExeSizeTests.JsonHasAllFields;
var
  mEntry: TCoreExeSizeEntry;
  mRoot, mFirst: TJSONObject;
  mUnits: TJSONArray;
begin
  WriteMap(cHeader + cMain + cSystem);
  mEntry := Evaluate(-1);
  mRoot := TJSONObject.ParseJSONValue(TCoreExeSize.ToJson([mEntry])) as TJSONObject;
  try
    mFirst := (mRoot.GetValue('entries') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('ok', mFirst.GetValue<string>('state'));
    Assert.AreEqual(Int64($820), mFirst.GetValue<Int64>('total'));
    Assert.IsNotNull(mFirst.GetValue('groups'));
    mUnits := mFirst.GetValue('units') as TJSONArray;
    Assert.AreEqual('System', TJSONObject(mUnits.Items[0]).GetValue<string>('name'));
  finally
    mRoot.Free;
  end;
end;

end.
