unit Atlas.IDE.Base.Foundation.EditorToolbar;

// Vertrag zwischen Base und der Atlas-Editorleiste (#1101, #2935): Die Einstellungen der Leiste gehören Base, der
// Dialog „Leiste anpassen“ der Leiste. Die Optionsseite fragt IAtlasToolbarCustomizer über die Registry; fehlt die
// Leiste, tut der Knopf nichts. Nur Records und Interfaces, kein Code.

interface

type
  /// <summary>Belegung der Leiste wie in den Einstellungen: editor.toolbar.items, .labels, .position.</summary>
  TAtlasToolbarLayout = record
    Items: string;
    Labels: Boolean;
    Position: string;
  end;

  /// <summary>Dialog „Leiste anpassen“ auf ALayout öffnen; True, wenn er mit OK geschlossen wurde.</summary>
  TAtlasToolbarCustomizeFunc = reference to function(var ALayout: TAtlasToolbarLayout): Boolean;

  /// <summary>Stellt die Editorleiste bereit. Nur im Hauptthread der IDE.</summary>
  IAtlasToolbarCustomizer = interface
    ['{92F72950-E9A6-464A-B2CE-FBFBD428C4C0}']
    /// <summary>Dialog „Leiste anpassen“ auf ALayout; True und ALayout geändert, wenn er mit OK geschlossen wurde.
    /// </summary>
    function Customize(var ALayout: TAtlasToolbarLayout): Boolean;
  end;

implementation

end.
