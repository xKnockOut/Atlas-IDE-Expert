/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Names: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Names (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.
/// </remarks>
unit Atlas.IDE.Designer.Forms.Contract.Names;

interface

uses
  System.SysUtils,
  System.Classes;

type

  /// <summary>Logik von TAtlasDesignerNames für das Hosting.</summary>
  IAtlasDesignerNames = interface
    /// <summary>Kommt AName in ANames vor (ohne Groß-/Kleinschreibung)?</summary>
    ['{88A81A5B-A0BD-4487-9374-407085595D28}']
    function Contains(const ANames: TArray<string>; const AName: string): Boolean;
    /// <summary>Steht AComponent (dieselbe Instanz) in AComponents?</summary>
    function ContainsComponent(const AComponents: TArray<TComponent>; AComponent: TComponent): Boolean;
    /// <summary>Namen der Komponenten in ihrer Reihenfolge.</summary>
    function NamesOf(const AComponents: TArray<TComponent>): TArray<string>;
  end;

implementation

end.
