unit Atlas.IDE.Base.Adapters.ModuleContributions;

// IAtlasModuleContributions (#3093) über TAtlasModuleContributions: fragt bei jedem Aufruf die Registry, die die
// Shell als Methodenreferenz hereinreicht. Ohne Registry (nil) leer wie TAtlasModuleContributions.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleContributions;

type
  TAtlasModuleContributionsAdapter = class(TInterfacedObject, IAtlasModuleContributions)
  private
    FRegistry: TFunc<IAtlasModuleRegistry>;
    function Registry: IAtlasModuleRegistry;
  public
    constructor Create(const ARegistry: TFunc<IAtlasModuleRegistry>);
    function Active(const AIID: TGUID): TArray<IInterface>;
    function First(const AIID: TGUID; out AItem): Boolean;
    function Commands: TArray<TAtlasModuleCommand>;
    function FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;
    function IsVisible(const ACommand: TAtlasModuleCommand): Boolean;
    function Offers(const AId: string): Boolean;
    function MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>;
    function FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string; out AEntry: TAtlasMenuEntry): Boolean;
    function Keys: TArray<TAtlasModuleKey>;
    function EditorViewActivated: TArray<string>;
    function ApplySettings: TArray<string>;
    function ThemeChanged: TArray<string>;
    function FileSaved(const AFileName: string): TArray<string>;
    function HoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Contributions;

{ TAtlasModuleContributionsAdapter }

constructor TAtlasModuleContributionsAdapter.Create(const ARegistry: TFunc<IAtlasModuleRegistry>);
begin
  inherited Create;
  FRegistry := ARegistry;
end;

function TAtlasModuleContributionsAdapter.Registry: IAtlasModuleRegistry;
begin
  Result := nil;
  if Assigned(FRegistry) then
  begin
    Result := FRegistry();
  end;
end;

function TAtlasModuleContributionsAdapter.Active(const AIID: TGUID): TArray<IInterface>;
begin
  Result := TAtlasModuleContributions.Active(Registry, AIID);
end;

function TAtlasModuleContributionsAdapter.First(const AIID: TGUID; out AItem): Boolean;
begin
  Result := TAtlasModuleContributions.First(Registry, AIID, AItem);
end;

function TAtlasModuleContributionsAdapter.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := TAtlasModuleContributions.Commands(Registry);
end;

function TAtlasModuleContributionsAdapter.FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;
begin
  Result := TAtlasModuleContributions.FindCommand(Registry, AId, ACommand);
end;

function TAtlasModuleContributionsAdapter.IsVisible(const ACommand: TAtlasModuleCommand): Boolean;
begin
  Result := TAtlasModuleContributions.IsVisible(ACommand);
end;

function TAtlasModuleContributionsAdapter.Offers(const AId: string): Boolean;
begin
  Result := TAtlasModuleContributions.Offers(Registry, AId);
end;

function TAtlasModuleContributionsAdapter.MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>;
begin
  Result := TAtlasModuleContributions.MenuEntries(Registry, APlace);
end;

function TAtlasModuleContributionsAdapter.FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string;
  out AEntry: TAtlasMenuEntry): Boolean;
begin
  Result := TAtlasModuleContributions.FindMenuEntry(Registry, APlace, AId, AEntry);
end;

function TAtlasModuleContributionsAdapter.Keys: TArray<TAtlasModuleKey>;
begin
  Result := TAtlasModuleContributions.Keys(Registry);
end;

function TAtlasModuleContributionsAdapter.EditorViewActivated: TArray<string>;
begin
  Result := TAtlasModuleContributions.EditorViewActivated(Registry);
end;

function TAtlasModuleContributionsAdapter.ApplySettings: TArray<string>;
begin
  Result := TAtlasModuleContributions.ApplySettings(Registry);
end;

function TAtlasModuleContributionsAdapter.ThemeChanged: TArray<string>;
begin
  Result := TAtlasModuleContributions.ThemeChanged(Registry);
end;

function TAtlasModuleContributionsAdapter.FileSaved(const AFileName: string): TArray<string>;
begin
  Result := TAtlasModuleContributions.FileSaved(Registry, AFileName);
end;

function TAtlasModuleContributionsAdapter.HoverValue(const AExpression: string; const ATypeChain: TArray<string>;
  const AText: string): string;
begin
  Result := TAtlasModuleContributions.HoverValue(Registry, AExpression, ATypeChain, AText);
end;

end.
