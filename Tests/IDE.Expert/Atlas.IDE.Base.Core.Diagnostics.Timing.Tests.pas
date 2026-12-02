unit Atlas.IDE.Base.Core.Diagnostics.Timing.Tests;

// Diagnosemodus: Ablage der letzten Daten und Umschalten über die Shell.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeDiagnosticModeTests = class
  public
    [Test]
    procedure LastDataFileIsExportFile;
    [Test]
    procedure ToggleSwitchesQuickToggle;
    [Test]
    procedure ToggleWithoutShellDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.IDE.Base.Core.Diagnostics.Timing;

procedure TAtlasIdeDiagnosticModeTests.LastDataFileIsExportFile;
begin
  Assert.AreEqual(TAtlasDiagnosticExport.LastDataFile, TAtlasIdeDiagnosticMode.LastDataFile);
end;

procedure TAtlasIdeDiagnosticModeTests.ToggleSwitchesQuickToggle;
var
  mKey: string;
begin
  mKey := '';
  TAtlasIdeDiagnosticMode.OnSwitch :=
    procedure(AKey: string)
    begin
      mKey := AKey;
    end;
  try
    TAtlasIdeDiagnosticMode.Toggle;
  finally
    TAtlasIdeDiagnosticMode.OnSwitch := nil;
  end;
  Assert.AreEqual(TAtlasIdeDiagnosticMode.cToggleKey, mKey);
end;

procedure TAtlasIdeDiagnosticModeTests.ToggleWithoutShellDoesNothing;
begin
  TAtlasIdeDiagnosticMode.OnSwitch := nil;
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeDiagnosticMode.Toggle;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeDiagnosticModeTests);

end.
