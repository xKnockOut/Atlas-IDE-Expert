/// <summary>Befehle „Große Blöcke einklappen“ (#2795) ohne IDE: Meldung ohne Server, abgeschaltet, ohne Editor.
/// </summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht. Die Rechnung prüft
/// Atlas.IDE.Editor.Folds.Internals.Blocks.Tests.</remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Blocks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.Folds.Hosting.Blocks;

type
  /// <summary>Befehle der Blockfaltung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasBlockFoldsCommandTests = class
  private
    FSource: TAtlasSettingsSource;
    FFolds: TAtlasIdeBlockFolds;
    FSaid: TArray<string>;
    /// <summary>Einstellungen mit editor.blockFolds = AOn.</summary>
    procedure UseSettings(AOn: Boolean);
  public
    /// <summary>Merkt die Quelle der Einstellungen und legt die Befehle ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Befehle frei und setzt die Quelle zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagen beide Faltbefehle, dass er fehlt.</summary>
    [Test]
    procedure WithoutServerSaysSo;
    /// <summary>Abgeschaltet tun die Befehle nichts, auch keine Meldung.</summary>
    [Test]
    procedure SwitchedOffStaysSilent;
    /// <summary>Aufklappen ohne Editor tut nichts.</summary>
    [Test]
    procedure UnfoldWithoutEditorStaysSilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Folds.Contract.Blocks,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.IDE.Editor.Folds.Providers.Blocks;

{ TAtlasBlockFoldsCommandTests }

procedure TAtlasBlockFoldsCommandTests.Setup;
var
  mFolds: IAtlasBlockFolds;
begin
  FSource := TAtlasSettings.Source;
  FSaid := nil;
  mFolds := TAtlasBlockFoldsProvider.Create;
  FFolds := TAtlasIdeBlockFolds.Create(mFolds, TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end));
end;

procedure TAtlasBlockFoldsCommandTests.TearDown;
begin
  FreeAndNil(FFolds);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FSaid := nil;
end;

procedure TAtlasBlockFoldsCommandTests.UseSettings(AOn: Boolean);
var
  mSource: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
  mValues: TAtlasBlockFoldsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := True;
  mValues := TAtlasBlockFoldsSettings.Defaults;
  mValues.BlockFolds := AOn;
  TAtlasBlockFoldsSettings.StoreIn(mValues, mSettings);
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mSettings;
    end;
  TAtlasSettings.Use(mSource);
end;

procedure TAtlasBlockFoldsCommandTests.WithoutServerSaysSo;
begin
  UseSettings(True);
  Assert.IsTrue(TAtlasIdeBlockFolds.Enabled);
  FFolds.FoldAtCursor;
  FFolds.FoldLarge;
  Assert.AreEqual(2, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
  Assert.Contains(FSaid[1], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasBlockFoldsCommandTests.SwitchedOffStaysSilent;
begin
  UseSettings(False);
  Assert.IsFalse(TAtlasIdeBlockFolds.Enabled);
  FFolds.FoldAtCursor;
  FFolds.FoldLarge;
  FFolds.UnfoldAll;
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasBlockFoldsCommandTests.UnfoldWithoutEditorStaysSilent;
begin
  UseSettings(True);
  FFolds.UnfoldAll;
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBlockFoldsCommandTests);

end.
