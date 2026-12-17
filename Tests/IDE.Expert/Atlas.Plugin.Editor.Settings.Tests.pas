unit Atlas.Plugin.Editor.Settings.Tests;

// Fassade der Plugin-Einstellungen für die Editor-Funktionen: liest über TAtlasSettings; ohne Quelle gelten die
// Vorgaben, die Schalter gelten nur mit eingeschaltetem Plugin.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TAtlasEditorSettingsReaderTests = class
  private
    FPrevious: TAtlasSettingsSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourceDefaultsApply;
    [Test]
    procedure SwitchesNeedPluginEnabled;
    /// <summary>Jeder Schalter liest seine eigene Einstellung: einzeln eingeschaltet, ist nur er an.</summary>
    [Test]
    procedure EachSwitchReadsItsOwnSetting;
    /// <summary>Mit ausgeschaltetem Plugin ist kein Schalter an, auch wenn alle Einstellungen an sind.</summary>
    [Test]
    procedure NoSwitchWithoutPlugin;
    /// <summary>Zahlen und Optionen der Schalter kommen aus den Einstellungen, auch mit ausgeschaltetem Plugin.</summary>
    [Test]
    procedure OptionsComeFromSettings;
    /// <summary>Gespeicherte Werte, Sitzungswerte, Beschriftung und Abgleich mit der IDE gehen an die Quelle.</summary>
    [Test]
    procedure FacadePassesToSource;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.SelectionMatches,
  Atlas.Plugin.Editor.Settings,
  Atlas.Tests.FixedSettings;

/// <summary>Plugin an, alle Schalter der Editor-Funktionen aus.</summary>
function AllOff: TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  Result.Enabled := True;
  Result.InlayHints := False;
  Result.InlayTypeHints := False;
  Result.InlayDefineHints := False;
  Result.InlayCharHints := False;
  Result.InlayMethodHints := False;
  Result.BlockEndLabels := False;
  Result.RecursionMarkers := False;
  Result.GutterColumn := False;
  Result.SelectionMatches := False;
  Result.ExitPoints := False;
  Result.Reassigned := False;
  Result.Problems := False;
  Result.TrackLines := False;
end;

/// <summary>Kennbuchstaben der Schalter, die bei ASettings an sind.</summary>
function SwitchesOn(const ASettings: TAtlasPluginSettings): string;
const
  cLetters: array[0..12] of Char = ('I', 'T', 'D', 'C', 'M', 'B', 'R', 'G', 'S', 'X', 'A', 'P', 'L');
var
  mOptions: TAtlasSelectionMatchOptions;
  mFlag, mOther: Boolean;
  mText: string;
  mOn: array[0..12] of Boolean;
  mIndex: Integer;
begin
  TAtlasSettings.Use(TTestSettings.Fixed(ASettings));
  mOn[0] := TAtlasEditorSettings.InlayHintsOn;
  mOn[1] := TAtlasEditorSettings.InlayTypeHintsOn;
  mOn[2] := TAtlasEditorSettings.InlayDefineHintsOn;
  mOn[3] := TAtlasEditorSettings.InlayCharHintsOn;
  mOn[4] := TAtlasEditorSettings.InlayMethodHintsOn;
  mOn[5] := TAtlasEditorSettings.BlockEndLabelsOn;
  mOn[6] := TAtlasEditorSettings.RecursionMarkersOn;
  mOn[7] := TAtlasEditorSettings.GutterColumnOn;
  mOn[8] := TAtlasEditorSettings.SelectionMatchesOn(mOptions, mFlag);
  mOn[9] := TAtlasEditorSettings.ExitPointsOn(mFlag, mOther, mFlag);
  mOn[10] := TAtlasEditorSettings.ReassignedOn(mText, mText, mText);
  mOn[11] := TAtlasEditorSettings.ProblemMarksOn;
  mOn[12] := TAtlasEditorSettings.TrackLinesOn;
  Result := '';
  for mIndex := Low(mOn) to High(mOn) do
  begin
    if mOn[mIndex] then
    begin
      Result := Result + cLetters[mIndex];
    end;
  end;
end;

{ TAtlasEditorSettingsReaderTests }

procedure TAtlasEditorSettingsReaderTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
end;

procedure TAtlasEditorSettingsReaderTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasEditorSettingsReaderTests.WithoutSourceDefaultsApply;
var
  mDefaults: TAtlasPluginSettings;
begin
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  mDefaults := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(mDefaults.Enabled and mDefaults.InlayHints, TAtlasEditorSettings.InlayHintsOn);
  Assert.AreEqual(mDefaults.InlayHints, TAtlasEditorSettings.Current.InlayHints);
end;

procedure TAtlasEditorSettingsReaderTests.SwitchesNeedPluginEnabled;
var
  mSource: TAtlasSettingsSource;
  mValues: TAtlasPluginSettings;
  mRevision: Cardinal;
begin
  mValues := TAtlasPluginSettings.Defaults;
  mValues.Enabled := True;
  mValues.InlayHints := True;
  mRevision := 1;
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mValues;
    end;
  mSource.Revision :=
    function: Cardinal
    begin
      Result := mRevision;
    end;
  mSource.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      mValues := ASettings;
      Inc(mRevision);
    end;
  TAtlasSettings.Use(mSource);
  Assert.IsTrue(TAtlasEditorSettings.InlayHintsOn);
  mValues.Enabled := False;
  TAtlasEditorSettings.Update(mValues);
  Assert.IsFalse(TAtlasEditorSettings.InlayHintsOn);
  TAtlasSettings.Use(FPrevious);
end;

procedure TAtlasEditorSettingsReaderTests.EachSwitchReadsItsOwnSetting;
var
  mValues: TAtlasPluginSettings;
begin
  Assert.AreEqual('', SwitchesOn(AllOff));
  mValues := AllOff;
  mValues.InlayHints := True;
  Assert.AreEqual('I', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.InlayTypeHints := True;
  Assert.AreEqual('T', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.InlayDefineHints := True;
  Assert.AreEqual('D', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.InlayCharHints := True;
  Assert.AreEqual('C', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.InlayMethodHints := True;
  Assert.AreEqual('M', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.BlockEndLabels := True;
  Assert.AreEqual('B', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.RecursionMarkers := True;
  Assert.AreEqual('R', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.GutterColumn := True;
  Assert.AreEqual('G', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.SelectionMatches := True;
  Assert.AreEqual('S', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.ExitPoints := True;
  Assert.AreEqual('X', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.Reassigned := True;
  Assert.AreEqual('A', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.Problems := True;
  Assert.AreEqual('P', SwitchesOn(mValues));
  mValues := AllOff;
  mValues.TrackLines := True;
  Assert.AreEqual('L', SwitchesOn(mValues));
end;

procedure TAtlasEditorSettingsReaderTests.NoSwitchWithoutPlugin;
var
  mValues: TAtlasPluginSettings;
begin
  mValues := AllOff;
  mValues.InlayHints := True;
  mValues.InlayTypeHints := True;
  mValues.InlayDefineHints := True;
  mValues.InlayCharHints := True;
  mValues.InlayMethodHints := True;
  mValues.BlockEndLabels := True;
  mValues.RecursionMarkers := True;
  mValues.GutterColumn := True;
  mValues.SelectionMatches := True;
  mValues.ExitPoints := True;
  mValues.Reassigned := True;
  mValues.Problems := True;
  mValues.TrackLines := True;
  Assert.AreEqual('ITDCMBRGSXAPL', SwitchesOn(mValues));
  mValues.Enabled := False;
  Assert.AreEqual('', SwitchesOn(mValues));
end;

procedure TAtlasEditorSettingsReaderTests.OptionsComeFromSettings;
var
  mValues: TAtlasPluginSettings;
  mOptions: TAtlasSelectionMatchOptions;
  mNavigate, mExceptions, mLoops, mBadge: Boolean;
  mTargets, mStyle, mColor: string;
begin
  mValues := AllOff;
  mValues.Enabled := False;
  mValues.BlockEndLabelsMinLines := 17;
  mValues.RecursionMarkersDepth := 4;
  mValues.SelectionMatchesMinLength := 3;
  mValues.SelectionMatchesCaseSensitive := True;
  mValues.SelectionMatchesWholeWord := True;
  mValues.SelectionMatchesMaxMatches := 250;
  mValues.SelectionMatchesNavigateF3 := True;
  mValues.ExitPointsExceptions := True;
  mValues.ExitPointsLoops := False;
  mValues.ExitPointsBadge := True;
  mValues.ReassignedTargets := 'locals';
  mValues.ReassignedStyle := 'underline';
  mValues.ReassignedColor := 'clRed';
  TAtlasSettings.Use(TTestSettings.Fixed(mValues));
  Assert.AreEqual(17, TAtlasEditorSettings.Current.BlockEndLabelsMinLines, 'Current liest die Quelle');
  Assert.AreEqual(17, TAtlasEditorSettings.BlockEndLabelsMinLines);
  Assert.AreEqual(4, TAtlasEditorSettings.RecursionMarkersDepth);
  Assert.IsFalse(TAtlasEditorSettings.SelectionMatchesOn(mOptions, mNavigate));
  Assert.AreEqual(3, mOptions.MinLength);
  Assert.IsTrue(mOptions.CaseSensitive);
  Assert.IsTrue(mOptions.WholeWord);
  Assert.AreEqual(250, mOptions.MaxMatches);
  Assert.IsTrue(mNavigate);
  // Vorbelegt mit dem Gegenteil: out-Parameter einfacher Typen kommen nicht geleert an.
  mExceptions := False;
  mLoops := True;
  mBadge := False;
  Assert.IsFalse(TAtlasEditorSettings.ExitPointsOn(mExceptions, mLoops, mBadge));
  Assert.IsTrue(mExceptions);
  Assert.IsFalse(mLoops);
  Assert.IsTrue(mBadge);
  Assert.IsFalse(TAtlasEditorSettings.ReassignedOn(mTargets, mStyle, mColor));
  Assert.AreEqual('locals', mTargets);
  Assert.AreEqual('underline', mStyle);
  Assert.AreEqual('clRed', mColor);
end;

procedure TAtlasEditorSettingsReaderTests.FacadePassesToSource;
var
  mSource: TAtlasSettingsSource;
  mStored: TAtlasPluginSettings;
  mLog: string;
  mValue: Boolean;
begin
  mStored := AllOff;
  mStored.BlockEndLabelsMinLines := 33;
  mSource := TTestSettings.Fixed(AllOff);
  mSource.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := mStored;
    end;
  mSource.SessionValue :=
    function(const AKey: string; out AValue: Boolean): Boolean
    begin
      AValue := AKey = 'an';
      Result := AKey <> 'fehlt';
    end;
  mSource.PutSessionValue :=
    procedure(AKey: string; AValue: Boolean)
    begin
      mLog := mLog + Format('put %s=%s;', [AKey, BoolToStr(AValue, True)]);
    end;
  mSource.DropSessionValue :=
    procedure(AKey: string)
    begin
      mLog := mLog + 'drop ' + AKey + ';';
    end;
  mSource.ToggleCaption :=
    function(AKey: string): string
    begin
      Result := 'Schalter ' + AKey;
    end;
  mSource.SyncIde :=
    procedure
    begin
      mLog := mLog + 'sync;';
    end;
  TAtlasSettings.Use(mSource);
  Assert.AreEqual(33, TAtlasEditorSettings.Stored.BlockEndLabelsMinLines);
  Assert.IsTrue(TAtlasEditorSettings.SessionValue('an', mValue));
  Assert.IsTrue(mValue);
  Assert.IsFalse(TAtlasEditorSettings.SessionValue('fehlt', mValue));
  TAtlasEditorSettings.PutSessionValue('k', True);
  TAtlasEditorSettings.DropSessionValue('k');
  TAtlasEditorSettings.SyncIde;
  Assert.AreEqual('put k=True;drop k;sync;', mLog);
  Assert.AreEqual('Schalter k', TAtlasEditorSettings.ToggleCaption('k'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorSettingsReaderTests);

end.
