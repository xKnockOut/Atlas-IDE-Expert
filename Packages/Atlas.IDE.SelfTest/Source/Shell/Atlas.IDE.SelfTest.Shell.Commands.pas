/// <summary>Beiträge des Moduls Selbsttest: Befehl „Selbsttest“ in Palette und Atlas-Menü und das Thema.</summary>
/// <remarks>
/// Beiträge des Moduls Selbsttest (#3638) für die Modulklasse (Atlas.IDE.SelfTest.Adapters.Module): der Befehl
/// „Selbsttest“ in der Palette und im Atlas-Menü, der das Fenster zeigt, und das Thema.</remarks>
unit Atlas.IDE.SelfTest.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Adapters.Module,
  Atlas.IDE.SelfTest.Shell.Service;

/// <summary>Alle Beiträge des Moduls. AService: Dienst dieser Anmeldung, bei jedem Aufruf gefragt; nil vor und nach
/// ihr.</summary>
function SelfTestModuleParts(const AService: TFunc<TAtlasSelfTestService>): TAtlasSelfTestModuleParts;

implementation

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.SelfTest.Shell.Texts;

const
  cShowCommand = 'Atlas.SelfTest';

/// <summary>Der Befehl „Selbsttest“; sichtbar, solange der Dienst läuft.</summary>
function Commands(const AService: TFunc<TAtlasSelfTestService>): TArray<TAtlasModuleCommand>;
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
      if AService() <> nil then
      begin
        AService().Show;
      end;
    end;
  mCommand.Visible :=
    function: Boolean
    begin
      Result := (AService() <> nil) and AService().Active;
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

function SelfTestModuleParts(const AService: TFunc<TAtlasSelfTestService>): TAtlasSelfTestModuleParts;
begin
  Result := Default(TAtlasSelfTestModuleParts);
  Result.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      Result := Commands(AService);
    end;
  Result.MenuEntries := MenuEntries;
  Result.ThemeChanged :=
    procedure
    begin
      if AService() <> nil then
      begin
        AService().ThemeChanged;
      end;
    end;
end;

end.
