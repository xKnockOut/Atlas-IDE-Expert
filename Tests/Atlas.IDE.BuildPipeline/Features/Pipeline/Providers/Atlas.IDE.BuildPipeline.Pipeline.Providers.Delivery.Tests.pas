unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery.Tests;

// Entscheidungen zu SDK und Bereitstellung (#2659) für die Shell, ohne laufenden Build.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryChecksTests = class
  public
    [Test]
    procedure OnlyWindowsNeedsNoSdk;
    /// <summary>Dateien neben der EXE sucht die Prüfung auf der Platte.</summary>
    [Test]
    procedure MissingFileNextToTheExeIsReported;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery;

function Checks: IAtlasDeliveryChecks;
begin
  Result := TAtlasDeliveryChecks.Create;
end;

{ TAtlasDeliveryChecksTests }

procedure TAtlasDeliveryChecksTests.OnlyWindowsNeedsNoSdk;
begin
  Assert.IsTrue(Checks.IsWindows('Win64'));
  Assert.IsFalse(Checks.IsWindows('Linux64'));
  Assert.IsFalse(Checks.NeedsSdk('Win64'));
  Assert.IsTrue(Checks.NeedsSdk('Linux64'));
end;

procedure TAtlasDeliveryChecksTests.MissingFileNextToTheExeIsReported;
var
  mInput: TAtlasDeliveryInput;
  mFiles: TAtlasDeliveryFiles;
  mFindings: TAtlasDeliveryFindings;
begin
  SetLength(mFiles, 1);
  mFiles[0] := Default(TAtlasDeliveryFile);
  mFiles[0].Name := 'gibtesnicht.dll';
  mFiles[0].Origin := TAtlasDeliveryOrigin.Required;
  mInput := Default(TAtlasDeliveryInput);
  mInput.Platform := 'Win64';
  mInput.Files := mFiles;
  mInput.OutputFolder := 'C:\gibt-es-nicht\';
  mFindings := Checks.Evaluate(TAtlasDeliveryPart.Files, mInput);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotInOutput);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryChecksTests);

end.
