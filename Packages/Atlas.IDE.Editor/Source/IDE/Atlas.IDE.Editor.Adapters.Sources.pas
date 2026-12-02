unit Atlas.IDE.Editor.Adapters.Sources;

// Parameter-Hint der Editor-Features (TAtlasEditorFeatureSet) als Quelle für den CodeInsight-Manager
// (Atlas.IDE.Base.Foundation.CodeInsight). Composition.Sources meldet ihn an, die Anbindungen nehmen das vor ihrem
// Abbau zurück. Die Vervollständigung stellt ihre Schnittstellen selbst bereit
// (Atlas.IDE.Editor.Completion.Hosting.Feature). Nur im Hauptthread.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Signature.Editor;

type
  TAtlasSignatureSourceAdapter = class(TInterfacedObject, IAtlasEditorSignature)
  private
    FGet: TFunc<TAtlasEditorSignature>;
    FEditView: TFunc<IOTAEditView>;
  public
    constructor Create(const AGet: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>);
    function Open: Boolean;
  end;

implementation

{ TAtlasSignatureSourceAdapter }

constructor TAtlasSignatureSourceAdapter.Create(const AGet: TFunc<TAtlasEditorSignature>;
  const AEditView: TFunc<IOTAEditView>);
begin
  inherited Create;
  FGet := AGet;
  FEditView := AEditView;
end;

function TAtlasSignatureSourceAdapter.Open: Boolean;
begin
  Result := FGet().Invoke(FEditView());
end;

end.
