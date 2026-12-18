/// <summary>IAtlasBulkFixPreview über TAtlasBulkFixPreview.</summary>
/// <remarks>
/// IAtlasBulkFixPreview über TAtlasBulkFixPreview (#1352): Der Dialog der Sammelkorrektur erreicht die Vorschau nur
/// über den Vertrag. Die Vorschau gehört dem Aufrufer und lebt länger als der Provider.</remarks>
unit Atlas.IDE.Rules.BulkFix.Providers.Preview;

interface

uses
  Atlas.IDE.Rules.BulkFix.Contract,
  Atlas.IDE.Rules.BulkFix.Preview;

type
  TAtlasBulkFixPreviewProvider = class(TInterfacedObject, IAtlasBulkFixPreview)
  private
    FPreview: TAtlasBulkFixPreview;
  public
    /// <summary>Zugang zur Vorschau APreview; sie gehört dem Aufrufer.</summary>
    constructor Create(APreview: TAtlasBulkFixPreview);
    /// <inheritdoc/>
    function GetRule: string;
    /// <inheritdoc/>
    function GetSummary: string;
    /// <inheritdoc/>
    function GetFile(AIndex: Integer): TAtlasBulkFixFile;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <inheritdoc/>
    function SelectedCount: Integer;
    /// <inheritdoc/>
    function SelectedFixes: Integer;
  end;

implementation

{ TAtlasBulkFixPreviewProvider }

constructor TAtlasBulkFixPreviewProvider.Create(APreview: TAtlasBulkFixPreview);
begin
  inherited Create;
  FPreview := APreview;
end;

function TAtlasBulkFixPreviewProvider.GetRule: string;
begin
  Result := FPreview.Rule;
end;

function TAtlasBulkFixPreviewProvider.GetSummary: string;
begin
  Result := FPreview.Summary;
end;

function TAtlasBulkFixPreviewProvider.GetFile(AIndex: Integer): TAtlasBulkFixFile;
begin
  Result := FPreview.Files[AIndex];
end;

function TAtlasBulkFixPreviewProvider.Count: Integer;
begin
  Result := FPreview.Count;
end;

procedure TAtlasBulkFixPreviewProvider.SetChecked(AIndex: Integer; AChecked: Boolean);
begin
  FPreview.SetChecked(AIndex, AChecked);
end;

function TAtlasBulkFixPreviewProvider.SelectedCount: Integer;
begin
  Result := FPreview.SelectedCount;
end;

function TAtlasBulkFixPreviewProvider.SelectedFixes: Integer;
begin
  Result := FPreview.SelectedFixes;
end;

end.
