unit Atlas.IDE.Base.Core.Problems.IdeErrors.Tests;

// Tests zu TAtlasIdeErrorSource (#1819): Schalter aus den Einstellungen,
// Abruf beim angemeldeten Modul mit Umrechnung in Probleme, ohne Modul oder
// bei unbekannter Datei keine Fehler der IDE.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TIdeErrorSourceTests = class
  private
    FPrevious: TAtlasSettingsSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnabledFollowsSettings;
    [Test]
    procedure WithoutModuleNoErrors;
    [Test]
    procedure ErrorsBecomeProblems;
    [Test]
    procedure UnknownFileGivesNil;
    [Test]
    procedure SlowVersionIsNotAskedAgain;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Problems.IdeErrors;

type
  TFakeIdeErrors = class(TInterfacedObject, IAtlasIdeErrors)
  public
    Known: string;
    Asked: string;
    function ErrorsOf(const AFileName: string; out AErrors: TArray<TAtlasIdeError>): Boolean;
  end;

{ TFakeIdeErrors }

function TFakeIdeErrors.ErrorsOf(const AFileName: string; out AErrors: TArray<TAtlasIdeError>): Boolean;
begin
  Asked := AFileName;
  AErrors := nil;
  Result := SameText(AFileName, Known);
  if Result then
  begin
    SetLength(AErrors, 1);
    AErrors[0] := Default(TAtlasIdeError);
    AErrors[0].Text := 'Undeclared identifier';
    AErrors[0].StartLine := 4;
    AErrors[0].StopLine := 4;
    AErrors[0].StopCharIndex := 5;
  end;
end;

/// <summary>Einstellungen mit festen Werten ASettings (eigene Routine, damit nur ASettings eingefangen wird).
/// </summary>
function FixedSource(const ASettings: TAtlasPluginSettings): TAtlasSettingsSource;
var
  mValues: TAtlasPluginSettings;
begin
  mValues := ASettings;
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mValues;
    end;
  Result.Stored := Result.Current;
end;

function SettingsWith(AEnabled, AProblems, AIdeErrors: Boolean): TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  Result.Enabled := AEnabled;
  Result.Problems := AProblems;
  Result.ProblemsIdeErrors := AIdeErrors;
end;

{ TIdeErrorSourceTests }

procedure TIdeErrorSourceTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
end;

procedure TIdeErrorSourceTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TIdeErrorSourceTests.EnabledFollowsSettings;
begin
  TAtlasSettings.Use(FixedSource(SettingsWith(True, True, True)));
  Assert.IsTrue(TAtlasIdeErrorSource.Enabled);
  TAtlasSettings.Use(FixedSource(SettingsWith(True, True, False)));
  Assert.IsFalse(TAtlasIdeErrorSource.Enabled, 'problems.ideErrors aus');
  TAtlasSettings.Use(FixedSource(SettingsWith(True, False, True)));
  Assert.IsFalse(TAtlasIdeErrorSource.Enabled, 'Probleme aus');
  TAtlasSettings.Use(FixedSource(SettingsWith(False, True, True)));
  Assert.IsFalse(TAtlasIdeErrorSource.Enabled, 'Plugin aus');
end;

procedure TIdeErrorSourceTests.WithoutModuleNoErrors;
var
  mProblems: TArray<TAtlasProblem>;
begin
  Assert.IsFalse(TAtlasIdeErrorSource.Query('a.pas', nil, mProblems));
  Assert.AreEqual(0, Integer(Length(mProblems)));
end;

procedure TIdeErrorSourceTests.ErrorsBecomeProblems;
var
  mFake: TFakeIdeErrors;
  mKeep: IAtlasIdeErrors;
  mProvided: IAtlasRegistration;
  mProblems: TArray<TAtlasProblem>;
  mReports: Integer;
begin
  mFake := TFakeIdeErrors.Create;
  mFake.Known := 'a.pas';
  mKeep := mFake;
  mProvided := AtlasModuleRegistry.Provide(IAtlasIdeErrors, mKeep);
  try
    mReports := 0;
    Assert.IsTrue(TAtlasIdeErrorSource.Query('a.pas',
      procedure(AText: string)
      begin
        Inc(mReports);
      end,
      mProblems));
    Assert.AreEqual('a.pas', mFake.Asked);
    Assert.AreEqual(1, Integer(Length(mProblems)));
    Assert.AreEqual(TAtlasProblem.cIdeSource, mProblems[0].Source);
    Assert.AreEqual('Undeclared identifier', mProblems[0].Message);
    Assert.AreEqual(0, mReports, 'schneller Abruf: keine Pause');
  finally
    mProvided.Revoke;
    mProvided := nil;
    mKeep := nil;
    mProblems := nil;
  end;
end;

procedure TIdeErrorSourceTests.UnknownFileGivesNil;
var
  mKeep: IAtlasIdeErrors;
  mProvided: IAtlasRegistration;
  mProblems: TArray<TAtlasProblem>;
  mFake: TFakeIdeErrors;
begin
  mFake := TFakeIdeErrors.Create;
  mFake.Known := 'a.pas';
  mKeep := mFake;
  mProvided := AtlasModuleRegistry.Provide(IAtlasIdeErrors, mKeep);
  try
    Assert.IsFalse(TAtlasIdeErrorSource.Query('b.pas', nil, mProblems));
    Assert.AreEqual(0, Integer(Length(mProblems)));
  finally
    mProvided.Revoke;
    mProvided := nil;
    mKeep := nil;
  end;
end;

procedure TIdeErrorSourceTests.SlowVersionIsNotAskedAgain;
var
  mFake: TFakeIdeErrors;
  mKeep: IAtlasIdeErrors;
  mProvided: IAtlasRegistration;
  mProblems: TArray<TAtlasProblem>;
  mSettings: TAtlasPluginSettings;
begin
  // In dieser Delphi-Version war ein Abruf schon einmal zu lange: auch nach einem Neustart nicht mehr fragen.
  mSettings := SettingsWith(True, True, True);
  mSettings.ProblemsIdeErrorsSlowIn := TAtlasIdeErrorSource.IdeVersion;
  TAtlasSettings.Use(FixedSource(mSettings));
  mFake := TFakeIdeErrors.Create;
  mFake.Known := 'a.pas';
  mKeep := mFake;
  mProvided := AtlasModuleRegistry.Provide(IAtlasIdeErrors, mKeep);
  try
    Assert.IsFalse(TAtlasIdeErrorSource.Query('a.pas', nil, mProblems));
    Assert.AreEqual('', mFake.Asked, 'die IDE wurde nicht gefragt');
    Assert.AreEqual(0, Integer(Length(mProblems)));
  finally
    mProvided.Revoke;
    mProvided := nil;
    mKeep := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeErrorSourceTests);

end.
