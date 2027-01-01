/// <summary>Vertrag des Features Settings: was die Seite „Editor“ im Optionsdialog von außen braucht.</summary>
/// <remarks>Den Dialog „Leiste anpassen“ (#1101) reicht die Shell herein; die Seite kennt die Editorleiste
/// nicht.</remarks>
unit Atlas.IDE.Editor.Settings.Contract;

interface

type
  /// <summary>Belegung der Editorleiste auf der Seite: editor.toolbar.items, .labels, .position.</summary>
  TAtlasToolbarPageValues = record
    Items: string;
    Labels: Boolean;
    Position: string;
  end;

  /// <summary>Dialog „Leiste anpassen“ auf AValues öffnen; True und AValues geändert, wenn er mit OK geschlossen
  /// wurde. Nur im Hauptthread.</summary>
  TAtlasToolbarPageCustomize = reference to function(var AValues: TAtlasToolbarPageValues): Boolean;

implementation

end.
