unit Atlas.IDE.Designer.Forms.Contract.Names;

// Vertrag zu Atlas.IDE.Designer.Forms.Names (#3093): Datentypen und die Schnittstelle der Logik, über die das Hosting
// des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge TAtlasLayoutLogic,
// TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.

interface

uses
  System.SysUtils,
  System.Classes;

type

  /// <summary>Logik von TAtlasDesignerNames für das Hosting.</summary>
  IAtlasDesignerNames = interface
    ['{88A81A5B-A0BD-4487-9374-407085595D28}']
    function Contains(const ANames: TArray<string>; const AName: string): Boolean;
    function ContainsComponent(const AComponents: TArray<TComponent>; AComponent: TComponent): Boolean;
    function NamesOf(const AComponents: TArray<TComponent>): TArray<string>;
  end;

implementation

end.
