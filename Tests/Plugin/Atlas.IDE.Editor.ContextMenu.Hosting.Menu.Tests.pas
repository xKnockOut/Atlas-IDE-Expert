/// <summary>Kontextmenü des Editors (#399) ohne IDE.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, ihr Kontextmenü gibt es nicht.</remarks>
unit Atlas.IDE.Editor.ContextMenu.Hosting.Menu.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Vor dem Anmelden fragt das Menü weder Einträge noch Module.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeContextMenuTests = class
  public
    /// <summary>Ohne Kontextmenü der IDE meldet sich nichts an, und niemand wird gefragt.</summary>
    [Test]
    procedure WithoutIdeAsksNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.ContextMenu.Contract,
  Atlas.IDE.Editor.ContextMenu.Hosting.Menu;

{ TAtlasIdeContextMenuTests }

procedure TAtlasIdeContextMenuTests.WithoutIdeAsksNothing;
var
  mMenu: TAtlasIdeContextMenu;
  mServices: TAtlasContextMenuServices;
  mAsked: Integer;
begin
  mAsked := 0;
  mServices := Default(TAtlasContextMenuServices);
  mServices.ModuleItems :=
    function: TArray<TAtlasContextMenuItem>
    begin
      Inc(mAsked);
      Result := nil;
    end;
  mMenu := TAtlasIdeContextMenu.Create(mServices);
  try
    mMenu.BeginGroup('Gruppe', '', nil);
    mMenu.AddWhen(TAtlasFeature.EditorCommands, 'Atlas.Test', 'Eintrag', nil, nil,
      function: Boolean
      begin
        Inc(mAsked);
        Result := True;
      end);
    mMenu.EndGroup;
    mMenu.EnsureAll;
  finally
    mMenu.Free;
  end;
  Assert.AreEqual(0, mAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeContextMenuTests);

end.
