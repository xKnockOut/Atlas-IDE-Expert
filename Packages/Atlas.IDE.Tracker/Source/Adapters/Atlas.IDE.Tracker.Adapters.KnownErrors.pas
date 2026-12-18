/// <summary>Adapter: erfüllt IAtlasKnownErrors des Debuggers über die bekannten Fehler des Trackers.</summary>
/// <remarks>
/// Bekannte Fehler beim Exception-Halt (#2460), Rolle Adapters: TAtlasKnownErrorsAdapter erfüllt IAtlasKnownErrors
/// aus Atlas.IDE.Base.Foundation.KnownErrors (Debugger und Tracker kennen sich nicht) und reicht an
/// IAtlasTrackerKnownErrors (Atlas.IDE.Tracker.Issues.Contract.KnownErrors) weiter. Anlegen nur in der Shell des
/// Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.KnownErrors;

interface

uses
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Tracker.Issues.Contract.KnownErrors;

type
  TAtlasKnownErrorsAdapter = class(TInterfacedObject, IAtlasKnownErrors)
  private
    FErrors: IAtlasTrackerKnownErrors;
  public
    /// <summary>Adapter, der an AErrors weiterreicht.</summary>
    constructor Create(const AErrors: IAtlasTrackerKnownErrors);
    /// <inheritdoc/>
    function Lookup(const AReport: TAtlasDebugExceptionReport): TAtlasKnownErrorsResult;
    /// <inheritdoc/>
    procedure Run(AAction: TAtlasKnownErrorAction; const AReport: TAtlasDebugExceptionReport; const AKey: string);
  end;

implementation

{ TAtlasKnownErrorsAdapter }

constructor TAtlasKnownErrorsAdapter.Create(const AErrors: IAtlasTrackerKnownErrors);
begin
  inherited Create;
  FErrors := AErrors;
end;

function TAtlasKnownErrorsAdapter.Lookup(const AReport: TAtlasDebugExceptionReport): TAtlasKnownErrorsResult;
begin
  Result := FErrors.Lookup(AReport);
end;

procedure TAtlasKnownErrorsAdapter.Run(AAction: TAtlasKnownErrorAction; const AReport: TAtlasDebugExceptionReport;
  const AKey: string);
begin
  FErrors.Run(AAction, AReport, AKey);
end;

end.
