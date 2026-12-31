/// <summary>Vertrag des Formularvergleichs: Änderungen zweier Fassungen eines Formulars, Zeilen der Liste und die
/// Dienste der IDE.</summary>
/// <remarks>
/// Vertrag des Formularvergleichs (#2583): die Änderungen, die der Server zwischen zwei Fassungen einer Formulardatei
/// findet (atlas.server.compareForms), die Zeilen der Liste mit zusammengefassten Positionen und die Dienste, die die
/// Shell hereinreicht (Austausch mit dem Server, Serverbefehl, aktuelles Formular, Fassung aus der
/// Versionsverwaltung, Auswahl im Designer).
/// </remarks>
unit Atlas.IDE.VersionControl.FormCompare.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung, in der Reihenfolge der Namen im Protokoll.</summary>
  TAtlasFormChangeKind = (Added, Removed, Renamed, Moved, TypeChanged, PropertyAdded, PropertyRemoved,
    PropertyChanged);
  /// <summary>Stand des Fensters: ohne Formular, es wird verglichen, Ergebnis da, gescheitert.</summary>
  TAtlasFormCompareState = (Empty, Loading, Ready, Failed, Unreadable);
  /// <summary>Zeile der Liste: eine Änderung, die zusammengefassten Positionen einer Komponente oder, aufgeklappt,
  /// eine davon.</summary>
  TAtlasFormRowKind = (Change, Group, Position);
  /// <summary>Warum es eine Fassung nicht gibt, wenn die Versionsverwaltung geantwortet hat: Sie konnte sie nicht
  /// lesen, es gibt den Stand nicht (Branch, Revision) oder das Formular fehlt in diesem Stand.</summary>
  TAtlasFormVersionGap = (Unread, UnknownBase, FileMissing);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Änderung zwischen den Fassungen.</summary>
  TAtlasFormChange = record
    Kind: TAtlasFormChangeKind;
    /// <summary>Name in der neuen Fassung (bei Removed in der alten), in Rahmen mit dem Rahmen davor
    /// (Frame1.Button1).</summary>
    Component: string;
    /// <summary>Klasse der Komponente, z. B. TButton.</summary>
    TypeName: string;
    /// <summary>Name der Eltern; '' beim Formular.</summary>
    Parent: string;
    /// <summary>Eigenschaft, in Kollektionen mit Index (Columns[2].Width); '' bei Änderungen der Komponente.
    /// </summary>
    PropertyName: string;
    /// <summary>Wert, Name oder Eltern vorher.</summary>
    OldValue: string;
    /// <summary>Wert, Name oder Eltern nachher.</summary>
    NewValue: string;
    /// <summary>Geerbtes Objekt (inherited): gespeichert sind nur Abweichungen vom Vorfahr.</summary>
    IsInherited: Boolean;
    /// <summary>Ereigniszuordnung wie OnClick.</summary>
    IsEvent: Boolean;
    /// <summary>Reine Position oder Größe (Left, Top, Width, Height ...).</summary>
    IsPosition: Boolean;
    /// <summary>Binärdaten; dann stehen die Größen in OldSize und NewSize.</summary>
    IsData: Boolean;
    /// <summary>Größe der Binärdaten vorher in Bytes.</summary>
    OldSize: Int64;
    /// <summary>Größe der Binärdaten nachher in Bytes.</summary>
    NewSize: Int64;
  end;
  /// <summary>Änderungen in der Reihenfolge des Servers.</summary>
  TAtlasFormChanges = TArray<TAtlasFormChange>;

  /// <summary>Zeile der Liste.</summary>
  TAtlasFormCompareRow = record
    Kind: TAtlasFormRowKind;
    /// <summary>Die Änderung; bei Group die erste Position der Komponente.</summary>
    Change: TAtlasFormChange;
    /// <summary>Group: Zahl der zusammengefassten Positionen, sonst 0.</summary>
    Count: Integer;
    /// <summary>Group: die zusammengefassten Positionen, bei einer Suche nur die gefundenen; sonst leer.</summary>
    Positions: TAtlasFormChanges;
    /// <summary>Group: Sind die Positionen aufgeklappt?</summary>
    Expanded: Boolean;
  end;
  /// <summary>Zeilen der Liste von oben nach unten.</summary>
  TAtlasFormCompareRows = TArray<TAtlasFormCompareRow>;

  /// <summary>Fassung eines Formulars aus der Versionsverwaltung.</summary>
  TAtlasFormVersion = record
    /// <summary>Ok oder der Grund, warum es die Fassung nicht gibt.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Genauerer Grund bei Outcome Failed.</summary>
    Gap: TAtlasFormVersionGap;
    /// <summary>Inhalt der Datei bei Ok.</summary>
    Content: TBytes;
  end;
  /// <summary>Liest Fassungen eines Formulars aus der Versionsverwaltung. Startet Prozesse, nur im Hintergrund.
  /// </summary>
  IAtlasFormVersions = interface
    ['{6F1B3C94-2E7A-4D05-B8C1-57A0D94E63F2}']
    /// <summary>AFormFile im Stand ABase; Outcome NoWorkingCopy, wenn AVcs keinen Vergleich bietet.</summary>
    function Read(const AVcs: IAtlasVersionControl; const AFormFile: string;
      const ABase: TAtlasVcsBase): TAtlasFormVersion;
  end;

  /// <summary>Austausch mit atlas.server.compareForms und Lesen der Fassungen; reine Rechnung ohne IDE.</summary>
  IAtlasFormComparison = interface
    ['{A3F7D258-16B9-4C0E-8E42-9D5B60C71FA4}']
    /// <summary>Serverbefehl für den Vergleich.</summary>
    function Command: string;
    /// <summary>Argumente des Befehls als JSON-Text; leere Fassung = es gibt sie nicht.</summary>
    function Arguments(const AOld, ANew: TBytes): string;
    /// <summary>Liest die Antwort; False bei unlesbarer Antwort oder Fehler.</summary>
    function Parse(const AText: string; out AChanges: TAtlasFormChanges): Boolean;
    /// <summary>Sagt die Antwort, dass sich eine Fassung nicht als Formular lesen lässt?</summary>
    function IsUnreadable(const AText: string): Boolean;
    /// <summary>Pfad der Komponente von AChange im Designer ('' = das Formular selbst); False für eine entfernte: Im
    /// Designer träfe ihr Name höchstens eine andere, gleichnamige.</summary>
    function DesignerPath(const AChange: TAtlasFormChange; out APath: string): Boolean;
    /// <summary>Fassung AContent als Text; binäre Formulare werden umgewandelt. False mit dem Grund AReason bei
    /// beschädigten Daten.</summary>
    function TryText(const AContent: TBytes; out AText, AReason: string): Boolean;
  end;

  /// <summary>Nimmt die geladene Fassung im Hauptthread entgegen.</summary>
  TAtlasFormVersionDone = reference to procedure(const AVersion: TAtlasFormVersion);

  /// <summary>Befehl im Hintergrund an den laufenden Server; False ohne Server. ADone bekommt den JSON-Text der
  /// Antwort ('' bei Fehler oder Zeitlimit).</summary>
  TAtlasFormCompareRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Lädt AFormFile im Stand ABase im Hintergrund; False, wenn nichts gestartet wurde.</summary>
  TAtlasFormVersionLoad = reference to function(const AFormFile: string; const ABase: TAtlasVcsBase;
    const ADone: TAtlasFormVersionDone): Boolean;
  /// <summary>Branches der Arbeitskopie zu AFormFile im Hintergrund; False, wenn nichts gestartet wurde.</summary>
  TAtlasFormBranchesLoad = reference to function(const AFormFile: string;
    const ADone: TProc<TArray<string>>): Boolean;
  /// <summary>Wählt AComponent (AProperty: Eigenschaft oder '') im Designer; False, wenn es nicht ging.</summary>
  TAtlasFormSelect = reference to function(const AFormFile, AComponent, AProperty: string): Boolean;
  /// <summary>Zeigt beide Fassungen als Textvergleich.</summary>
  TAtlasFormTextCompare = reference to procedure(const ATitle, AOldText, ANewText: string);

  /// <summary>Dienste der IDE für das Fenster; die Shell reicht sie herein und nimmt sie beim Abmelden zurück.
  /// </summary>
  TAtlasFormCompareServices = record
    /// <summary>Argumente und Antwort des Servers, Fassungen als Text.</summary>
    Comparison: IAtlasFormComparison;
    Run: TAtlasFormCompareRun;
    /// <summary>Formulardatei (.dfm/.fmx) zur Datei im Editor bzw. im Designer; '' ohne.</summary>
    CurrentForm: TFunc<string>;
    /// <summary>Aktueller Stand eines Formulars: offen aus dem Designer oder Editor, sonst von der Platte.</summary>
    CurrentContent: TFunc<string, TBytes>;
    LoadVersion: TAtlasFormVersionLoad;
    LoadBranches: TAtlasFormBranchesLoad;
    SelectComponent: TAtlasFormSelect;
    CompareText: TAtlasFormTextCompare;
  end;

implementation

end.
