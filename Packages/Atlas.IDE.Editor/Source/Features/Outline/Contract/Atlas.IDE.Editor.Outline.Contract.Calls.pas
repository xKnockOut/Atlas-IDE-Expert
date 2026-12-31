/// <summary>Vertrag der Ordnung „Aufrufe“ in der Gliederung: Aufrufe je Methode und die geordneten Einträge.</summary>
/// <remarks>
/// Der Server liefert die Aufrufe (#2580). Order bekommt die gezeigten Einträge in Quelltextreihenfolge und nennt je
/// Stelle der neuen Ordnung, welcher von ihnen dort steht; die Zeilen selbst baut das Fenster.</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Calls;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
  /// <summary>Implementierte Methode Owner.Name und die Methoden derselben Klasse, die sie ruft.</summary>
  TAtlasOutlineMethodCalls = record
    Owner: string;
    Name: string;
    Callees: TArray<string>;
  end;

  /// <summary>Aufrufe aller implementierten Methoden einer Datei.</summary>
  TAtlasOutlineCalls = TArray<TAtlasOutlineMethodCalls>;

  /// <summary>Gezeigter Eintrag in Quelltextreihenfolge.</summary>
  TAtlasOutlineCallSource = record
    /// <summary>Knoten der Gliederung.</summary>
    Node: Integer;
    /// <summary>Einrückung in Stufen.</summary>
    Depth: Integer;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Entry: der Eintrag selbst; Reference: Verweis auf einen, der weiter oben steht; Data: Kopfzeile „Daten“
  /// eines Typs.</summary>
  TAtlasOutlineCallKind = (Entry, Reference, Data);
{$SCOPEDENUMS OFF}

  /// <summary>Stelle in der Ordnung „Aufrufe“.</summary>
  TAtlasOutlineCallEntry = record
    Kind: TAtlasOutlineCallKind;
    /// <summary>Index in den gezeigten Einträgen; bei Data -1.</summary>
    Source: Integer;
    /// <summary>Knoten der Gliederung; bei Data der Typ.</summary>
    Node: Integer;
    /// <summary>Einrückung in Stufen.</summary>
    Depth: Integer;
  end;

  /// <summary>Aufrufe lesen und die Einträge danach ordnen.</summary>
  IAtlasOutlineCallPlan = interface
    ['{C8F27B65-4E1A-49D3-86F0-B93A5D7E0C42}']
    /// <summary>Antwort AText von atlas.server.unitCalls; leer ohne Text oder bei unbekanntem Format.</summary>
    function FromJson(const AText: string): TAtlasOutlineCalls;
    /// <summary>Einträge ASource (Quelltextreihenfolge, gefiltert) in der Ordnung „Aufrufe“.</summary>
    function Order(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineCallSource>;
      const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineCallEntry>;
  end;

implementation

end.
