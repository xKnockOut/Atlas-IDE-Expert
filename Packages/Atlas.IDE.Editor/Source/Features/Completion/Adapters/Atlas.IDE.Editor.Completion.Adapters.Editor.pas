/// <summary>Vervollständigung einer Editor-Sitzung für den CodeInsight-Manager und zum Einsetzen von
/// Vorlagen.</summary>
/// <remarks>
/// Stellt IAtlasEditorCompletion (#2935) und IAtlasSnippetEditing über IAtlasCompletionFeature bereit; die Liste
/// selbst führt das Hosting. Beide halten das Feature, bis der Scope sie löst. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Completion.Adapters.Editor;

interface

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Editor.Completion.Contract;

type
  /// <summary>Vervollständigung für den CodeInsight-Manager.</summary>
  TAtlasEditorCompletionAdapter = class(TInterfacedObject, IAtlasEditorCompletion)
  private
    FFeature: IAtlasCompletionFeature;
  public
    /// <summary>AFeature führt die Liste der Sitzung.</summary>
    constructor Create(const AFeature: IAtlasCompletionFeature);
    /// <inheritdoc/>
    function Open(AAutomatic: Boolean): Boolean;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    function PlaceholdersActive: Boolean;
    /// <inheritdoc/>
    function GuardPending: Boolean;
  end;

  /// <summary>Einsetzen von Vorlagen in den oberen Editor.</summary>
  TAtlasSnippetEditingAdapter = class(TInterfacedObject, IAtlasSnippetEditing)
  private
    FFeature: IAtlasCompletionFeature;
  public
    /// <summary>AFeature setzt im Editor der Sitzung ein.</summary>
    constructor Create(const AFeature: IAtlasCompletionFeature);
    /// <inheritdoc/>
    procedure Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
    /// <inheritdoc/>
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
  end;

implementation

{ TAtlasEditorCompletionAdapter }

constructor TAtlasEditorCompletionAdapter.Create(const AFeature: IAtlasCompletionFeature);
begin
  inherited Create;
  FFeature := AFeature;
end;

function TAtlasEditorCompletionAdapter.Open(AAutomatic: Boolean): Boolean;
begin
  Result := FFeature.Open(AAutomatic);
end;

function TAtlasEditorCompletionAdapter.Visible: Boolean;
begin
  Result := FFeature.Visible;
end;

function TAtlasEditorCompletionAdapter.PlaceholdersActive: Boolean;
begin
  Result := FFeature.PlaceholdersActive;
end;

function TAtlasEditorCompletionAdapter.GuardPending: Boolean;
begin
  Result := FFeature.GuardPending;
end;

{ TAtlasSnippetEditingAdapter }

constructor TAtlasSnippetEditingAdapter.Create(const AFeature: IAtlasCompletionFeature);
begin
  inherited Create;
  FFeature := AFeature;
end;

procedure TAtlasSnippetEditingAdapter.Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
begin
  FFeature.InsertSnippet(AFileName, ASnippet);
end;

procedure TAtlasSnippetEditingAdapter.StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
begin
  FFeature.StartPlaceholders(AFileName, ABefore, AOffset, AExpansion);
end;

end.
