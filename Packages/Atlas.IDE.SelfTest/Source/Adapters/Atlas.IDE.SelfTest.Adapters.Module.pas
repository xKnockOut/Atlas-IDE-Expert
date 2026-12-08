unit Atlas.IDE.SelfTest.Adapters.Module;

// Modulklasse des Selbsttests (#3638): erfüllt IAtlasModule. Der Selbsttest läuft Szenarien gegen die laufende IDE
// (Atlas.IDE.SelfTest.Scenarios) und liest über die Prüfpunkte anderer Module (Atlas.IDE.Base.Foundation.SelfTest),
// was Atlas anzeigt. Das Modul ist nur im Testprofil der IDE installiert (nicht im Release-Paket) und greift weder
// in den Editor noch in die Einstellungen ein, solange kein Lauf gestartet ist. Die Beiträge, die später dazukommen
// (Befehl, Fenster, Lauf ohne Aufsicht), reicht die Composition (Atlas.IDE.SelfTest.Shell.Composition) herein; die
// Modulklasse kennt keine Unit des Features.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasSelfTestModule = class(TInterfacedObject, IAtlasModule)
  public const
    cModuleId = 'atlas.selftest';
  private
    FName: string;
    FActive: Boolean;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasSelfTestModule }

constructor TAtlasSelfTestModule.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TAtlasSelfTestModule.Info: TAtlasModuleInfo;
begin
  // Ein Lauf bedient die IDE wie ein Mensch: nur im normalen Start, nicht im abgesicherten. Ohne eigenen
  // Modulschalter (er kommt mit dem ersten Beitrag).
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

end.
