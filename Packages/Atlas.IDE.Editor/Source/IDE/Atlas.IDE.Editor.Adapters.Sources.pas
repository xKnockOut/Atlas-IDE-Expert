unit Atlas.IDE.Editor.Adapters.Sources;

// Vervollständigung und Parameter-Hint der Editor-Features (TAtlasEditorFeatureSet) als Quellen für den
// CodeInsight-Manager (Atlas.IDE.Base.Foundation.CodeInsight), dazu das Einsetzen von Vorlagen
// (Atlas.IDE.Base.Foundation.Snippets). Composition.Sources meldet sie an, die Anbindungen
// nehmen das vor ihrem Abbau zurück; angelegt wird die Vervollständigung erst beim ersten Öffnen. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Signature.Editor;

type
  /// <summary>Vervollständigung: AGet legt sie beim ersten Öffnen an, AExisting liefert sie nur, wenn es sie schon
  /// gibt (sonst nil).</summary>
  TAtlasCompletionSourceAdapter = class(TInterfacedObject, IAtlasEditorCompletion)
  private
    FGet: TFunc<TAtlasEditorCompletion>;
    FExisting: TFunc<TAtlasEditorCompletion>;
    FEditView: TFunc<IOTAEditView>;
  public
    constructor Create(const AGet, AExisting: TFunc<TAtlasEditorCompletion>; const AEditView: TFunc<IOTAEditView>);
    function Open(AAutomatic: Boolean): Boolean;
    function Visible: Boolean;
    function PlaceholdersActive: Boolean;
    function GuardPending: Boolean;
  end;

  /// <summary>Einsetzen von Vorlagen über die Vervollständigung (AGet legt sie beim ersten Gebrauch an).</summary>
  TAtlasSnippetEditingAdapter = class(TInterfacedObject, IAtlasSnippetEditing)
  private
    FGet: TFunc<TAtlasEditorCompletion>;
    FEditView: TFunc<IOTAEditView>;
    /// <summary>Oberer Editor, wenn er AFileName zeigt; sonst nil.</summary>
    function ViewOf(const AFileName: string): IOTAEditView;
  public
    constructor Create(const AGet: TFunc<TAtlasEditorCompletion>; const AEditView: TFunc<IOTAEditView>);
    procedure Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
  end;

  TAtlasSignatureSourceAdapter = class(TInterfacedObject, IAtlasEditorSignature)
  private
    FGet: TFunc<TAtlasEditorSignature>;
    FEditView: TFunc<IOTAEditView>;
  public
    constructor Create(const AGet: TFunc<TAtlasEditorSignature>; const AEditView: TFunc<IOTAEditView>);
    function Open: Boolean;
  end;

implementation

{ TAtlasCompletionSourceAdapter }

constructor TAtlasCompletionSourceAdapter.Create(const AGet, AExisting: TFunc<TAtlasEditorCompletion>;
  const AEditView: TFunc<IOTAEditView>);
begin
  inherited Create;
  FGet := AGet;
  FExisting := AExisting;
  FEditView := AEditView;
end;

function TAtlasCompletionSourceAdapter.Open(AAutomatic: Boolean): Boolean;
begin
  Result := FGet().Invoke(FEditView(), AAutomatic);
end;

function TAtlasCompletionSourceAdapter.Visible: Boolean;
var
  mCompletion: TAtlasEditorCompletion;
begin
  mCompletion := FExisting();
  Result := (mCompletion <> nil) and mCompletion.Visible;
end;

function TAtlasCompletionSourceAdapter.PlaceholdersActive: Boolean;
var
  mCompletion: TAtlasEditorCompletion;
begin
  mCompletion := FExisting();
  Result := (mCompletion <> nil) and mCompletion.PlaceholdersActive;
end;

function TAtlasCompletionSourceAdapter.GuardPending: Boolean;
begin
  Result := FGet().GuardPending(FEditView());
end;

{ TAtlasSnippetEditingAdapter }

constructor TAtlasSnippetEditingAdapter.Create(const AGet: TFunc<TAtlasEditorCompletion>;
  const AEditView: TFunc<IOTAEditView>);
begin
  inherited Create;
  FGet := AGet;
  FEditView := AEditView;
end;

function TAtlasSnippetEditingAdapter.ViewOf(const AFileName: string): IOTAEditView;
begin
  Result := FEditView();
  if (Result <> nil) and ((Result.Buffer = nil) or not SameText(Result.Buffer.FileName, AFileName)) then
  begin
    Result := nil;
  end;
end;

procedure TAtlasSnippetEditingAdapter.Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
var
  mView: IOTAEditView;
begin
  mView := ViewOf(AFileName);
  if mView <> nil then
  begin
    FGet().InsertSnippet(mView, ASnippet);
  end;
end;

procedure TAtlasSnippetEditingAdapter.StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mView: IOTAEditView;
begin
  mView := ViewOf(AFileName);
  if mView <> nil then
  begin
    FGet().StartPlaceholders(mView, ABefore, AOffset, AExpansion);
  end;
end;

{ TAtlasSignatureSourceAdapter }

constructor TAtlasSignatureSourceAdapter.Create(const AGet: TFunc<TAtlasEditorSignature>;
  const AEditView: TFunc<IOTAEditView>);
begin
  inherited Create;
  FGet := AGet;
  FEditView := AEditView;
end;

function TAtlasSignatureSourceAdapter.Open: Boolean;
begin
  Result := FGet().Invoke(FEditView());
end;

end.
