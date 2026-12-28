unit Atlas.IDE.Base.Platform.Diagnostics.PluginFrame.Tests;

// Diagnose-Fenster mit den Reitern des Plugins: Seiten wechseln, Hinweis bei
// ausgeschalteter Messung, Leiste mit Belegung und Schwelle, Filter „Nur X
// zeigen“, Abschalten und Zeile kopieren über das Kontextmenü, die Wahl folgt
// der Funktion über einen neuen Stand, Zeichnen ohne Fehler, Knöpfe der Leiste
// in einer zweiten Zeile, wenn das Fenster schmal ist; „Auswerten“ unter den
// Hängern (#3636): mit der Einstellung zu sehen, während der Auswertung gesperrt; der
// Reiter „Stabilität“ (#4016) arbeitet auch ohne Messung und ohne die Leiste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasDiagnosticsFrameTests = class
  public
    [Test]
    procedure StartsOnMainThreadWithBar;
    [Test]
    procedure PluginOffShowsNoteCompletionStays;
    [Test]
    procedure TabsSwitchPages;
    /// <summary>Der Reiter „Hauptthread je Modul“ (#3925) hängt nicht an der Messung des Plugins.</summary>
    [Test]
    procedure ModulePageStaysWithoutPluginTimings;
    [Test]
    procedure ModulePageShowsNoteWhenOff;
    [Test]
    procedure ModuleHeaderSortsAndTurns;
    [Test]
    procedure ModuleOpensItsEntries;
    [Test]
    procedure ModuleSelectionFollowsName;
    /// <summary>Auch die Wahl der Sammelzeile bleibt beim nächsten Stand.</summary>
    [Test]
    procedure SelectionOfTheRestStays;
    /// <summary>Die Wahl folgt auch bei den Einträgen dem Namen; ein anderes Modul beginnt ohne Wahl.</summary>
    [Test]
    procedure EntrySelectionFollowsName;
    /// <summary>Im flach angedockten Fenster bleiben Teiler, Einträge und Summenzeile zu sehen.</summary>
    [Test]
    procedure LowModulePageKeepsTheEntries;
    [Test]
    procedure DraggedModuleHeightReturns;
    [Test]
    procedure StabilityWorksWithoutTimings;
    [Test]
    procedure BarShowsBusyThresholdAndPause;
    [Test]
    procedure OnlyFilterAndMenuActions;
    [Test]
    procedure SelectionFollowsFeature;
    [Test]
    procedure PaintsAllPages;
    [Test]
    procedure NarrowWindowWrapsTheTabs;
    [Test]
    procedure BarTwoRowsRule;
    [Test]
    procedure NarrowBarPutsButtonsBelow;
    [Test]
    procedure AnalyzeButtonSitsBelowTheHangs;
    [Test]
    procedure AnalyzeButtonFollowsTheSetting;
    [Test]
    procedure AnalyzeButtonIsLockedWhileRunning;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleLoadView,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.IDE.Base.Platform.Diagnostics.ModulePage,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

function Feature(AFeature: TAtlasFeature; ATotalMs: Double): TAtlasFeatureTiming;
begin
  Result := Default(TAtlasFeatureTiming);
  Result.Feature := AFeature;
  Result.Stat.Calls := 1;
  Result.Stat.TotalMs := ATotalMs;
  Result.Stat.MaxMs := ATotalMs;
end;

function SlowCall(AFeature: TAtlasFeature; AMs: Double): TAtlasSlowCall;
begin
  Result := Default(TAtlasSlowCall);
  Result.Feature := AFeature;
  Result.Ms := AMs;
end;

function Snapshot: TAtlasPluginSnapshot;
var
  mHang: TAtlasHangEntry;
begin
  Result := Default(TAtlasPluginSnapshot);
  Result.ThresholdMs := 16;
  Result.Busy := TArray<Double>.Create(10, 50);
  Result.Features := TArray<TAtlasFeatureTiming>.Create(Feature(TAtlasFeature.Minimap, 40),
    Feature(TAtlasFeature.Outline, 20));
  Result.Slow := TArray<TAtlasSlowCall>.Create(SlowCall(TAtlasFeature.Minimap, 40),
    SlowCall(TAtlasFeature.Outline, 20));
  mHang := Default(TAtlasHangEntry);
  mHang.DurationMs := 900;
  mHang.WithAtlas := True;
  Result.Hangs := TArray<TAtlasHangEntry>.Create(mHang);
end;

function ModuleRow(const AModule: string; AWindowUs: Int64; ASlow: Integer): TAtlasModuleLoadRow;
var
  mEntry: TAtlasEntryLoad;
begin
  mEntry := Default(TAtlasEntryLoad);
  mEntry.Name := 'T' + AModule + '.Run';
  mEntry.Calls := 2;
  mEntry.TotalUs := AWindowUs;
  mEntry.MaxUs := AWindowUs;
  Result := Default(TAtlasModuleLoadRow);
  Result.Module := AModule;
  Result.Window.TotalUs := AWindowUs;
  Result.Window.Calls := 2;
  Result.Window.Slow := ASlow;
  Result.Frequent := mEntry;
  Result.Entries := TArray<TAtlasEntryLoad>.Create(mEntry);
end;

/// <summary>Zwei Module: Editor mit mehr Zeit, Search mit mehr Spitzen.</summary>
function ModuleSnapshot: TAtlasModuleLoadSnapshot;
begin
  Result := Default(TAtlasModuleLoadSnapshot);
  Result.WindowSeconds := 60;
  Result.SlowUs := 50000;
  Result.Rows := TArray<TAtlasModuleLoadRow>.Create(ModuleRow('Editor', 900000, 1), ModuleRow('Search', 200000, 3));
end;

function NewModulePage: TAtlasModulePage;
begin
  Result := TAtlasModulePage.Create(nil);
  Result.SetSnapshot(ModuleSnapshot, True);
end;

function NewFrame(AForm: TForm): TAtlasDiagnosticsFrame;
begin
  AForm.Width := 800;
  AForm.Height := 500;
  Result := TAtlasDiagnosticsFrame.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alClient;
  Result.SetColors(TAtlasColors.Dark);
end;

{ TAtlasDiagnosticsFrameTests }

procedure TAtlasDiagnosticsFrameTests.StartsOnMainThreadWithBar;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    Assert.AreEqual(Ord(TAtlasDiagnosticPage.MainThread), Ord(mFrame.ActivePage));
    Assert.IsTrue(mFrame.PluginTimings);
    Assert.IsTrue(mFrame.Bar.Visible);
    Assert.IsTrue(mFrame.MainThread.Visible);
    Assert.IsFalse(mFrame.OffNote.Visible);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabHangs),
      TAtlasDiagnosticTabs.Caption(TAtlasDiagnosticPage.Hangs));
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.PluginOffShowsNoteCompletionStays;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mFrame.SetPluginTimings(False);
    Assert.IsFalse(mFrame.Bar.Visible);
    Assert.IsFalse(mFrame.MainThread.Visible);
    Assert.IsTrue(mFrame.OffNote.Visible, 'Hinweis statt Tabellen');
    mFrame.SelectPage(TAtlasDiagnosticPage.Completion);
    Assert.IsFalse(mFrame.OffNote.Visible);
    Assert.IsTrue(mFrame.Completion.Parent.Visible, 'Vervollständigung wie bisher');
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.TabsSwitchPages;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mFrame.SelectPage(TAtlasDiagnosticPage.Server);
    Assert.IsTrue(mFrame.Server.Visible);
    Assert.IsFalse(mFrame.MainThread.Visible);
    mFrame.SelectPage(TAtlasDiagnosticPage.Completion);
    Assert.IsFalse(mFrame.Bar.Visible, 'die Vervollständigung hat eigene Knöpfe');
    Assert.IsFalse(mFrame.Server.Visible);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.StabilityWorksWithoutTimings;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mFrame.SetPluginTimings(False);
    mFrame.SelectPage(TAtlasDiagnosticPage.Stability);
    Assert.IsTrue(mFrame.Stability.Visible);
    Assert.IsFalse(mFrame.OffNote.Visible, 'der Hinweis gilt der Messung');
    mFrame.SetPluginTimings(True);
    Assert.IsTrue(mFrame.Stability.Visible);
    Assert.IsFalse(mFrame.Bar.Visible or mFrame.Footer.Visible, 'Leiste und Fußzeile gehören der Messung');
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabStability),
      TAtlasDiagnosticTabs.Caption(TAtlasDiagnosticPage.Stability));
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.ModulePageStaysWithoutPluginTimings;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mFrame.SelectPage(TAtlasDiagnosticPage.Modules);
    Assert.IsTrue(mFrame.Modules.Visible);
    Assert.IsTrue(mFrame.Bar.Visible);
    mFrame.SetPluginTimings(False);
    mFrame.Modules.SetSnapshot(ModuleSnapshot, True);
    Assert.IsTrue(mFrame.Modules.Visible, 'eigene Messung');
    Assert.IsTrue(mFrame.Modules.Body.Visible);
    Assert.IsFalse(mFrame.OffNote.Visible);
    Assert.IsFalse(mFrame.Bar.Visible);
    Assert.AreEqual(2, Integer(Length(mFrame.Modules.Modules.Rows)));
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.ModulePageShowsNoteWhenOff;
var
  mPage: TAtlasModulePage;
begin
  mPage := NewModulePage;
  try
    Assert.IsFalse(mPage.OffNote.Visible);
    mPage.SetSnapshot(Default(TAtlasModuleLoadSnapshot), False);
    Assert.IsTrue(mPage.OffNote.Visible);
    Assert.IsFalse(mPage.Body.Visible);
  finally
    mPage.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.ModuleHeaderSortsAndTurns;
var
  mPage: TAtlasModulePage;
begin
  mPage := NewModulePage;
  try
    Assert.AreEqual('Editor', mPage.Modules.Rows[0].Cells[0], 'zuerst nach der Zeit im Fenster');
    mPage.Modules.OnHeader(mPage.Modules, Ord(TAtlasModuleLoadColumn.Slow));
    Assert.AreEqual('Search', mPage.Modules.Rows[0].Cells[0], 'meiste Spitzen zuerst');
    mPage.Modules.OnHeader(mPage.Modules, Ord(TAtlasModuleLoadColumn.Slow));
    Assert.AreEqual('Editor', mPage.Modules.Rows[0].Cells[0], 'zweiter Klick kehrt um');
    mPage.Modules.OnHeader(mPage.Modules, Ord(TAtlasModuleLoadColumn.Module));
    Assert.AreEqual('Editor', mPage.Modules.Rows[0].Cells[0], 'Namen zuerst A');
    Assert.IsTrue(mPage.Modules.Columns[0].Caption.EndsWith('▲'), mPage.Modules.Columns[0].Caption);
  finally
    mPage.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.ModuleOpensItsEntries;
var
  mPage: TAtlasModulePage;
begin
  mPage := NewModulePage;
  try
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagModuleHint),
      mPage.EntriesCaption.Caption);
    mPage.Modules.OnOpen(mPage.Modules);
    Assert.AreEqual(0, Integer(Length(mPage.Entries.Rows)), 'ohne Wahl');
    mPage.Modules.SelectRow(1);
    mPage.Modules.OnOpen(mPage.Modules);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagModuleEntries, ['Search']),
      mPage.EntriesCaption.Caption);
    Assert.AreEqual(1, Integer(Length(mPage.Entries.Rows)));
    Assert.AreEqual('TSearch.Run', mPage.Entries.Rows[0].Cells[0]);
    mPage.SetSnapshot(Default(TAtlasModuleLoadSnapshot), True);
    Assert.AreEqual(0, Integer(Length(mPage.Entries.Rows)), 'Modul nicht mehr da');
  finally
    mPage.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.SelectionOfTheRestStays;
const
  cSecondUs = 1000000;
var
  mPage: TAtlasModulePage;
  mLoad: TAtlasModuleLoad;
  mIndex, mRest: Integer;
begin
  mPage := NewModulePage;
  mLoad := TAtlasModuleLoad.Create(TAtlasModuleLoad.cDefaultSlowUs);
  try
    for mIndex := 1 to TAtlasModulePage.cTopModules + 2 do
    begin
      mLoad.Add('M' + IntToStr(mIndex), 'TFoo.Run', cSecondUs, mIndex * 1000);
    end;
    mPage.SetSnapshot(mLoad.Snapshot(cSecondUs), True);
    mRest := High(mPage.Modules.Rows);
    Assert.AreEqual(Integer(TAtlasModulePage.cTopModules), mRest);
    mPage.Modules.SelectRow(mRest);
    mLoad.Add('M1', 'TFoo.Run', cSecondUs, 1000);
    mPage.SetSnapshot(mLoad.Snapshot(cSecondUs), True);
    Assert.AreEqual(mRest, mPage.Modules.Selected);
    Assert.AreEqual('', mPage.SelectedModule);
  finally
    mLoad.Free;
    mPage.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.EntrySelectionFollowsName;
const
  cSecondUs = 1000000;
var
  mPage: TAtlasModulePage;
  mLoad: TAtlasModuleLoad;
begin
  mPage := NewModulePage;
  mLoad := TAtlasModuleLoad.Create(TAtlasModuleLoad.cDefaultSlowUs);
  try
    mLoad.Add('Editor', 'TCaret.Moved', cSecondUs, 3000);
    mLoad.Add('Editor', 'THints.Show', cSecondUs, 2000);
    mLoad.Add('Search', 'TQuery.Run', cSecondUs, 1000);
    mLoad.Add('Search', 'TQuery.Stop', cSecondUs, 1000);
    mPage.SetSnapshot(mLoad.Snapshot(cSecondUs), True);
    mPage.Modules.SelectRow(0);
    mPage.Modules.OnOpen(mPage.Modules);
    mPage.Entries.SelectRow(1);
    mLoad.Add('Editor', 'THints.Show', cSecondUs, 5000);
    mPage.SetSnapshot(mLoad.Snapshot(cSecondUs), True);
    Assert.AreEqual('THints.Show', mPage.Entries.Rows[0].Cells[0]);
    Assert.AreEqual(0, mPage.Entries.Selected, 'die Wahl folgt dem Eintrag');
    mPage.Modules.OnOpen(mPage.Modules);
    Assert.AreEqual(0, mPage.Entries.Selected, 'dasselbe Modul');
    mPage.Modules.SelectRow(1);
    mPage.Modules.OnOpen(mPage.Modules);
    Assert.AreEqual(2, Integer(Length(mPage.Entries.Rows)));
    Assert.AreEqual(-1, mPage.Entries.Selected, 'anderes Modul');
  finally
    mLoad.Free;
    mPage.Free;
  end;
end;

/// <summary>Seite mit zwei Modulen, die AForm in der Höhe AHeight (96 dpi) füllt.</summary>
function ShownModulePage(AForm: TForm; AHeight: Integer): TAtlasModulePage;
begin
  Result := TAtlasModulePage.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alClient;
  Result.SetSnapshot(ModuleSnapshot, True);
  AForm.ClientWidth := AForm.ScaleValue(600);
  AForm.ClientHeight := AForm.ScaleValue(AHeight);
  AForm.Show;
  Application.ProcessMessages;
end;

procedure TAtlasDiagnosticsFrameTests.LowModulePageKeepsTheEntries;
var
  mForm: TForm;
  mPage: TAtlasModulePage;
begin
  mForm := TForm.CreateNew(nil);
  try
    mPage := ShownModulePage(mForm, 200);
    Assert.IsTrue(mPage.Modules.Height >= 2 * mPage.Modules.RowHeight, 'Module');
    Assert.IsTrue(mPage.Entries.Height >= 2 * mPage.Entries.RowHeight, 'Einträge');
    Assert.IsTrue(mPage.Entries.Top + mPage.Entries.Height <= mPage.Total.Top, 'Summenzeile frei');
    mForm.ClientHeight := mForm.ScaleValue(600);
    Application.ProcessMessages;
    Assert.AreEqual(mForm.ScaleValue(250), mPage.Modules.Height, 'mit Platz die volle Höhe');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.DraggedModuleHeightReturns;
var
  mForm: TForm;
  mIndex: Integer;
  mPage: TAtlasModulePage;
begin
  mForm := TForm.CreateNew(nil);
  try
    mPage := ShownModulePage(mForm, 600);
    mPage.Modules.Height := mForm.ScaleValue(150);
    for mIndex := 0 to mPage.Body.ControlCount - 1 do
    begin
      if mPage.Body.Controls[mIndex] is TSplitter then
      begin
        TSplitter(mPage.Body.Controls[mIndex]).OnMoved(mPage.Body.Controls[mIndex]);
      end;
    end;
    mForm.ClientHeight := mForm.ScaleValue(200);
    Application.ProcessMessages;
    Assert.IsTrue(mPage.Modules.Height < mForm.ScaleValue(150));
    mForm.ClientHeight := mForm.ScaleValue(600);
    Application.ProcessMessages;
    Assert.AreEqual(mForm.ScaleValue(150), mPage.Modules.Height, 'wie gezogen');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.ModuleSelectionFollowsName;
var
  mPage: TAtlasModulePage;
begin
  mPage := NewModulePage;
  try
    mPage.Modules.SelectRow(0);
    mPage.Modules.OnHeader(mPage.Modules, Ord(TAtlasModuleLoadColumn.Slow));
    Assert.AreEqual(1, mPage.Modules.Selected);
    Assert.AreEqual('Editor', mPage.SelectedModule);
  finally
    mPage.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.BarShowsBusyThresholdAndPause;
var
  mFrame: TAtlasDiagnosticsFrame;
  mSnapshot: TAtlasPluginSnapshot;
  mPause: Boolean;
  mResets: Integer;
begin
  mPause := False;
  mResets := 0;
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mSnapshot := Snapshot;
    mFrame.SetSnapshot(mSnapshot, 2);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagBusy, [2, '30']), mFrame.Bar.Busy.Caption);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagThreshold, [16]),
      mFrame.Bar.Threshold.Caption);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagWorkers, [2]),
      mFrame.Background.Header.Caption);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagHangSummary, [1, 1]),
      mFrame.Hangs.Header.Caption);
    mFrame.Bar.OnPause :=
      procedure(APause: Boolean)
      begin
        mPause := APause;
      end;
    mFrame.Bar.OnReset :=
      procedure
      begin
        Inc(mResets);
      end;
    mFrame.Bar.PauseButton.Click;
    Assert.IsTrue(mPause, 'läuft: Knopf hält an');
    mSnapshot.Paused := True;
    mFrame.SetSnapshot(mSnapshot, 0);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagResume), mFrame.Bar.PauseButton.Caption);
    mFrame.Bar.PauseButton.Click;
    Assert.IsFalse(mPause);
    mFrame.Bar.ResetButton.Click;
    Assert.AreEqual(1, mResets);
    mFrame.FeatureDisabled(TAtlasFeature.Minimap);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagDisabled,
      [TAtlasGuard.FeatureName(TAtlasFeature.Minimap)]),
      mFrame.Bar.Note.Caption);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.OnlyFilterAndMenuActions;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
  mDisabled: TAtlasFeature;
  mCopied: string;
begin
  mDisabled := TAtlasFeature.Completion;
  mCopied := '';
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mFrame.SetSnapshot(Snapshot, 0);
    Assert.AreEqual(2, Integer(Length(mFrame.MainThread.Slow.Rows)));
    mFrame.MainThread.ShowOnly(TAtlasFeature.Outline);
    Assert.AreEqual(1, Integer(Length(mFrame.MainThread.Slow.Rows)));
    Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagSlowOnly,
      [TAtlasGuard.FeatureName(TAtlasFeature.Outline)]),
      mFrame.MainThread.SlowCaption.Caption);
    mFrame.MainThread.ShowAllSlow;
    Assert.AreEqual(2, Integer(Length(mFrame.MainThread.Slow.Rows)));
    mFrame.MainThread.OnDisable :=
      procedure(AFeature: TAtlasFeature)
      begin
        mDisabled := AFeature;
      end;
    mFrame.MainThread.OnCopyText :=
      procedure(AText: string)
      begin
        mCopied := AText;
      end;
    // Erste Zeile: die meiste eigene Zeit.
    mFrame.MainThread.Features.SelectRow(0);
    mFrame.MainThread.Menu.DisableItem.Click;
    Assert.AreEqual(Ord(TAtlasFeature.Minimap), Ord(mDisabled));
    mFrame.MainThread.Menu.CopyRowItem.Click;
    Assert.Contains(mCopied, TAtlasGuard.FeatureName(TAtlasFeature.Minimap));
    mFrame.MainThread.Menu.OnlyItem.Click;
    Assert.IsTrue(mFrame.MainThread.FilterOn);
    Assert.AreEqual(Ord(TAtlasFeature.Minimap), Ord(mFrame.MainThread.Filter));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.SelectionFollowsFeature;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
  mSnapshot: TAtlasPluginSnapshot;
  mFeature: TAtlasFeature;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mSnapshot := Snapshot;
    mFrame.SetSnapshot(mSnapshot, 0);
    mFrame.MainThread.Features.SelectRow(1);
    Assert.IsTrue(mFrame.MainThread.SelectedFeature(mFeature));
    Assert.AreEqual(Ord(TAtlasFeature.Outline), Ord(mFeature));
    // Die Gliederung überholt die Minimap: die Wahl bleibt bei der Gliederung, jetzt Zeile 0.
    mSnapshot.Features[1].Stat.TotalMs := 100;
    mFrame.SetSnapshot(mSnapshot, 0);
    Assert.AreEqual(0, mFrame.MainThread.Features.Selected);
    Assert.IsTrue(mFrame.MainThread.SelectedFeature(mFeature));
    Assert.AreEqual(Ord(TAtlasFeature.Outline), Ord(mFeature));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.PaintsAllPages;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
  mPage: TAtlasDiagnosticPage;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mFrame.SetSnapshot(Snapshot, 1);
    mForm.Show;
    // Repaint zeichnet sofort; Nachrichten erst nach der Schleife.
    for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
    begin
      mFrame.SelectPage(mPage);
      mFrame.Repaint;
    end;
    Application.ProcessMessages;
    Assert.AreEqual(Ord(High(TAtlasDiagnosticPage)), Ord(mFrame.ActivePage));
  finally
    mForm.Free;
  end;
end;

/// <summary>Prüft, dass jeder Reiter ganz in der Leiste liegt und dort anzuklicken ist.</summary>
procedure CheckTabs(ATabs: TAtlasDiagnosticTabs; const AWhat: string);
var
  mFound, mPage: TAtlasDiagnosticPage;
  mRect: TRect;
begin
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    mRect := ATabs.TabRect(mPage);
    Assert.IsTrue((mRect.Left >= 0) and (mRect.Right <= ATabs.Width) and (mRect.Bottom <= ATabs.Height),
      AWhat + ': ' + TAtlasDiagnosticTabs.Caption(mPage));
    Assert.IsTrue(ATabs.PageAt(mRect.CenterPoint.X, mRect.CenterPoint.Y, mFound), AWhat);
    Assert.AreEqual(Ord(mPage), Ord(mFound), AWhat);
  end;
end;

procedure TAtlasDiagnosticsFrameTests.NarrowWindowWrapsTheTabs;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mForm.Show;
    mForm.ClientWidth := mForm.ScaleValue(1200);
    Application.ProcessMessages;
    CheckTabs(mFrame.Tabs, 'breit');
    Assert.AreEqual(0, mFrame.Tabs.TabRect(TAtlasDiagnosticPage.Stability).Top, 'eine Zeile');
    mForm.ClientWidth := mForm.ScaleValue(328);
    Application.ProcessMessages;
    CheckTabs(mFrame.Tabs, 'schmal');
    Assert.IsTrue(mFrame.Tabs.TabRect(TAtlasDiagnosticPage.Stability).Top > 0, 'umgebrochen');
    Assert.IsTrue(mFrame.Bar.Top >= mFrame.Tabs.Top + mFrame.Tabs.Height, 'die Leiste rückt nach unten');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.BarTwoRowsRule;
begin
  Assert.IsFalse(TAtlasDiagnosticBar.NeedsTwoRows(500, 300, 800), 'passt nebeneinander');
  Assert.IsFalse(TAtlasDiagnosticBar.NeedsTwoRows(500, 300, 900), 'Platz übrig');
  Assert.IsTrue(TAtlasDiagnosticBar.NeedsTwoRows(500, 300, 799), 'ein Punkt zu schmal');
  Assert.IsFalse(TAtlasDiagnosticBar.NeedsTwoRows(500, 300, 0), 'ohne Breite (noch nicht angeordnet)');
end;

procedure TAtlasDiagnosticsFrameTests.NarrowBarPutsButtonsBelow;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
  mBar: TAtlasDiagnosticBar;
  mButtons, mSpark, mThreshold: TRect;
  mRowHeight: Integer;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mFrame.SetSnapshot(Snapshot, 0);
    mForm.Show;
    mForm.ClientWidth := 1400;
    Application.ProcessMessages;
    mBar := mFrame.Bar;
    mRowHeight := mBar.Height;
    Assert.AreEqual(Ord(alRight), Ord(mBar.Buttons.Align), 'breit: Knöpfe rechts');
    // Schmal wie das Fenster in seiner Startgröße: Die Knöpfe lagen über Verlauf und Schwelle.
    mForm.ClientWidth := 520;
    Application.ProcessMessages;
    Assert.AreEqual(Ord(alBottom), Ord(mBar.Buttons.Align), 'schmal: Knöpfe darunter');
    Assert.AreEqual(2 * mRowHeight, mBar.Height);
    mButtons := mBar.Buttons.BoundsRect;
    mSpark := mBar.Spark.BoundsRect;
    mThreshold := mBar.Threshold.BoundsRect;
    Assert.IsFalse(mButtons.IntersectsWith(mSpark), 'Verlauf frei');
    Assert.IsFalse(mButtons.IntersectsWith(mThreshold), 'Schwelle frei');
    Assert.IsTrue(mBar.PauseButton.Visible and (mBar.PauseButton.Width > 0));
    mForm.ClientWidth := 1400;
    Application.ProcessMessages;
    Assert.AreEqual(Ord(alRight), Ord(mBar.Buttons.Align), 'wieder breit: eine Zeile');
    Assert.AreEqual(mRowHeight, mBar.Height);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.AnalyzeButtonSitsBelowTheHangs;
var
  mForm: TForm;
  mFrame: TAtlasDiagnosticsFrame;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mForm);
    mFrame.SetSnapshot(Snapshot, 0);
    Assert.IsNotNull(mFrame.AnalyzeButton);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalButton),
      mFrame.AnalyzeButton.Caption);
    Assert.IsTrue(mFrame.Hangs.Footer.Visible, 'Vorgabe: zu sehen');
    Assert.AreEqual(Integer(alBottom), Integer(mFrame.Hangs.Footer.Align), 'unter der Liste');
    Assert.IsTrue(mFrame.AnalyzeButton.Parent = mFrame.Hangs.Footer);
    Assert.IsTrue(mFrame.Hangs.Footer.Parent = mFrame.Hangs);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.AnalyzeButtonFollowsTheSetting;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    mFrame.ShowAnalyze(False);
    Assert.IsFalse(mFrame.Hangs.Footer.Visible, 'Einstellung aus: Knopf und Leiste weg');
    mFrame.ShowAnalyze(True);
    Assert.IsTrue(mFrame.Hangs.Footer.Visible);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasDiagnosticsFrameTests.AnalyzeButtonIsLockedWhileRunning;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := TAtlasDiagnosticsFrame.Create(nil);
  try
    Assert.IsTrue(mFrame.AnalyzeButton.Enabled);
    mFrame.SetAnalyzeBusy(True);
    Assert.IsFalse(mFrame.AnalyzeButton.Enabled, 'läuft: keine zweite Auswertung');
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalRunning),
      mFrame.AnalyzeButton.Caption);
    mFrame.SetAnalyzeBusy(False);
    Assert.IsTrue(mFrame.AnalyzeButton.Enabled);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalButton),
      mFrame.AnalyzeButton.Caption);
  finally
    mFrame.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDiagnosticsFrameTests);

end.
