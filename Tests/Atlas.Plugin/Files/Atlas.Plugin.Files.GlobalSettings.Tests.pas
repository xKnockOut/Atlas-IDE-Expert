unit Atlas.Plugin.Files.GlobalSettings.Tests;

// Tests zu TAtlasGlobalSettingsFile mit einem eigenen Ordner für %APPDATA%: Inhalt lesen und schreiben, unveränderter
// Text, fehlgeschlagenes Schreiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TGlobalSettingsFileTests = class
  private
    FFolder: string;
    FAppData: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingFileIsReadableAndEmpty;
    [Test]
    procedure TextRoundTrip;
    /// <summary>Derselbe Text schreibt nichts: Der Server beobachtet die Datei.</summary>
    [Test]
    procedure UnchangedTextIsNotWritten;
    /// <summary>settings.json lässt sich nicht schreiben: SaveText sagt es dem Aufrufer.</summary>
    [Test]
    procedure SaveTextReportsFailure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Atlas.Text.AppData,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Files.GlobalSettings;

{ TGlobalSettingsFileTests }

procedure TGlobalSettingsFileTests.Setup;
begin
  FAppData := TAppData.Roaming;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasGlobalSettingsTests-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
end;

procedure TGlobalSettingsFileTests.TearDown;
begin
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FAppData := '';
end;

procedure TGlobalSettingsFileTests.MissingFileIsReadableAndEmpty;
var
  mContent: TAtlasTextFileContent;
begin
  Assert.IsTrue(TAtlasGlobalSettingsFile.Load(mContent));
  Assert.AreEqual('', mContent.Text);
  Assert.AreEqual('', TAtlasGlobalSettingsFile.Text);
end;

procedure TGlobalSettingsFileTests.TextRoundTrip;
const
  cText = '{"settings": {"probe": true}}';
begin
  Assert.IsTrue(TAtlasGlobalSettingsFile.SaveText(cText));
  Assert.AreEqual(cText, TAtlasGlobalSettingsFile.Text.Trim);
  Assert.IsTrue(TAtlasGlobalSettingsFile.FileName.StartsWith(FFolder), TAtlasGlobalSettingsFile.FileName);
end;

procedure TGlobalSettingsFileTests.UnchangedTextIsNotWritten;
begin
  Assert.IsTrue(TAtlasGlobalSettingsFile.SaveText(''), 'nichts zu tun ist kein Fehler');
  Assert.IsFalse(TFile.Exists(TAtlasGlobalSettingsFile.FileName));
end;

procedure TGlobalSettingsFileTests.SaveTextReportsFailure;
begin
  // Ein Ordner gleichen Namens: keine Datei zum Lesen da, das Schreiben scheitert.
  ForceDirectories(TAtlasGlobalSettingsFile.FileName);
  Assert.IsFalse(TAtlasGlobalSettingsFile.SaveText('{"settings": {"probe": true}}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TGlobalSettingsFileTests);

end.
