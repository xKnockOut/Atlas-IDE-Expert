unit Atlas.IDE.Editor.Adapters.Sources;

// Parameter-Hint der Editor-Features (TAtlasEditorFeatureSet) als Quelle für den CodeInsight-Manager
// (Atlas.IDE.Base.Foundation.CodeInsight) und das Ende der Sitzung an die Features (IAtlasCodeInsightSessionClient).
// Composition.Sources meldet beides an, die Anbindungen nehmen das vor ihrem Abbau zurück. Die Vervollständigung
// stellt ihre Schnittstellen selbst bereit (Atlas.IDE.Editor.Completion.Hosting.Feature). Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  /// <summary>Parameter-Hint: AOpen öffnet ihn am Editor (legt ihn beim ersten Mal an).</summary>
  TAtlasSignatureSourceAdapter = class(TInterfacedObject, IAtlasEditorSignature)
  private
    FOpen: TFunc<Boolean>;
  public
    constructor Create(const AOpen: TFunc<Boolean>);
    function Open: Boolean;
  end;

  /// <summary>Ende der Sitzung an AClosing und AClosed weitergeben (IAtlasCodeInsightSessionClient).</summary>
  TAtlasSessionClientAdapter = class(TInterfacedObject, IAtlasCodeInsightSessionClient)
  private
    FClosing: TProc;
    FClosed: TProc;
  public
    constructor Create(const AClosing, AClosed: TProc);
    procedure SessionClosing;
    procedure SessionClosed;
  end;

implementation

{ TAtlasSignatureSourceAdapter }

constructor TAtlasSignatureSourceAdapter.Create(const AOpen: TFunc<Boolean>);
begin
  inherited Create;
  FOpen := AOpen;
end;

function TAtlasSignatureSourceAdapter.Open: Boolean;
begin
  Result := FOpen();
end;

{ TAtlasSessionClientAdapter }

constructor TAtlasSessionClientAdapter.Create(const AClosing, AClosed: TProc);
begin
  inherited Create;
  FClosing := AClosing;
  FClosed := AClosed;
end;

procedure TAtlasSessionClientAdapter.SessionClosing;
begin
  FClosing();
end;

procedure TAtlasSessionClientAdapter.SessionClosed;
begin
  FClosed();
end;

end.
