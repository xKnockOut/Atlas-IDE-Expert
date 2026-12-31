/// <summary>Rücksprungpunkte der Editorleiste als IAtlasReturnPoints.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Internals.ReturnPoint;

type
  /// <summary>Erzeugt IAtlasReturnPoints.</summary>
  TAtlasReturnPointsProvider = class(TAtlasReturnPoints)
  public
    /// <summary>Leere Rücksprungpunkte.</summary>
    class function New: IAtlasReturnPoints; static;
  end;

implementation

{ TAtlasReturnPointsProvider }

class function TAtlasReturnPointsProvider.New: IAtlasReturnPoints;
begin
  Result := TAtlasReturnPointsProvider.Create;
end;

end.
