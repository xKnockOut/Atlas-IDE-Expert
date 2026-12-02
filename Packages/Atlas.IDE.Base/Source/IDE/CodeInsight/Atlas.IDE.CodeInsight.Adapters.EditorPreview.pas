unit Atlas.IDE.CodeInsight.Adapters.EditorPreview;

// Vorschautext im Editor (Atlas.IDE.Base.Platform.EditorPreview) als Vertrag für die Features
// (Atlas.IDE.Base.Foundation.EditorPreview): jede Vorschau besitzt ihren Zeichner und gibt ihn mit der letzten
// Referenz frei. Base meldet TAtlasEditorPreviews in der Registry an. Nur im Hauptthread.

interface

uses
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Base.Platform.EditorPreview;

type
  TAtlasEditorPreviewAdapter = class(TInterfacedObject, IAtlasEditorPreview)
  private
    FPreview: TAtlasEditorPreview;
  public
    constructor Create(AElement: TAtlasDrawnElement; AFollowCursor: Boolean);
    destructor Destroy; override;
    procedure Show(const AFileName: string; ALine, AColumn: Integer; const AText: string);
    procedure Clear;
  end;

  TAtlasEditorPreviews = class(TInterfacedObject, IAtlasEditorPreviews)
  public
    function NewPreview(AElement: TAtlasDrawnElement; AFollowCursor: Boolean): IAtlasEditorPreview;
  end;

implementation

{ TAtlasEditorPreviewAdapter }

constructor TAtlasEditorPreviewAdapter.Create(AElement: TAtlasDrawnElement; AFollowCursor: Boolean);
begin
  inherited Create;
  FPreview := TAtlasEditorPreview.Create;
  FPreview.Element := AElement;
  FPreview.FollowCursor := AFollowCursor;
end;

destructor TAtlasEditorPreviewAdapter.Destroy;
begin
  FPreview.Free;
  inherited;
end;

procedure TAtlasEditorPreviewAdapter.Show(const AFileName: string; ALine, AColumn: Integer; const AText: string);
begin
  FPreview.Show(AFileName, ALine, AColumn, AText);
end;

procedure TAtlasEditorPreviewAdapter.Clear;
begin
  FPreview.Clear;
end;

{ TAtlasEditorPreviews }

function TAtlasEditorPreviews.NewPreview(AElement: TAtlasDrawnElement; AFollowCursor: Boolean): IAtlasEditorPreview;
begin
  Result := TAtlasEditorPreviewAdapter.Create(AElement, AFollowCursor);
end;

end.
