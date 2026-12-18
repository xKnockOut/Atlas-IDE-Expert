/// <summary>Modulklasse des Selbsttests: erfüllt IAtlasModule und reicht Befehl, Menüeintrag und Thema an die Shell
/// weiter.</summary>
/// <remarks>
/// Modulklasse des Selbsttests (#3638): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.SelfTest.Shell.Composition) über den Scope des Moduls bereitstellt: den Befehl „Selbsttest“ (Palette und
/// Atlas-Menü) und das Thema. Der Selbsttest läuft Szenarien gegen die laufende IDE (Atlas.IDE.SelfTest.Scenarios) und
/// liest über die Prüfpunkte anderer Module (Atlas.IDE.Base.Foundation.SelfTest), was Atlas anzeigt. Das Modul ist nur
/// im Testprofil der IDE installiert (nicht im Release-Paket) und greift weder in den Editor noch in die Einstellungen
/// ein, solange kein Lauf gestartet ist. Was die Beiträge tun, reicht die Shell als TAtlasSelfTestModuleParts herein
/// (Atlas.IDE.SelfTest.Shell.Commands); die Modulklasse kennt keine Unit des Features.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Beiträge des Moduls, die die Shell füllt.</summary>
  TAtlasSelfTestModuleParts = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    ThemeChanged: TProc;
  end;

  TAtlasSelfTestModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasFollowsTheme)
  public const
    cModuleId = 'atlas.selftest';
  private
    FName: string;
    FActive: Boolean;
    FParts: TAtlasSelfTestModuleParts;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AParts: TAtlasSelfTestModuleParts);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <summary>Teile freigeben (beim Abmelden, Regel 3): danach erreicht kein Aufruf mehr die Shell.</summary>
    procedure ReleaseParts;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasSelfTestModule }

constructor TAtlasSelfTestModule.Create(const AName: string; const AParts: TAtlasSelfTestModuleParts);
begin
  inherited Create;
  FName := AName;
  FParts := AParts;
end;

function TAtlasSelfTestModule.Info: TAtlasModuleInfo;
begin
  // Ein Lauf bedient die IDE wie ein Mensch: nur im normalen Start, nicht im abgesicherten. Ohne eigenen
  // Modulschalter: Wer das Paket des Testprofils installiert, will den Selbsttest.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance, TAtlasSafeLevel.Normal, '');
end;

procedure TAtlasSelfTestModule.Start;
begin
  FActive := True;
end;

procedure TAtlasSelfTestModule.Stop;
begin
  FActive := False;
end;

function TAtlasSelfTestModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasSelfTestModule.Commands: TArray<TAtlasModuleCommand>;
begin
  if Assigned(FParts.Commands) then
  begin
    Result := FParts.Commands();
  end
  else
  begin
    Result := nil;
  end;
end;

function TAtlasSelfTestModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  if Assigned(FParts.MenuEntries) then
  begin
    Result := FParts.MenuEntries();
  end
  else
  begin
    Result := nil;
  end;
end;

procedure TAtlasSelfTestModule.ThemeChanged;
begin
  TAtlasCalls.Call(FParts.ThemeChanged);
end;

procedure TAtlasSelfTestModule.ReleaseParts;
begin
  FParts := Default(TAtlasSelfTestModuleParts);
end;

end.
