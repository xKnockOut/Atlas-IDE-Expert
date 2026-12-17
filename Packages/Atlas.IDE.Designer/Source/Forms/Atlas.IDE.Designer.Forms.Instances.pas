/// <summary>Gemeinsamer Teil der Hüllen, mit denen zustandsbehaftete Root-Klassen als Contract-Schnittstelle ans
/// Hosting gehen.</summary>
/// <remarks>
/// Gemeinsamer Teil der Hüllen, mit denen zustandsbehaftete Root-Klassen des Features Forms als Contract-Schnittstelle
/// ans Hosting gehen (#3093): hält die Instanz und gibt sie frei, wenn sie der Hülle gehört.</remarks>
unit Atlas.IDE.Designer.Forms.Instances;

interface

type
  /// <summary>Hält AImpl; gibt es im Destruktor frei, wenn AOwns.</summary>
  TAtlasHeldInstance<T: class> = class(TInterfacedObject)
  protected
    FImpl: T;
    FOwns: Boolean;
  public
    /// <summary>Hülle um AImpl; mit AOwns gibt sie die Instanz frei.</summary>
    constructor Create(AImpl: T; AOwns: Boolean);
    destructor Destroy; override;
  end;

implementation

{ TAtlasHeldInstance<T> }

constructor TAtlasHeldInstance<T>.Create(AImpl: T; AOwns: Boolean);
begin
  inherited Create;
  FImpl := AImpl;
  FOwns := AOwns;
end;

destructor TAtlasHeldInstance<T>.Destroy;
begin
  if FOwns then
  begin
    FImpl.Free;
  end;
  inherited Destroy;
end;

end.
