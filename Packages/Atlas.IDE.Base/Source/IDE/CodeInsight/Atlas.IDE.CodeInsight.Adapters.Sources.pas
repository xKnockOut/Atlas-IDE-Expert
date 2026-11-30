unit Atlas.IDE.CodeInsight.Adapters.Sources;

// Vervollständigung und Parameter-Hint der Anbindungen (TAtlasCodeInsightEditors) als Quellen für den
// CodeInsight-Manager (Atlas.IDE.Base.Foundation.CodeInsight). Composition.Sources meldet sie an, die Anbindungen
// nehmen das vor ihrem Abbau zurück; angelegt wird die Vervollständigung erst beim ersten Öffnen. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Completion.Editor,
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
