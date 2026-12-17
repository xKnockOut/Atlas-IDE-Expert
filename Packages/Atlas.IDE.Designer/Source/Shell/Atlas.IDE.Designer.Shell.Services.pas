/// <summary>Dienste von Base für das Hosting des Designers.</summary>
/// <remarks>
/// Dienste von Base für das Hosting des Designers (#3093): Die Shell holt die Änderungen am Code (IAtlasCodeEdits),
/// die Dienste des Hosts (IAtlasHostServices) und die Listen im Ergebnisfenster (IAtlasResultsItems) aus der Registry
/// von Base, reicht die laufende Serversitzung weiter, legt Leerlauf-Wächter des Compilers über
/// TAtlasIdeBuildIdleGate an und reicht den Papierkorb des Änderungsprotokolls weiter (TAtlasFormsServices). Dazu
/// reicht sie die Logik aus Root an die Zugänge des Hostings (TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic,
/// TAtlasStateLogic). Die Composition ruft Provide beim Anmelden und Revoke beim Abmelden (Modulregel 3).</remarks>
unit Atlas.IDE.Designer.Shell.Services;

interface

uses
  Atlas.IDE.Designer.Forms.Hosting.Services;

type
  TAtlasDesignerShellServices = class
  public
    /// <summary>Dienste von Base für das Hosting: Änderungen am Code, Host, Ergebnislisten, Sitzung, Leerlauf-Wächter
    /// und Papierkorb.</summary>
    class function New: TAtlasDesignerServices; static;
    /// <summary>Logik und Dienste an das Hosting reichen.</summary>
    class procedure Provide; static;
    /// <summary>Logik und Dienste zurücknehmen.</summary>
    class procedure Revoke; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.HostServices,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Designer.Forms.Contract.Services,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Platform.Compile.IdleGate,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.LayoutLogic,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.ToolLogic,
  Atlas.IDE.Designer.Forms.Hosting.ToolLogic,
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.ModelLogic,
  Atlas.IDE.Designer.Forms.Hosting.ModelLogic,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.StateLogic,
  Atlas.IDE.Designer.Forms.Hosting.StateLogic;

type
  /// <summary>Leerlauf-Wächter von Base für das Hosting; Aufträge laufen unter dem Feature der Designer-Leiste.
  /// </summary>
  TAtlasDesignerIdleGateAdapter = class(TInterfacedObject, IAtlasDesignerIdleGate)
  private
    FGate: TAtlasIdeBuildIdleGate;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Run(const AProc: TProc);
    function Idle: Boolean;
  end;

{ TAtlasDesignerIdleGateAdapter }

constructor TAtlasDesignerIdleGateAdapter.Create;
begin
  inherited Create;
  FGate := TAtlasIdeBuildIdleGate.Create(TAtlasFeature.DesignerBar);
end;

destructor TAtlasDesignerIdleGateAdapter.Destroy;
begin
  // Der Wächter verwirft zurückgehaltene Aufträge samt Zeitgeber.
  FGate.Free;
  inherited Destroy;
end;

procedure TAtlasDesignerIdleGateAdapter.Run(const AProc: TProc);
begin
  FGate.Run(AProc);
end;

function TAtlasDesignerIdleGateAdapter.Idle: Boolean;
begin
  Result := FGate.Idle;
end;

/// <summary>Erster Anbieter von AService in der Registry von Base; nil ohne Anmeldung.</summary>
function FindService(const AService: TGUID): IInterface;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(AService) do
  begin
    Result := mItem;
    Exit;
  end;
end;

function FindCodeEdits: IAtlasCodeEdits;
begin
  Result := nil;
  Supports(FindService(IAtlasCodeEdits), IAtlasCodeEdits, Result);
end;

function FindHost: IAtlasHostServices;
begin
  Result := nil;
  Supports(FindService(IAtlasHostServices), IAtlasHostServices, Result);
end;

function FindResults: IAtlasResultsItems;
begin
  Result := nil;
  Supports(FindService(IAtlasResultsItems), IAtlasResultsItems, Result);
end;

function CurrentSession: TLspSession;
begin
  Result := TAtlasIdeHost.ActiveSession;
end;

function NewGate: IAtlasDesignerIdleGate;
begin
  Result := TAtlasDesignerIdleGateAdapter.Create;
end;

procedure RecycleFile(const AFileName: string);
begin
  TAtlasIdeUndo.Recycle(AFileName);
end;

{ TAtlasDesignerShellServices }

class function TAtlasDesignerShellServices.New: TAtlasDesignerServices;
begin
  Result := Default(TAtlasDesignerServices);
  Result.CodeEdits := FindCodeEdits;
  Result.Host := FindHost;
  Result.Results := FindResults;
  Result.Session := CurrentSession;
  Result.NewIdleGate := NewGate;
  Result.Recycle := RecycleFile;
end;

class procedure TAtlasDesignerShellServices.Provide;
begin
  TAtlasLayoutLogic.Use(TAtlasDesignerLayoutLogics.New);
  TAtlasToolLogic.Use(TAtlasDesignerToolLogics.New);
  TAtlasModelLogic.Use(TAtlasDesignerModelLogics.New);
  TAtlasStateLogic.Use(TAtlasDesignerStateLogics.New);
  TAtlasFormsServices.Use(New);
end;

class procedure TAtlasDesignerShellServices.Revoke;
begin
  TAtlasFormsServices.Use(Default(TAtlasDesignerServices));
  TAtlasLayoutLogic.Use(Default(TAtlasDesignerLayoutLogic));
  TAtlasToolLogic.Use(Default(TAtlasDesignerToolLogic));
  TAtlasModelLogic.Use(Default(TAtlasDesignerModelLogic));
  TAtlasStateLogic.Use(Default(TAtlasDesignerStateLogic));
end;

end.
