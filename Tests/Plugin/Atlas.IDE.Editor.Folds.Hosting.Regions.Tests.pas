/// <summary>Regionen beim Öffnen (#1814) ohne IDE: Einstellung und Befehle mit und ohne laufendes Feature.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht. Die Rechnung prüft
/// Atlas.IDE.Editor.Folds.Internals.Regions.Tests.</remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Regions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  /// <summary>Befehle der Composition nach editor.regionFolds und vor bzw. nach dem Anmelden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasRegionFoldsHostingTests = class
  private
    FSource: TAtlasSettingsSource;
    /// <summary>Einstellungen mit editor.regionFolds = AMode.</summary>
    procedure UseSettings(const AMode: string);
  public
    /// <summary>Merkt die Quelle der Einstellungen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ab und setzt die Quelle zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eingeschaltet nur zwischen Install und Uninstall und nicht mit off.</summary>
    [Test]
    procedure EnabledFollowsInstallAndSetting;
    /// <summary>Notifier und Zeitgeber lassen sich ohne Dienste der IDE anlegen und freigeben.</summary>
    [Test]
    procedure LivesWithoutIde;
    /// <summary>Befehle ohne Editor tun nichts, auch ohne laufendes Feature.</summary>
    [Test]
    procedure CommandsWithoutEditor;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Folds.Composition,
  Atlas.IDE.Editor.Folds.Hosting.Regions,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Providers.Regions;

{ TAtlasRegionFoldsHostingTests }

procedure TAtlasRegionFoldsHostingTests.Setup;
begin
  FSource := TAtlasSettings.Source;
end;

procedure TAtlasRegionFoldsHostingTests.TearDown;
begin
  TAtlasFoldsComposition.Uninstall;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasRegionFoldsHostingTests.UseSettings(const AMode: string);
var
  mSource: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
  mValues: TAtlasFoldsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := True;
  mValues := TAtlasFoldsSettings.Defaults;
  mValues.RegionFolds := AMode;
  TAtlasFoldsSettings.StoreIn(mValues, mSettings);
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mSettings;
    end;
  TAtlasSettings.Use(mSource);
end;

procedure TAtlasRegionFoldsHostingTests.EnabledFollowsInstallAndSetting;
var
  mActions: TAtlasRegionFoldActions;
begin
  UseSettings('collapse');
  mActions := TAtlasFoldsComposition.Actions;
  Assert.IsFalse(mActions.IsEnabled, 'vor Install');
  TAtlasFoldsComposition.Install(TAtlasEditorCommandView.Create(nil, nil));
  Assert.IsTrue(mActions.IsEnabled, 'collapse');
  UseSettings('off');
  Assert.IsFalse(mActions.IsEnabled, 'off');
  UseSettings('collapse');
  TAtlasFoldsComposition.Uninstall;
  Assert.IsFalse(mActions.IsEnabled, 'nach Uninstall');
end;

procedure TAtlasRegionFoldsHostingTests.LivesWithoutIde;
var
  mRules: IAtlasRegionFolds;
  mFolds: TAtlasIdeRegionFolds;
begin
  UseSettings('expand');
  mRules := TAtlasRegionFoldsProvider.Create;
  mFolds := TAtlasIdeRegionFolds.Create(mRules);
  try
    Assert.IsTrue(mFolds.Enabled);
    mFolds.ViewActivated;
  finally
    mFolds.Free;
  end;
end;

procedure TAtlasRegionFoldsHostingTests.CommandsWithoutEditor;
var
  mActions: TAtlasRegionFoldActions;
begin
  UseSettings('collapse');
  mActions := TAtlasFoldsComposition.Actions;
  mActions.CollapseAll();
  mActions.ViewActivated();
  TAtlasFoldsComposition.Install(TAtlasEditorCommandView.Create(nil, nil));
  mActions.CollapseAll();
  mActions.ExpandAll();
  mActions.ViewActivated();
  Assert.IsTrue(mActions.IsEnabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRegionFoldsHostingTests);

end.
