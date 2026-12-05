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
  System.SysUtils,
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

  /// <summary>Übernommener Eintrag bzw. Enter auf einem nicht sichtbaren Mitglied (#2108).</summary>
  TAtlasCommitEvent = reference to procedure(const AItem: TAtlasCompletionItem);

  /// <summary>Mehrere Quellen als eine (#408, TAtlasCompletionProviders): fragt alle, je Quelle mit Zeitlimit.
  /// </summary>
  IAtlasCompletionProviders = interface(IAtlasCompletionProvider)
    ['{14775F1C-46A3-4141-8CF5-B43BEDA33C39}']
    procedure Add(const AProvider: IAtlasCompletionProvider);
  end;

  /// <summary>Einstellungen der Liste, die der Aufrufer vor dem Öffnen setzt: Gruppen geerbter Member (#419),
  /// Chips (#422), Umfang (#497), lernende Gewichtung aus dem Verlauf der IDE (#418), Favoriten aus ihrer Ablage
  /// (#458).</summary>
  TAtlasCompletionListOptions = record
    GroupInherited: Boolean;
    /// <summary>Nach erwartetem Typ ordnen (#3233, #3248): Gruppe „Enthält“, Verlauf der Routine.</summary>
    ExpectedTypeGroups: Boolean;
    ChipsEnabled: Boolean;
    ListMode: TAtlasListMode;
    ListScope: TAtlasListScope;
    Learning: Boolean;
    Favorites: Boolean;
  end;

  /// <summary>Ablauf der offenen Liste (TAtlasCompletionController) für Editor und Eingabefelder: Anfrage,
  /// Filtern beim Weitertippen, Auswahl, Chips, Favoriten und Übernehmen. Nur im Hauptthread.</summary>
  IAtlasCompletionController = interface
    ['{E54AEED2-3D0E-467C-A8B5-B10741F6AB34}']
    function GetActive: Boolean;
    function GetVisible: Boolean;
    function GetEmpty: Boolean;
    function GetPassive: Boolean;
    function GetPrefix: string;
    function GetOptions: TAtlasCompletionListOptions;
    procedure SetOptions(const AValue: TAtlasCompletionListOptions);
    function GetOnCommit: TAtlasCommitEvent;
    procedure SetOnCommit(const AValue: TAtlasCommitEvent);
    function GetOnInaccessible: TAtlasCommitEvent;
    procedure SetOnInaccessible(const AValue: TAtlasCommitEvent);
    /// <summary>Neue Liste für AContext.</summary>
    procedure Start(const AContext: TAtlasContext);
    /// <summary>Wurde die Liste an diesem Wort gerade mit Esc geschlossen?</summary>
    function Dismissed(const AContext: TAtlasContext): Boolean;
    procedure UpdatePrefix(const APrefix: string);
    procedure Requery(const AContext: TAtlasContext);
    procedure Close;
    function HandleKey(AKey: TAtlasNavigationKey): Boolean;
    procedure Select(APosition: Integer);
    procedure CommitSelected;
    procedure SelectChip(AChip: TAtlasChip);
    procedure SelectChipAt(AIndex: Integer);
    function ToggleFavorite(APosition: Integer; out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    function ToggleSelectedFavorite(out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    function CanRevealInaccessible: Boolean;
    function RevealInaccessible: Boolean;
    function SelectedItem(out AItem: TAtlasCompletionItem): Boolean;
    function CanCommitOnCharacter: Boolean;
    function NeedsQuery(const APrefix: string): Boolean;
    function SetMode: Boolean;
    property Active: Boolean read GetActive;
    property Visible: Boolean read GetVisible;
    property Empty: Boolean read GetEmpty;
    property Passive: Boolean read GetPassive;
    property Prefix: string read GetPrefix;
    property Options: TAtlasCompletionListOptions read GetOptions write SetOptions;
    property OnCommit: TAtlasCommitEvent read GetOnCommit write SetOnCommit;
    property OnInaccessible: TAtlasCommitEvent read GetOnInaccessible write SetOnInaccessible;
  end;

  /// <summary>Legt die leere Sammlung der Quellen an (Kompositionswurzel).</summary>
  TAtlasCompletionProvidersFactory = reference to function: IAtlasCompletionProviders;
  /// <summary>Legt den Ablauf einer Liste über AProvider an, gezeigt in AView (Kompositionswurzel).</summary>
  TAtlasCompletionControllerFactory = reference to function(const AProvider: IAtlasCompletionProvider;
    const AView: IAtlasCompletionView): IAtlasCompletionController;

  /// <summary>Platzhalter-Modus nach dem Einsetzen einer Vorlage (#51, TAtlasPlaceholderSession), ohne Editor.
  /// </summary>
  IAtlasPlaceholderSession = interface
    ['{A5166CDB-E1C0-4C95-91F8-66ABCBBD3933}']
    procedure Link(const AField: TAtlasPlaceholderField);
    function CurrentNumber: Integer;
    function Position: Integer;
    function Count: Integer;
    function Current: TAtlasPlaceholderField;
    function Fields: TArray<TAtlasPlaceholderField>;
    function FinalOffset: Integer;
    function Next: Boolean;
    procedure Previous;
    function Update(const ADocument: string): Boolean;
    function MirrorEdits: TAtlasPlaceholderEdits;
    procedure Applied(const AEdits: TAtlasPlaceholderEdits);
    function FieldText(const AField: TAtlasPlaceholderField): string;
    function GetText: string;
    property Text: string read GetText;
  end;

  /// <summary>Vervollständigung einer Editor-Sitzung, wie sie die Editor-Features des Moduls halten: Das Objekt
  /// stellt auch IAtlasEditorCompletion und IAtlasSnippetEditing bereit und legt die Liste erst beim ersten
  /// Gebrauch an. Nur im Hauptthread.</summary>
  IAtlasCompletionFeature = interface
    ['{FE9AD859-D68A-451B-ABA2-84D5BFDC8D4B}']
    /// <summary>Ist die Liste gerade offen? Legt nichts an.</summary>
    function Visible: Boolean;
    /// <summary>Bricht laufende Serveranfragen ab und wartet auf sie; vor dem Freigeben der Sitzung.</summary>
    procedure Shutdown;
    /// <summary>Gibt Liste, Popup und Quellen frei; danach legt das Objekt nichts mehr an.</summary>
    procedure Release;
  end;

  /// <summary>Legt die Vervollständigung der Sitzung an; AOpenSignature öffnet nach dem Übernehmen mit Klammern
  /// den Parameter-Hint (#430).</summary>
  TAtlasCompletionFeatureFactory = reference to function(const AOpenSignature: TProc): IAtlasCompletionFeature;

implementation

end.
