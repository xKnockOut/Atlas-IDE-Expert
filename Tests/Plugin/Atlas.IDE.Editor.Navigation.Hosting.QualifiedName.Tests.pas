/// <summary>Qualifizierter Name am Cursor (#128) ohne Server.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Navigation.Hosting.QualifiedName.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Navigation.Hosting.QualifiedName;

type
  /// <summary>Befehl ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeQualifiedNameTests = class
  private
    FCommand: TAtlasIdeQualifiedName;
    FSaid: TArray<string>;
  public
    /// <summary>Legt den Befehl ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Befehl frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagt der Befehl, dass er fehlt.</summary>
    [Test]
    procedure CopyWithoutServerSaysSo;
    /// <summary>Ohne Server kein Name, aber die Meldung.</summary>
    [Test]
    procedure HereWithoutServerIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView;

{ TAtlasIdeQualifiedNameTests }

procedure TAtlasIdeQualifiedNameTests.Setup;
begin
  FSaid := nil;
  FCommand := TAtlasIdeQualifiedName.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end));
end;

procedure TAtlasIdeQualifiedNameTests.TearDown;
begin
  FreeAndNil(FCommand);
  FSaid := nil;
end;

procedure TAtlasIdeQualifiedNameTests.CopyWithoutServerSaysSo;
begin
  FCommand.CopyToClipboard(True);
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasIdeQualifiedNameTests.HereWithoutServerIsEmpty;
var
  mName: string;
begin
  mName := 'alt';
  Assert.IsFalse(FCommand.Here(mName));
  Assert.AreEqual('', mName);
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeQualifiedNameTests);

end.
