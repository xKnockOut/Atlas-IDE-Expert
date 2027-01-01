/// <summary>Was das Kontextmenü des Editors von Base und den Modulen braucht.</summary>
/// <remarks>Das Hosting kennt weder die Registry noch ihre Abfragen; die Shell füllt TAtlasContextMenuServices.
/// </remarks>
unit Atlas.IDE.Editor.ContextMenu.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Eintrag eines Moduls im Kontextmenü (#1455) mit seinem Befehl.</summary>
  TAtlasContextMenuItem = record
    /// <summary>Befehl; bei einer Trennlinie sind Id und Caption „-“.</summary>
    Command: TAtlasModuleCommand;
    /// <summary>Untermenü, Kennung der Gruppe und Bedingung des Eintrags.</summary>
    Entry: TAtlasMenuEntry;
    /// <summary>Zeigt das Modul den Befehl gerade?</summary>
    Shown: Boolean;
  end;

  /// <summary>Sucht den Befehl AId eines angemeldeten Moduls; False, wenn es keinen gibt.</summary>
  TAtlasFindModuleCommand = reference to function(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;

  /// <summary>Dienste für das Kontextmenü.</summary>
  TAtlasContextMenuServices = record
    /// <summary>Lage beim Öffnen, Gruppen und Tastenkürzel-Tipps (#600).</summary>
    State: IAtlasEditorMenuState;
    /// <summary>Einträge der Module in ihrer Reihenfolge.</summary>
    ModuleItems: TFunc<TArray<TAtlasContextMenuItem>>;
    /// <summary>Befehl eines Moduls beim Aufruf neu suchen.</summary>
    FindCommand: TAtlasFindModuleCommand;
  end;

implementation

end.
