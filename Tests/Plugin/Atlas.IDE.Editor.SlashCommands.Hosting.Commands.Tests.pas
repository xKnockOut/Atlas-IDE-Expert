/// <summary>Schnellbefehle (#293) ohne Editoransicht.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.SlashCommands.Hosting.Commands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.SlashCommands.Hosting.Commands;

type
  /// <summary>Schnellbefehle ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeSlashCommandsTests = class
  private
    FCommand: TAtlasIdeSlashCommands;
    FSaid: TArray<string>;
  public
    /// <summary>Legt den Befehl ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Befehl frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Ansicht bzw. mit einem fremden Interface passiert nichts.</summary>
    [Test]
    procedure OtherInterfaceIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView;

{ TAtlasIdeSlashCommandsTests }

procedure TAtlasIdeSlashCommandsTests.Setup;
begin
  FSaid := nil;
  FCommand := TAtlasIdeSlashCommands.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end), nil, nil);
end;

procedure TAtlasIdeSlashCommandsTests.TearDown;
begin
  FreeAndNil(FCommand);
  FSaid := nil;
end;

procedure TAtlasIdeSlashCommandsTests.OtherInterfaceIsIgnored;
var
  mOther: IInterface;
begin
  mOther := TInterfacedObject.Create;
  FCommand.ViewModified(nil);
  FCommand.ViewModified(mOther);
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSlashCommandsTests);

end.
