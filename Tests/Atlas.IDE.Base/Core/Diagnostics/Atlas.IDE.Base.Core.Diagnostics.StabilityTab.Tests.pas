/// <summary>Anbindung des Reiters „Stabilität“ (#4016): Lesen und Leeren über die Zugänge der Shell, Hänger im Reiter
/// „Hänger“ zeigen, Rückrufe nach dem Ende des Diagnosemodus.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.StabilityTab.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Core.Diagnostics.Stability,
  Atlas.IDE.Base.Core.Diagnostics.StabilityTab,
  Atlas.Vcl.Diagnostics.PluginFrame;

type
  [TestFixture]
  TAtlasStabilityTabTests = class
  private
    FFrame: TAtlasDiagnosticsFrame;
    FTab: TAtlasStabilityTab;
    FReads: Integer;
    FRecording: Boolean;
    /// <summary>Antwort der letzten Leseanfrage.</summary>
    FAnswer: TAtlasStabilityAnswer;
    /// <summary>Rahmen des Fensters.</summary>
    function Frame: TAtlasDiagnosticsFrame;
    /// <summary>Buch der Tests: Lesen liefert das Beispiel, Leeren einen leeren Stand.</summary>
    function Access: TAtlasStabilityAccess;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SelectingThePageReadsTheBook;
    [Test]
    procedure ShownWindowReadsOnlyOnItsPage;
    [Test]
    procedure ClearShowsTheEmptyBook;
    [Test]
    procedure SettingReachesThePage;
    [Test]
    procedure HangIsShownOnItsPage;
    [Test]
    procedure VanishedHangIsReported;
    [Test]
    procedure FreedTabTakesItsCallbacksAway;
    /// <summary>Eine Antwort, die erst nach dem Ende des Diagnosemodus kommt, ändert nichts mehr.</summary>
    [Test]
    procedure LateAnswerAfterTheTabIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityModel,
  Atlas.Text.Stability.Contract,
  Atlas.Vcl.Diagnostics.PluginParts,
  Atlas.Tests.StabilitySample;

const
  cHangMs = 2100;

/// <summary>Hänger mit cHangMs von heute 10:40 Ortszeit.</summary>
function HangEvent: TStabilityEvent;
begin
  Result := TStabilitySample.Event(0, TStabilityKind.Hang, '2.6.0');
  Result.DurationMs := cHangMs;
  Result.ThresholdMs := cHangMs;
end;

{ TAtlasStabilityTabTests }

procedure TAtlasStabilityTabTests.Setup;
begin
  FReads := 0;
  FRecording := True;
  FFrame := TAtlasDiagnosticsFrame.Create(nil);
  FTab := TAtlasStabilityTab.Create(Access, Frame);
  FTab.Wire(FFrame);
end;

procedure TAtlasStabilityTabTests.TearDown;
begin
  FreeAndNil(FTab);
  FreeAndNil(FFrame);
  FAnswer := nil;
end;

function TAtlasStabilityTabTests.Frame: TAtlasDiagnosticsFrame;
begin
  Result := FFrame;
end;

function TAtlasStabilityTabTests.Access: TAtlasStabilityAccess;
begin
  Result.Read :=
    procedure(AAnswer: TAtlasStabilityAnswer)
    begin
      Inc(FReads);
      FAnswer := AAnswer;
      AAnswer(TStabilitySample.Filled);
    end;
  Result.Clear :=
    procedure(AAnswer: TAtlasStabilityAnswer)
    begin
      AAnswer(TStabilitySample.Content(nil));
    end;
  Result.Recording :=
    function: Boolean
    begin
      Result := FRecording;
    end;
end;

procedure TAtlasStabilityTabTests.SelectingThePageReadsTheBook;
begin
  Assert.AreEqual(0, FReads, 'andere Seite gewählt');
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(Ord(TAtlasStabilityState.Filled), Ord(FFrame.Stability.Model.State));
end;

procedure TAtlasStabilityTabTests.ShownWindowReadsOnlyOnItsPage;
begin
  FTab.WindowShown(FFrame);
  FTab.WindowShown(nil);
  Assert.AreEqual(0, FReads);
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  FTab.WindowShown(FFrame);
  Assert.AreEqual(2, FReads);
end;

procedure TAtlasStabilityTabTests.ClearShowsTheEmptyBook;
begin
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  FFrame.Stability.Actions.Clear();
  Assert.AreEqual(Ord(TAtlasStabilityState.Empty), Ord(FFrame.Stability.Model.State));
end;

procedure TAtlasStabilityTabTests.SettingReachesThePage;
begin
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  Assert.IsFalse(FFrame.Stability.Panes.Parts.Note.Visible);
  FRecording := False;
  FTab.ApplySettings(FFrame);
  Assert.IsTrue(FFrame.Stability.Panes.Parts.Note.Visible);
  FTab.ApplySettings(nil);
end;

procedure TAtlasStabilityTabTests.HangIsShownOnItsPage;
var
  mEnabled: Boolean;
begin
  mEnabled := TAtlasPluginTimings.Enabled;
  TAtlasPluginTimings.Enabled := True;
  try
    TAtlasPluginTimings.Shared.Reset;
    TAtlasPluginTimings.NoteHang(TStabilitySample.Today, cHangMs, '', False, Default(TAtlasHangFrames));
    FFrame.SetSnapshot(TAtlasPluginTimings.Shared.Snapshot, 0);
    FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
    FFrame.Stability.Actions.ShowHang(HangEvent);
    Assert.AreEqual(Ord(TAtlasDiagnosticPage.Hangs), Ord(FFrame.ActivePage));
    Assert.AreEqual(0, FFrame.Hangs.Grid.Selected);
  finally
    TAtlasPluginTimings.Shared.Reset;
    TAtlasPluginTimings.Enabled := mEnabled;
  end;
end;

procedure TAtlasStabilityTabTests.VanishedHangIsReported;
begin
  FFrame.SetPluginTimings(False);
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  FFrame.Stability.Actions.ShowHang(HangEvent);
  Assert.AreEqual(Ord(TAtlasDiagnosticPage.Stability), Ord(FFrame.ActivePage));
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityHangGone),
    FFrame.Stability.Panes.Parts.Note.Caption);
end;

procedure TAtlasStabilityTabTests.FreedTabTakesItsCallbacksAway;
begin
  FreeAndNil(FTab);
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  Assert.AreEqual(0, FReads);
  Assert.IsFalse(Assigned(FFrame.Stability.Actions.Clear) or Assigned(FFrame.Stability.Actions.ShowHang));
  Assert.AreEqual(Ord(TAtlasStabilityState.Loading), Ord(FFrame.Stability.Model.State));
end;

procedure TAtlasStabilityTabTests.LateAnswerAfterTheTabIsIgnored;
begin
  FFrame.SelectPage(TAtlasDiagnosticPage.Stability);
  FFrame.Stability.Actions.Clear();
  FreeAndNil(FTab);
  FAnswer(TStabilitySample.Filled);
  Assert.AreEqual(Ord(TAtlasStabilityState.Empty), Ord(FFrame.Stability.Model.State));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityTabTests);

end.
