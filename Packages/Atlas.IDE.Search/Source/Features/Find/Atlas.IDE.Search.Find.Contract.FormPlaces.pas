/// <summary>Vertrag für Komponente und Eigenschaft zu einer Zeile einer Text-Formulardatei.</summary>
/// <remarks>
/// Vertrag zu Treffern in Formulardateien (#2291): Zu einer Zeile einer Text-Formulardatei (.dfm, .fmx) die
/// Komponente und die Eigenschaft, in deren Block sie steht. Die Umsetzung steht in
/// Atlas.IDE.Search.Find.Providers.FormPlaces; die Komposition reicht sie über TAtlasFindServices
/// (Atlas.IDE.Search.Find.Hosting.Services) an das Hosting.</remarks>
unit Atlas.IDE.Search.Find.Contract.FormPlaces;

interface

type
  /// <summary>Ort eines Treffers in einer Formulardatei.</summary>
  TAtlasFormPlace = record
    /// <summary>Zeile im Formular gefunden (sonst binär oder außerhalb jedes object-Blocks).</summary>
    Found: Boolean;
    /// <summary>Name des Formulars (oberstes object/inherited).</summary>
    FormName: string;
    /// <summary>Komponenten unter dem Formular von außen nach innen, durch Punkte getrennt; Frames (inline) zählen
    /// als Glied (fraAdresse.edtOrt). Leer: das Formular selbst.</summary>
    ComponentPath: string;
    /// <summary>Eigenschaft wie in der Datei (Font.Name); in Sammlungen mit Index (Columns[1].FieldName). Leer auf
    /// der Kopfzeile oder dem end des Blocks.</summary>
    PropertyPath: string;
    /// <summary>Komponente für die Anzeige: letztes Glied von ComponentPath, sonst der Formularname.</summary>
    function ComponentName: string;
  end;

  /// <summary>Logik von TAtlasFormPlaces für das Hosting.</summary>
  IAtlasFormPlaces = interface
    /// <summary>Ist AFileName eine Formulardatei (.dfm oder .fmx)?</summary>
    ['{7E3A9B12-5C64-4D0F-8B2E-91A7C3F45D60}']
    function IsFormFile(const AFileName: string): Boolean;
    /// <summary>Komponente und Eigenschaft, in deren Block die Zeile ALine (0-basiert) steht.</summary>
    function PlaceAt(const ALines: TArray<string>; ALine: Integer): TAtlasFormPlace;
    /// <summary>Text eines Treffers in der Formulardatei mit Komponente und Eigenschaft.</summary>
    function HitText(const APlace: TAtlasFormPlace; const ALineText: string): string;
  end;

implementation

{ TAtlasFormPlace }

function TAtlasFormPlace.ComponentName: string;
var
  mIndex: Integer;
begin
  Result := FormName;
  if ComponentPath = '' then
  begin
    Exit;
  end;
  Result := ComponentPath;
  for mIndex := Length(ComponentPath) downto 1 do
  begin
    if ComponentPath[mIndex] = '.' then
    begin
      Result := Copy(ComponentPath, mIndex + 1, MaxInt);
      Exit;
    end;
  end;
end;

end.
