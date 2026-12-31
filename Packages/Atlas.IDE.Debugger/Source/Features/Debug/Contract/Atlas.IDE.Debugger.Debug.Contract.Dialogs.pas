/// <summary>Vervollständigung in den Debugger-Dialogen und Verlauf der Ausdrücke je Projekt als Vertrag für das
/// Hosting.</summary>
/// <remarks>
/// Vervollständigung in den Debugger-Dialogen (#538) und Verlauf der Ausdrücke je Projekt als Vertrag zwischen Logik
/// und Hosting (#3093): Dialog und Feld, Eingaben im Feld, IAtlasExpressionHistory. Umgesetzt in
/// Atlas.IDE.Debugger.Debug.Internals.DialogCompletion und .DialogInput; das Hosting erreicht diese Logik über
/// IAtlasDebugDialogsLogic (TAtlasDebugDialogsSlot in Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic).
/// Dazu die Dateien des Benutzers unter %LOCALAPPDATA%\Atlas, in denen die Teile des Debuggers sich etwas je Projekt
/// merken: IAtlasDebugUserFile für beliebigen Text, IAtlasExpressionStore für einen Verlauf mit seiner Datei
/// (.Internals.UserFile und .ExpressionStore).</remarks>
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
    ['{DF90E45F-FC50-45B4-9317-96E6A6FBD1B3}']
    /// <summary>Lesezugriff für Limit.</summary>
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

  /// <summary>Übernimmt den Text einer Datei; False, wenn er unbrauchbar ist.</summary>
  TAtlasDebugFileRead = reference to function(const AText: string): Boolean;

  /// <summary>Datei des Benutzers unter %LOCALAPPDATA%\Atlas. Ist sie beim Laden gesperrt, bleibt sie, wie sie ist. Nur
  /// im Hauptthread.</summary>
  IAtlasDebugUserFile = interface
    ['{70E07DDE-966A-4034-9367-01D06F988335}']
    /// <summary>Liest die Datei und gibt ihren Text an ARead, wenn es sie gibt. AWhat benennt sie im Protokoll, ohne
    /// Pfad.</summary>
    procedure Load(const AWhat: string; const ARead: TAtlasDebugFileRead);
    /// <summary>Darf Atlas die Datei schreiben? False vor Load und wenn sie dabei gesperrt war.</summary>
    function Writable: Boolean;
    /// <summary>Schreibt AText, wenn Writable; ein Fehler steht nur im Protokoll.</summary>
    procedure Save(const AWhat, AText: string);
  end;

  /// <summary>Verlauf je Projekt mit seiner Datei: Änderungen stehen sofort darin. Nur im Hauptthread.</summary>
  IAtlasExpressionStore = interface
    ['{91A89472-56FD-4383-833C-587833F9A42F}']
    /// <summary>Liest die Datei beim ersten Aufruf. Ist sie gesperrt, bleibt der Verlauf leer und wird nicht
    /// geschrieben.</summary>
    procedure Load;
    /// <summary>Einträge von AProject, neuester zuerst; leer vor Load.</summary>
    function Items(const AProject: string): TArray<string>;
    /// <summary>AExpression in AProject nach vorn; lädt vorher.</summary>
    procedure Add(const AProject, AExpression: string);
    /// <summary>AExpression aus AProject entfernen; lädt vorher.</summary>
    procedure Remove(const AProject, AExpression: string);
    /// <summary>Ersetzt die Einträge von AProject durch AList (ältester zuerst); lädt vorher.</summary>
    procedure Replace(const AProject: string; const AList: TArray<string>);
  end;

  /// <summary>Logik der Debugger-Dialoge und des Verlaufs für das Hosting.</summary>
  IAtlasDebugDialogsLogic = interface
    ['{2B23C1DB-4E9D-40C5-BB3A-2B8010A7EE1D}']
    /// <summary>Dialog zu Fensterklasse und Titel.</summary>
    function DialogOf(const AClassName, ACaption: string): TAtlasDebugDialog;
    /// <summary>Feld zur Beschriftung ALabel in ADialog.</summary>
    function FieldOf(ADialog: TAtlasDebugDialog; const ALabel: string): TAtlasDebugField;
    /// <summary>Feld, in dem Atlas vervollständigt.</summary>
    function Completes(AField: TAtlasDebugField): Boolean;
    /// <summary>Zeile (0-basiert) aus einem Text; -1 ohne Zahl ab 1.</summary>
    function ScopeLine(const ALineText: string): Integer;
    /// <summary>Bezeichner vor ACaret (0-basiert) in AText.</summary>
    function PrefixAt(const AText: string; ACaret: Integer): string;
    /// <summary>Geht die Liste nach der Änderung von AOld zu ANew von selbst auf?</summary>
    function OpensAfter(const AOld, ANew: string; ACaret: Integer): Boolean;
    /// <summary>Beschriftung des nächsten Labels links bzw. über AOwn; '' ohne.</summary>
    function NearestLabel(const ALabels: TAtlasDialogLabels; const AOwn: TRect): string;
    /// <summary>Ist der ganze, nicht leere Text markiert?</summary>
    function AllSelected(const AText: string; AStart, AStop: Integer): Boolean;
    /// <summary>Steht vor dem Wort APrefix an ACharacter ein „.“?</summary>
    function MemberTrigger(const AText: string; ACharacter: Integer; const APrefix: string): Boolean;
    /// <summary>Was die offene Liste nach einer Eingabe tut.</summary>
    function Follow(AHistoryMode, ASameWord, ANeedsQuery: Boolean): TAtlasDialogFollow;
    /// <summary>Übernimmt Atlas die Taste?</summary>
    function WantsKey(const AInput: TAtlasDialogKeyInput): Boolean;
    /// <summary>Bereich und Schreibmarke für AInsert.</summary>
    function Commit(const AText: string; ACaret, AWordStart: Integer; const AInsert: string;
      AHistoryMode: Boolean): TAtlasDialogCommit;
    /// <summary>Neuer, leerer Verlauf mit höchstens ALimit Einträgen je Projekt.</summary>
    function NewHistory(ALimit: Integer): IAtlasExpressionHistory;
    /// <summary>Datei AFileName unter %LOCALAPPDATA%\Atlas, noch nicht gelesen.</summary>
    function NewUserFile(const AFileName: string): IAtlasDebugUserFile;
    /// <summary>Verlauf mit höchstens ALimit Einträgen je Projekt in der Datei AFileName unter %LOCALAPPDATA%\Atlas;
    /// AWhat benennt sie im Protokoll. Gelesen wird sie erst mit Load.</summary>
    function NewStore(const AFileName, AWhat: string; ALimit: Integer): IAtlasExpressionStore;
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
