/// <summary>Zusammenbau der Vervollständigung: Quellen, Ablauf der Liste, Platzhalter-Modus und Vervollständigung der
/// Sitzung.</summary>
/// <remarks>
/// Setzt die Vervollständigung zusammen (#410): die Logik hinter den Verträgen des Features (Sammlung der Quellen,
/// Ablauf der Liste, Platzhalter-Modus) für das Hosting, dazu die Vervollständigung einer Editor-Sitzung für die
/// Editor-Features und die Adapters, die sie dem CodeInsight-Manager, den Vorlagen und den Eingabefeldern außerhalb
/// des Editors anbieten. Aufgerufen aus der Komposition des Moduls.</remarks>
unit Atlas.IDE.Editor.Completion.Composition.Parts;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Foundation.ExpressionCompletion,
  Atlas.Plugin.Completion.History,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Editor.Completion.Hosting.Feature;

type
  TAtlasCompletionParts = class
  public
    /// <summary>Sammlung der Quellen, Ablauf der Liste und Platzhalter-Modus in ASources einsetzen; Verlauf und
    /// Favoriten stehen dort schon.</summary>
    class procedure AddTo(var ASources: TAtlasCompletionSources); static;
    /// <summary>Ablauf einer Liste über eine Quelle, gezeigt in einer Ansicht; AHistory und AFavorites für Gewichtung
    /// und Favoriten, nil für Eingabefelder.</summary>
    class function ControllerFactory(const AHistory: IAtlasIdeHistory;
      const AFavorites: IAtlasIdeFavorites): TAtlasCompletionControllerFactory; static;
    /// <summary>Vervollständigung einer Editor-Sitzung mit AParts.</summary>
    class function FeatureFactory(const AParts: TAtlasCompletionFeatureParts): TAtlasCompletionFeatureFactory;
      static;
    /// <summary>AFeature für den CodeInsight-Manager.</summary>
    class function EditorCompletion(const AFeature: IAtlasCompletionFeature): IAtlasEditorCompletion; static;
    /// <summary>AFeature zum Einsetzen von Vorlagen.</summary>
    class function SnippetEditing(const AFeature: IAtlasCompletionFeature): IAtlasSnippetEditing; static;
    /// <summary>Vervollständigung für Eingabefelder außerhalb des Editors über die Quelle aus ANewProvider; AIssueUrl
    /// nennt die Adressen der Issue-Links in der Doku (#1123), APublish meldet die gezeigten Einträge an den Selbsttest
    /// (beide nil: ohne).</summary>
    class function ExpressionCompletion(const ANewProvider: TAtlasExpressionProviderFactory;
      const AIssueUrl: TAtlasDocIssueUrl; const APublish: TAtlasSelfTestPublish): IAtlasExpressionCompletion; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Completion.Providers.Composite,
  Atlas.IDE.Editor.Completion.Providers.Placeholders,
  Atlas.IDE.Editor.Completion.Providers.Controller,
  Atlas.IDE.Editor.Completion.Adapters.Editor,
  Atlas.IDE.Editor.Completion.Adapters.Expression,
  Atlas.IDE.Editor.Completion.Hosting.ExpressionPopup;

class procedure TAtlasCompletionParts.AddTo(var ASources: TAtlasCompletionSources);
begin
  ASources.NewProviders :=
    function: IAtlasCompletionProviders
    begin
      Result := TAtlasCompletionProviders.Create;
    end;
  ASources.NewController := ControllerFactory(ASources.History, ASources.Favorites);
  ASources.NewPlaceholderSession :=
    function(const ADocument: string; AOffset: Integer; const AExpansion: TAtlasSnippetExpansion):
      IAtlasPlaceholderSession
    begin
      Result := TAtlasPlaceholderSession.Create(ADocument, AOffset, AExpansion);
    end;
end;

class function TAtlasCompletionParts.ControllerFactory(const AHistory: IAtlasIdeHistory;
  const AFavorites: IAtlasIdeFavorites): TAtlasCompletionControllerFactory;
begin
  Result :=
    function(const AProvider: IAtlasCompletionProvider; const AView: IAtlasCompletionView):
      IAtlasCompletionController
    begin
      Result := TAtlasCompletionControllerProvider.Create(AProvider, AView, AHistory, AFavorites);
    end;
end;

class function TAtlasCompletionParts.FeatureFactory(
  const AParts: TAtlasCompletionFeatureParts): TAtlasCompletionFeatureFactory;
var
  mParts: TAtlasCompletionFeatureParts;
begin
  mParts := AParts;
  Result :=
    function(const AOpenSignature: TProc): IAtlasCompletionFeature
    begin
      Result := TAtlasCompletionFeature.Create(mParts, AOpenSignature);
    end;
end;

class function TAtlasCompletionParts.EditorCompletion(
  const AFeature: IAtlasCompletionFeature): IAtlasEditorCompletion;
begin
  Result := TAtlasEditorCompletionAdapter.Create(AFeature);
end;

class function TAtlasCompletionParts.SnippetEditing(const AFeature: IAtlasCompletionFeature): IAtlasSnippetEditing;
begin
  Result := TAtlasSnippetEditingAdapter.Create(AFeature);
end;

class function TAtlasCompletionParts.ExpressionCompletion(
  const ANewProvider: TAtlasExpressionProviderFactory;
  const AIssueUrl: TAtlasDocIssueUrl; const APublish: TAtlasSelfTestPublish): IAtlasExpressionCompletion;
var
  mNewPopup: TAtlasExpressionPopupFactory;
begin
  mNewPopup :=
    function: IAtlasExpressionPopup
    begin
      Result := TAtlasExpressionPopup.Create(AIssueUrl, APublish);
    end;
  Result := TAtlasExpressionCompletionAdapter.Create(ANewProvider, mNewPopup, ControllerFactory(nil, nil));
end;

end.
