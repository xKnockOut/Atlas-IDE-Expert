/// <summary>Messung je Modul im Diagnose-Fenster (#3925): Schalter, Füllen des Reiters, Anhalten, Zurücksetzen und
/// Bericht.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.PluginTimings.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame,
  Atlas.IDE.Base.Platform.Diagnostics.PluginTimings;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasIdePluginTimingsTests = class
  private
    FSource: TAtlasSettingsSource;
    FWasMeasured: Boolean;
    FWasTimed: Boolean;
    FTimings: TAtlasIdePluginTimings;
    FFrame: TAtlasDiagnosticsFrame;
    /// <summary>Übernimmt die Einstellung AModules (diagnostics.mainThreadByModule) bei ausgeschaltetem bzw. mit
    /// AMode eingeschaltetem Diagnosemodus.</summary>
    procedure Apply(AMode, AModules: Boolean);
    /// <summary>Ein Eintrag in den Hauptthread, den die Messung zählt.</summary>
    procedure Enter;
    /// <summary>Erste Zeile des Reiters; '' ohne. Sie nennt den häufigsten Eintrag mit seiner Anzahl.</summary>
    function FirstRow: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MeasuringFollowsItsSetting;
    [Test]
    procedure OnlyTheVisiblePageIsFilled;
    /// <summary>Angehalten bleibt der Stand auch, wenn Einstellungen, Farben oder ein neues Fenster ihn neu
    /// zeichnen.</summary>
    [Test]
    procedure PauseHoldsTheModules;
    [Test]
    procedure PauseHoldsTheReport;
    [Test]
    procedure ResetWhilePausedStartsAgain;
    [Test]
    procedure ReportNamesTheModulesOnlyWhenMeasured;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts,
  Atlas.Tests.FixedSettings;

{ TAtlasIdePluginTimingsTests }

procedure TAtlasIdePluginTimingsTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  FWasMeasured := TAtlasModuleTime.Enabled;
  FWasTimed := TAtlasPluginTimings.Enabled;
  TAtlasModuleTime.Enabled := False;
  TAtlasPluginTimings.Enabled := False;
  FTimings := TAtlasIdePluginTimings.Create;
  FFrame := TAtlasDiagnosticsFrame.Create(nil);
  TAtlasIdePluginTimings.Wire(FFrame);
end;

procedure TAtlasIdePluginTimingsTests.TearDown;
begin
  FFrame.Bar.OnPause(False);
  FreeAndNil(FFrame);
  FreeAndNil(FTimings);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasPluginTimings.Shared.Reset;
  TAtlasPluginTimings.Enabled := FWasTimed;
  TAtlasModuleTime.Enabled := FWasMeasured;
end;

procedure TAtlasIdePluginTimingsTests.Apply(AMode, AModules: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticPluginTimings := True;
  mSettings.DiagnosticsMainThreadByModule := AModules;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FTimings.Apply(AMode, FFrame);
end;

procedure TAtlasIdePluginTimingsTests.Enter;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Minimap,
    procedure
    begin
      mDone := True;
    end);
  Assert.IsTrue(mDone);
end;

function TAtlasIdePluginTimingsTests.FirstRow: string;
begin
  Result := FFrame.Modules.Modules.RowText(0);
end;

procedure TAtlasIdePluginTimingsTests.MeasuringFollowsItsSetting;
begin
  Apply(False, True);
  Assert.IsTrue(TAtlasModuleTime.Enabled, 'auch ohne Diagnosemodus');
  Assert.IsFalse(TAtlasPluginTimings.Enabled);
  Assert.IsTrue(FFrame.Modules.Body.Visible);
  Apply(True, False);
  Assert.IsFalse(TAtlasModuleTime.Enabled);
  Assert.IsTrue(TAtlasPluginTimings.Enabled);
  Assert.IsTrue(FFrame.Modules.OffNote.Visible);
end;

procedure TAtlasIdePluginTimingsTests.OnlyTheVisiblePageIsFilled;
begin
  Apply(True, True);
  Enter;
  FFrame.SelectPage(TAtlasDiagnosticPage.MainThread);
  TAtlasIdePluginTimings.RefreshModules(FFrame, False);
  Assert.AreEqual('', FirstRow, 'verdeckt');
  FFrame.SelectPage(TAtlasDiagnosticPage.Modules);
  TAtlasIdePluginTimings.RefreshModules(FFrame, False);
  Assert.IsTrue(FirstRow.Contains('(1)'), FirstRow);
end;

procedure TAtlasIdePluginTimingsTests.PauseHoldsTheModules;
var
  mHeld: string;
begin
  Apply(True, True);
  FFrame.SelectPage(TAtlasDiagnosticPage.Modules);
  Enter;
  FFrame.Bar.OnPause(True);
  mHeld := FirstRow;
  Assert.IsTrue(mHeld.Contains('(1)'), mHeld);
  Enter;
  TAtlasIdePluginTimings.RefreshModules(FFrame, True);
  Assert.AreEqual(mHeld, FirstRow, 'neu gezeichnet');
  FreeAndNil(FFrame);
  FFrame := TAtlasDiagnosticsFrame.Create(nil);
  TAtlasIdePluginTimings.Wire(FFrame);
  TAtlasIdePluginTimings.RefreshModules(FFrame, True);
  Assert.AreEqual(mHeld, FirstRow, 'neues Fenster');
  FFrame.Bar.OnPause(False);
  Assert.IsTrue(FirstRow.Contains('(2)'), 'weiter: der neue Stand');
end;

procedure TAtlasIdePluginTimingsTests.PauseHoldsTheReport;
begin
  Apply(True, True);
  Enter;
  FFrame.Bar.OnPause(True);
  Enter;
  Assert.IsTrue(TAtlasIdePluginTimings.Report.Contains('(1)'), 'wie der angehaltene Reiter');
  FFrame.Bar.OnPause(False);
  Assert.IsTrue(TAtlasIdePluginTimings.Report.Contains('(2)'));
end;

procedure TAtlasIdePluginTimingsTests.ResetWhilePausedStartsAgain;
begin
  Apply(True, True);
  Enter;
  FFrame.Bar.OnPause(True);
  FFrame.Bar.OnReset();
  Assert.AreEqual('', FirstRow);
  Enter;
  TAtlasIdePluginTimings.RefreshModules(FFrame, True);
  Assert.AreEqual('', FirstRow, 'noch angehalten');
end;

procedure TAtlasIdePluginTimingsTests.ReportNamesTheModulesOnlyWhenMeasured;
begin
  Apply(False, False);
  Assert.AreEqual('', TAtlasIdePluginTimings.Report);
  Apply(False, True);
  Enter;
  Assert.IsTrue(TAtlasIdePluginTimings.Report.StartsWith('### '), 'nur der Abschnitt je Modul');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePluginTimingsTests);

end.
