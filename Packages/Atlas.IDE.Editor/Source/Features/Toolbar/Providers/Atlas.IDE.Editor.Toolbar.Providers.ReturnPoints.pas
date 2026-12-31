/// <summary>Rücksprungpunkte der Editorleiste als IAtlasReturnPoints.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Erzeugt IAtlasReturnPoints.</summary>
  TAtlasReturnPointsProvider = record
  public
    /// <summary>Leere Rücksprungpunkte.</summary>
    class function New: IAtlasReturnPoints; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Internals.ReturnPoint;

{ TAtlasReturnPointsProvider }

class function TAtlasReturnPointsProvider.New: IAtlasReturnPoints;
begin
  Result := TAtlasReturnPoints.Create;
end;

end.
