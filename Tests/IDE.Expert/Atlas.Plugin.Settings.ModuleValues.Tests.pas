unit Atlas.Plugin.Settings.ModuleValues.Tests;

// Werte der Einstellungen, die Modulen gehören (A-01): nach Namen mitgetragen, mit Art und Vorgabe aus dem Katalog.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModuleValuesTests = class
  public
    /// <summary>Vorgaben und Arten kommen aus dem Schema.</summary>
    [Test]
    procedure DefaultsComeFromCatalog;
    /// <summary>Speichern und Laden behält jeden Wert, auch ohne das Modul.</summary>
    [Test]
    procedure SaveAndLoadKeepValues;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn die andere geändert wird.</summary>
    [Test]
    procedure CopiesAreIndependent;
    /// <summary>Unbekannte Namen, fremde Arten und Namen der eigenen Bereiche werden nicht mitgetragen.</summary>
    [Test]
    procedure OtherNamesKeepValueOfCaller;
    /// <summary>Eine angemeldete Prüfung wirkt beim Normalisieren, nach dem Lösen nicht mehr.</summary>
    [Test]
    procedure RulesApplyWhileRegistered;
    /// <summary>Leer angelegte Einstellungen lesen Vorgaben.</summary>
    [Test]
    procedure EmptyRecordReadsDefaults;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleValues,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values;

const
  /// <summary>Einstellungen des Moduls Willkommensseite je Art.</summary>
  cFlag = 'WelcomePageUnsaved';
  cNumber = 'WelcomePageColumns';
  cText = 'WelcomePageLayout';

/// <summary>Zahl unter AName in AValues; ADefault, wenn sie nicht mitgetragen wird.</summary>
function NumberIn(const AValues: TAtlasModuleValues; const AName: string; ADefault: Integer): Integer;
begin
  Result := ADefault;
  AValues.Reader.Number(AName, Result);
end;

/// <summary>Text unter AName in AValues; ADefault, wenn er nicht mitgetragen wird.</summary>
function TextIn(const AValues: TAtlasModuleValues; const AName, ADefault: string): string;
begin
  Result := ADefault;
  AValues.Reader.Text(AName, Result);
end;

/// <summary>AValues mit der Zahl AValue unter AName.</summary>
function WithNumber(const AValues: TAtlasModuleValues; const AName: string; AValue: Integer): TAtlasModuleValues;
var
  mName: string;
  mValue: Integer;
begin
  Result := AValues;
  mName := AName;
  mValue := AValue;
  Result.Write(
    procedure(AIo: TAtlasSettingsExchange)
    begin
      AIo.Number(mName, mValue);
    end);
end;

{ TModuleValuesTests }

procedure TModuleValuesTests.DefaultsComeFromCatalog;
var
  mValues: TAtlasModuleValues;
begin
  mValues := TAtlasPluginSettings.Defaults.ModuleValues;
  Assert.AreEqual(1, NumberIn(mValues, cFlag, -1));
  Assert.AreEqual(2, NumberIn(mValues, cNumber, -1));
  Assert.AreEqual('off', TextIn(mValues, cText, 'fehlt'));
  Assert.AreEqual('[]', TextIn(mValues, 'WelcomePageWidgetsItems', 'fehlt'));
end;

procedure TModuleValuesTests.SaveAndLoadKeepValues;
var
  mStore: IAtlasSettingsStore;
  mSaved, mLoaded: TAtlasPluginSettings;
begin
  mStore := TTextStore.Create;
  mSaved := TAtlasPluginSettings.Defaults;
  mSaved.ModuleValues := WithNumber(WithNumber(mSaved.ModuleValues, cFlag, 0), cNumber, 3);
  mSaved.Save(mStore);
  Assert.AreEqual(0, mStore.ReadInteger(cFlag, -1), 'unter dem Registry-Namen');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(0, NumberIn(mLoaded.ModuleValues, cFlag, -1));
  Assert.AreEqual(3, NumberIn(mLoaded.ModuleValues, cNumber, -1));
  Assert.AreEqual('off', TextIn(mLoaded.ModuleValues, cText, 'fehlt'));
end;

procedure TModuleValuesTests.CopiesAreIndependent;
var
  mFirst, mSecond: TAtlasPluginSettings;
begin
  mFirst := TAtlasPluginSettings.Defaults;
  mSecond := mFirst;
  mSecond.ModuleValues := WithNumber(mSecond.ModuleValues, cNumber, 3);
  Assert.AreEqual(2, NumberIn(mFirst.ModuleValues, cNumber, -1));
  Assert.AreEqual(3, NumberIn(mSecond.ModuleValues, cNumber, -1));
  Assert.AreEqual(2, NumberIn(TAtlasPluginSettings.Defaults.ModuleValues, cNumber, -1), 'Vorgabe unverändert');
end;

procedure TModuleValuesTests.OtherNamesKeepValueOfCaller;
var
  mValues: TAtlasModuleValues;
begin
  mValues := WithNumber(TAtlasPluginSettings.Defaults.ModuleValues, 'GibtEsNicht', 5);
  Assert.AreEqual(7, NumberIn(mValues, 'GibtEsNicht', 7), 'unbekannt');
  Assert.AreEqual(7, NumberIn(mValues, cText, 7), 'Text ist keine Zahl');
  Assert.AreEqual('x', TextIn(mValues, cNumber, 'x'), 'Zahl ist kein Text');
  Assert.AreEqual(7, NumberIn(mValues, 'WelcomePage', 7), 'liest TAtlasPluginSettings selbst');
end;

procedure TModuleValuesTests.RulesApplyWhileRegistered;
var
  mSettings: TAtlasPluginSettings;
  mRegistration: IAtlasRegistration;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mRegistration := TAtlasModuleValueRules.Add(
    procedure(var AValues: TAtlasModuleValues)
    begin
      AValues := WithNumber(AValues, cNumber, 1);
    end);
  try
    mSettings.Normalize;
    Assert.AreEqual(1, NumberIn(mSettings.ModuleValues, cNumber, -1));
  finally
    mRegistration.Revoke;
  end;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Normalize;
  Assert.AreEqual(2, NumberIn(mSettings.ModuleValues, cNumber, -1), 'gelöst');
end;

procedure TModuleValuesTests.EmptyRecordReadsDefaults;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Default(TAtlasPluginSettings);
  Assert.AreEqual(2, NumberIn(mSettings.ModuleValues, cNumber, -1));
  Assert.AreEqual(3, NumberIn(WithNumber(mSettings.ModuleValues, cNumber, 3), cNumber, -1));
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleValuesTests);

end.
