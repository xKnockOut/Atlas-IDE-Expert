/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Names: die Schnittstelle der Logik, über die das Hosting
/// rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasModelLogic (Atlas.IDE.Designer.Forms.Hosting.ModelLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Names;

interface

uses
  System.Classes;

type

  /// <summary>Logik von TAtlasDesignerNames für das Hosting.</summary>
  IAtlasDesignerNames = interface
    ['{88A81A5B-A0BD-4487-9374-407085595D28}']
    /// <summary>Kommt AName in ANames vor (ohne Groß-/Kleinschreibung)?</summary>
    function Contains(const ANames: TArray<string>; const AName: string): Boolean;
    /// <summary>Steht AComponent (dieselbe Instanz) in AComponents?</summary>
    function ContainsComponent(const AComponents: TArray<TComponent>; AComponent: TComponent): Boolean;
    /// <summary>Namen der Komponenten in ihrer Reihenfolge.</summary>
    function NamesOf(const AComponents: TArray<TComponent>): TArray<string>;
  end;

implementation

end.
