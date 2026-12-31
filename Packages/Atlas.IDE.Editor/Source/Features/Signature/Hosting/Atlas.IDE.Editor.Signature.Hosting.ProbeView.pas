/// <summary>Ansicht des Parameter-Hints, die den Stand für den Selbsttest meldet (#3638).</summary>
/// <remarks>Reicht ShowSignature und HideSignature an die eigentliche Ansicht weiter und meldet danach die Prüfpunkte
/// signature.text (ganze Signatur) und signature.parameter (aktiver Parameter). Ohne VCL; der Editorteil setzt
/// sie vor die Ansicht des Hints.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.ProbeView;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Signature.Contract;

type
  /// <summary>Meldewege der Prüfpunkte an den Selbsttest; setzt die Kompositionswurzel, nil: nicht melden.</summary>
  TAtlasSignatureProbes = record
    /// <summary>Ganze Signatur (signature.text).</summary>
    Text: TAtlasSelfTestPublish;
    /// <summary>Aktiver Parameter (signature.parameter).</summary>
    Parameter: TAtlasSelfTestPublish;
  end;

  /// <summary>Ansicht vor AInner, die Signatur und aktiven Parameter meldet.</summary>
  TAtlasSignatureProbeView = class(TInterfacedObject, IAtlasSignatureView)
  private
    FInner: IAtlasSignatureView;
    FProbes: TAtlasSignatureProbes;
    /// <summary>ANew an AValue melden, wenn gesetzt.</summary>
    procedure Publish(const AValue: TAtlasSelfTestPublish; const ANew: TAtlasSelfTestValue);
  public
    /// <summary>AInner zeigt den Hint; AProbes melden die Prüfpunkte.</summary>
    constructor Create(const AInner: IAtlasSignatureView; const AProbes: TAtlasSignatureProbes);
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

constructor TAtlasSignatureProbeView.Create(const AInner: IAtlasSignatureView;
  const AProbes: TAtlasSignatureProbes);
begin
  inherited Create;
  FInner := AInner;
  FProbes := AProbes;
end;

destructor TAtlasSignatureProbeView.Destroy;
begin
  FProbes := Default(TAtlasSignatureProbes);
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
  Publish(FProbes.Text, Ready(mLabel));
  Publish(FProbes.Parameter, Ready(mParameter));
end;

procedure TAtlasSignatureProbeView.HideSignature;
begin
  FInner.HideSignature;
  Publish(FProbes.Text, Default(TAtlasSelfTestValue));
  Publish(FProbes.Parameter, Default(TAtlasSelfTestValue));
end;

end.
