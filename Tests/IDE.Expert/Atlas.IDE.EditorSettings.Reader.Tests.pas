unit Atlas.IDE.EditorSettings.Reader.Tests;

// Fassade der Plugin-Einstellungen für die Editor-Funktionen: Ohne Quelle gelten Vorgaben und Schreiben tut
// nichts; mit Quelle gehen Sitzungswerte, Beschriftungen und der Abgleich mit der IDE an die Quelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorSettingsReaderTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourceSessionIsEmpty;
    [Test]
    procedure SessionValuesGoToSource;
    [Test]
    procedure CaptionAndSyncComeFromSource;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.PluginSettings,
  Atlas.IDE.EditorSettings.Reader;

type
  TFakeSettings = class(TInterfacedObject, IAtlasPluginSettings)
  public
    Key: string;
    Value: Boolean;
    HasValue: Boolean;
    Syncs: Integer;
    function Current: TAtlasPluginSettings;
    function Stored: TAtlasPluginSettings;
    procedure Update(const ASettings: TAtlasPluginSettings);
    function Revision: Cardinal;
    function SessionValue(const AKey: string; out AValue: Boolean): Boolean;
    procedure PutSessionValue(const AKey: string; AValue: Boolean);
    procedure DropSessionValue(const AKey: string);
    function ToggleCaption(const AKey: string): string;
    procedure SyncIde;
  end;

{ TFakeSettings }

function TFakeSettings.Current: TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
end;

function TFakeSettings.Stored: TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
end;

procedure TFakeSettings.Update(const ASettings: TAtlasPluginSettings);
begin
end;

function TFakeSettings.Revision: Cardinal;
begin
  Result := 1;
end;

function TFakeSettings.SessionValue(const AKey: string; out AValue: Boolean): Boolean;
begin
  AValue := Value;
  Result := HasValue and (AKey = Key);
end;

procedure TFakeSettings.PutSessionValue(const AKey: string; AValue: Boolean);
begin
  Key := AKey;
  Value := AValue;
  HasValue := True;
end;

procedure TFakeSettings.DropSessionValue(const AKey: string);
begin
  if AKey = Key then
  begin
    HasValue := False;
  end;
end;

function TFakeSettings.ToggleCaption(const AKey: string): string;
begin
  Result := 'Caption of ' + AKey;
end;

procedure TFakeSettings.SyncIde;
begin
  Inc(Syncs);
end;

{ TAtlasEditorSettingsReaderTests }

procedure TAtlasEditorSettingsReaderTests.TearDown;
begin
  TAtlasEditorSettings.Use(nil);
end;

procedure TAtlasEditorSettingsReaderTests.WithoutSourceSessionIsEmpty;
var
  mValue: Boolean;
begin
  TAtlasEditorSettings.Use(nil);
  TAtlasEditorSettings.PutSessionValue('editor.hints', True);
  TAtlasEditorSettings.DropSessionValue('editor.hints');
  TAtlasEditorSettings.SyncIde;
  mValue := True;
  Assert.IsFalse(TAtlasEditorSettings.SessionValue('editor.hints', mValue));
  Assert.IsFalse(mValue);
  Assert.AreEqual('', TAtlasEditorSettings.ToggleCaption('editor.hints'));
end;

procedure TAtlasEditorSettingsReaderTests.SessionValuesGoToSource;
var
  mSource: IAtlasPluginSettings;
  mFake: TFakeSettings;
  mValue: Boolean;
begin
  mFake := TFakeSettings.Create;
  mSource := mFake;
  TAtlasEditorSettings.Use(mSource);
  TAtlasEditorSettings.PutSessionValue('editor.hints', True);
  Assert.IsTrue(TAtlasEditorSettings.SessionValue('editor.hints', mValue));
  Assert.IsTrue(mValue);
  TAtlasEditorSettings.DropSessionValue('editor.hints');
  Assert.IsFalse(TAtlasEditorSettings.SessionValue('editor.hints', mValue));
  Assert.IsFalse(mFake.HasValue);
end;

procedure TAtlasEditorSettingsReaderTests.CaptionAndSyncComeFromSource;
var
  mSource: IAtlasPluginSettings;
  mFake: TFakeSettings;
begin
  mFake := TFakeSettings.Create;
  mSource := mFake;
  TAtlasEditorSettings.Use(mSource);
  Assert.AreEqual('Caption of editor.hints', TAtlasEditorSettings.ToggleCaption('editor.hints'));
  TAtlasEditorSettings.SyncIde;
  Assert.AreEqual(1, mFake.Syncs);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorSettingsReaderTests);

end.
