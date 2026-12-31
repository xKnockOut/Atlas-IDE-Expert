/// <summary>IAtlasFormPlaces für Atlas-Suche und Trefferliste: Komponente und Eigenschaft zu einer Zeile (#2291).
/// </summary>
/// <remarks>Reicht die Aufrufe an Atlas.IDE.Search.Find.Internals.FormPlaces weiter; erzeugt die Shell.</remarks>
unit Atlas.IDE.Search.Find.Providers.FormPlaces;

interface

uses
  Atlas.IDE.Search.Find.Contract.FormPlaces;

type
  /// <summary>IAtlasFormPlaces über die Klassenmethoden von TAtlasFormPlaces (für das Hosting).</summary>
  TAtlasFormPlacesService = class(TInterfacedObject, IAtlasFormPlaces)
  public
    /// <inheritdoc/>
    function IsFormFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
    /// <inheritdoc/>
    function HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Internals.FormPlaces;

{ TAtlasFormPlacesService }

function TAtlasFormPlacesService.IsFormFile(const AFileName: string): Boolean;
begin
  Result := TAtlasFormPlaces.IsFormFile(AFileName);
end;

function TAtlasFormPlacesService.PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
begin
  Result := TAtlasFormPlaces.PlaceAt(ALines, ALine);
end;

function TAtlasFormPlacesService.HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
begin
  Result := TAtlasFormPlaces.HitText(APlace, ALineText);
end;

end.
