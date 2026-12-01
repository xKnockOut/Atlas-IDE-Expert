unit Atlas.IDE.Base.Foundation.Results;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): Verwendungen, Implementierungen,
// Aufrufdiagramm und Auswirkungen im Ergebnisfenster von Base. Base stellt IAtlasResultsCommands ab der
// Unit-Initialisierung bereit (TAtlasIdeResults, TAtlasIdeImpact); Editormenü, Tasten und Hover der
// Editor-Funktionen rufen darüber, ohne Atlas.IDE.Results.Commands einzubinden. Nur Interfaces, kein Code.

interface

uses
  System.SysUtils;

type
  /// <summary>Stellt Base bereit: Suchen mit Ausgabe im Ergebnisfenster. Nur im Hauptthread.</summary>
  IAtlasResultsCommands = interface
    ['{93E59CAB-FB45-4032-8215-073410CEF1DD}']
    /// <summary>Verwendungen des Symbols am Cursor im Ergebnisfenster.</summary>
    procedure FindReferences;
    /// <summary>Implementierungen des Symbols am Cursor im Ergebnisfenster.</summary>
    procedure FindImplementations;
    /// <summary>Aufrufdiagramm erlaubt (callHierarchy.diagram)?</summary>
    function CallDiagramAllowed: Boolean;
    /// <summary>Aufrufdiagramm der Routine am Cursor (#1122).</summary>
    procedure ShowCallDiagram;
    /// <summary>Auswirkungen anzeigen erlaubt (navigation.impact, #1120)?</summary>
    function ImpactAllowed: Boolean;
    /// <summary>Auswirkungen des Symbols am Cursor mit der Vorgabe der Tiefe.</summary>
    procedure ShowImpact;
    /// <summary>Verwendungen von AName an der Stelle (0-basiert) im Ergebnisfenster; ADone erhält die Zahl der
    /// Treffer (darf nil sein).</summary>
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
  end;

implementation

end.
