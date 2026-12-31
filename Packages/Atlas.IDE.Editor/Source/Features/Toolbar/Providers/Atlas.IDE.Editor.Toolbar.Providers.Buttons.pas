/// <summary>Knöpfe der Editorleiste als IAtlasToolbarButtons.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.Buttons;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Internals.Buttons;

type
  /// <summary>Erzeugt IAtlasToolbarButtons.</summary>
  TAtlasToolbarButtonsProvider = class(TAtlasToolbarButtons)
  public
    /// <summary>AHooks: Dienste des Moduls; ASections: Abschnitte der Datei im Editor.</summary>
    class function New(const AHooks: TAtlasToolbarHooks;
      const ASections: IAtlasToolbarSections): IAtlasToolbarButtons; static;
  end;

implementation

{ TAtlasToolbarButtonsProvider }

class function TAtlasToolbarButtonsProvider.New(const AHooks: TAtlasToolbarHooks;
  const ASections: IAtlasToolbarSections): IAtlasToolbarButtons;
begin
  Result := TAtlasToolbarButtonsProvider.Create(AHooks, ASections);
end;

end.
