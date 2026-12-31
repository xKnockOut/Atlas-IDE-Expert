/// <summary>Tests der IDE-Auskünfte für den lokalen Verlauf ohne laufende IDE: Einstellungen werden zu Regeln, ohne
/// Projekt gibt es keinen Ordner.</summary>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Place.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places;

type
  /// <summary>Auskünfte ohne Open Tools API (BorlandIDEServices = nil).</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasIdeLocalHistoryEnvironmentTests = class
  private
    FEnvironment: IAtlasLocalHistoryEnvironment;
    FSettings: TAtlasLocalHistoryPlaceSettings;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ausgeschaltet kommen weder Ordner noch Regeln.</summary>
    [Test]
    procedure SwitchedOffHasNoRules;
    /// <summary>Eingeschaltet gelten Tage, Größe in Byte und Masken auch ohne Projekt; der Ordner fehlt.</summary>
    [Test]
    procedure RulesFollowSettingsWithoutProject;
    /// <summary>Ohne Projekt ist die Kennung leer, und es gibt weder Puffer noch Projektdateien.</summary>
    [Test]
    procedure NothingOpenWithoutProject;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Place,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Places;

{ TAtlasIdeLocalHistoryEnvironmentTests }

procedure TAtlasIdeLocalHistoryEnvironmentTests.Setup;
var
  mVcs: IAtlasVcsService;
  mPlaces: IAtlasLocalHistoryPlaces;
begin
  FSettings.Enabled := True;
  FSettings.Exclude := '*.log; *.tmp';
  FSettings.Days := 9;
  FSettings.MaxMB := 3000;
  mVcs := TAtlasNullVcsService.Create;
  mPlaces := TAtlasLocalHistoryPlaces.Create;
  FEnvironment := TAtlasIdeLocalHistoryEnvironment.Create(mVcs, mPlaces,
    function: TAtlasLocalHistoryPlaceSettings
    begin
      Result := FSettings;
    end);
end;

procedure TAtlasIdeLocalHistoryEnvironmentTests.TearDown;
begin
  FEnvironment := nil;
  FSettings := Default(TAtlasLocalHistoryPlaceSettings);
end;

procedure TAtlasIdeLocalHistoryEnvironmentTests.SwitchedOffHasNoRules;
var
  mPlace: TAtlasLocalHistoryPlace;
begin
  FSettings.Enabled := False;
  mPlace := FEnvironment.Current;
  Assert.IsFalse(mPlace.Enabled);
  Assert.AreEqual(0, mPlace.Rules.Days);
  Assert.AreEqual(0, Integer(Length(mPlace.Rules.Exclude)));
end;

procedure TAtlasIdeLocalHistoryEnvironmentTests.RulesFollowSettingsWithoutProject;
var
  mPlace: TAtlasLocalHistoryPlace;
begin
  mPlace := FEnvironment.Current;
  Assert.IsTrue(mPlace.Enabled);
  Assert.AreEqual('', mPlace.Root);
  Assert.AreEqual(9, mPlace.Rules.Days);
  Assert.IsTrue(mPlace.Rules.MaxBytes = Int64(3145728000), 'über 2 GB in Byte');
  Assert.AreEqual(2, Integer(Length(mPlace.Rules.Exclude)));
  Assert.AreEqual('*.tmp', mPlace.Rules.Exclude[1]);
end;

procedure TAtlasIdeLocalHistoryEnvironmentTests.NothingOpenWithoutProject;
begin
  Assert.AreEqual('', FEnvironment.Key);
  Assert.AreEqual(0, Integer(Length(FEnvironment.Buffers('C:\Kasse', False))));
  Assert.AreEqual(0, Integer(Length(FEnvironment.ProjectFiles)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeLocalHistoryEnvironmentTests);

end.
