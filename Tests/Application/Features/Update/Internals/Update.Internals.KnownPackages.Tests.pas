unit Update.Internals.KnownPackages.Tests;

// Tests des Update-Installers (#1519): Known Packages: Planung, Rückfall und fremde Profile.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.UpdateFakes;

type
  [TestFixture]
  TUpdateInternalsKnownPackagesTests = class
  private
    FFake: TFakeUpdateSystem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PlansKnownPackages;
    [Test]
    procedure PlanRemovesLegacyAndDisabled;
    [Test]
    procedure RevertRestoresRegistry;
    [Test]
    procedure FindsUseInOtherProfile;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Updates.Contract,
  Atlas.Common.Updates.Ides,
  Update.Internals.KnownPackages;

const
  cKey = 'Software\Embarcadero\BDS\37.0';
  cKnown = cKey + '\Known Packages';
  cDir = 'C:\Atlas\Win32';

{ TUpdateInternalsKnownPackagesTests }

procedure TUpdateInternalsKnownPackagesTests.Setup;
begin
  FFake := TFakeUpdateSystem.Create;
end;

procedure TUpdateInternalsKnownPackagesTests.TearDown;
begin
  FreeAndNil(FFake);
end;

function Target: TUpdatePackageTarget;
begin
  Result := Default(TUpdatePackageTarget);
  Result.RegistryKey := cKey;
  Result.Platform := TUpdateIdes.cWin32;
  Result.PackageDir := cDir;
  Result.Suffix := '370';
end;

procedure TUpdateInternalsKnownPackagesTests.PlansKnownPackages;
var
  mChanges: TArray<TUpdateRegistryChange>;
begin
  FFake.Registry.WriteValue(cKnown, cDir + '\Atlas.IDE.Base370.bpl', 'Atlas Base');
  FFake.Registry.WriteValue(cKnown, cDir + '\Atlas.IDE.Debugger370.bpl', 'Atlas Debugger');
  FFake.Registry.WriteValue(cKnown, 'C:\Fremd\Anderer370.bpl', 'Fremd');
  // Gleicher Name aus einem anderen Ordner: wird ersetzt.
  FFake.Registry.WriteValue(cKnown, 'D:\Alt\Atlas.IDE.Search370.bpl', 'Atlas Search');
  mChanges := TUpdateKnownPackages.Plan(FFake.Registry, Target, TArray<string>.Create('Atlas.IDE.Search',
    'Atlas.IDE.Base'));
  TUpdateKnownPackages.Apply(FFake.Registry, mChanges);
  Assert.AreEqual(cDir + '\Atlas.IDE.Base370.bpl=Atlas Base;C:\Fremd\Anderer370.bpl=Fremd;' + cDir +
    '\Atlas.IDE.Search370.bpl=Atlas Search;', FFake.Registry.Dump(cKnown));
  Assert.AreEqual(2, Integer(Length(TUpdateKnownPackages.Registered(FFake.Registry, Target))));
end;

procedure TUpdateInternalsKnownPackagesTests.PlanRemovesLegacyAndDisabled;
var
  mChanges: TArray<TUpdateRegistryChange>;
begin
  FFake.Registry.WriteValue(cKnown, 'C:\Tools\Atlas.IDE.Expert370.bpl', 'Atlas 1.x');
  FFake.Registry.WriteValue(cKey + '\Disabled Packages', cDir + '\Atlas.IDE.Base370.bpl', 'Atlas Base');
  FFake.Registry.WriteValue(cKey + '\Disabled Packages', 'C:\Fremd\Anderer370.bpl', 'Fremd');
  mChanges := TUpdateKnownPackages.Plan(FFake.Registry, Target, TArray<string>.Create('Atlas.IDE.Base'));
  TUpdateKnownPackages.Apply(FFake.Registry, mChanges);
  Assert.AreEqual(cDir + '\Atlas.IDE.Base370.bpl=Atlas Base;', FFake.Registry.Dump(cKnown));
  Assert.AreEqual('C:\Fremd\Anderer370.bpl=Fremd;', FFake.Registry.Dump(cKey + '\Disabled Packages'));
end;

/// <summary>Werte ohne Reihenfolge: Der Rückfall stellt Inhalt her, nicht die Reihenfolge.</summary>
function Sorted(const ADump: string): string;
var
  mParts: TArray<string>;
begin
  mParts := ADump.Split([';'], TStringSplitOptions.ExcludeEmpty);
  TArray.Sort<string>(mParts);
  Result := string.Join(';', mParts);
end;

procedure TUpdateInternalsKnownPackagesTests.RevertRestoresRegistry;
var
  mChanges: TArray<TUpdateRegistryChange>;
  mBefore: string;
begin
  FFake.Registry.WriteValue(cKnown, cDir + '\Atlas.IDE.Debugger370.bpl', 'Atlas Debugger');
  FFake.Registry.WriteValue(cKnown, 'C:\Tools\BetterDelphiLSP290.bpl', 'Alt');
  mBefore := Sorted(FFake.Registry.Dump(cKnown));
  mChanges := TUpdateKnownPackages.Plan(FFake.Registry, Target, TArray<string>.Create('Atlas.IDE.Base'));
  TUpdateKnownPackages.Apply(FFake.Registry, mChanges);
  Assert.AreNotEqual(mBefore, Sorted(FFake.Registry.Dump(cKnown)));
  TUpdateKnownPackages.Revert(FFake.Registry, mChanges);
  Assert.AreEqual(mBefore, Sorted(FFake.Registry.Dump(cKnown)));
end;

procedure TUpdateInternalsKnownPackagesTests.FindsUseInOtherProfile;
begin
  FFake.Registry.WriteValue(cKnown, cDir + '\Atlas.IDE.Debugger370.bpl', 'Atlas Debugger');
  Assert.IsFalse(TUpdateKnownPackages.UsedElsewhere(FFake.Registry, cDir + '\Atlas.IDE.Debugger370.bpl', cKey));
  FFake.Registry.WriteValue('Software\Embarcadero\Test\37.0\Known Packages', cDir + '\Atlas.IDE.Debugger370.bpl',
    'Atlas Debugger');
  Assert.IsTrue(TUpdateKnownPackages.UsedElsewhere(FFake.Registry, cDir + '\atlas.ide.debugger370.bpl', cKey));
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInternalsKnownPackagesTests);

end.
