unit Atlas.IDE.Welcome.Page.Settings.Tests;

// Einstellungen der Willkommensseite, die nur ihr Modul liest (A-01): dieselben Namen und Vorgaben wie im Schema.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TWelcomePageSettingsTests = class
  public
    /// <summary>Jede mitgetragene Einstellung der Seite hat genau ein Feld und umgekehrt.</summary>
    [Test]
    procedure FieldsMatchCatalogNames;
    /// <summary>Die Vorgaben der Unit sind die des Schemas.</summary>
    [Test]
    procedure DefaultsMatchCatalog;
    /// <summary>StoreIn legt begrenzte Werte ab und lässt die übrigen Einstellungen stehen.</summary>
    [Test]
    procedure StoreInKeepsOtherSettings;
    /// <summary>Die angemeldete Prüfung begrenzt gespeicherte Werte, auch wenn sie niemand über From liest.</summary>
    [Test]
    procedure RegisteredRuleLimitsValues;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleValues,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Page.Settings;

/// <summary>Schreibt jeden Wert als Text nach AInto; ein Name darf nur einmal vorkommen.</summary>
function Recorder(AInto: TDictionary<string, string>): TAtlasSettingsExchange;
var
  mStore: TAtlasSettingsIo;
begin
  mStore := Default(TAtlasSettingsIo);
  mStore.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    begin
      AInto.Add(AName, IntToStr(AValue));
    end;
  mStore.WriteString :=
    procedure(const AName, AValue: string)
    begin
      AInto.Add(AName, AValue);
    end;
  Result := TAtlasSettingsExchange.Writer(mStore);
end;

/// <summary>Gehört die mitgetragene Einstellung AName der Willkommensseite? Testergebnisse, Sprint und Versionen
/// liest nur der Tracker (Atlas.IDE.Tracker.Issues.Internals.Settings).</summary>
function IsOwn(const AName: string): Boolean;
begin
  Result := (AName = 'WhatsNewSeen') or (StartsStr('WelcomePage', AName) and
    not StartsStr('WelcomePageTests', AName) and (AName <> 'WelcomePageSprint') and (AName <> 'WelcomePageVersions'));
end;

{ TWelcomePageSettingsTests }

procedure TWelcomePageSettingsTests.FieldsMatchCatalogNames;
var
  mFields: TDictionary<string, string>;
  mWelcome: TAtlasWelcomeValues;
  mName: string;
  mCount: Integer;
begin
  mCount := 0;
  mFields := TDictionary<string, string>.Create;
  try
    mWelcome := TAtlasWelcomeSettings.Defaults;
    TAtlasWelcomeSettings.Exchange(mWelcome, Recorder(mFields));
    for mName in TAtlasModuleValues.Names do
    begin
      if IsOwn(mName) then
      begin
        Inc(mCount);
        Assert.IsTrue(mFields.ContainsKey(mName), mName + ' ohne Feld');
      end;
    end;
    Assert.AreEqual(mCount, Integer(mFields.Count), 'Feld ohne Eintrag im Schema');
  finally
    mFields.Free;
  end;
end;

procedure TWelcomePageSettingsTests.DefaultsMatchCatalog;
var
  mFields, mCatalog: TDictionary<string, string>;
  mWelcome: TAtlasWelcomeValues;
  mPair: TPair<string, string>;
begin
  mFields := TDictionary<string, string>.Create;
  mCatalog := TDictionary<string, string>.Create;
  try
    mWelcome := TAtlasWelcomeSettings.Defaults;
    TAtlasWelcomeSettings.Exchange(mWelcome, Recorder(mFields));
    TAtlasModuleValues.Defaults.Exchange(Recorder(mCatalog));
    for mPair in mFields do
    begin
      Assert.AreEqual(mCatalog[mPair.Key], mPair.Value, mPair.Key);
    end;
  finally
    mCatalog.Free;
    mFields.Free;
  end;
end;

procedure TWelcomePageSettingsTests.StoreInKeepsOtherSettings;
var
  mSettings: TAtlasPluginSettings;
  mWelcome: TAtlasWelcomeValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.WelcomePageTrendsPoints := 12;
  mWelcome := TAtlasWelcomeSettings.From(mSettings);
  mWelcome.WelcomePageColumns := 9;
  mWelcome.WelcomePageLayout := ' ATLAS ';
  TAtlasWelcomeSettings.StoreIn(mWelcome, mSettings);
  Assert.AreEqual(3, NumberSetting(mSettings, 'WelcomePageColumns'), 'auf 1 bis 3 begrenzt');
  Assert.AreEqual('atlas', TextSetting(mSettings, 'WelcomePageLayout'));
  Assert.IsTrue(FlagSetting(mSettings, 'WelcomePageHeader'));
  Assert.AreEqual(12, mSettings.WelcomePageTrendsPoints);
end;

procedure TWelcomePageSettingsTests.RegisteredRuleLimitsValues;
var
  mSettings: TAtlasPluginSettings;
  mRegistration: IAtlasRegistration;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'WelcomePageMaxProjects', 500);
  mSettings.Normalize;
  Assert.AreEqual(500, NumberSetting(mSettings, 'WelcomePageMaxProjects'), 'ohne das Modul unverändert');
  mRegistration := TAtlasWelcomeSettings.AddRule;
  try
    mSettings.Normalize;
  finally
    mRegistration.Revoke;
  end;
  Assert.AreEqual(30, NumberSetting(mSettings, 'WelcomePageMaxProjects'));
end;

initialization
  TDUnitX.RegisterTestFixture(TWelcomePageSettingsTests);

end.
