unit Atlas.IDE.EditorSettings.Reader.Tests;

// Fassade der Plugin-Einstellungen für die Editor-Funktionen: liest über TAtlasSettings; ohne Quelle gelten die
// Vorgaben, die Schalter gelten nur mit eingeschaltetem Plugin.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorSettingsReaderTests = class
  private
    FPrevious: TAtlasSettingsSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourceDefaultsApply;
    [Test]
    procedure SwitchesNeedPluginEnabled;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.EditorSettings.Reader;

{ TAtlasEditorSettingsReaderTests }

procedure TAtlasEditorSettingsReaderTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
end;

procedure TAtlasEditorSettingsReaderTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasEditorSettingsReaderTests.WithoutSourceDefaultsApply;
var
  mDefaults: TAtlasPluginSettings;
begin
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  mDefaults := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(mDefaults.Enabled and mDefaults.InlayHints, TAtlasEditorSettings.InlayHintsOn);
  Assert.AreEqual(mDefaults.InlayHints, TAtlasEditorSettings.Current.InlayHints);
end;

procedure TAtlasEditorSettingsReaderTests.SwitchesNeedPluginEnabled;
var
  mSource: TAtlasSettingsSource;
  mValues: TAtlasPluginSettings;
  mRevision: Cardinal;
begin
  mValues := TAtlasPluginSettings.Defaults;
  mValues.Enabled := True;
  mValues.InlayHints := True;
  mRevision := 1;
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mValues;
    end;
  mSource.Revision :=
    function: Cardinal
    begin
      Result := mRevision;
    end;
  mSource.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      mValues := ASettings;
      Inc(mRevision);
    end;
  TAtlasSettings.Use(mSource);
  Assert.IsTrue(TAtlasEditorSettings.InlayHintsOn);
  mValues.Enabled := False;
  TAtlasEditorSettings.Update(mValues);
  Assert.IsFalse(TAtlasEditorSettings.InlayHintsOn);
  TAtlasSettings.Use(FPrevious);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorSettingsReaderTests);

end.
