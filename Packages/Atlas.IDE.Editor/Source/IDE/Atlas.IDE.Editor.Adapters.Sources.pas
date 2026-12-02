unit Atlas.IDE.Editor.Adapters.Sources;

// Parameter-Hint der Editor-Features (TAtlasEditorFeatureSet) als Quelle für den CodeInsight-Manager
// (Atlas.IDE.Base.Foundation.CodeInsight). Composition.Sources meldet ihn an, die Anbindungen nehmen das vor ihrem
// Abbau zurück. Die Vervollständigung stellt ihre Schnittstellen selbst bereit
// (Atlas.IDE.Editor.Completion.Hosting.Feature). Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  /// <summary>Parameter-Hint: AOpen öffnet ihn am Editor (legt ihn beim ersten Mal an).</summary>
  TAtlasSignatureSourceAdapter = class(TInterfacedObject, IAtlasEditorSignature)
  private
    FOpen: TFunc<Boolean>;
  public
    constructor Create(const AOpen: TFunc<Boolean>);
    function Open: Boolean;
  end;

implementation

{ TAtlasSignatureSourceAdapter }

constructor TAtlasSignatureSourceAdapter.Create(const AOpen: TFunc<Boolean>);
begin
  inherited Create;
  FOpen := AOpen;
end;

function TAtlasSignatureSourceAdapter.Open: Boolean;
begin
  Result := FOpen();
end;

end.
