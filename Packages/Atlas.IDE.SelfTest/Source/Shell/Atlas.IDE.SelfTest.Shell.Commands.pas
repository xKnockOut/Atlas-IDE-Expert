/// <summary>Beiträge des Moduls Selbsttest: Befehl „Selbsttest“ in Palette und Atlas-Menü und das Thema.</summary>
/// <remarks>
/// Beiträge des Moduls Selbsttest (#3638) für die Modulklasse (Atlas.IDE.SelfTest.Adapters.Module): der Befehl
/// „Selbsttest“ in der Palette und im Atlas-Menü, der das Fenster zeigt, und das Thema.</remarks>
unit Atlas.IDE.SelfTest.Shell.Commands;

interface

uses
  Atlas.IDE.SelfTest.Adapters.Module;

/// <summary>Alle Beiträge des Moduls.</summary>
function SelfTestModuleParts: TAtlasSelfTestModuleParts;

implementation

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.SelfTest.Shell.Service,
  Atlas.IDE.SelfTest.Shell.Texts;

const
  cShowCommand = 'Atlas.SelfTest';

function Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cShowCommand;
  mCommand.Caption := TAtlasSelfTestStrings.Text(TAtlasSelfTestTextId.CommandShow);
  mCommand.Description := TAtlasSelfTestStrings.Text(TAtlasSelfTestTextId.CommandShowHint);
  mCommand.Run :=
    procedure
    begin
      TAtlasSelfTestService.Show;
    end;
  mCommand.Visible :=
    function: Boolean
    begin
      Result := TAtlasSelfTestService.Active;
    end;
  Result := [mCommand];
end;

function MenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
begin
  mEntry := Default(TAtlasMenuEntry);
  mEntry.CommandId := cShowCommand;
  mEntry.Place := TAtlasMenuPlace.AtlasMenu;
  Result := [mEntry];
end;

procedure ThemeChanged;
begin
  TAtlasSelfTestService.ThemeChanged;
end;

function SelfTestModuleParts: TAtlasSelfTestModuleParts;
begin
  Result := Default(TAtlasSelfTestModuleParts);
  Result.Commands := Commands;
  Result.MenuEntries := MenuEntries;
  Result.ThemeChanged := ThemeChanged;
end;

end.
