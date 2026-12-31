/// <summary>Leerlauf-Wächter des Compilers (IAtlasDesignerIdleGate) über TAtlasIdeBuildIdleGate.</summary>
/// <remarks>
/// Aufträge des Hostings (Rückgängig, Desktop-Layout) laufen erst, wenn kein Compile läuft; Fehler meldet der Wächter
/// unter dem Feature der Designer-Leiste. Erzeugt nur Atlas.IDE.Designer.Shell.Services.</remarks>
unit Atlas.IDE.Designer.Adapters.IdleGate;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Compile.IdleGate,
  Atlas.IDE.Designer.Forms.Contract.Services;

type
  TAtlasIdeDesignerIdleGate = class(TInterfacedObject, IAtlasDesignerIdleGate)
  private
    FGate: TAtlasIdeBuildIdleGate;
  public
    /// <summary>Wächter ohne wartende Aufträge.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Run(const AProc: TProc);
    /// <inheritdoc/>
    function Idle: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeDesignerIdleGate }

constructor TAtlasIdeDesignerIdleGate.Create;
begin
  inherited Create;
  FGate := TAtlasIdeBuildIdleGate.Create(TAtlasFeature.DesignerBar);
end;

destructor TAtlasIdeDesignerIdleGate.Destroy;
begin
  // Der Wächter verwirft zurückgehaltene Aufträge samt Zeitgeber.
  FGate.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerIdleGate.Run(const AProc: TProc);
begin
  FGate.Run(AProc);
end;

function TAtlasIdeDesignerIdleGate.Idle: Boolean;
begin
  Result := FGate.Idle;
end;

end.
