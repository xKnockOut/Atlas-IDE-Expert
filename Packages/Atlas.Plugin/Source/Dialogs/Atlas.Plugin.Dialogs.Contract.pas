/// <summary>Verträge der Dienste hinter einem modalen Dialog.</summary>
/// <remarks>
/// Die Shell hält einen solchen Dienst nur über diese Interfaces; die gemeinsame Umsetzung steht in
/// Atlas.Plugin.Dialogs.Flow.</remarks>
unit Atlas.Plugin.Dialogs.Contract;

interface

type
  /// <summary>Dienst hinter einem modalen Dialog, wie ihn sein Besitzer und spätere Antworten sehen.</summary>
  IAtlasDialogFlow = interface
    ['{5C0E7B1A-62D4-4F93-9A8E-3D17C2B4F605}']
    /// <summary>Abmelden: Der Dienst vergisst alles, was ihm die Shell gegeben hat; spätere Antworten bleiben
    /// wirkungslos. Mehrfach erlaubt.</summary>
    procedure Close;
    /// <summary>Ist der Dienst abgemeldet?</summary>
    function Closed: Boolean;
    /// <summary>Gilt die Anfrage ARequest noch: nicht abgemeldet und keine neuere?</summary>
    function IsCurrent(ARequest: Integer): Boolean;
    /// <summary>Wie IsCurrent; gilt sie nicht mehr, ist der Dienst danach wieder frei für einen Aufruf.</summary>
    function Take(ARequest: Integer): Boolean;
  end;

  /// <summary>Dienst mit einem Befehl, der den Dialog zeigt.</summary>
  IAtlasDialogCommand = interface(IAtlasDialogFlow)
    ['{A4F2D86C-1B39-4E75-8C60-7E95B3A1D2F8}']
    /// <summary>Führt den Befehl aus; nichts, solange ein Aufruf läuft oder nach dem Abmelden.</summary>
    procedure Execute;
  end;

implementation

end.
