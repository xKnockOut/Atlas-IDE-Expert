unit Atlas.Plugin.Processes.LoadedModules.Tests;

// Tests für die geladenen Module des Prozesses (#3380, Windows).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasLoadedModulesTests = class
  public
    [Test]
    procedure ContainsOwnProgramAndRtl;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Processes.LoadedModules;

/// <summary>Ein Modul mit dem Dateinamen AName (ohne Pfad) ist geladen.</summary>
function Has(const AModules: TArray<string>; const AName: string): Boolean;
var
  mModule: string;
begin
  Result := False;
  for mModule in AModules do
  begin
    if SameText(ExtractFileName(mModule), AName) then
    begin
      Result := True;
    end;
  end;
end;

procedure TAtlasLoadedModulesTests.ContainsOwnProgramAndRtl;
var
  mModules: TArray<string>;
begin
  mModules := TAtlasLoadedModules.Names;
  Assert.IsTrue(Has(mModules, ExtractFileName(ParamStr(0))), 'das Testprogramm selbst');
  Assert.IsTrue(Has(mModules, 'kernel32.dll'), 'Windows-Systemmodul mit vollem Pfad');
  mModules := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLoadedModulesTests);

end.
