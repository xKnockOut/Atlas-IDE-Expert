unit Atlas.IDE.Base.Platform.Diagnostics.Edition.Tests;

// Kommandozeilen-Compiler der IDE im Plugin (Atlas.IDE.Base.Platform.Diagnostics.Edition, #1822, #3536): Die Suche
// nach dcc32/dcc64 im Ordner der Installation (hier ein Ordner unter dem Temp-Pfad mit bin und bin64), ihre einmalige
// Auswertung je Quelle, die Rückfalleben $(BDS), die Antworten CommandLineMissing und LogNote je nach Einstellung
// diagnostics.editionCheck und der Hinweis, der ohne fehlenden Compiler nichts zeigt. Das Einblenden des Hinweises
// selbst braucht ein Fenster und bleibt dem Handtest.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TIdeEditionTests = class
  private
    FRoot: string;
    FBds: string;
    FSource: TAtlasSettingsSource;
    FShown: Boolean;
    procedure UseSettings(AEditionCheck, AShown: Boolean);
    procedure UseRoot;
    procedure PutCompiler(const ASub, AName: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BothCompilersAreFound;
    [Test]
    procedure OnlyTheThirtyTwoBitCompilerIsFound;
    [Test]
    procedure OnlyTheSixtyFourBitCompilerIsFound;
    [Test]
    procedure NoCompilerIsFoundInAnEmptyInstallation;
    [Test]
    procedure TheSearchHappensOncePerSource;
    [Test]
    procedure ANewSourceSearchesAgain;
    [Test]
    procedure WithoutSourceTheBdsVariableIsUsed;
    [Test]
    procedure WithAnEmptySourceTheBdsVariableIsUsed;
    [Test]
    procedure WithoutAnyFolderNothingIsChecked;
    [Test]
    procedure CommandLineIsNotMissingWithACompiler;
    [Test]
    procedure CommandLineIsMissingWithoutACompiler;
    [Test]
    procedure CommandLineIsNotMissingWithTheCheckOff;
    [Test]
    procedure CommandLineIsNotMissingWhenNothingWasChecked;
    [Test]
    procedure LogNoteNamesTheCompilers;
    [Test]
    procedure LogNoteSaysNoneWithoutCompiler;
    [Test]
    procedure LogNoteIsEmptyWithTheCheckOff;
    [Test]
    procedure NoticeStaysQuietWithACompiler;
    [Test]
    procedure NoticeStaysQuietWithTheCheckOff;
    [Test]
    procedure NoticeStaysQuietWhenItWasShownBefore;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Diagnostics.Edition,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Base.Platform.Diagnostics.Edition;

{ TIdeEditionTests }

procedure TIdeEditionTests.UseSettings(AEditionCheck, AShown: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticsEditionCheck := AEditionCheck;
  mSettings.EditionNoticeShown := AShown;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TIdeEditionTests.UseRoot;
var
  mRoot: string;
begin
  mRoot := FRoot;
  TAtlasIdeEdition.UseRootDirectory(
    function: string
    begin
      Result := mRoot;
    end);
end;

procedure TIdeEditionTests.PutCompiler(const ASub, AName: string);
var
  mFolder: string;
begin
  mFolder := TPath.Combine(FRoot, ASub);
  TDirectory.CreateDirectory(mFolder);
  TFile.WriteAllText(TPath.Combine(mFolder, AName), '');
end;

procedure TIdeEditionTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  // Eindeutig: Winapi.Windows kennt GetEnvironmentVariable und SetEnvironmentVariable auch.
  FBds := System.SysUtils.GetEnvironmentVariable('BDS');
  FShown := False;
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasEditionTests_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'bin'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'bin64'));
  UseSettings(True, False);
end;

procedure TIdeEditionTests.TearDown;
begin
  TAtlasIdeEdition.UseRootDirectory(nil);
  if FBds = '' then
  begin
    Winapi.Windows.SetEnvironmentVariable('BDS', nil);
  end
  else
  begin
    Winapi.Windows.SetEnvironmentVariable('BDS', PChar(FBds));
  end;
  TAtlasSettings.Use(FSource);
  TTestTempFolder.Remove(FRoot);
  FBds := '';
end;

procedure TIdeEditionTests.BothCompilersAreFound;
begin
  PutCompiler('bin', 'dcc32.exe');
  PutCompiler('bin64', 'dcc64.exe');
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.Tools.Checked);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc32);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc64);
  Assert.IsTrue(TAtlasIdeEdition.Tools.CommandLine);
end;

procedure TIdeEditionTests.OnlyTheThirtyTwoBitCompilerIsFound;
begin
  PutCompiler('bin', 'dcc32.exe');
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc32);
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc64);
  Assert.IsTrue(TAtlasIdeEdition.Tools.CommandLine);
end;

procedure TIdeEditionTests.OnlyTheSixtyFourBitCompilerIsFound;
begin
  PutCompiler('bin64', 'dcc64.exe');
  UseRoot;
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc32);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc64);
  Assert.IsTrue(TAtlasIdeEdition.Tools.CommandLine);
end;

procedure TIdeEditionTests.NoCompilerIsFoundInAnEmptyInstallation;
begin
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.Tools.Checked, 'Der Ordner ist bekannt und wurde geprüft');
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc32);
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc64);
  Assert.IsFalse(TAtlasIdeEdition.Tools.CommandLine);
end;

procedure TIdeEditionTests.TheSearchHappensOncePerSource;
begin
  UseRoot;
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc32);
  PutCompiler('bin', 'dcc32.exe');
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc32, 'Das Ergebnis der ersten Suche bleibt');
end;

procedure TIdeEditionTests.ANewSourceSearchesAgain;
begin
  UseRoot;
  Assert.IsFalse(TAtlasIdeEdition.Tools.Dcc32);
  PutCompiler('bin', 'dcc32.exe');
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc32, 'Eine neue Quelle sucht noch einmal');
end;

procedure TIdeEditionTests.WithoutSourceTheBdsVariableIsUsed;
begin
  PutCompiler('bin', 'dcc32.exe');
  Winapi.Windows.SetEnvironmentVariable('BDS', PChar(FRoot));
  TAtlasIdeEdition.UseRootDirectory(nil);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Checked);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc32);
end;

procedure TIdeEditionTests.WithAnEmptySourceTheBdsVariableIsUsed;
begin
  PutCompiler('bin64', 'dcc64.exe');
  Winapi.Windows.SetEnvironmentVariable('BDS', PChar(FRoot));
  TAtlasIdeEdition.UseRootDirectory(
    function: string
    begin
      Result := '';
    end);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Checked);
  Assert.IsTrue(TAtlasIdeEdition.Tools.Dcc64);
end;

procedure TIdeEditionTests.WithoutAnyFolderNothingIsChecked;
begin
  Winapi.Windows.SetEnvironmentVariable('BDS', nil);
  TAtlasIdeEdition.UseRootDirectory(nil);
  Assert.IsFalse(TAtlasIdeEdition.Tools.Checked);
  Assert.IsTrue(TAtlasIdeEdition.Tools.CommandLine, 'Ungeprüft gilt der Compiler als vorhanden');
end;

procedure TIdeEditionTests.CommandLineIsNotMissingWithACompiler;
begin
  PutCompiler('bin', 'dcc32.exe');
  UseRoot;
  Assert.IsFalse(TAtlasIdeEdition.CommandLineMissing);
end;

procedure TIdeEditionTests.CommandLineIsMissingWithoutACompiler;
begin
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.CommandLineMissing);
end;

procedure TIdeEditionTests.CommandLineIsNotMissingWithTheCheckOff;
begin
  UseSettings(False, False);
  UseRoot;
  Assert.IsFalse(TAtlasIdeEdition.CommandLineMissing);
end;

procedure TIdeEditionTests.CommandLineIsNotMissingWhenNothingWasChecked;
begin
  Winapi.Windows.SetEnvironmentVariable('BDS', nil);
  TAtlasIdeEdition.UseRootDirectory(nil);
  Assert.IsFalse(TAtlasIdeEdition.CommandLineMissing);
end;

procedure TIdeEditionTests.LogNoteNamesTheCompilers;
begin
  PutCompiler('bin', 'dcc32.exe');
  PutCompiler('bin64', 'dcc64.exe');
  UseRoot;
  Assert.AreEqual(', command-line compiler: dcc32, dcc64', TAtlasIdeEdition.LogNote);
end;

procedure TIdeEditionTests.LogNoteSaysNoneWithoutCompiler;
begin
  UseRoot;
  Assert.IsTrue(TAtlasIdeEdition.LogNote.StartsWith(', command-line compiler: none'));
end;

procedure TIdeEditionTests.LogNoteIsEmptyWithTheCheckOff;
begin
  UseSettings(False, False);
  UseRoot;
  Assert.AreEqual('', TAtlasIdeEdition.LogNote);
end;

procedure TIdeEditionTests.NoticeStaysQuietWithACompiler;
var
  mNotice: TAtlasIdeEditionNotice;
  mCalled: Boolean;
begin
  PutCompiler('bin', 'dcc32.exe');
  UseRoot;
  mCalled := False;
  mNotice := TAtlasIdeEditionNotice.Create(
    procedure
    begin
      mCalled := True;
    end);
  try
    Assert.IsFalse(TAtlasSettings.Stored.EditionNoticeShown, 'Nichts wurde gezeigt, nichts gemerkt');
    Assert.IsFalse(mCalled);
  finally
    mNotice.Free;
  end;
end;

procedure TIdeEditionTests.NoticeStaysQuietWithTheCheckOff;
var
  mNotice: TAtlasIdeEditionNotice;
begin
  UseSettings(False, False);
  UseRoot;
  mNotice := TAtlasIdeEditionNotice.Create(nil);
  try
    Assert.IsFalse(TAtlasSettings.Stored.EditionNoticeShown);
  finally
    mNotice.Free;
  end;
end;

procedure TIdeEditionTests.NoticeStaysQuietWhenItWasShownBefore;
var
  mNotice: TAtlasIdeEditionNotice;
begin
  UseSettings(True, True);
  UseRoot;
  mNotice := TAtlasIdeEditionNotice.Create(nil);
  try
    Assert.IsTrue(TAtlasSettings.Stored.EditionNoticeShown, 'Der Merker bleibt');
  finally
    mNotice.Free;
  end;
end;

end.
