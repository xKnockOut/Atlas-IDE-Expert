/// <summary>Leiste „KI-Assistent debuggt“ zwischen Eingang und Fenster: Inhalt, Knöpfe und Quelle des Stands.</summary>
/// <remarks>
/// Leiste „KI-Assistent debuggt“ (#1874) zwischen Eingang und Fenster: Inhalt und Knöpfe der Leiste und die Quelle,
/// aus der die Leiste ihren Stand liest und an die sie Klicks meldet. Die Quelle stellt der Eingang
/// (Atlas.IDE.Assistants.Access.Internals.DebugBarSource), die Leiste kennt ihn nicht.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.DebugBar;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Knöpfe der Leiste; der Wert ist der Teil (PartAt).</summary>
  TAtlasAssistantDebugButton = (Pause, TakeOver);
  {$SCOPEDENUMS OFF}

  /// <summary>Inhalt der Leiste.</summary>
  TAtlasAssistantDebugView = record
    Text: string;
    PauseCaption: string;
    PauseHint: string;
    TakeOverCaption: string;
    TakeOverHint: string;
    /// <summary>Ohne eigene Sitzung des Assistenten gibt es nichts zu übernehmen.</summary>
    CanTakeOver: Boolean;
  end;

  IAtlasDebugBarSource = interface
    ['{DF1D73ED-F4DB-466B-B147-742BA89F1615}']
    /// <summary>Leiste zeigen? ABanner ist die Einstellung debug.mcp.banner.</summary>
    function Shown(ABanner: Boolean): Boolean;
    /// <summary>Inhalt der Leiste; leer, solange der Eingang nicht läuft.</summary>
    function View: TAtlasAssistantDebugView;
    /// <summary>Klick auf AButton ausführen (Pause umschalten bzw. übernehmen).</summary>
    procedure Press(AButton: TAtlasAssistantDebugButton);
  end;

implementation

end.
