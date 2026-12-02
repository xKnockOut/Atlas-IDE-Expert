unit Atlas.IDE.Editor.Composition.Sources;

// Legt die Editor-Features der Sitzung an (Adapters.EditorFeatures) und meldet Vervollständigung, Parameter-Hint und
// das Ende der Sitzung als Quellen des CodeInsight-Managers an (Atlas.IDE.Base.Foundation.CodeInsight, #2935), dazu
// das Einsetzen von Vorlagen (Foundation.Snippets) und die Vervollständigung für Eingabefelder außerhalb des Editors
// (Atlas.IDE.Base.Foundation.ExpressionCompletion, Debugger-Dialoge #538). Die Anbindungen des Managers rufen es
// über IAtlasEditorFeatureSource beim Anlegen, nehmen die Anmeldungen vor ihrem Abbau zurück und geben die Features
// danach frei; so lebt alles mit dem Manager.

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.CodeInsight.Manager.Editors;

/// <summary>Editor-Features anlegen und über AScope anmelden; Ergebnis: die Anmeldungen und das Freigeben.
/// </summary>
function ProvideEditorSources(const AScope: IAtlasModuleScope;
  const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
/// <summary>Editorleisten anmelden: den mitlaufenden Kopf beim Manager (IAtlasStickyHeader; Strg+Klick im Kopf
/// springt über IAtlasDefinitionJump) und „Leiste anpassen“ für die Optionsseite (IAtlasToolbarCustomizer). Nach
/// dem Installieren der Leisten; Anmeldung über AScope.</summary>
procedure ConnectEditorBars(const AScope: IAtlasModuleScope);
/// <summary>Anmeldungen der Editorleisten zurücknehmen; vor dem Deinstallieren der Leisten.</summary>
procedure DisconnectEditorBars;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Editor.Completion.Hosting.Feature,
  Atlas.IDE.Editor.Completion.Hosting.Expression,
  Atlas.IDE.Editor.Completion.Composition.Parts,
  Atlas.IDE.Signature.Editor,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Editor.Adapters.Sources,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Core.Signature.Contract,
  Atlas.IDE.Editor.Commands.Editor,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Adapters.StickyHeader,
  Atlas.IDE.Editor.Adapters.EditorFeatures,
  Atlas.IDE.Editor.TestUnitLens.Composition,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Base.Foundation.EditorToolbar,
  Atlas.IDE.Editor.Composition.EditorAdapters,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

var
  GStickyHeader: IAtlasRegistration;
  GToolbarCustomizer: IAtlasRegistration;


/// <summary>Freigeben nach dem Zurücknehmen der Anmeldungen: offene Liste eines Eingabefelds schließen (gibt Popup
/// und Quelle frei), dann die Features.</summary>
function ReleaseOf(AFeatures: TAtlasEditorFeatureSet; const AExpression: IAtlasExpressionCompletion): TProc;
begin
  Result :=
    procedure
    begin
      AExpression.Close;
      AFeatures.Free;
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

/// <summary>Vervollständigung der Sitzung mit den Quellen aus dem Kern (EditorAdapters); Enter auf einem nicht
/// sichtbaren Mitglied (#2108) bietet Sichtbarkeit anheben und Eigenschaft anlegen an, dieselbe Auswahl wie Strg+.
/// </summary>
function CompletionParts(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasCompletionFeatureParts;
begin
  // Aufgerufen im Zeitlimit-Arbeiter (#493): nur eine laufende Sitzung, nie ein Start.
  Result.RunningSession := AHooks.RunningSession;
  Result.Diagnose := AHooks.Diagnose;
  Result.EditView := AHooks.EditView;
  Result.Sources :=
    function(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc): TAtlasCompletionSources
    begin
      Result := EditorCompletionSources(ASession, ALog);
    end;
  Result.OfferActions :=
    procedure(const AActions: TArray<TLspCodeAction>)
    begin
      TAtlasIdeEditorCommands.OfferActions(AActions);
    end;
end;

/// <summary>Vervollständigung, Quelle des Parameter-Hints und die Code-Aktionen der Editor-Befehle.</summary>
function FeatureFactories(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureFactories;
begin
  Result.NewCompletion := TAtlasCompletionParts.FeatureFactory(CompletionParts(AHooks));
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
  // Code Lens zur Testunit (#189).
  Result.NewTestUnitLens :=
    function(const ASession: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc): TObject
    begin
      Result := TAtlasTestUnitLensComposition.NewLens(ASession, ARun);
    end;
end;

function ProvideEditorSources(const AScope: IAtlasModuleScope;
  const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
var
  mFeatures: TAtlasEditorFeatureSet;
  mCompletion: IAtlasCompletionFeature;
  mSignature: TFunc<TAtlasEditorSignature>;
  mExpression: IAtlasExpressionCompletion;
begin
  mFeatures := TAtlasEditorFeatureSet.Create(AHooks, FeatureFactories(AHooks));
  mExpression := TAtlasExpressionCompletion.Create(ExpressionProvider, TAtlasCompletionParts.ControllerFactory());
  mCompletion := mFeatures.Completion;
  mSignature := SignatureOf(mFeatures);
  Result.Registrations := TArray<IAtlasRegistration>.Create(
    AScope.Provide(IAtlasEditorCompletion, mCompletion as IAtlasEditorCompletion),
    AScope.Provide(IAtlasEditorSignature,
      TAtlasSignatureSourceAdapter.Create(mSignature, AHooks.EditView) as IAtlasEditorSignature),
    AScope.Provide(IAtlasSnippetEditing, mCompletion as IAtlasSnippetEditing),
    AScope.Provide(IAtlasCodeInsightSessionClient, SessionClientOf(mFeatures)),
    AScope.Provide(IAtlasExpressionCompletion, mExpression));
  Result.Release := ReleaseOf(mFeatures, mExpression);
end;

procedure ConnectEditorBars(const AScope: IAtlasModuleScope);
begin
  if GStickyHeader <> nil then
  begin
    Exit;
  end;
  TAtlasStructureComposition.SetDefinitionJump(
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
  GStickyHeader := AScope.Provide(IAtlasStickyHeader,
    TAtlasStickyHeaderAdapter.Create(TAtlasStructureComposition.HeaderSource) as IAtlasStickyHeader);
  GToolbarCustomizer := AScope.Provide(IAtlasToolbarCustomizer,
    TAtlasToolbarComposition.NewCustomizer);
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
  TAtlasStructureComposition.SetDefinitionJump(nil);
end;

end.
