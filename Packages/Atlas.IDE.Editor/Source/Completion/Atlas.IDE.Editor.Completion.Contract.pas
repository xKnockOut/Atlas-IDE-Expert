unit Atlas.IDE.Editor.Completion.Contract;

// Datenquelle der Vervollständigung (#408): Die Oberfläche (Popup, #410) kennt
// nur IAtlasCompletionProvider und weiß nicht, woher die Einträge kommen.
// Standardquelle ist der Atlas-Server; weitere Quellen
// (Snippets #51, DelphiLSP #63, Testdaten) werden über TAtlasCompletionProviders
// zusammengeführt. Die Daten (Kontext, Einträge, Details) stehen in
// Atlas.Plugin.Completion.Contract.
//
// Ablauf: Query kehrt sofort zurück. Die Quelle liefert ihre Einträge in
// beliebig vielen Teilmengen über AddItems und meldet zum Schluss genau einmal
// Complete, auch wenn sie nichts gefunden hat oder ein Fehler auftrat. Beides
// darf aus jedem Thread kommen; die Oberfläche leitet es selbst in den
// Hauptthread. Nach Cancel oder einem neuen Query ruft die Quelle die Senke
// des alten Query nicht mehr auf.

interface

uses
  Atlas.Plugin.Completion.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasDetailsCallback = reference to procedure(const ADetails: TAtlasItemDetails);

  /// <summary>Quelle, die Details zu einem ihrer Einträge nachliefern kann.</summary>
  IAtlasCompletionResolver = interface
    ['{7D1E4A92-3B6C-4F8E-A5D0-9C2B81E6F347}']
    /// <summary>Fragt die Details zu AItem an; ACallback im Hauptthread, nur für die jüngste Anfrage.
    /// False, wenn die Quelle zu AItem nichts weiß.</summary>
    function Resolve(const AItem: TAtlasCompletionItem; const ACallback: TAtlasDetailsCallback): Boolean;
  end;

  IAtlasCompletionSink = interface
    ['{5B0E6F3A-2C47-4D8E-9A1F-7E3C2B9D4A61}']
    procedure AddItems(const AItems: TAtlasCompletionItems);
    /// <summary>Die Liste ist gekürzt (LSP isIncomplete): Beim Weitertippen neu fragen (#431).
    /// Vor Complete aufzurufen.</summary>
    procedure MarkIncomplete;
    /// <summary>Hinweis bei unvollständigem Code (#457), nur wenn nicht sicher; vor Complete aufzurufen.</summary>
    procedure MarkSyntax(const ANotice: TAtlasSyntaxNotice);
    /// <summary>Die Quelle ist fertig; genau einmal je Query.</summary>
    procedure Complete;
  end;

  IAtlasCompletionProvider = interface
    ['{C3A8D1E4-6F2B-4B7A-8E5D-1A9F0C3E7B24}']
    /// <summary>Startet die Suche und kehrt sofort zurück; bricht einen laufenden Query ab.</summary>
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    /// <summary>Bricht den laufenden Query ab; seine Senke wird nicht mehr aufgerufen.</summary>
    procedure Cancel;
  end;

  /// <summary>Quelle mit Namen (#493): Die Sicherung zählt ihre Fehler getrennt und schaltet nur sie ab.</summary>
  IAtlasNamedProvider = interface
    ['{4E7B2C19-8D3A-4F6E-B1C5-9A0D7E3F2B68}']
    function ProviderName: string;
  end;

  TAtlasChip = Atlas.Plugin.Completion.Contract.TAtlasChip;

  TAtlasChipCounts = Atlas.Plugin.Completion.Contract.TAtlasChipCounts;

  /// <summary>Anzeige der Liste; umgesetzt vom Popup (Atlas.UI) bzw. von Tests.</summary>
  IAtlasCompletionView = interface
    ['{8D2F4B61-3E9A-4C57-A1D0-6B7E2F9C3A15}']
    /// <summary>Zeigt bzw. aktualisiert die Liste. AOrder: Indizes in AItems in Anzeigereihenfolge;
    /// ASelected: Position in AOrder; APattern: getippter Anfang, zum Hervorheben der Treffer.</summary>
    procedure ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>; ASelected: Integer;
      const APattern: string);
    procedure HideList;
    /// <summary>Leerer Zustand (#423): keine Treffer für APrefix unter ATotal Einträgen.</summary>
    procedure ShowEmpty(const APrefix: string; ATotal: Integer);
    /// <summary>Zahl der sichtbaren Zeilen für Bild auf/ab.</summary>
    function PageSize: Integer;
    /// <summary>Filter-Chips (#422): Treffer je Art, gewählter Chip; AVisible = False blendet sie aus.</summary>
    procedure ShowChips(const ACounts: TAtlasChipCounts; AActive: TAtlasChip; AVisible: Boolean);
  end;

  /// <summary>Ansicht mit Hinweis bei unvollständigem Code (#457); das Popup, wahlweise auch Tests.</summary>
  IAtlasCompletionSyntaxView = interface
    ['{2C6E9B41-7A3D-4E85-B0F2-9D1C5A8E3B76}']
    /// <summary>Warnleiste bzw. Hinweis im leeren Zustand; Trust Sure blendet ihn aus.</summary>
    procedure ShowSyntax(const ANotice: TAtlasSyntaxNotice);
  end;

  /// <summary>Ansicht, die nur wegen der Sichtbarkeit fehlende Treffer nennt (#2108); das Popup, wahlweise auch
  /// Tests.</summary>
  IAtlasCompletionHiddenView = interface
    ['{6B1F3D84-92C5-4E7A-8D36-1F0A5C9E2B47}']
    /// <summary>AItems: passende Mitglieder mit Inaccessible, die die Liste noch nicht zeigt; leer ohne. Vor jedem
    /// Zeigen der Liste bzw. des leeren Zustands.</summary>
    procedure ShowInaccessible(const AItems: TAtlasCompletionItems);
  end;

implementation

end.
