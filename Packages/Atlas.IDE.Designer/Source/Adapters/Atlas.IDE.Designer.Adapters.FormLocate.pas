/// <summary>IAtlasFormLocate für die Suche: Treffer in Formulardateien im Designer zeigen.</summary>
/// <remarks>
/// IAtlasFormLocate (Atlas.IDE.Base.Foundation.FormLocate, #2291) für die Suche: Treffer in Formulardateien im
/// Designer zeigen. Der Adapter kennt das Hosting nicht; die Komposition reicht ihm die Anzeige als Methodenreferenz
/// (Atlas.IDE.Designer.Forms.Hosting.FormHits) und meldet ihn über den Scope des Moduls an.</remarks>
unit Atlas.IDE.Designer.Adapters.FormLocate;

interface

uses
  Atlas.IDE.Base.Foundation.FormLocate;

type
  /// <summary>Zeigt einen Ort im Formular; False, wenn nicht gezeigt.</summary>
  TAtlasFormHitShow = reference to function(const AFormFile, AComponentPath, APropertyPath: string): Boolean;

  TAtlasDesignerFormLocate = class(TInterfacedObject, IAtlasFormLocate)
  private
    FShow: TAtlasFormHitShow;
  public
    /// <summary>Adapter, der die Treffer über AShow zeigt.</summary>
    constructor Create(const AShow: TAtlasFormHitShow);
    /// <inheritdoc/>
    function ShowFormHit(const AFormFile, AComponentPath, APropertyPath: string): Boolean;
  end;

implementation

{ TAtlasDesignerFormLocate }

constructor TAtlasDesignerFormLocate.Create(const AShow: TAtlasFormHitShow);
begin
  inherited Create;
  FShow := AShow;
end;

function TAtlasDesignerFormLocate.ShowFormHit(const AFormFile, AComponentPath, APropertyPath: string): Boolean;
begin
  Result := Assigned(FShow) and FShow(AFormFile, AComponentPath, APropertyPath);
end;

end.
