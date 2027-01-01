unit Atlas.IDE.VersionControl.Branching.Hosting.Dialogs.Tests;

// IAtlasVcsBranchingDialogs ohne Fenster: Texte für andere Features und „nicht mehr fragen“ in den Einstellungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.VersionControl.Branching.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsBranchingDialogsTests = class
  private
    FLanguage: TAtlasLanguage;
    FSource: TAtlasSettingsSource;
    FDialogs: IAtlasVcsBranchingDialogs;
    /// <summary>vcs.branch.confirm der gespeicherten Einstellungen.</summary>
    FConfirm: Boolean;
    /// <summary>Zahl der Speichervorgänge.</summary>
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Andere Features nennen den Zustand des Servers in Worten.</summary>
    [Test]
    procedure ServerStateInWords;
    /// <summary>„Nicht mehr fragen“ schaltet vcs.branch.confirm aus und speichert nur beim ersten Mal.</summary>
    [Test]
    procedure StopAskingSavesOnce;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Branching.Hosting.Dialogs;

{ TAtlasVcsBranchingDialogsTests }

procedure TAtlasVcsBranchingDialogsTests.Setup;
var
  mSource: TAtlasSettingsSource;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  FConfirm := True;
  FSaved := 0;
  mSource := Default(TAtlasSettingsSource);
  mSource.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasPluginSettings.Defaults;
      Result.VcsBranchConfirm := FConfirm;
    end;
  mSource.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      FConfirm := ASettings.VcsBranchConfirm;
      Inc(FSaved);
    end;
  TAtlasSettings.Use(mSource);
  FDialogs := TAtlasVcsBranchingDialogs.Create(Default(TAtlasVcsBranchingServices));
end;

procedure TAtlasVcsBranchingDialogsTests.TearDown;
begin
  FDialogs := nil;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasVcsBranchingDialogsTests.ServerStateInWords;
begin
  Assert.AreEqual('Anmeldung nötig', FDialogs.ServerState(TAtlasVcsOutcome.LoginNeeded));
  Assert.AreEqual('nicht erreichbar', FDialogs.ServerState(TAtlasVcsOutcome.TimedOut));
end;

procedure TAtlasVcsBranchingDialogsTests.StopAskingSavesOnce;
begin
  FDialogs.StopAsking;
  Assert.IsFalse(FConfirm);
  Assert.AreEqual(1, FSaved);
  FDialogs.StopAsking;
  Assert.AreEqual(1, FSaved, 'schon aus: nichts zu speichern');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchingDialogsTests);

end.
