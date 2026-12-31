/// <summary>Zusammenbau der Vervollständigung: Quellen, Ablauf der Liste, Platzhalter-Modus und Vervollständigung der
/// Sitzung.</summary>
/// <remarks>
/// Setzt die Vervollständigung zusammen (#410): die Logik hinter den Verträgen des Features (Sammlung der Quellen,
/// Ablauf der Liste, Platzhalter-Modus) für das Hosting, dazu die Vervollständigung einer Editor-Sitzung für die
/// Editor-Features. Aufgerufen aus der Komposition des Moduls.</remarks>
unit Atlas.IDE.Editor.Completion.Composition.Parts;

interface

uses
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Editor.Completion.Hosting.Feature;

type
  TAtlasCompletionParts = class
  public
    /// <summary>Sammlung der Quellen, Ablauf der Liste und Platzhalter-Modus in ASources einsetzen.</summary>
    class procedure AddTo(var ASources: TAtlasCompletionSources); static;
    /// <summary>Ablauf einer Liste über eine Quelle, gezeigt in einer Ansicht (auch für Eingabefelder).</summary>
    class function ControllerFactory: TAtlasCompletionControllerFactory; static;
    /// <summary>Vervollständigung einer Editor-Sitzung mit AParts.</summary>
    class function FeatureFactory(const AParts: TAtlasCompletionFeatureParts): TAtlasCompletionFeatureFactory;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Completion.Providers.Composite,
  Atlas.IDE.Editor.Completion.Providers.Placeholders,
  Atlas.IDE.Editor.Completion.Providers.Controller;

class procedure TAtlasCompletionParts.AddTo(var ASources: TAtlasCompletionSources);
begin
  ASources.NewProviders :=
    function: IAtlasCompletionProviders
    begin
      Result := TAtlasCompletionProviders.Create;
    end;
  ASources.NewController := ControllerFactory();
  ASources.NewPlaceholderSession :=
    function(const ADocument: string; AOffset: Integer; const AExpansion: TAtlasSnippetExpansion):
      IAtlasPlaceholderSession
    begin
      Result := TAtlasPlaceholderSession.Create(ADocument, AOffset, AExpansion);
    end;
end;

class function TAtlasCompletionParts.ControllerFactory: TAtlasCompletionControllerFactory;
begin
  Result :=
    function(const AProvider: IAtlasCompletionProvider; const AView: IAtlasCompletionView):
      IAtlasCompletionController
    begin
      Result := TAtlasCompletionControllerProvider.Create(AProvider, AView);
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

end.
