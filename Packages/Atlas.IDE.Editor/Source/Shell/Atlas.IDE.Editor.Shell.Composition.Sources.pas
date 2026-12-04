unit Atlas.IDE.Editor.Shell.Composition.Sources;

// Legt die Editor-Features der Sitzung an (Adapters.EditorFeatures) und meldet Vervollständigung, Parameter-Hint und
// das Ende der Sitzung als Quellen des CodeInsight-Managers an (Atlas.IDE.Base.Foundation.CodeInsight, #2935), dazu
// das Einsetzen von Vorlagen (Foundation.Snippets) und die Vervollständigung für Eingabefelder außerhalb des Editors
// (Atlas.IDE.Base.Foundation.ExpressionCompletion, Debugger-Dialoge #538). Die Anbindungen des Managers rufen es
// über IAtlasEditorFeatureSource beim Anlegen, nehmen die Anmeldungen vor ihrem Abbau zurück und geben die Features
// danach frei; so lebt alles mit dem Manager.

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Shell.Session.Editors;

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
  Atlas.IDE.Editor.Completion.Hosting.Expression,
  Atlas.IDE.Editor.Completion.Composition.Parts,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Editor.Adapters.Sources,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Shell.Composition.FeatureSet,
  Atlas.IDE.Editor.Adapters.StickyHeader,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Base.Foundation.EditorToolbar,
  Atlas.IDE.Editor.Shell.Composition.EditorAdapters,
  Atlas.IDE.Editor.Shell.Composition.Features,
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

/// <summary>Parameter-Hint der Features öffnen (legt ihn beim ersten Mal an).</summary>
function OpenSignatureOf(AFeatures: TAtlasEditorFeatureSet): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := AFeatures.OpenSignature;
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

function ProvideEditorSources(const AScope: IAtlasModuleScope;
  const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
var
  mFeatures: TAtlasEditorFeatureSet;
  mCompletion: IAtlasCompletionFeature;
  mExpression: IAtlasExpressionCompletion;
begin
  mFeatures := TAtlasEditorFeatureSet.Create(AHooks, FeatureFactories(AHooks));
  mExpression := TAtlasExpressionCompletion.Create(ExpressionProvider, TAtlasCompletionParts.ControllerFactory());
  mCompletion := mFeatures.Completion;
  Result.Registrations := TArray<IAtlasRegistration>.Create(
    AScope.Provide(IAtlasEditorCompletion, mCompletion as IAtlasEditorCompletion),
    AScope.Provide(IAtlasEditorSignature,
      TAtlasSignatureSourceAdapter.Create(OpenSignatureOf(mFeatures)) as IAtlasEditorSignature),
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
