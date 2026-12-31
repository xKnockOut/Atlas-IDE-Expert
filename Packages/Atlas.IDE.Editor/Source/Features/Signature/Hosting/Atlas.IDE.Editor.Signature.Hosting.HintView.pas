/// <summary>Der Parameter-Hint als Ansicht des Controllers.</summary>
/// <remarks>
/// Der Parameter-Hint (TAtlasSignatureHint) als Ansicht des Controllers (IAtlasSignatureView aus
/// Atlas.IDE.Editor.Signature.Contract). Reicht nur weiter; der Controller hält den Adapter, die Kompositionswurzel
/// setzt ihn über TAtlasSignatureViews.Factory ein.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.HintView;

interface

uses
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.Hint;

type
  TAtlasSignatureHintView = class(TInterfacedObject, IAtlasSignatureView)
  private
    FHint: TAtlasSignatureHint;
  public
    /// <summary>AHint lebt so lange wie die Nutzer des Adapters (Controller).</summary>
    constructor Create(AHint: TAtlasSignatureHint);
    /// <inheritdoc/>
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    /// <inheritdoc/>
    procedure HideSignature;
  end;

implementation

{ TAtlasSignatureHintView }

constructor TAtlasSignatureHintView.Create(AHint: TAtlasSignatureHint);
begin
  inherited Create;
  FHint := AHint;
end;

procedure TAtlasSignatureHintView.ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
begin
  FHint.ShowSignature(AHelp, ASignature, AParameter);
end;

procedure TAtlasSignatureHintView.HideSignature;
begin
  FHint.HideSignature;
end;

end.
