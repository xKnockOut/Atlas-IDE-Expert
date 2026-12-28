unit Atlas.Plugin.Settings.ModuleSettings.Tests;

// Grundlage für die Einstellungen eines Moduls (A-01): Vorgaben aus dem Schema, Grenzen, Speichern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TModuleSettingsTests = class
  private
    FSource: TAtlasSettingsSource;
  public
    /// <summary>Merkt sich die Quelle der Einstellungen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Setzt die gemerkte Quelle wieder ein.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Defaults liest die Vorgaben aus dem Schema.</summary>
    [Test]
    procedure DefaultsComeFromSchema;
    /// <summary>From bringt Werte in ihre Grenzen, StoreIn ebenso und lässt die übrigen stehen.</summary>
    [Test]
    procedure FromAndStoreInLimitValues;
    /// <summary>AddRule begrenzt die mitgetragenen Werte, solange die Anmeldung besteht.</summary>
    [Test]
    procedure RuleLimitsValues;
    /// <summary>Update speichert über den gespeicherten Einstellungen.</summary>
    [Test]
    procedure UpdateWritesToStored;
    /// <summary>Current liest nur bei neuer Revision oder neuer Quelle neu.</summary>
    [Test]
    procedure CurrentFollowsRevisionAndSource;
    /// <summary>Shared liefert die Einstellungen des Plugins aus derselben Quelle.</summary>
    [Test]
    procedure SharedReadsPluginSettings;
    /// <summary>From liest die wirksamen Einstellungen nur einmal je Revision, andere jedes Mal.</summary>
    [Test]
    procedure FromReusesCurrentValues;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values;

const
  /// <summary>Mitgetragene Zahl und Schalter der Willkommensseite, Vorgaben 2 und True.</summary>
  cColumns = 'WelcomePageColumns';
  cHeader = 'WelcomePageHeader';
  cMaxColumns = 3;

type
  /// <summary>Werte des Beispiels.</summary>
  TSampleValues = record
    Columns: Integer;
    Header: Boolean;
  end;

  /// <summary>Einstellungen eines Beispielmoduls.</summary>
  TSampleSettings = class(TAtlasModuleSettings<TSampleValues>)
  public
    /// <summary>Zwei Felder unter ihren Registry-Namen.</summary>
    class procedure Exchange(var AValues: TSampleValues; const AIo: TAtlasSettingsExchange); override;
    /// <summary>Spalten auf 1 bis cMaxColumns.</summary>
    class procedure Normalize(var AValues: TSampleValues); override;
  end;

var
  /// <summary>Stand der Testquelle.</summary>
  GStored: TAtlasPluginSettings;
  GRevision: Cardinal;
  /// <summary>Aufrufe von TSampleSettings.Normalize.</summary>
  GNormalized: Integer;

/// <summary>Quelle, die GStored liest und schreibt.</summary>
function TestSource: TAtlasSettingsSource;
begin
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := GStored;
    end;
  Result.Stored := Result.Current;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      GStored := ASettings;
    end;
  Result.Revision :=
    function: Cardinal
    begin
      Result := GRevision;
    end;
end;

{ TSampleSettings }

class procedure TSampleSettings.Exchange(var AValues: TSampleValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Number(cColumns, AValues.Columns);
  AIo.Flag(cHeader, AValues.Header);
end;

class procedure TSampleSettings.Normalize(var AValues: TSampleValues);
begin
  Inc(GNormalized);
  AValues.Columns := EnsureRange(AValues.Columns, 1, cMaxColumns);
end;

{ TModuleSettingsTests }

procedure TModuleSettingsTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  GStored := TAtlasPluginSettings.Defaults;
  GRevision := 1;
  TAtlasSettings.Use(TestSource);
end;

procedure TModuleSettingsTests.TearDown;
begin
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  GStored := Default(TAtlasPluginSettings);
end;

procedure TModuleSettingsTests.DefaultsComeFromSchema;
var
  mValues: TSampleValues;
begin
  mValues := TSampleSettings.Defaults;
  Assert.AreEqual(2, mValues.Columns);
  Assert.IsTrue(mValues.Header);
end;

procedure TModuleSettingsTests.FromAndStoreInLimitValues;
var
  mSettings: TAtlasPluginSettings;
  mValues: TSampleValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, cColumns, 9);
  PutSetting(mSettings, 'WelcomePageMaxProjects', 7);
  mValues := TSampleSettings.From(mSettings);
  Assert.AreEqual(cMaxColumns, mValues.Columns);
  mValues.Columns := 0;
  mValues.Header := False;
  TSampleSettings.StoreIn(mValues, mSettings);
  Assert.AreEqual(1, NumberSetting(mSettings, cColumns));
  Assert.IsFalse(FlagSetting(mSettings, cHeader));
  Assert.AreEqual(7, NumberSetting(mSettings, 'WelcomePageMaxProjects'), 'fremder Wert bleibt');
end;

procedure TModuleSettingsTests.RuleLimitsValues;
var
  mSettings: TAtlasPluginSettings;
  mRegistration: IAtlasRegistration;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, cColumns, 9);
  mRegistration := TSampleSettings.AddRule;
  try
    mSettings.Normalize;
  finally
    mRegistration.Revoke;
  end;
  Assert.AreEqual(cMaxColumns, NumberSetting(mSettings, cColumns));
  PutSetting(mSettings, cColumns, 9);
  mSettings.Normalize;
  Assert.AreEqual(9, NumberSetting(mSettings, cColumns), 'gelöst');
end;

procedure TModuleSettingsTests.UpdateWritesToStored;
var
  mValues: TSampleValues;
begin
  mValues := TSampleSettings.Stored;
  mValues.Columns := 3;
  TSampleSettings.Update(mValues);
  Inc(GRevision);
  Assert.AreEqual(3, NumberSetting(GStored, cColumns));
  Assert.AreEqual(3, TSampleSettings.Current.Columns);
end;

procedure TModuleSettingsTests.CurrentFollowsRevisionAndSource;
var
  mSource: TAtlasSettingsSource;
begin
  Assert.AreEqual(2, TSampleSettings.Current.Columns);
  PutSetting(GStored, cColumns, 3);
  Assert.AreEqual(2, TSampleSettings.Current.Columns, 'gleiche Revision');
  Inc(GRevision);
  Assert.AreEqual(3, TSampleSettings.Current.Columns);
  PutSetting(GStored, cColumns, 1);
  TAtlasSettings.Use(TestSource);
  Assert.AreEqual(1, TSampleSettings.Current.Columns, 'neue Quelle, gleiche Revision');
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  Assert.AreEqual(2, TSampleSettings.Current.Columns, 'ohne Quelle die Vorgaben');
  mSource := TestSource;
  mSource.Revision := nil;
  TAtlasSettings.Use(mSource);
  Assert.AreEqual(1, TSampleSettings.Current.Columns, 'Quelle ohne Revision');
  PutSetting(GStored, cColumns, 3);
  Assert.AreEqual(3, TSampleSettings.Current.Columns, 'ohne Revision immer neu gelesen');
end;

procedure TModuleSettingsTests.SharedReadsPluginSettings;
begin
  GStored.Outline := False;
  Assert.IsFalse(TSampleSettings.Shared.Outline);
  GStored.Outline := True;
  Assert.IsTrue(TSampleSettings.Shared.Outline);
end;

procedure TModuleSettingsTests.FromReusesCurrentValues;
var
  mOther: TAtlasPluginSettings;
begin
  Assert.AreEqual(2, TSampleSettings.Current.Columns);
  GNormalized := 0;
  Assert.AreEqual(2, TSampleSettings.From(TAtlasSettings.Current).Columns);
  Assert.AreEqual(0, GNormalized, 'wirksame Einstellungen: Kopie genügt');
  mOther := TAtlasSettings.Current;
  PutSetting(mOther, cColumns, 3);
  Assert.AreEqual(3, TSampleSettings.From(mOther).Columns, 'geänderte Einstellungen neu gelesen');
  Assert.AreEqual(2, TSampleSettings.Current.Columns, 'Kopie unberührt');
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleSettingsTests);

end.
