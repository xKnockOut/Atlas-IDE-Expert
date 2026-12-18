/// <summary>IAtlasModuleContributions über TAtlasModuleContributions; fragt bei jedem Aufruf die Registry der
/// Shell.</summary>
/// <remarks>
/// IAtlasModuleContributions (#3093) über TAtlasModuleContributions: fragt bei jedem Aufruf die Registry, die die
/// Shell als Methodenreferenz hereinreicht. Ohne Registry (nil) leer wie TAtlasModuleContributions.</remarks>
unit Atlas.IDE.Base.Adapters.ModuleContributions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleContributions;

type
  TAtlasModuleContributionsAdapter = class(TInterfacedObject, IAtlasModuleContributions)
  private
    FRegistry: TFunc<IAtlasModuleRegistry>;
    /// <summary>Aktuelle Registry der Shell; nil ohne Registry.</summary>
    function Registry: IAtlasModuleRegistry;
  public
    /// <summary>Beiträge aus der Registry, die ARegistry bei jedem Aufruf liefert.</summary>
    constructor Create(const ARegistry: TFunc<IAtlasModuleRegistry>);
    /// <inheritdoc/>
    function Active(const AIID: TGUID): TArray<IInterface>;
    /// <inheritdoc/>
    function First(const AIID: TGUID; out AItem): Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;
    /// <inheritdoc/>
    function IsVisible(const ACommand: TAtlasModuleCommand): Boolean;
    /// <inheritdoc/>
    function Offers(const AId: string): Boolean;
    /// <inheritdoc/>
    function MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    function FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string; out AEntry: TAtlasMenuEntry): Boolean;
    /// <inheritdoc/>
    function Keys: TArray<TAtlasModuleKey>;
    /// <inheritdoc/>
    function EditorViewActivated: TArray<string>;
    /// <inheritdoc/>
    function ApplySettings: TArray<string>;
    /// <inheritdoc/>
    function ThemeChanged: TArray<string>;
    /// <inheritdoc/>
    function FileSaved(const AFileName: string): TArray<string>;
    /// <inheritdoc/>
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
