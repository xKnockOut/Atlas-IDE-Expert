unit Atlas.IDE.CodeInsight.Composition.Sources;

// Meldet Vervollständigung und Parameter-Hint der Editor-Anbindungen als Quellen des CodeInsight-Managers an
// (Atlas.IDE.Base.Foundation.CodeInsight, #2935). Die Anbindungen rufen es beim Anlegen und nehmen die Anmeldungen
// vor ihrem Abbau zurück.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.Signature.Editor;

/// <summary>Adapter anlegen und in der Registry anmelden; Ergebnis: die Anmeldungen.</summary>
function ProvideEditorSources(const ACompletion, AExistingCompletion: TFunc<TAtlasEditorCompletion>;
  const ASignature: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>): TArray<IAtlasRegistration>;

implementation

uses
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.CodeInsight.Adapters.Sources;

function ProvideEditorSources(const ACompletion, AExistingCompletion: TFunc<TAtlasEditorCompletion>;
  const ASignature: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>): TArray<IAtlasRegistration>;
var
  mCompletion: IAtlasEditorCompletion;
  mSignature: IAtlasEditorSignature;
begin
  mCompletion := TAtlasCompletionSourceAdapter.Create(ACompletion, AExistingCompletion, AEditView);
  mSignature := TAtlasSignatureSourceAdapter.Create(ASignature, AEditView);
  Result := nil;
  SetLength(Result, 2);
  Result[0] := AtlasModuleRegistry.Provide(IAtlasEditorCompletion, mCompletion);
  Result[1] := AtlasModuleRegistry.Provide(IAtlasEditorSignature, mSignature);
end;

end.
