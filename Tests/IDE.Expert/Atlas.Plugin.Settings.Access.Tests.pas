unit Atlas.Plugin.Settings.Access.Tests;

// Zugang zu den Plugin-Einstellungen (#3093): Ohne Quelle gelten Vorgaben und Schreiben tut nichts; mit Quelle
// gehen Werte, Sitzungswerte, Beschriftungen und der Abgleich mit der IDE an die Quelle, CurrentRef folgt der
// Revision.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TAtlasSettingsAccessTests = class
  private
    FPrevious: TAtlasSettingsSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourceSessionIsEmpty;
    [Test]
    procedure SessionValuesGoToSource;
    [Test]
    procedure CaptionAndSyncComeFromSource;
    [Test]
    procedure CurrentRefFollowsRevision;
    /// <summary>Ohne Quelle legt Use die Vorgaben gleich an: Wer die Quelle tauscht und zurücksetzt, lässt dem
    /// nächsten CurrentRef nichts neu anzulegen (#3878, Aufwärmtest des Leckmonitors).</summary>
    [Test]
    procedure UseWithoutSourceKeepsDefaultsCopy;
    [Test]
    procedure UpdateGoesToSource;
  end;

implementation

uses
  Atlas.Common.Diagnostics.ShutdownLeaks,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Quelle mit festen Werten; Revision wächst mit jedem Update.</summary>
  TFakeSettings = class
  public
    Key: string;
    Value: Boolean;
    HasValue: Boolean;
    Syncs: Integer;
    Updates: Integer;
    Rev: Cardinal;
    Values: TAtlasPluginSettings;
    function Source: TAtlasSettingsSource;
  end;

{ TFakeSettings }

function TFakeSettings.Source: TAtlasSettingsSource;
var
  mSelf: TFakeSettings;
begin
  mSelf := Self;
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mSelf.Values;
    end;
  Result.Stored := Result.Current;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      mSelf.Values := ASettings;
      Inc(mSelf.Updates);
      Inc(mSelf.Rev);
    end;
  Result.Revision :=
    function: Cardinal
    begin
      Result := mSelf.Rev;
    end;
  Result.SessionValue :=
    function(const AKey: string; out AValue: Boolean): Boolean
    begin
      AValue := mSelf.Value;
      Result := mSelf.HasValue and (AKey = mSelf.Key);
    end;
  Result.PutSessionValue :=
    procedure(AKey: string; AValue: Boolean)
    begin
      mSelf.Key := AKey;
      mSelf.Value := AValue;
      mSelf.HasValue := True;
    end;
  Result.DropSessionValue :=
    procedure(AKey: string)
    begin
      if AKey = mSelf.Key then
      begin
        mSelf.HasValue := False;
      end;
    end;
  Result.ToggleCaption :=
    function(AKey: string): string
    begin
      Result := 'Caption of ' + AKey;
    end;
  Result.SyncIde :=
    procedure
    begin
      Inc(mSelf.Syncs);
    end;
end;

{ TAtlasSettingsAccessTests }

procedure TAtlasSettingsAccessTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
end;

procedure TAtlasSettingsAccessTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasSettingsAccessTests.WithoutSourceSessionIsEmpty;
var
  mValue: Boolean;
begin
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  TAtlasSettings.PutSessionValue('editor.hints', True);
  TAtlasSettings.DropSessionValue('editor.hints');
  TAtlasSettings.SyncIde;
  mValue := True;
  Assert.IsFalse(TAtlasSettings.SessionValue('editor.hints', mValue));
  Assert.IsFalse(mValue);
  Assert.AreEqual('', TAtlasSettings.ToggleCaption('editor.hints'));
end;

procedure TAtlasSettingsAccessTests.SessionValuesGoToSource;
var
  mFake: TFakeSettings;
  mValue: Boolean;
begin
  mFake := TFakeSettings.Create;
  try
    TAtlasSettings.Use(mFake.Source);
    TAtlasSettings.PutSessionValue('editor.hints', True);
    Assert.IsTrue(TAtlasSettings.SessionValue('editor.hints', mValue));
    Assert.IsTrue(mValue);
    TAtlasSettings.DropSessionValue('editor.hints');
    Assert.IsFalse(TAtlasSettings.SessionValue('editor.hints', mValue));
    Assert.IsFalse(mFake.HasValue);
  finally
    TAtlasSettings.Use(FPrevious);
    mFake.Free;
  end;
end;

procedure TAtlasSettingsAccessTests.CaptionAndSyncComeFromSource;
var
  mFake: TFakeSettings;
begin
  mFake := TFakeSettings.Create;
  try
    TAtlasSettings.Use(mFake.Source);
    Assert.AreEqual('Caption of editor.hints', TAtlasSettings.ToggleCaption('editor.hints'));
    TAtlasSettings.SyncIde;
    Assert.AreEqual(1, mFake.Syncs);
  finally
    TAtlasSettings.Use(FPrevious);
    mFake.Free;
  end;
end;

procedure TAtlasSettingsAccessTests.CurrentRefFollowsRevision;
var
  mFake: TFakeSettings;
begin
  mFake := TFakeSettings.Create;
  try
    mFake.Values := TAtlasPluginSettings.Defaults;
    mFake.Values.InlayHints := False;
    TAtlasSettings.Use(mFake.Source);
    Assert.IsFalse(TAtlasSettings.CurrentRef.InlayHints);
    // Gleiche Revision: Die Kopie bleibt, auch wenn die Quelle andere Werte hätte.
    mFake.Values.InlayHints := True;
    Assert.IsFalse(TAtlasSettings.CurrentRef.InlayHints);
    Inc(mFake.Rev);
    Assert.IsTrue(TAtlasSettings.CurrentRef.InlayHints);
  finally
    TAtlasSettings.Use(FPrevious);
    mFake.Free;
  end;
end;

procedure TAtlasSettingsAccessTests.UseWithoutSourceKeepsDefaultsCopy;
var
  mFake: TFakeSettings;
  mBefore: Int64;
  mExpected: Boolean;
begin
  // Vorher lesen: Die Temporäre von Defaults lebt bis zum Ende der Routine und zählte sonst mit.
  mExpected := TAtlasPluginSettings.Defaults.InlayHints;
  mFake := TFakeSettings.Create;
  try
    mFake.Values := TAtlasPluginSettings.Defaults;
    TAtlasSettings.Use(mFake.Source);
    TAtlasSettings.CurrentRef;
    TAtlasSettings.Use(Default(TAtlasSettingsSource));
    mBefore := TShutdownLeaks.AllocatedBytes;
    Assert.AreEqual(mExpected, TAtlasSettings.CurrentRef.InlayHints);
    Assert.AreEqual(Int64(0), TShutdownLeaks.AllocatedBytes - mBefore, 'CurrentRef hat neu belegt');
  finally
    TAtlasSettings.Use(FPrevious);
    mFake.Free;
  end;
end;

procedure TAtlasSettingsAccessTests.UpdateGoesToSource;
var
  mFake: TFakeSettings;
  mSettings: TAtlasPluginSettings;
begin
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  mSettings := TAtlasSettings.Current;
  mSettings.InlayHints := not mSettings.InlayHints;
  TAtlasSettings.Update(mSettings);
  Assert.AreEqual(TAtlasPluginSettings.Defaults.InlayHints, TAtlasSettings.Current.InlayHints);
  Assert.AreEqual(Cardinal(0), TAtlasSettings.Revision);
  mFake := TFakeSettings.Create;
  try
    mFake.Values := TAtlasPluginSettings.Defaults;
    TAtlasSettings.Use(mFake.Source);
    TAtlasSettings.Update(mSettings);
    Assert.AreEqual(1, mFake.Updates);
    Assert.AreEqual(mSettings.InlayHints, TAtlasSettings.Current.InlayHints);
    Assert.AreEqual(Cardinal(1), TAtlasSettings.Revision);
  finally
    TAtlasSettings.Use(FPrevious);
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsAccessTests);

end.
