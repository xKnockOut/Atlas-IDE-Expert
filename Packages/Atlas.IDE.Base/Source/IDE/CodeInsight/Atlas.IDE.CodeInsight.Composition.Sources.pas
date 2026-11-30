unit Atlas.IDE.CodeInsight.Composition.Sources;

// Meldet Vervollständigung und Parameter-Hint der Editor-Anbindungen als Quellen des CodeInsight-Managers an
// (Atlas.IDE.Base.Foundation.CodeInsight, #2935), dazu das Einsetzen von Vorlagen (Foundation.Snippets). Die
// Anbindungen rufen es beim Anlegen und nehmen die Anmeldungen vor ihrem Abbau zurück. Dazu die Vervollständigung
// für Eingabefelder außerhalb des Editors (Atlas.IDE.Base.Foundation.ExpressionCompletion, Debugger-Dialoge #538);
// sie lebt mit dem Manager.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.Signature.Editor,
  Atlas.IDE.CodeInsight.Adapters.Expression;

/// <summary>Adapter anlegen und in der Registry anmelden; Ergebnis: die Anmeldungen.</summary>
function ProvideEditorSources(const ACompletion, AExistingCompletion: TFunc<TAtlasEditorCompletion>;
  const ASignature: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>): TArray<IAtlasRegistration>;
/// <summary>Vervollständigung für Eingabefelder anmelden (IAtlasExpressionCompletion); ANewProvider legt die
/// Quelle der Liste an.</summary>
procedure ProvideExpressionCompletion(const ANewProvider: TAtlasExpressionProviderFactory);
/// <summary>Anmeldung zurücknehmen; schließt eine offene Liste.</summary>
procedure RevokeExpressionCompletion;

implementation

uses
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.CodeInsight.Adapters.Sources,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

var
  GExpression: IAtlasRegistration;
  GExpressionCompletion: IAtlasExpressionCompletion;


function ProvideEditorSources(const ACompletion, AExistingCompletion: TFunc<TAtlasEditorCompletion>;
  const ASignature: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>): TArray<IAtlasRegistration>;
var
  mCompletion: IAtlasEditorCompletion;
  mSignature: IAtlasEditorSignature;
  mSnippets: IAtlasSnippetEditing;
begin
  mCompletion := TAtlasCompletionSourceAdapter.Create(ACompletion, AExistingCompletion, AEditView);
  mSignature := TAtlasSignatureSourceAdapter.Create(ASignature, AEditView);
  mSnippets := TAtlasSnippetEditingAdapter.Create(ACompletion, AEditView);
  Result := TArray<IAtlasRegistration>.Create(
    AtlasModuleRegistry.Provide(IAtlasEditorCompletion, mCompletion),
    AtlasModuleRegistry.Provide(IAtlasEditorSignature, mSignature),
    AtlasModuleRegistry.Provide(IAtlasSnippetEditing, mSnippets));
end;

procedure ProvideExpressionCompletion(const ANewProvider: TAtlasExpressionProviderFactory);
begin
  if GExpression <> nil then
  begin
    Exit;
  end;
  GExpressionCompletion := TAtlasExpressionCompletionAdapter.Create(ANewProvider);
  GExpression := AtlasModuleRegistry.Provide(IAtlasExpressionCompletion, GExpressionCompletion);
end;

procedure RevokeExpressionCompletion;
begin
  if GExpression = nil then
  begin
    Exit;
  end;
  GExpression.Revoke;
  GExpression := nil;
  // Schließt die Liste und gibt Popup und Quelle frei.
  GExpressionCompletion.Close;
  GExpressionCompletion := nil;
end;

end.
