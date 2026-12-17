/// <summary>Parameter-Hint und Sitzungsereignisse der Editor-Features als Quellen für den
/// CodeInsight-Manager.</summary>
/// <remarks>
/// Parameter-Hint der Editor-Features (TAtlasEditorFeatureSet) als Quelle für den CodeInsight-Manager
/// (Atlas.IDE.Base.Foundation.CodeInsight) und das Ende der Sitzung an die Features (IAtlasCodeInsightSessionClient).
/// Composition.Sources meldet beides an, die Anbindungen nehmen das vor ihrem Abbau zurück. Die Vervollständigung
/// stellt ihre Schnittstellen selbst bereit (Atlas.IDE.Editor.Completion.Hosting.Feature). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Adapters.Sources;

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
    /// <summary>Adapter über AOpen, das den Parameter-Hint öffnet.</summary>
    constructor Create(const AOpen: TFunc<Boolean>);
    /// <inheritdoc/>
    function Open: Boolean;
  end;

  /// <summary>Ende der Sitzung an AClosing und AClosed weitergeben (IAtlasCodeInsightSessionClient).</summary>
  TAtlasSessionClientAdapter = class(TInterfacedObject, IAtlasCodeInsightSessionClient)
  private
    FClosing: TProc;
    FClosed: TProc;
  public
    /// <summary>Adapter über AClosing und AClosed, gerufen vor und nach dem Ende der Sitzung.</summary>
    constructor Create(const AClosing, AClosed: TProc);
    /// <inheritdoc/>
    procedure SessionClosing;
    /// <inheritdoc/>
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
