unit Atlas.IDE.Analysis.Adapters.Module;

// Modulklasse der Analyse (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
// (Atlas.IDE.Analysis.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle (Palette), Menüeinträge,
// Einstellungen und Thema. Was die Beiträge tun, reicht die Shell als TAtlasAnalysisModuleParts herein
// (Atlas.IDE.Analysis.Shell.Commands, #3093); die Modulklasse kennt keine Fenster.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Beiträge des Moduls, die die Shell füllt.</summary>
  TAtlasAnalysisModuleParts = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
  end;

  TAtlasAnalysisModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasAppliesSettings, IAtlasFollowsTheme)
  public const
    cModuleId = 'atlas.analysis';
    cSwitch = 'analysis';
  private
    FName: string;
    FActive: Boolean;
    FParts: TAtlasAnalysisModuleParts;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AParts: TAtlasAnalysisModuleParts);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
    function Commands: TArray<TAtlasModuleCommand>;
    function MenuEntries: TArray<TAtlasMenuEntry>;
    procedure ApplySettings;
    procedure ThemeChanged;
    /// <summary>Teile freigeben (beim Abmelden, Regel 3): danach erreicht kein Aufruf mehr die Shell.</summary>
    procedure ReleaseParts;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasAnalysisModule }

constructor TAtlasAnalysisModule.Create(const AName: string; const AParts: TAtlasAnalysisModuleParts);
begin
  inherited Create;
  FName := AName;
  FParts := AParts;
end;

function TAtlasAnalysisModule.Info: TAtlasModuleInfo;
begin
  // Lief mit den Editorbefehlen schon im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;
procedure TAtlasAnalysisModule.Start;
begin
  FActive := True;
end;
procedure TAtlasAnalysisModule.Stop;
begin
  FActive := False;
end;
function TAtlasAnalysisModule.IsActive: Boolean;
begin
  Result := FActive;
end;
function TAtlasAnalysisModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := nil;
  if Assigned(FParts.Commands) then
  begin
    Result := FParts.Commands();
  end;
end;

function TAtlasAnalysisModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := nil;
  if Assigned(FParts.MenuEntries) then
  begin
    Result := FParts.MenuEntries();
  end;
end;

procedure TAtlasAnalysisModule.ApplySettings;
begin
  if Assigned(FParts.ApplySettings) then
  begin
    FParts.ApplySettings();
  end;
end;

procedure TAtlasAnalysisModule.ThemeChanged;
begin
  if Assigned(FParts.ThemeChanged) then
  begin
    FParts.ThemeChanged();
  end;
end;

procedure TAtlasAnalysisModule.ReleaseParts;
begin
  FParts := Default(TAtlasAnalysisModuleParts);
end;

end.
