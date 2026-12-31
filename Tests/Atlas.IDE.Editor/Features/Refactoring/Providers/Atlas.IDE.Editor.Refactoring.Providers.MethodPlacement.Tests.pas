unit Atlas.IDE.Editor.Refactoring.Providers.MethodPlacement.Tests;

// Tests für „implementation wie Klasse ordnen“ hinter IAtlasMethodPlacement: Schalter editor.methodPlacement, Meldung
// bei abgeschaltetem Befehl und der Zeitgeber für neue Rümpfe. Ordnen und Einfügestelle rechnet der Server.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMethodPlacementProviderTests = class
  private
    FSource: TAtlasSettingsSource;
    FPlacement: IAtlasMethodPlacement;
    FMessages: TArray<string>;
    FTimerLog: string;
    /// <summary>Einstellungen mit editor.methodPlacement = AMode; AEnabled: Atlas an.</summary>
    procedure UseMode(const AMode: string; AEnabled: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnabledFollowsSettings;
    [Test]
    procedure SwitchedOffRunSaysSo;
    [Test]
    procedure ChangesRestartTheTimerOnlyWhenEnabled;
    [Test]
    procedure SwitchingTheViewRestartsTheTimer;
    [Test]
    procedure ReleasingStopsTheTimer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Editor.Refactoring.Internals.Services,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Providers.MethodPlacement,
  Atlas.IDE.Editor.Refactoring.TestSupport;

{ TAtlasMethodPlacementProviderTests }

procedure TAtlasMethodPlacementProviderTests.UseMode(const AMode: string; AEnabled: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := AEnabled;
  mSettings.MethodPlacement := AMode;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasMethodPlacementProviderTests.Setup;
var
  mServices: TAtlasRefactoringServices;
begin
  FSource := TAtlasSettings.Source;
  FMessages := nil;
  FTimerLog := '';
  UseMode('declaration', True);
  mServices := Default(TAtlasRefactoringServices);
  mServices.NewTimer :=
    function(AIntervalMs: Integer; const ATick: TProc): IAtlasRefactoringTimer
    begin
      Result := TTestRefactoringTimer.Create(
        procedure(AText: string)
        begin
          FTimerLog := FTimerLog + AText;
        end);
    end;
  TAtlasRefactoringHost.Use(mServices);
  FPlacement := TAtlasMethodPlacementProvider.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end,
    function: TAtlasUnopenedPolicy
    begin
      Result := Default(TAtlasUnopenedPolicy);
    end);
end;

procedure TAtlasMethodPlacementProviderTests.TearDown;
begin
  FPlacement := nil;
  TAtlasRefactoringHost.Use(Default(TAtlasRefactoringServices));
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FMessages := nil;
  FTimerLog := '';
end;

procedure TAtlasMethodPlacementProviderTests.EnabledFollowsSettings;
begin
  Assert.IsTrue(FPlacement.Enabled);
  UseMode('OFF', True);
  Assert.IsFalse(FPlacement.Enabled, 'editor.methodPlacement = off');
  UseMode('declaration', False);
  Assert.IsFalse(FPlacement.Enabled, 'Atlas aus');
end;

procedure TAtlasMethodPlacementProviderTests.SwitchedOffRunSaysSo;
begin
  UseMode('off', True);
  FPlacement.Run;
  Assert.AreEqual(1, Integer(Length(FMessages)));
  FMessages := nil;
  // Eingeschaltet, aber ohne Editor: nichts zu tun, keine Meldung.
  UseMode('declaration', True);
  FPlacement.Run;
  Assert.AreEqual(0, Integer(Length(FMessages)));
end;

procedure TAtlasMethodPlacementProviderTests.ChangesRestartTheTimerOnlyWhenEnabled;
begin
  FPlacement.EditorModified;
  Assert.AreEqual('+', FTimerLog);
  UseMode('off', True);
  FPlacement.EditorModified;
  Assert.AreEqual('+', FTimerLog, 'abgeschaltet');
end;

procedure TAtlasMethodPlacementProviderTests.SwitchingTheViewRestartsTheTimer;
begin
  FPlacement.Dismiss;
  Assert.AreEqual('+', FTimerLog);
end;

procedure TAtlasMethodPlacementProviderTests.ReleasingStopsTheTimer;
begin
  FPlacement := nil;
  Assert.AreEqual('-', FTimerLog);
end;

end.
