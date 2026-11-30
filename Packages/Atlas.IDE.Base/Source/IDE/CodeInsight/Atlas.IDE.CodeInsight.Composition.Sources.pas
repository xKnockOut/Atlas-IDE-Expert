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
/// <summary>Editorleisten anmelden: den mitlaufenden Kopf beim Manager (IAtlasStickyHeader; Strg+Klick im Kopf
/// springt über IAtlasDefinitionJump) und „Leiste anpassen“ für die Optionsseite (IAtlasToolbarCustomizer). Nach
/// dem Installieren der Leisten.</summary>
procedure ConnectEditorBars;
/// <summary>Anmeldungen der Editorleisten zurücknehmen; vor dem Deinstallieren der Leisten.</summary>
procedure DisconnectEditorBars;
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
  Atlas.Core.Lsp.Session,
  Atlas.Core.Signature.Contract,
  Atlas.IDE.Commands.Editor,
  Atlas.IDE.Outline.StickyScroll,
  Atlas.IDE.CodeInsight.Adapters.EditorFeatures,
  Atlas.IDE.CodeInsight.Adapters.StickyHeader,
  Atlas.IDE.CodeInsight.Adapters.ToolbarCustomizer,
  Atlas.IDE.Base.Foundation.EditorToolbar,
  Atlas.IDE.CodeInsight.Composition.EditorAdapters,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

var
  GStickyHeader: IAtlasRegistration;
  GToolbarCustomizer: IAtlasRegistration;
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

/// <summary>Quellen aus dem Kern (EditorAdapters) und die Code-Aktionen der Editor-Befehle.</summary>
function FeatureFactories: TAtlasEditorFeatureFactories;
begin
  Result.NewCompletionSources :=
    function(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc): TAtlasCompletionSources
    begin
      Result := EditorCompletionSources(ASession, ALog);
    end;
  Result.NewSignatureSource :=
    function(ASession: TAtlasSessionFunc): IAtlasSignatureSource
    begin
      Result := EditorSignatureSource(ASession);
    end;
  // Klick auf die Marke „braucht kein Self“ (#686): dieselbe Auswahl wie Strg+.
  Result.OpenCodeActions :=
    procedure
    begin
      TAtlasIdeEditorCommands.CodeActions;
    end;
  // Enter auf einem nicht sichtbaren Mitglied der Vervollständigung (#2108): Sichtbarkeit anheben, Eigenschaft
  // anlegen.
  Result.OfferActions :=
    procedure(const AActions: TArray<TLspCodeAction>)
    begin
      TAtlasIdeEditorCommands.OfferActions(AActions);
    end;
end;

function ProvideEditorSources(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
var
  mFeatures: TAtlasEditorFeatureSet;
  mCompletion: TFunc<TAtlasEditorCompletion>;
  mExisting: TFunc<TAtlasEditorCompletion>;
  mSignature: TFunc<TAtlasEditorSignature>;
begin
  mFeatures := TAtlasEditorFeatureSet.Create(AHooks, FeatureFactories);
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

procedure ConnectEditorBars;
begin
  if GStickyHeader <> nil then
  begin
    Exit;
  end;
  TAtlasIdeStickyScroll.SetDefinitionJump(
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    var
      mJump: IAtlasDefinitionJump;
    begin
      // Den Sprung macht der Manager, solange er angemeldet ist.
      if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasDefinitionJump, mJump) then
      begin
        mJump.JumpToDefinition(AFileName, ALine, ACharacter);
      end;
    end);
  GStickyHeader := AtlasModuleRegistry.Provide(IAtlasStickyHeader,
    TAtlasStickyHeaderAdapter.Create as IAtlasStickyHeader);
  GToolbarCustomizer := AtlasModuleRegistry.Provide(IAtlasToolbarCustomizer,
    TAtlasToolbarCustomizerAdapter.Create as IAtlasToolbarCustomizer);
end;

procedure DisconnectEditorBars;
begin
  if GStickyHeader = nil then
  begin
    Exit;
  end;
  GToolbarCustomizer.Revoke;
  GToolbarCustomizer := nil;
  GStickyHeader.Revoke;
  GStickyHeader := nil;
  TAtlasIdeStickyScroll.SetDefinitionJump(nil);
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
