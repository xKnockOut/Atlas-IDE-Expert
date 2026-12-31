/// <summary>Verträge der Vervollständigung: Datenquellen, Senke, Ansicht, Ablauf der Liste und
/// Platzhalter-Modus.</summary>
/// <remarks>
/// Datenquelle der Vervollständigung (#408): Die Oberfläche (Popup, #410) kennt
/// nur IAtlasCompletionProvider und weiß nicht, woher die Einträge kommen.
/// Standardquelle ist der Atlas-Server; weitere Quellen
/// (Snippets #51, DelphiLSP #63, Testdaten) werden über TAtlasCompletionProviders
/// zusammengeführt. Die Daten (Kontext, Einträge, Details) stehen in
/// Atlas.Plugin.Completion.Contract.
///
/// Ablauf: Query kehrt sofort zurück. Die Quelle liefert ihre Einträge in
/// beliebig vielen Teilmengen über AddItems und meldet zum Schluss genau einmal
/// Complete, auch wenn sie nichts gefunden hat oder ein Fehler auftrat. Beides
/// darf aus jedem Thread kommen; die Oberfläche leitet es selbst in den
/// Hauptthread. Nach Cancel oder einem neuen Query ruft die Quelle die Senke
/// des alten Query nicht mehr auf.</remarks>
unit Atlas.IDE.Editor.Completion.Contract;

interface

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Completion.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Nimmt die nachgelieferten Details ADetails entgegen.</summary>
  TAtlasDetailsCallback = reference to procedure(const ADetails: TAtlasItemDetails);

  /// <summary>Quelle, die Details zu einem ihrer Einträge nachliefern kann.</summary>
  IAtlasCompletionResolver = interface
    ['{7D1E4A92-3B6C-4F8E-A5D0-9C2B81E6F347}']
    /// <summary>Fragt die Details zu AItem an; ACallback im Hauptthread, nur für die jüngste Anfrage.
    /// False, wenn die Quelle zu AItem nichts weiß.</summary>
    function Resolve(const AItem: TAtlasCompletionItem; const ACallback: TAtlasDetailsCallback): Boolean;
  end;

  /// <summary>Empfänger der Einträge eines Query; die Quelle ruft ihn aus jedem Thread.</summary>
  IAtlasCompletionSink = interface
    ['{5B0E6F3A-2C47-4D8E-9A1F-7E3C2B9D4A61}']
    /// <summary>Liefert eine Teilmenge der Einträge; beliebig oft vor Complete, aus jedem Thread.</summary>
    procedure AddItems(const AItems: TAtlasCompletionItems);
    /// <summary>Die Liste ist gekürzt (LSP isIncomplete): Beim Weitertippen neu fragen (#431).
    /// Vor Complete aufzurufen.</summary>
    procedure MarkIncomplete;
    /// <summary>Hinweis bei unvollständigem Code (#457), nur wenn nicht sicher; vor Complete aufzurufen.</summary>
    procedure MarkSyntax(const ANotice: TAtlasSyntaxNotice);
    /// <summary>Die Quelle ist fertig; genau einmal je Query.</summary>
    procedure Complete;
  end;

  /// <summary>Datenquelle der Vervollständigung (#408).</summary>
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
    /// <summary>Name der Quelle für Sicherung und Protokoll.</summary>
    function ProviderName: string;
  end;

  TAtlasChip = Atlas.Plugin.Completion.Contract.TAtlasChip;

  TAtlasChipCounts = Atlas.Plugin.Completion.Contract.TAtlasChipCounts;

  /// <summary>Anzeige der Liste; umgesetzt von Atlas.IDE.Editor.Completion.Hosting.PopupView bzw. von Tests.</summary>
  IAtlasCompletionView = interface
    ['{8D2F4B61-3E9A-4C57-A1D0-6B7E2F9C3A15}']
    /// <summary>Zeigt bzw. aktualisiert die Liste. AOrder: Indizes in AItems in Anzeigereihenfolge;
    /// ASelected: Position in AOrder; APattern: getippter Anfang, zum Hervorheben der Treffer.</summary>
    procedure ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>; ASelected: Integer;
      const APattern: string);
    /// <summary>Blendet die Liste aus.</summary>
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
    /// <summary>Meldet AProvider als weitere Quelle an.</summary>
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
    /// <summary>Lesezugriff für Active.</summary>
    function GetActive: Boolean;
    /// <summary>Lesezugriff für Visible.</summary>
    function GetVisible: Boolean;
    /// <summary>Lesezugriff für Empty.</summary>
    function GetEmpty: Boolean;
    /// <summary>Lesezugriff für Passive.</summary>
    function GetPassive: Boolean;
    /// <summary>Lesezugriff für Prefix.</summary>
    function GetPrefix: string;
    /// <summary>Lesezugriff für Options.</summary>
    function GetOptions: TAtlasCompletionListOptions;
    /// <summary>Schreibzugriff für Options.</summary>
    procedure SetOptions(const AValue: TAtlasCompletionListOptions);
    /// <summary>Lesezugriff für OnCommit.</summary>
    function GetOnCommit: TAtlasCommitEvent;
    /// <summary>Schreibzugriff für OnCommit.</summary>
    procedure SetOnCommit(const AValue: TAtlasCommitEvent);
    /// <summary>Lesezugriff für OnInaccessible.</summary>
    function GetOnInaccessible: TAtlasCommitEvent;
    /// <summary>Schreibzugriff für OnInaccessible.</summary>
    procedure SetOnInaccessible(const AValue: TAtlasCommitEvent);
    /// <summary>Neue Liste für AContext.</summary>
    procedure Start(const AContext: TAtlasContext);
    /// <summary>Wurde die Liste an diesem Wort gerade mit Esc geschlossen?</summary>
    function Dismissed(const AContext: TAtlasContext): Boolean;
    /// <summary>Filtert die Liste nach dem neuen Präfix APrefix, ohne die Quellen erneut zu fragen.</summary>
    procedure UpdatePrefix(const APrefix: string);
    /// <summary>Fragt die Quellen für AContext neu und behält die offene Liste bei.</summary>
    procedure Requery(const AContext: TAtlasContext);
    /// <summary>Schließt die Liste und bricht den laufenden Query ab.</summary>
    procedure Close;
    /// <summary>Wertet eine Navigationstaste aus; True, wenn die Liste sie verbraucht hat.</summary>
    function HandleKey(AKey: TAtlasNavigationKey): Boolean;
    /// <summary>Wählt den Eintrag an Position APosition der Anzeige.</summary>
    procedure Select(APosition: Integer);
    /// <summary>Übernimmt den gewählten Eintrag (OnCommit).</summary>
    procedure CommitSelected;
    /// <summary>Filtert die Liste auf den Chip AChip.</summary>
    procedure SelectChip(AChip: TAtlasChip);
    /// <summary>Wählt den Chip an Index AIndex der Leiste.</summary>
    procedure SelectChipAt(AIndex: Integer);
    /// <summary>Schaltet den Favoriten-Status des Eintrags an APosition um; AItem ist der Eintrag.</summary>
    function ToggleFavorite(APosition: Integer; out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    /// <summary>Schaltet den Favoriten-Status des gewählten Eintrags um; AItem ist der Eintrag.</summary>
    function ToggleSelectedFavorite(out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    /// <summary>Gibt es nur wegen der Sichtbarkeit fehlende Treffer, die sich zeigen lassen (#2108)?</summary>
    function CanRevealInaccessible: Boolean;
    /// <summary>Zeigt die nur wegen der Sichtbarkeit fehlenden Treffer; False, wenn es keine gibt.</summary>
    function RevealInaccessible: Boolean;
    /// <summary>Gewählter Eintrag in AItem; False ohne Auswahl.</summary>
    function SelectedItem(out AItem: TAtlasCompletionItem): Boolean;
    /// <summary>Darf ein getipptes Commit-Zeichen (#429) den gewählten Eintrag übernehmen?</summary>
    function CanCommitOnCharacter: Boolean;
    /// <summary>Muss für APrefix neu gefragt statt lokal gefiltert werden (Liste gekürzt oder anderes Präfix der
    /// Anfrage, #616)?</summary>
    function NeedsQuery(const APrefix: string): Boolean;
    /// <summary>Ist die Liste im Mengenmodus (#448), mit Kontrollkästchen statt einfacher Auswahl?</summary>
    function SetMode: Boolean;
    /// <summary>Ist eine Vervollständigung gestartet und noch nicht geschlossen?</summary>
    property Active: Boolean read GetActive;
    /// <summary>Ist die Liste offen und hat Treffer?</summary>
    property Visible: Boolean read GetVisible;
    /// <summary>Zeigt die Liste den leeren Zustand (keine Treffer)?</summary>
    property Empty: Boolean read GetEmpty;
    /// <summary>Ist nichts gewählt, weil nur Deklarationen eines unbekannten Namens passen (#471)? Enter gehört dann
    /// dem Editor.</summary>
    property Passive: Boolean read GetPassive;
    /// <summary>Getippter Anfang des Worts, nach dem gefiltert wird.</summary>
    property Prefix: string read GetPrefix;
    /// <summary>Einstellungen der Liste, vor dem Öffnen zu setzen.</summary>
    property Options: TAtlasCompletionListOptions read GetOptions write SetOptions;
    /// <summary>Aufruf beim Übernehmen eines Eintrags.</summary>
    property OnCommit: TAtlasCommitEvent read GetOnCommit write SetOnCommit;
    /// <summary>Aufruf bei Enter auf einem nur wegen der Sichtbarkeit fehlenden Mitglied (#2108).</summary>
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
    /// <summary>Verknüpft den weiteren Platzhalter AField außerhalb der Vorlage (#473) mit den gleich
    /// nummerierten.</summary>
    procedure Link(const AField: TAtlasPlaceholderField);
    /// <summary>Nummer des aktuellen Platzhalters.</summary>
    function CurrentNumber: Integer;
    /// <summary>Stelle des aktuellen Platzhalters ab 1, für die Fußzeile.</summary>
    function Position: Integer;
    /// <summary>Zahl der nummerierten Platzhalter, für die Fußzeile.</summary>
    function Count: Integer;
    /// <summary>Aktueller Platzhalter.</summary>
    function Current: TAtlasPlaceholderField;
    /// <summary>Alle Platzhalter mit ihrer Lage im Dokument.</summary>
    function Fields: TArray<TAtlasPlaceholderField>;
    /// <summary>Offset der Endposition ($0 bzw. Ende der Vorlage).</summary>
    function FinalOffset: Integer;
    /// <summary>Springt zum nächsten Platzhalter; False, wenn danach nur noch die Endposition kommt.</summary>
    function Next: Boolean;
    /// <summary>Springt zum vorigen Platzhalter; am ersten bleibt der Cursor dort.</summary>
    procedure Previous;
    /// <summary>Übernimmt den geänderten Text ADocument; False, wenn die Änderung außerhalb der aktuellen Platzhalter
    /// liegt.</summary>
    function Update(const ADocument: string): Boolean;
    /// <summary>Änderungen, die verknüpfte Platzhalter an den Text des aktuellen angleichen.</summary>
    function MirrorEdits: TAtlasPlaceholderEdits;
    /// <summary>Die Änderungen AEdits aus MirrorEdits sind geschrieben; verschiebt die Platzhalter
    /// entsprechend.</summary>
    procedure Applied(const AEdits: TAtlasPlaceholderEdits);
    /// <summary>Text des Platzhalters AField im aktuellen Dokument.</summary>
    function FieldText(const AField: TAtlasPlaceholderField): string;
    /// <summary>Lesezugriff für Text.</summary>
    function GetText: string;
    /// <summary>Dokumenttext, auf den sich die Lage der Platzhalter bezieht.</summary>
    property Text: string read GetText;
  end;

  /// <summary>Quelle der Liste in Eingabefeldern; AHistory liefert den Verlauf der letzten Anfrage (auch im
  /// Hintergrund), ACaption beschriftet ihn.</summary>
  TAtlasExpressionProviderFactory = reference to function(const AHistory: TFunc<TArray<string>>;
    const ACaption: string): IAtlasCompletionProvider;

  /// <summary>Popup der Vervollständigung für ein Eingabefeld außerhalb des Editors (#538). Nur im
  /// Hauptthread.</summary>
  IAtlasExpressionPopup = interface
    ['{4C8F1B60-E35A-4D27-9B71-0A6E2D94C5F8}']
    /// <summary>Das Popup als Ansicht des Ablaufs.</summary>
    function View: IAtlasCompletionView;
    /// <summary>Position der Anzeige gewählt (AOnSelect) bzw. mit der Maus übernommen (AOnAccept).</summary>
    procedure Connect(const AOnSelect, AOnAccept: TProc<Integer>);
    /// <summary>Unter AAnchor (Bildschirm) zeigen, Breiten nach den Einstellungen.</summary>
    procedure Place(const AAnchor: TRect);
  end;

  /// <summary>Legt das Popup für Eingabefelder an.</summary>
  TAtlasExpressionPopupFactory = reference to function: IAtlasExpressionPopup;

  /// <summary>Vervollständigung einer Editor-Sitzung für die Editor-Features des Moduls und die Adapters, die sie
  /// anderen anbieten (Atlas.IDE.Editor.Completion.Adapters.Editor); legt die Liste erst beim ersten Gebrauch an.
  /// Nur im Hauptthread.</summary>
  IAtlasCompletionFeature = interface
    ['{FE9AD859-D68A-451B-ABA2-84D5BFDC8D4B}']
    /// <summary>Ist die Liste gerade offen? Legt nichts an.</summary>
    function Visible: Boolean;
    /// <summary>Öffnet die Liste im oberen Editor; AAutomatic: beim Tippen statt von Hand. False, wenn sie nicht
    /// geöffnet wurde.</summary>
    function Open(AAutomatic: Boolean): Boolean;
    /// <summary>Laufen Platzhalter eines übernommenen Eintrags? Legt nichts an.</summary>
    function PlaceholdersActive: Boolean;
    /// <summary>Wartet ein Vorschlag nach dem Übernehmen auf das nächste Zeichen?</summary>
    function GuardPending: Boolean;
    /// <summary>Setzt ASnippet an der Schreibmarke ein, wenn der obere Editor AFileName zeigt.</summary>
    procedure InsertSnippet(const AFileName: string; const ASnippet: TAtlasSnippet);
    /// <summary>Platzhalter-Modus für schon eingesetzten Text AExpansion ab Zeichen AOffset, wenn der obere Editor
    /// AFileName zeigt; ABefore: Dokument vor dem Einsetzen.</summary>
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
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
