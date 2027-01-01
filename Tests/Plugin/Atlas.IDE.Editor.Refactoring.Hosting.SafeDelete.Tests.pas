/// <summary>„Sicher löschen“ am Cursor (#716) ohne Server.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.SafeDelete.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Ohne Server oder Editor startet kein Umbau.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeSafeDeleteCommandTests = class
  public
    /// <summary>Die Umbauten werden gar nicht erst geholt.</summary>
    [Test]
    procedure WithoutServerAsksNoRefactoring;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.IDE.Editor.Refactoring.Hosting.SafeDelete;

{ TAtlasIdeSafeDeleteCommandTests }

procedure TAtlasIdeSafeDeleteCommandTests.WithoutServerAsksNoRefactoring;
var
  mAsked: Boolean;
  mSaid: string;
  mCommand: TAtlasIdeSafeDeleteCommand;
begin
  mAsked := False;
  mSaid := '';
  mCommand := TAtlasIdeSafeDeleteCommand.Create(TAtlasEditorCommandView.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      mSaid := mSaid + AText;
    end),
    function: IAtlasRefactoringCommands
    begin
      mAsked := True;
      Result := nil;
    end);
  try
    mCommand.Run;
  finally
    mCommand.Free;
  end;
  Assert.IsFalse(mAsked);
  Assert.Contains(mSaid, TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSafeDeleteCommandTests);

end.
