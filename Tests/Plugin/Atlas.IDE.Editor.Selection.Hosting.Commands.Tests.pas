/// <summary>Auswahl erweitern und verkleinern, F3 mit Markierung ohne IDE: Meldung ohne Server, sonst still.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Selection.Hosting.Commands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Selection.Hosting.Commands;

type
  /// <summary>Befehle ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSelectionCommandTests = class
  private
    FCommands: TAtlasIdeSelectionCommands;
    FSaid: TArray<string>;
  public
    /// <summary>Legt die Befehle ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Befehle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagen Erweitern und Verkleinern, dass er fehlt.</summary>
    [Test]
    procedure WithoutServerSaysSo;
    /// <summary>Ohne Editor geht F3 an die IDE, ohne Meldung.</summary>
    [Test]
    procedure FindWithoutEditorLeavesKey;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Selection.Contract,
  Atlas.IDE.Editor.Selection.Providers.Rules;

{ TAtlasSelectionCommandTests }

procedure TAtlasSelectionCommandTests.Setup;
var
  mRules: IAtlasSelectionRules;
begin
  FSaid := nil;
  mRules := TAtlasSelectionRulesProvider.Create;
  FCommands := TAtlasIdeSelectionCommands.Create(mRules, TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end));
end;

procedure TAtlasSelectionCommandTests.TearDown;
begin
  FreeAndNil(FCommands);
  FSaid := nil;
end;

procedure TAtlasSelectionCommandTests.WithoutServerSaysSo;
begin
  FCommands.Expand;
  FCommands.Shrink;
  Assert.AreEqual(2, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
  Assert.Contains(FSaid[1], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasSelectionCommandTests.FindWithoutEditorLeavesKey;
begin
  Assert.IsFalse(FCommands.TryFind(False));
  Assert.IsFalse(FCommands.TryFind(True));
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelectionCommandTests);

end.
