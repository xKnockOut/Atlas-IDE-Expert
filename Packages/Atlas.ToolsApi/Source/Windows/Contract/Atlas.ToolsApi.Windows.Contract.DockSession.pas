/// <summary>Vertrag zwischen einem andockbaren Fenster und seinem Ablauf.</summary>
unit Atlas.ToolsApi.Windows.Contract.DockSession;

interface

type
  /// <summary>Zugang zum laufenden Ablauf eines Fensters.</summary>
  IAtlasDockSession = interface
    ['{5B8E4F17-0C6D-4A92-B3E5-9D71F2A8C046}']
    /// <summary>Hört auf: löst den Frame, spätere Ergebnisse verfallen.</summary>
    procedure Close;
    /// <summary>Holt die Daten, wenn seit dem Start noch nichts geholt wurde.</summary>
    procedure EnsureData;
  end;

implementation

end.
