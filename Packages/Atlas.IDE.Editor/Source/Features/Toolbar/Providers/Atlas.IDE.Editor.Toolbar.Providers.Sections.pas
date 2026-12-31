/// <summary>Abschnitte der Datei im Editor als IAtlasToolbarSections.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.Sections;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Erzeugt IAtlasToolbarSections.</summary>
  TAtlasToolbarSectionsProvider = record
  public
    /// <summary>Abschnitte, noch ohne Datei.</summary>
    class function New: IAtlasToolbarSections; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Internals.Sections;

{ TAtlasToolbarSectionsProvider }

class function TAtlasToolbarSectionsProvider.New: IAtlasToolbarSections;
begin
  Result := TAtlasToolbarSections.Create;
end;

end.
