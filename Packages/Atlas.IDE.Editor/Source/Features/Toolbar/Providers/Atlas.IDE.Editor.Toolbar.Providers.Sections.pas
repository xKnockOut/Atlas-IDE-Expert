/// <summary>Abschnitte der Datei im Editor als IAtlasToolbarSections.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.Sections;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Internals.Sections;

type
  /// <summary>Erzeugt IAtlasToolbarSections.</summary>
  TAtlasToolbarSectionsProvider = class(TAtlasToolbarSections)
  public
    /// <summary>Abschnitte, noch ohne Datei.</summary>
    class function New: IAtlasToolbarSections; static;
  end;

implementation

{ TAtlasToolbarSectionsProvider }

class function TAtlasToolbarSectionsProvider.New: IAtlasToolbarSections;
begin
  Result := TAtlasToolbarSectionsProvider.Create;
end;

end.
