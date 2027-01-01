/// <summary>Was die Shell von jeder Verbindung zu einem Dienst von Base braucht: das Trennen beim Abbau.</summary>
/// <remarks>
/// Zu #2929. Basis der Klassen in Atlas.IDE.Editor.Adapters.Workbench, Adapters.CodeEdits und
/// Adapters.EditorElements, genutzt von Atlas.IDE.Editor.Shell.Workbench.</remarks>
unit Atlas.IDE.Editor.Adapters.Link;

interface

type
  /// <summary>Verbindung zu einem Dienst von Base, die beim Abbau getrennt wird.</summary>
  TAtlasWorkbenchLink = class abstract(TInterfacedObject)
  public
    /// <summary>Quelle freigeben; danach verhält sich die Verbindung wie ohne Quelle.</summary>
    procedure Detach; virtual; abstract;
  end;

implementation

end.
