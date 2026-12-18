/// <summary>Ansicht des Parameter-Hints, die den Stand für den Selbsttest meldet.</summary>
/// <remarks>
/// Ansicht des Parameter-Hints, die den Stand für den Selbsttest meldet (#3638): reicht ShowSignature und
/// HideSignature an die eigentliche Ansicht weiter und meldet danach die Prüfpunkte signature.text (ganze Signatur)
/// und signature.parameter (aktiver Parameter). Ohne VCL; die Kompositionswurzel setzt sie in TAtlasSignatureViews
/// vor die Ansicht des Hints.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.ProbeView;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureProbeView = class(TInterfacedObject, IAtlasSignatureView)
  private
    FInner: IAtlasSignatureView;
    FSignature: TAtlasSelfTestPublish;
    FParameter: TAtlasSelfTestPublish;
    /// <summary>ANew an AValue melden, wenn gesetzt.</summary>
    procedure Publish(const AValue: TAtlasSelfTestPublish; const ANew: TAtlasSelfTestValue);
  public
    /// <summary>AInner zeigt den Hint; ASignature und AParameter melden die Prüfpunkte (nil: nicht melden).</summary>
    constructor Create(const AInner: IAtlasSignatureView; const ASignature, AParameter: TAtlasSelfTestPublish);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    /// <inheritdoc/>
    procedure HideSignature;
  end;

implementation

function Ready(const AText: string): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.Text := AText;
end;

{ TAtlasSignatureProbeView }

constructor TAtlasSignatureProbeView.Create(const AInner: IAtlasSignatureView; const ASignature, AParameter:
  TAtlasSelfTestPublish);
begin
  inherited Create;
  FInner := AInner;
  FSignature := ASignature;
  FParameter := AParameter;
end;

destructor TAtlasSignatureProbeView.Destroy;
begin
  FSignature := nil;
  FParameter := nil;
  FInner := nil;
  inherited Destroy;
end;

procedure TAtlasSignatureProbeView.Publish(const AValue: TAtlasSelfTestPublish; const ANew: TAtlasSelfTestValue);
begin
  if Assigned(AValue) then
  begin
    AValue(ANew);
  end;
end;

procedure TAtlasSignatureProbeView.ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
var
  mLabel: string;
  mParameter: string;
begin
  FInner.ShowSignature(AHelp, ASignature, AParameter);
  mLabel := '';
  mParameter := '';
  if (ASignature >= 0) and (ASignature < Length(AHelp.Signatures)) then
  begin
    mLabel := AHelp.Signatures[ASignature].Label_;
    if (AParameter >= 0) and (AParameter < Length(AHelp.Signatures[ASignature].Parameters)) then
    begin
      mParameter := AHelp.Signatures[ASignature].Parameters[AParameter].Text(mLabel);
    end;
  end;
  Publish(FSignature, Ready(mLabel));
  Publish(FParameter, Ready(mParameter));
end;

procedure TAtlasSignatureProbeView.HideSignature;
begin
  FInner.HideSignature;
  Publish(FSignature, Default(TAtlasSelfTestValue));
  Publish(FParameter, Default(TAtlasSelfTestValue));
end;

end.
