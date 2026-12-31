unit Atlas.IDE.Build.ChangeCost.Providers.MeasureFile.Tests;

// Kosten einer Änderung (#2636), Ablage der Messungen: fehlende Datei, Hin- und Rückweg in einem neuen Ordner und ein
// Schreibfehler, der keine Ausnahme auslöst.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ChangeCost.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasChangeCostMeasureFileTests = class
  private
    FFolder: string;
    /// <summary>Ablage im Ordner AFolder.</summary>
    function Store(const AFolder: string): IAtlasChangeCostMeasureFile;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingFileReadsNothing;
    [Test]
    procedure WritesAndReadsInANewFolder;
    [Test]
    procedure WriteFailureRaisesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.ChangeCost.Providers.MeasureFile;

{ TAtlasChangeCostMeasureFileTests }

function TAtlasChangeCostMeasureFileTests.Store(const AFolder: string): IAtlasChangeCostMeasureFile;
begin
  Result := TAtlasChangeCostMeasureFile.Create(AFolder);
end;

procedure TAtlasChangeCostMeasureFileTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasChangeCostFile' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasChangeCostMeasureFileTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasChangeCostMeasureFileTests.MissingFileReadsNothing;
var
  mText: string;
begin
  Assert.IsFalse(Store(FFolder).TryRead(mText));
end;

procedure TAtlasChangeCostMeasureFileTests.WritesAndReadsInANewFolder;
var
  mFolder, mText: string;
begin
  mFolder := TPath.Combine(FFolder, 'Atlas');
  Store(mFolder).Write('[{"durationMs":5,"units":2}]');
  Assert.IsTrue(TFile.Exists(TPath.Combine(mFolder, 'change-cost.json')));
  Assert.IsTrue(Store(mFolder).TryRead(mText));
  Assert.AreEqual('[{"durationMs":5,"units":2}]', mText);
end;

procedure TAtlasChangeCostMeasureFileTests.WriteFailureRaisesNothing;
var
  mBlocked, mText: string;
begin
  // Eine Datei steht dort, wo der Ordner hin müsste.
  mBlocked := TPath.Combine(FFolder, 'Atlas');
  TFile.WriteAllText(mBlocked, 'x');
  Store(mBlocked).Write('[]');
  Assert.IsFalse(Store(mBlocked).TryRead(mText));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangeCostMeasureFileTests);

end.
