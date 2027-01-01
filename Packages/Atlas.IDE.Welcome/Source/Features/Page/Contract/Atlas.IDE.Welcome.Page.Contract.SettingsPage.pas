/// <summary>Regeln und Tabelle „Eigene Kacheln“ für den Abschnitt „Willkommensseite“ im Optionsdialog.</summary>
/// <remarks>
/// Den Abschnitt (Atlas.IDE.Welcome.Page.Hosting.SettingsSection) legt die Shell je Optionsseite neu an und reicht ihm
/// TAtlasWelcomeSettingsRules herein. Die Tabelle hat einen Zustand und gehört genau einer Optionsseite, die übrigen
/// Regeln haben keinen.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.SettingsPage;

{$SCOPEDENUMS ON}

interface

uses
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  /// <summary>Was die Tabelle gerade einschränkt: nichts, gespeicherte Kacheln nicht lesbar (kein JSON-Array), mehr
  /// eingeschaltete Kacheln als die Seite zeigt, keine weitere persönliche Kachel möglich, gewählte Kachel aus der
  /// .atlas.</summary>
  TAtlasOwnTileNote = (None, Unreadable, TooManyShown, Full, Team);

  /// <summary>Tabelle „Eigene Kacheln“ der Optionsseite: Zeilen, Auswahl und was die Knöpfe tun.</summary>
  IAtlasOwnTileTable = interface
    ['{C7E2F0B4-58A3-4D19-8E6B-91F4D3A07C52}']
    /// <summary>Lesezugriff von Rows.</summary>
    function GetRows: TArray<TAtlasOwnTile>;
    /// <summary>Lesezugriff von Selected.</summary>
    function GetSelected: Integer;
    /// <summary>Schreibzugriff von Selected: begrenzt auf die vorhandenen Zeilen, mit Zeilen nie ohne Auswahl.
    /// </summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>Lesezugriff von PersonalJson: ohne Änderung der gelesene Text.</summary>
    function GetPersonalJson: string;
    /// <summary>Lesezugriff von Hidden.</summary>
    function GetHidden: string;
    /// <summary>Zeilen aus den JSON-Texten APersonal (Einstellungen) und ATeam (.atlas) und der Liste AHidden der
    /// ausgeblendeten Kacheln der .atlas; gewählt ist danach die erste Zeile.</summary>
    procedure Load(const APersonal, ATeam, AHidden: string);
    /// <summary>Vorgabe für eine neue persönliche Kachel; in der Tabelle steht sie erst nach Add.</summary>
    function NewTile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile;
    /// <summary>ATile hinter die persönlichen Kacheln stellen und wählen; False, wenn keine mehr hineinpasst.
    /// </summary>
    function Add(const ATile: TAtlasOwnTile): Boolean;
    /// <summary>Persönliche Kopie der gewählten Zeile mit dem Titel ATitle: hinter dem Original, bei einer Kachel
    /// der .atlas hinter den persönlichen. False ohne Auswahl oder wenn keine mehr hineinpasst.</summary>
    function Duplicate(const ATitle: string): Boolean;
    /// <summary>Angaben der gewählten persönlichen Kachel durch ATile ersetzen; Kennung und Herkunft bleiben.
    /// </summary>
    procedure Replace(const ATile: TAtlasOwnTile);
    /// <summary>Gewählte persönliche Kachel entfernen; gewählt ist danach die nächste Zeile.</summary>
    procedure Remove;
    /// <summary>Gewählte persönliche Kachel um ADelta Zeilen verschieben (-1 nach oben, 1 nach unten).</summary>
    procedure MoveBy(ADelta: Integer);
    /// <summary>Geht MoveBy(ADelta)?</summary>
    function CanMove(ADelta: Integer): Boolean;
    /// <summary>Passt noch eine persönliche Kachel hinein, und lässt sich der gespeicherte Text ergänzen?</summary>
    function CanAdd: Boolean;
    /// <summary>Ist die gewählte Zeile persönlich, also änderbar?</summary>
    function Editable: Boolean;
    /// <summary>Zeigt die Seite Zeile AIndex, soweit es an ihr liegt (ohne die Höchstzahl)?</summary>
    function IsShown(AIndex: Integer): Boolean;
    /// <summary>Zeile AIndex zeigen oder nicht. Eine in der .atlas abgeschaltete Kachel bleibt aus.</summary>
    procedure Show(AIndex: Integer; AShow: Boolean);
    /// <summary>Ist die Kachel mit der Kennung AId auf der Seite eingeblendet? Wie TAtlasOwnTileSettings.IsOn: True
    /// auch für unbekannte; eine der .atlas zählt nach der Liste Hidden, auch wenn die Datei sie abschaltet.</summary>
    function IsTileOn(const AId: string): Boolean;
    /// <summary>Kachel AId ein- oder ausblenden, wie TAtlasOwnTileSettings.WithShown. Eine der .atlas muss dazu nicht
    /// in der Tabelle stehen: Layouts gelten für alle Projekte.</summary>
    procedure SwitchTile(const AId: string; AOn: Boolean);
    /// <summary>Was die Tabelle gerade einschränkt; das Wichtigere zuerst.</summary>
    function Note: TAtlasOwnTileNote;
    /// <summary>Alle Zeilen, die persönlichen zuerst.</summary>
    property Rows: TArray<TAtlasOwnTile> read GetRows;
    /// <summary>Gewählte Zeile, -1 ohne Zeilen.</summary>
    property Selected: Integer read GetSelected write SetSelected;
    /// <summary>Persönliche Kacheln für die Einstellungen.</summary>
    property PersonalJson: string read GetPersonalJson;
    /// <summary>Ausgeblendete Kacheln der .atlas für die Einstellungen.</summary>
    property Hidden: string read GetHidden;
  end;

  /// <summary>Registry-Name der Einstellung, die den Bereich AId zeigt; '' für unbekannte Bereiche.</summary>
  TAtlasWelcomeSettingOf = reference to function(const AId: string): string;

  /// <summary>Regeln und Tabelle einer Optionsseite.</summary>
  TAtlasWelcomeSettingsRules = record
    /// <summary>Layouts lesen, schreiben und ändern.</summary>
    Layouts: IAtlasWelcomeLayoutRules;
    /// <summary>Spalten eines Layouts.</summary>
    Board: IAtlasWelcomeBoardRules;
    /// <summary>Reihen des Projektverlaufs in der Einstellung.</summary>
    Trends: IAtlasTrendRules;
    /// <summary>Knöpfe der Schnellaktionen und Programm der Konsole in den Einstellungen.</summary>
    QuickActions: IAtlasQuickActionStepRules;
    /// <summary>Tabelle „Eigene Kacheln“, neu für diese Optionsseite.</summary>
    OwnTiles: IAtlasOwnTileTable;
    /// <summary>Einstellung, die einen Bereich zeigt.</summary>
    SettingOf: TAtlasWelcomeSettingOf;
  end;

implementation

end.
