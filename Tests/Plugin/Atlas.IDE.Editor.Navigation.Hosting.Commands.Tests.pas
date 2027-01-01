/// <summary>Sprünge im Editor ohne IDE: Meldung ohne Server, sonst still.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Navigation.Hosting.Commands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Navigation.Hosting.Commands;

type
  /// <summary>Befehle ohne Sitzung mit einer Meldungszeile, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasNavigationCommandTests = class
  private
    FCommands: TAtlasIdeNavigationCommands;
    FSaid: TArray<string>;
  public
    /// <summary>Legt die Befehle ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Befehle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Server sagt „Gehe zu Typdefinition“, dass er fehlt.</summary>
    [Test]
    procedure TypeDefinitionWithoutServerSaysSo;
    /// <summary>Ohne Gegenstück meldet nur der Befehl, nicht die Taste.</summary>
    [Test]
    procedure ToggleWithoutMethodSaysSo;
    /// <summary>Sprung zum Gegenstück und Befunde tun ohne Editor nichts.</summary>
    [Test]
    procedure JumpsWithoutEditorStaySilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Navigation.Contract,
  Atlas.IDE.Editor.Navigation.Hosting.Texts,
  Atlas.IDE.Editor.Navigation.Providers.MatchJump;

{ TAtlasNavigationCommandTests }

procedure TAtlasNavigationCommandTests.Setup;
var
  mServices: TAtlasNavigationServices;
begin
  FSaid := nil;
  mServices := Default(TAtlasNavigationServices);
  mServices.MatchJump := TAtlasMatchJumpProvider.Create;
  FCommands := TAtlasIdeNavigationCommands.Create(mServices, TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end));
end;

procedure TAtlasNavigationCommandTests.TearDown;
begin
  FreeAndNil(FCommands);
  FSaid := nil;
end;

procedure TAtlasNavigationCommandTests.TypeDefinitionWithoutServerSaysSo;
begin
  FCommands.GoToTypeDefinition;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

procedure TAtlasNavigationCommandTests.ToggleWithoutMethodSaysSo;
begin
  Assert.IsFalse(TAtlasIdeNavigationCommands.TryToggleMethod);
  Assert.AreEqual(0, Integer(Length(FSaid)), 'die Taste geht still an die IDE');
  FCommands.ToggleMethod;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.Contains(FSaid[0], TAtlasNavigationTexts.Text(TAtlasNavigationTextId.MethodToggleNone));
end;

procedure TAtlasNavigationCommandTests.JumpsWithoutEditorStaySilent;
begin
  FCommands.JumpToMatch(False);
  FCommands.JumpToMatch(True);
  FCommands.StepProblem(True);
  FCommands.StepProblem(False);
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNavigationCommandTests);

end.
