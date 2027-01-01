/// <summary>Formatieren (#43) ohne Server und abgeschaltet.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Formatting.Hosting.Commands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.Formatting.Hosting.Commands;

type
  /// <summary>Befehl ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeFormatCommandTests = class
  private
    FCommand: TAtlasIdeFormatCommand;
    FSaid: TArray<string>;
    FSource: TAtlasSettingsSource;
    /// <summary>Führt den Befehl mit dem Schalter „Formatieren“ auf AOn aus.</summary>
    procedure RunWith(AOn: Boolean);
  public
    /// <summary>Legt den Befehl ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Befehl frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagt der Befehl, dass er fehlt.</summary>
    [Test]
    procedure WithoutServerSaysSo;
    /// <summary>Abgeschaltet nennt der Befehl die Einstellung.</summary>
    [Test]
    procedure SwitchedOffSaysSo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Formatting.Hosting.Texts,
  Atlas.IDE.Editor.Formatting.Providers.Log;

{ TAtlasIdeFormatCommandTests }

procedure TAtlasIdeFormatCommandTests.Setup;
begin
  FSaid := nil;
  FSource := TAtlasSettings.Source;
  FCommand := TAtlasIdeFormatCommand.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end), nil, TAtlasFormatLogProvider.New);
end;

procedure TAtlasIdeFormatCommandTests.TearDown;
begin
  FreeAndNil(FCommand);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FSaid := nil;
end;

procedure TAtlasIdeFormatCommandTests.RunWith(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.FormatCode := AOn;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FCommand.Run;
end;

procedure TAtlasIdeFormatCommandTests.WithoutServerSaysSo;
begin
  RunWith(True);
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasIdeFormatCommandTests.SwitchedOffSaysSo;
begin
  RunWith(False);
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasFormattingTexts.Text(TAtlasFormattingTextId.FormatCodeOff));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeFormatCommandTests);

end.
