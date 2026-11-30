unit Atlas.IDE.CodeInsight.Composition.Sources;

// Legt die Editor-Features der Sitzung an (Adapters.EditorFeatures) und meldet Vervollständigung, Parameter-Hint und
// das Ende der Sitzung als Quellen des CodeInsight-Managers an (Atlas.IDE.Base.Foundation.CodeInsight, #2935), dazu
// das Einsetzen von Vorlagen (Foundation.Snippets). Die Anbindungen rufen es beim Anlegen, nehmen die Anmeldungen
// vor ihrem Abbau zurück und geben die Features danach frei. Dazu die Vervollständigung
// für Eingabefelder außerhalb des Editors (Atlas.IDE.Base.Foundation.ExpressionCompletion, Debugger-Dialoge #538);
// sie lebt mit dem Manager.

interface

uses
  Atlas.IDE.CodeInsight.Manager.Editors,
  Atlas.IDE.CodeInsight.Adapters.Expression;

/// <summary>Editor-Features anlegen und in der Registry anmelden; Ergebnis: die Anmeldungen und das Freigeben.
/// </summary>
function ProvideEditorSources(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
/// <summary>Vervollständigung für Eingabefelder anmelden (IAtlasExpressionCompletion); ANewProvider legt die
/// Quelle der Liste an.</summary>
procedure ProvideExpressionCompletion(const ANewProvider: TAtlasExpressionProviderFactory);
/// <summary>Anmeldung zurücknehmen; schließt eine offene Liste.</summary>
procedure RevokeExpressionCompletion;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.Signature.Editor,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.CodeInsight.Adapters.Sources,
  Atlas.IDE.CodeInsight.Adapters.EditorFeatures,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

var
  GExpression: IAtlasRegistration;
  GExpressionCompletion: IAtlasExpressionCompletion;


/// <summary>Freigeben der Features nach dem Zurücknehmen der Anmeldungen.</summary>
function ReleaseOf(AFeatures: TAtlasEditorFeatureSet): TProc;
begin
  Result :=
    procedure
    begin
      AFeatures.Free;
    end;
end;

/// <summary>Vervollständigung der Features; AExisting: nur, wenn es sie schon gibt.</summary>
function CompletionOf(AFeatures: TAtlasEditorFeatureSet; AExisting: Boolean): TFunc<TAtlasEditorCompletion>;
begin
  Result :=
    function: TAtlasEditorCompletion
    begin
      if AExisting then
      begin
        Result := AFeatures.ExistingCompletion;
      end
      else
      begin
        Result := AFeatures.Completion;
      end;
    end;
end;

function SignatureOf(AFeatures: TAtlasEditorFeatureSet): TFunc<TAtlasEditorSignature>;
begin
  Result :=
    function: TAtlasEditorSignature
    begin
      Result := AFeatures.Signature;
    end;
end;

function SessionClientOf(AFeatures: TAtlasEditorFeatureSet): IAtlasCodeInsightSessionClient;
begin
  Result := TAtlasSessionClientAdapter.Create(
    procedure
    begin
      AFeatures.SessionClosing;
    end,
    procedure
    begin
      AFeatures.SessionClosed;
    end);
end;

function ProvideEditorSources(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
var
  mFeatures: TAtlasEditorFeatureSet;
  mCompletion: TFunc<TAtlasEditorCompletion>;
  mExisting: TFunc<TAtlasEditorCompletion>;
  mSignature: TFunc<TAtlasEditorSignature>;
begin
  mFeatures := TAtlasEditorFeatureSet.Create(AHooks);
  mCompletion := CompletionOf(mFeatures, False);
  mExisting := CompletionOf(mFeatures, True);
  mSignature := SignatureOf(mFeatures);
  Result.Registrations := TArray<IAtlasRegistration>.Create(
    AtlasModuleRegistry.Provide(IAtlasEditorCompletion,
      TAtlasCompletionSourceAdapter.Create(mCompletion, mExisting, AHooks.EditView) as IAtlasEditorCompletion),
    AtlasModuleRegistry.Provide(IAtlasEditorSignature,
      TAtlasSignatureSourceAdapter.Create(mSignature, AHooks.EditView) as IAtlasEditorSignature),
    AtlasModuleRegistry.Provide(IAtlasSnippetEditing,
      TAtlasSnippetEditingAdapter.Create(mCompletion, AHooks.EditView) as IAtlasSnippetEditing),
    AtlasModuleRegistry.Provide(IAtlasCodeInsightSessionClient, SessionClientOf(mFeatures)));
  Result.Release := ReleaseOf(mFeatures);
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
