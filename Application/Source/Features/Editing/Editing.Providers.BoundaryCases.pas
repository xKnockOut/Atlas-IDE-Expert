/// <summary>Umsetzung von IEditingBoundaryCases über TBoundaryCaseReports.Report.</summary>
/// <remarks>
/// IEditingBoundaryCases über TBoundaryCaseReports.Report.</remarks>
unit Editing.Providers.BoundaryCases;

interface

uses
  Editing.Contract.BoundaryCases;

type
  TEditingBoundaryCasesProvider = class(TInterfacedObject, IEditingBoundaryCases)
  public
    /// <inheritdoc/>
    function Report(const ARequest: TEditingBoundaryRequest; out AReport: string): Boolean;
  end;

implementation

uses
  Editing.BoundaryCases.Report;

{ TEditingBoundaryCasesProvider }

function TEditingBoundaryCasesProvider.Report(const ARequest: TEditingBoundaryRequest; out AReport: string): Boolean;
var
  mRequest: TBoundaryCaseRequest;
begin
  mRequest := Default(TBoundaryCaseRequest);
  mRequest.FileName := ARequest.FileName;
  mRequest.Line := ARequest.Line;
  mRequest.Routine := ARequest.Routine;
  mRequest.Max := ARequest.Max;
  mRequest.Json := ARequest.Json;
  Result := TBoundaryCaseReports.Report(ARequest.Text, mRequest, AReport);
end;

end.
