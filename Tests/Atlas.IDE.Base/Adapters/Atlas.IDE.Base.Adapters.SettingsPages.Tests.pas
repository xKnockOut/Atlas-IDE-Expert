unit Atlas.IDE.Base.Adapters.SettingsPages.Tests;

// Jeder Aufruf des Vertrags kommt mit seinen Angaben am passenden Haken an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSettingsPagesTests = class
  public
    [Test]
    procedure PassesCallsToHooks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsPages,
  Atlas.IDE.Base.Adapters.SettingsPages;

{ TAtlasSettingsPagesTests }

procedure TAtlasSettingsPagesTests.PassesCallsToHooks;
var
  mHooks: TAtlasSettingsPagesHooks;
  mItem: IAtlasSettingsPages;
  mLog: string;
begin
  mHooks.ShowSetting :=
    procedure(const AKey, AArgument: string)
    begin
      mLog := mLog + Format('%s=%s;', [AKey, AArgument]);
    end;
  mHooks.ShowVcsServer :=
    procedure(const AFolder: string)
    begin
      mLog := mLog + AFolder + ';';
    end;
  mHooks.ShowIdePage :=
    function(const AName: string): Boolean
    begin
      Result := AName = 'IDE';
    end;
  mHooks.ShowModulePage :=
    function(const AName: string): Boolean
    begin
      Result := AName = 'modules.a';
    end;
  mItem := TAtlasIdeSettingsPages.Create(mHooks);
  mItem.ShowSetting('Key', 'Vorgabe');
  mItem.ShowVcsServer('Ordner');
  Assert.AreEqual('Key=Vorgabe;Ordner;', mLog);
  Assert.IsTrue(mItem.ShowIdePage('IDE'));
  Assert.IsFalse(mItem.ShowIdePage('modules.a'));
  Assert.IsTrue(mItem.ShowModulePage('modules.a'));
  Assert.IsFalse(mItem.ShowModulePage('IDE'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPagesTests);

end.
