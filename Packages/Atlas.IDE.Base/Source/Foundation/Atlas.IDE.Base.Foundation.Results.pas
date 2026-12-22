/// <summary>Vertrag zwischen Base und den Editor-Funktionen: Ergebnisse im Ergebnisfenster von Base.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): Verwendungen, Implementierungen,
/// Aufrufdiagramm und Auswirkungen im Ergebnisfenster von Base. Base stellt IAtlasResultsCommands ab der
/// Unit-Initialisierung bereit (TAtlasIdeResults, TAtlasIdeImpact); Editormenü, Tasten und Hover der
/// Editor-Funktionen rufen darüber, ohne Atlas.IDE.Base.Platform.Results.Commands einzubinden. Listen mit
/// Kennungen eines Moduls (Notizen, Suchtreffer im Designer, Deadlocks) zeigt es über IAtlasResultsItems (#3093);
/// deren Werte stehen in Atlas.Plugin.Results.Contract. Nur Interfaces und Records, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.Results;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Results.Contract;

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

  /// <summary>Werte der Listen mit Kennungen (Atlas.Plugin.Results.Contract).</summary>
  TAtlasResultsItemAction = Atlas.Plugin.Results.Contract.TAtlasResultsItemAction;
  TAtlasResultsItemCommand = Atlas.Plugin.Results.Contract.TAtlasResultsItemCommand;
  TAtlasResultsItemMenu = Atlas.Plugin.Results.Contract.TAtlasResultsItemMenu;
  TAtlasResultsItem = Atlas.Plugin.Results.Contract.TAtlasResultsItem;
  TAtlasResultsItemGroup = Atlas.Plugin.Results.Contract.TAtlasResultsItemGroup;
  TAtlasResultsItemList = Atlas.Plugin.Results.Contract.TAtlasResultsItemList;

  /// <summary>Stellt Base bereit: Listen mit Kennungen eines Moduls im Ergebnisfenster (#3093). Nur im
  /// Hauptthread.</summary>
  IAtlasResultsItems = interface
    ['{1DACF05E-339A-4ADB-B2D3-C319E1A6C70D}']
    /// <summary>Zeigt AList im Ergebnisfenster (legt es bei Bedarf an).</summary>
    procedure ShowItems(const AList: TAtlasResultsItemList);
    /// <summary>Zeigt AList neu, aber nur, wenn das Ergebnisfenster gerade die Liste von AList.Owner zeigt; öffnet
    /// nichts und ersetzt keine fremde Liste. False, wenn es sie nicht zeigt.</summary>
    function RefreshItems(const AList: TAtlasResultsItemList): Boolean;
    /// <summary>Aktionen der Liste von AOwner vergessen (Modul stoppt, Regel 3); die Liste bleibt sichtbar.
    /// </summary>
    procedure ReleaseItems(const AOwner: string);
  end;

implementation

end.
