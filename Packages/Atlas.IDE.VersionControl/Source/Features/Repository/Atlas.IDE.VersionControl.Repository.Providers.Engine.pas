/// <summary>IAtlasVcsEngine über TAtlasIdeVcsCore.</summary>
unit Atlas.IDE.VersionControl.Repository.Providers.Engine;

interface

uses
  Atlas.IDE.VersionControl.Repository.Contract;

type
  /// <summary>IAtlasVcsEngine; den Zustand hält TAtlasIdeVcsCore, jede Instanz erreicht denselben.</summary>
  TAtlasVcsEngine = class(TInterfacedObject, IAtlasVcsEngine)
  public
    /// <inheritdoc/>
    procedure Start(const AMessage: TAtlasIdeVcsMessage; const ABackend: TAtlasIdeVcsBackend);
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function AtLeast(AMinimumMs: Cardinal): Cardinal;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Repository.Internals.Service;

{ TAtlasVcsEngine }

procedure TAtlasVcsEngine.Start(const AMessage: TAtlasIdeVcsMessage; const ABackend: TAtlasIdeVcsBackend);
begin
  TAtlasIdeVcsCore.Start(AMessage, ABackend);
end;

procedure TAtlasVcsEngine.Stop;
begin
  TAtlasIdeVcsCore.Stop;
end;

function TAtlasVcsEngine.AtLeast(AMinimumMs: Cardinal): Cardinal;
begin
  Result := TAtlasIdeVcsCore.AtLeast(AMinimumMs);
end;

end.
