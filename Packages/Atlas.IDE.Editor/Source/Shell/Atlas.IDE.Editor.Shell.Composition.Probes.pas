/// <summary>Prüfpunkte des Moduls Editor für den Selbsttest.</summary>
/// <remarks>
/// Prüfpunkte des Moduls Editor für den Selbsttest (#3638), Teil der Komposition: legt die Quelle an
/// (Atlas.IDE.Editor.Adapters.SelfTestSource), meldet sie über den Scope des Moduls an und verbindet die Ansichten mit
/// ihr: Liste der Vervollständigung und Tooltip über ihre Meldewege (Publish), der Parameter-Hint über eine Ansicht,
/// die vor die eigentliche gesetzt wird. Ohne das Modul Selbsttest kostet das einen Eintrag in der Registry. Die
/// Anmeldung des Moduls ruft StartEditorProbes nach StartEditorComposition (die Fabriken der Ansichten stehen dann),
/// sein Abmelden StopEditorProbes nach StopEditorComposition.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Probes;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Quelle anlegen, über AScope anmelden und die Ansichten anschließen; mehrfacher Aufruf schadet nicht.
/// </summary>
procedure StartEditorProbes(const AScope: IAtlasModuleScope);

/// <summary>Meldewege zurücknehmen, die ursprüngliche Fabrik des Parameter-Hints wiederherstellen und die Quelle
/// abhängen (Modulregel 3).</summary>
procedure StopEditorProbes;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.Editor.Completion.Hosting.ProbeValue,
  Atlas.IDE.Editor.Hover.Hosting.ProbeValue,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.Hint,
  Atlas.IDE.Editor.Signature.Hosting.ProbeView;

var
  GSource: IAtlasEditorSelfTestSource;
  GRegistration: IAtlasRegistration;
  /// <summary>Fabrik des Parameter-Hints vor dem Anschließen; nil, solange nichts angeschlossen ist.</summary>
  GSignatureFactory: TAtlasSignatureViewFactory;

/// <summary>Setzt vor die Fabrik der Hint-Ansicht eine, die Signatur und aktiven Parameter meldet.</summary>
procedure HookSignature(const ASource: IAtlasEditorSelfTestSource);
var
  mInner: TAtlasSignatureViewFactory;
  mText: TAtlasSelfTestPublish;
  mParameter: TAtlasSelfTestPublish;
begin
  mInner := TAtlasSignatureViews.Factory;
  if not Assigned(mInner) then
  begin
    Exit;
  end;
  GSignatureFactory := mInner;
  mText := ASource.Publisher(cProbeSignatureText);
  mParameter := ASource.Publisher(cProbeSignatureParameter);
  TAtlasSignatureViews.Factory :=
    function(AHint: TAtlasSignatureHint): IAtlasSignatureView
    var
      mView: IAtlasSignatureView;
    begin
      mView := mInner(AHint);
      Result := TAtlasSignatureProbeView.Create(mView, mText, mParameter);
    end;
end;

procedure StartEditorProbes(const AScope: IAtlasModuleScope);
begin
  if GSource <> nil then
  begin
    Exit;
  end;
  GSource := TAtlasEditorSelfTestSource.Create;
  GRegistration := AScope.Provide(IAtlasSelfTestSource, GSource as IAtlasSelfTestSource);
  TAtlasCompletionProbe.Publish := GSource.Publisher(cProbeCompletionItems);
  TAtlasHoverProbe.Publish := GSource.Publisher(cProbeHoverText);
  HookSignature(GSource);
end;

procedure StopEditorProbes;
begin
  TAtlasCompletionProbe.Publish := nil;
  TAtlasHoverProbe.Publish := nil;
  if Assigned(GSignatureFactory) then
  begin
    TAtlasSignatureViews.Factory := GSignatureFactory;
    GSignatureFactory := nil;
  end;
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
    GRegistration := nil;
  end;
  if GSource <> nil then
  begin
    GSource.Detach;
    GSource := nil;
  end;
end;

end.
