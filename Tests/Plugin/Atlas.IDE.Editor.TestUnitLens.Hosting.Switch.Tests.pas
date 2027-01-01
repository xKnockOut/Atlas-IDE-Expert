/// <summary>Wechsel zur Testunit (#189) ohne Server.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Switch.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Switch;

type
  /// <summary>Befehl ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeTestUnitSwitchTests = class
  private
    FCommand: TAtlasIdeTestUnitSwitch;
    FSaid: TArray<string>;
  public
    /// <summary>Legt den Befehl ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Befehl frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagt der Wechsel, dass er fehlt.</summary>
    [Test]
    procedure SwitchWithoutServerSaysSo;
    /// <summary>Ohne Server sagt auch das Anlegen zu einer Datei, dass er fehlt.</summary>
    [Test]
    procedure OpenForWithoutServerSaysSo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView;

{ TAtlasIdeTestUnitSwitchTests }

procedure TAtlasIdeTestUnitSwitchTests.Setup;
begin
  FSaid := nil;
  FCommand := TAtlasIdeTestUnitSwitch.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end), nil);
end;

procedure TAtlasIdeTestUnitSwitchTests.TearDown;
begin
  FreeAndNil(FCommand);
  FSaid := nil;
end;

procedure TAtlasIdeTestUnitSwitchTests.SwitchWithoutServerSaysSo;
begin
  FCommand.Switch;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasIdeTestUnitSwitchTests.OpenForWithoutServerSaysSo;
begin
  FCommand.OpenFor('C:\P\A.pas');
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeTestUnitSwitchTests);

end.
