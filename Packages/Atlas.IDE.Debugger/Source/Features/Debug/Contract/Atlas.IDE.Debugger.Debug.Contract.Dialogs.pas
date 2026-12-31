/// <summary>Vervollständigung in den Debugger-Dialogen und Verlauf der Ausdrücke je Projekt als Vertrag für das
/// Hosting.</summary>
/// <remarks>
/// Vervollständigung in den Debugger-Dialogen (#538) und Verlauf der Ausdrücke je Projekt als Vertrag zwischen Logik
/// und Hosting (#3093): Dialog und Feld, Eingaben im Feld, IAtlasExpressionHistory. Umgesetzt in
/// Atlas.IDE.Debugger.Debug.Internals.DialogCompletion und .DialogInput; das Hosting erreicht diese Logik über
/// TAtlasDebugDialogsLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Dialogs;

interface

uses
  System.Types;

const
  /// <summary>Einträge je Projekt im Verlauf der Dialoge.</summary>
  cAtlasExpressionHistoryLimit = 20;

{$SCOPEDENUMS ON}

type
  TAtlasDebugDialog = (None, Evaluate, Watch, Breakpoint);

  TAtlasDebugField = (None, Expression, Condition, LogExpression, FileName, LineNumber);

  /// <summary>Sichtbares Label im Container des Felds: Beschriftung und Lage.</summary>
  TAtlasDialogLabel = record
    Caption: string;
    Bounds: TRect;
    /// <summary>Beschriftung ACaption eines Dialogs mit ihrem Rechteck ABounds (Bildschirmkoordinaten).</summary>
    class function Create(const ACaption: string; const ABounds: TRect): TAtlasDialogLabel; static;
  end;

  TAtlasDialogLabels = TArray<TAtlasDialogLabel>;

  /// <summary>Offene Liste nach einer Eingabe: schließen, neu fragen oder nur das Präfix nachführen.</summary>
  TAtlasDialogFollow = (Close, Query, UpdatePrefix);

  /// <summary>Zustand beim Druck einer Taste im verfolgten Feld.</summary>
  TAtlasDialogKeyInput = record
    /// <summary>Feld verfolgt, hat den Fokus und die Vervollständigung ist an.</summary>
    Tracked: Boolean;
    /// <summary>Leertaste mit Strg (ohne weitere Umschalter).</summary>
    CtrlSpace: Boolean;
    /// <summary>Ohne Umschalttasten.</summary>
    Plain: Boolean;
    /// <summary>Taste bewegt bzw. bestätigt in der Liste.</summary>
    Navigation: Boolean;
    /// <summary>Pfeil nach unten.</summary>
    Down: Boolean;
    ListVisible: Boolean;
    ListActive: Boolean;
    /// <summary>Eingabefeld des Fensters „Auswerten“ mit eigenem Verlauf.</summary>
    OwnField: Boolean;
    FieldEmpty: Boolean;
  end;

  /// <summary>Auswahl im Feld beim Übernehmen: ersetzt wird SelStart bis SelStop, danach steht die Schreibmarke
  /// auf Caret.</summary>
  TAtlasDialogCommit = record
    SelStart: Integer;
    SelStop: Integer;
    Caret: Integer;
  end;

  /// <summary>Die letzten Ausdrücke (bzw. Texte) je Projekt, neuester zuerst, ohne Doppelte.</summary>
  IAtlasExpressionHistory = interface
    /// <summary>Lesezugriff für Limit.</summary>
    ['{DF90E45F-FC50-45B4-9317-96E6A6FBD1B3}']
    function GetLimit: Integer;
    /// <summary>AExpression (getrimmt) zuerst; ein gleicher Eintrag rückt nach vorn. Leer bleibt weg.
    /// True, wenn sich etwas geändert hat.</summary>
    function Add(const AProject, AExpression: string): Boolean;
    /// <summary>Neuester zuerst.</summary>
    function Items(const AProject: string): TArray<string>;
    /// <summary>AExpression (getrimmt) entfernen; True, wenn es ihn gab.</summary>
    function Remove(const AProject, AExpression: string): Boolean;
    /// <summary>Vergisst alle Ausdrücke aller Projekte.</summary>
    procedure Clear;
    /// <summary>Liest AText; False bei ungültigem JSON oder falscher Form (dann leer).</summary>
    function LoadFromText(const AText: string): Boolean;
    /// <summary>Verlauf als JSON-Text zum Speichern.</summary>
    function ToText: string;
    /// <summary>Höchstens so viele Einträge je Projekt.</summary>
    property Limit: Integer read GetLimit;
  end;

  /// <summary>Dialog zu Fensterklasse und Titel.</summary>
  TAtlasDebugDialogOf = reference to function(const AClassName, ACaption: string): TAtlasDebugDialog;
  /// <summary>Feld zur Beschriftung ALabel in ADialog.</summary>
  TAtlasDebugFieldOf = reference to function(ADialog: TAtlasDebugDialog; const ALabel: string): TAtlasDebugField;
  /// <summary>Feld, in dem Atlas vervollständigt.</summary>
  TAtlasDebugFieldTest = reference to function(AField: TAtlasDebugField): Boolean;
  /// <summary>Zeile (0-basiert) aus einem Text; -1 ohne Zahl ab 1.</summary>
  TAtlasDialogLineOf = reference to function(const ALineText: string): Integer;
  /// <summary>Bezeichner vor ACaret (0-basiert) in AText.</summary>
  TAtlasDialogPrefixAt = reference to function(const AText: string; ACaret: Integer): string;
  /// <summary>Geht die Liste nach der Änderung von AOld zu ANew von selbst auf?</summary>
  TAtlasDialogOpensAfter = reference to function(const AOld, ANew: string; ACaret: Integer): Boolean;
  /// <summary>Beschriftung des nächsten Labels links bzw. über AOwn; '' ohne.</summary>
  TAtlasDialogNearestLabel = reference to function(const ALabels: TAtlasDialogLabels; const AOwn: TRect): string;
  /// <summary>Ist der ganze, nicht leere Text markiert?</summary>
  TAtlasDialogAllSelected = reference to function(const AText: string; AStart, AStop: Integer): Boolean;
  /// <summary>Steht vor dem Wort APrefix an ACharacter ein „.“?</summary>
  TAtlasDialogMemberTrigger = reference to function(const AText: string; ACharacter: Integer;
    const APrefix: string): Boolean;
  /// <summary>Was die offene Liste nach einer Eingabe tut.</summary>
  TAtlasDialogFollowOf = reference to function(AHistoryMode, ASameWord, ANeedsQuery: Boolean): TAtlasDialogFollow;
  /// <summary>Übernimmt Atlas die Taste?</summary>
  TAtlasDialogWantsKey = reference to function(const AInput: TAtlasDialogKeyInput): Boolean;
  /// <summary>Bereich und Schreibmarke für AInsert.</summary>
  TAtlasDialogCommitOf = reference to function(const AText: string; ACaret, AWordStart: Integer;
    const AInsert: string; AHistoryMode: Boolean): TAtlasDialogCommit;
  /// <summary>Neuer, leerer Verlauf mit höchstens ALimit Einträgen je Projekt.</summary>
  TAtlasExpressionHistoryFactory = reference to function(ALimit: Integer): IAtlasExpressionHistory;

  /// <summary>Logik der Debugger-Dialoge und des Verlaufs für das Hosting.</summary>
  TAtlasDebugDialogsLogic = record
    DialogOf: TAtlasDebugDialogOf;
    FieldOf: TAtlasDebugFieldOf;
    Completes: TAtlasDebugFieldTest;
    ScopeLine: TAtlasDialogLineOf;
    PrefixAt: TAtlasDialogPrefixAt;
    OpensAfter: TAtlasDialogOpensAfter;
    NearestLabel: TAtlasDialogNearestLabel;
    AllSelected: TAtlasDialogAllSelected;
    MemberTrigger: TAtlasDialogMemberTrigger;
    Follow: TAtlasDialogFollowOf;
    WantsKey: TAtlasDialogWantsKey;
    Commit: TAtlasDialogCommitOf;
    NewHistory: TAtlasExpressionHistoryFactory;
  end;

{$SCOPEDENUMS OFF}

implementation

{ TAtlasDialogLabel }

class function TAtlasDialogLabel.Create(const ACaption: string; const ABounds: TRect): TAtlasDialogLabel;
begin
  Result.Caption := ACaption;
  Result.Bounds := ABounds;
end;

end.
