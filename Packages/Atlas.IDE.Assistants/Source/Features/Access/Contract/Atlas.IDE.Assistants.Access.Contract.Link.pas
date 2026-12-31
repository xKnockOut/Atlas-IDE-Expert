/// <summary>Assistenten-Kopplung, Vertrag zwischen Protokoll und IDE: was die IDE dem verbundenen Assistenten liefert
/// und für ihn tut.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377), Vertrag zwischen dem Protokoll (Atlas.IDE.Assistants.Access.Internals.LinkProtocol)
/// und der IDE: was die IDE dem verbundenen Assistenten liefert und für ihn tut (IAtlasLinkIde), der Ausgang einer
/// Verbindung (IAtlasLinkPeer) und die Records dazwischen. Zeilen und Zeichen sind 0-basiert wie im LSP.
/// Dazu, was die Kopplung (Atlas.IDE.Assistants.Access.Internals.Link) von der IDE braucht: Editor (IAtlasLinkEditor),
/// Vergleichsfenster der Vorschläge (IAtlasLinkDiffWindow) und das Menü des Statusfelds (IAtlasLinkMenu); die Shell
/// gibt sie ihr als TAtlasLinkHost.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.Link;

interface

uses
  System.Types,
  System.SysUtils;

type
  TAtlasLinkPosition = record
    Line: Integer;
    Character: Integer;
    /// <summary>Stelle aus Zeile und Zeichen (0-basiert).</summary>
    class function At(ALine, ACharacter: Integer): TAtlasLinkPosition; static;
  end;

  /// <summary>Auswahl im Editor; Known = False ohne Editor.</summary>
  TAtlasLinkSelection = record
    Known: Boolean;
    FileName: string;
    Text: string;
    Start: TAtlasLinkPosition;
    Stop: TAtlasLinkPosition;
    /// <summary>Ist die Auswahl leer (Anfang gleich Ende)?</summary>
    function IsEmpty: Boolean;
    /// <summary>Schlüssel für die Entprellung: Datei und Bereich (der Text folgt dem Bereich).</summary>
    function Key: string;
  end;

  /// <summary>Ein offener Reiter.</summary>
  TAtlasLinkTab = record
    FileName: string;
    Active: Boolean;
    Dirty: Boolean;
  end;

  /// <summary>Ein Befund oder eine Compilermeldung; Severity ist 'Error', 'Warning', 'Information' oder 'Hint'.
  /// </summary>
  TAtlasLinkDiagnostic = record
    FileName: string;
    Message: string;
    Severity: string;
    Source: string;
    Code: string;
    Start: TAtlasLinkPosition;
    Stop: TAtlasLinkPosition;
  end;

  /// <summary>Parameter von openFile.</summary>
  TAtlasLinkOpenRequest = record
    FileName: string;
    StartText: string;
    EndText: string;
    SelectToEndOfLine: Boolean;
    MakeFrontmost: Boolean;
  end;

  /// <summary>Ergebnis von openFile.</summary>
  TAtlasLinkOpenResult = record
    Opened: Boolean;
    LineCount: Integer;
  end;

  /// <summary>Zustand einer Datei für checkDocumentDirty.</summary>
  TAtlasLinkDocument = record
    Open: Boolean;
    Dirty: Boolean;
  end;

  /// <summary>Parameter von openDiff.</summary>
  TAtlasLinkDiffRequest = record
    OldFileName: string;
    NewFileName: string;
    NewText: string;
    TabName: string;
  end;

  /// <summary>Entscheidung über einen Vorschlag: angenommen mit AText (so steht die Datei jetzt), sonst abgelehnt.
  /// </summary>
  TAtlasLinkDiffDone = reference to procedure(AAccepted: Boolean; const AText: string);

  /// <summary>Was die IDE dem Protokoll liefert und für es tut; alle Aufrufe im Hauptthread.</summary>
  IAtlasLinkIde = interface
    ['{6C2E9A41-8B3D-4F07-9E15-D4A7B0C38F62}']
    /// <summary>Arbeitsordner der IDE (Ordner der Projekte der Gruppe).</summary>
    function WorkspaceFolders: TArray<string>;
    /// <summary>Offene Reiter des Editors in ihrer Reihenfolge.</summary>
    function OpenTabs: TArray<TAtlasLinkTab>;
    /// <summary>Aktuelle Auswahl bzw. Schreibmarke im Editor.</summary>
    function CurrentSelection: TAtlasLinkSelection;
    /// <summary>Zuletzt gemeldete Auswahl, auch wenn der Editor inzwischen keine hat.</summary>
    function LatestSelection: TAtlasLinkSelection;
    /// <summary>Datei öffnen und nach ARequest einen Bereich auswählen.</summary>
    function OpenFile(const ARequest: TAtlasLinkOpenRequest): TAtlasLinkOpenResult;
    /// <summary>Zustand der Datei AFileName im Editor (offen, Text, ungespeichert geändert).</summary>
    function Document(const AFileName: string): TAtlasLinkDocument;
    /// <summary>Offene Datei AFileName speichern; False, wenn sie nicht offen ist oder das Speichern
    /// scheitert.</summary>
    function SaveDocument(const AFileName: string): Boolean;
    /// <summary>Befunde und Compilermeldungen von AFileName; '' = aller offenen Dateien.</summary>
    function Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
    /// <summary>Vorschlag zeigen; ADone genau einmal, nach der Entscheidung (auch beim Schließen).</summary>
    procedure OpenDiff(const ARequest: TAtlasLinkDiffRequest; const ADone: TAtlasLinkDiffDone);
    /// <summary>Reiter mit dem Namen ATabName schließen; False, wenn es ihn nicht gibt.</summary>
    function CloseTab(const ATabName: string): Boolean;
    /// <summary>Alle Vergleichsfenster schließen; Ergebnis ist ihre Anzahl.</summary>
    function CloseAllDiffs: Integer;
    /// <summary>Pause für KI-Assistenten (#1906): Änderungen werden abgelehnt.</summary>
    function Paused: Boolean;
  end;

  /// <summary>Die Gegenstelle einer Verbindung; Send nach dem Trennen tut nichts.</summary>
  IAtlasLinkPeer = interface
    ['{1F8B6D27-3C59-4A0E-B7D4-92E05C1A6B38}']
    /// <summary>Nachricht AJson an den Client senden.</summary>
    procedure Send(const AJson: string);
  end;

  /// <summary>Bereich im Text; Found = False, wenn startText nicht vorkommt.</summary>
  TAtlasLinkRange = record
    Found: Boolean;
    Start: TAtlasLinkPosition;
    Stop: TAtlasLinkPosition;
  end;

  {$SCOPEDENUMS ON}
  TAtlasLinkDecision = (Accept, Reject, Edit);
  {$SCOPEDENUMS OFF}

  TAtlasLinkDecided = reference to procedure(AId: Integer; ADecision: TAtlasLinkDecision);

  /// <summary>Vergleichsfenster eines Vorschlags; es entscheidet einmal und meldet das an den Rückruf der Fabrik.
  /// Mit der letzten Referenz geht das Fenster.</summary>
  IAtlasLinkDiffWindow = interface
    ['{609C90BF-CFC3-43C5-A9BC-D5ACB5E5B2EA}']
    /// <summary>Fenster zeigen und nach vorn holen.</summary>
    procedure Present;
    /// <summary>Rückruf lösen und verbergen.</summary>
    procedure Dismiss;
    /// <summary>Entscheidung gilt nicht (Anwenden scheiterte): Knöpfe wieder frei.</summary>
    procedure Reopen;
    /// <summary>Unterschied neu zeigen (die Datei hat sich inzwischen geändert).</summary>
    procedure ShowDiff(const AOld, ANew: string);
  end;

  /// <summary>Fenster für Vorschlag AId an AFileName von AOld nach ANew; AOnDecide meldet die Entscheidung.
  /// </summary>
  TAtlasLinkDiffWindowFactory = reference to function(AId: Integer; const AFileName, AOld, ANew: string;
    const AOnDecide: TAtlasLinkDecided): IAtlasLinkDiffWindow;

  /// <summary>Menü des Statusfelds „Assistent verbunden“.</summary>
  IAtlasLinkMenu = interface
    ['{65F6727E-CECE-45FF-9E9C-73273047B46D}']
    /// <summary>An APoint zeigen; AOnDisconnect bei „Trennen“.</summary>
    procedure Popup(const APoint: TPoint; const AOnDisconnect: TProc);
  end;

  /// <summary>Editor der IDE für die Kopplung; nur im Hauptthread.</summary>
  IAtlasLinkEditor = interface
    ['{6CC5FF30-86B7-4278-99A8-55E04195D91E}']
    /// <summary>Ordner der Projekte der Gruppe, sonst der Ordner der obersten Datei.</summary>
    function Folders: TArray<string>;
    /// <summary>Offene Reiter des Editors in ihrer Reihenfolge.</summary>
    function Tabs: TArray<TAtlasLinkTab>;
    /// <summary>Auswahl bzw. Schreibmarke im Editor; den Text holt sie nur, wenn sich der Bereich gegenüber
    /// ACacheKey geändert hat (große Auswahlen kosten sonst bei jedem Takt).</summary>
    function Selection(var ACacheKey, ACacheText: string): TAtlasLinkSelection;
    /// <summary>AFileName im Editor zeigen; False, wenn es nicht ging.</summary>
    function ShowFile(const AFileName: string): Boolean;
    /// <summary>Bereich ARange in der obersten Ansicht markieren, wenn sie AFileName mit dem Text AText zeigt.
    /// </summary>
    procedure SelectRange(const AFileName, AText: string; const ARange: TAtlasLinkRange);
    /// <summary>Zustand der Datei AFileName im Editor (offen, Text, ungespeichert geändert).</summary>
    function Document(const AFileName: string): TAtlasLinkDocument;
    /// <summary>Offene Datei AFileName speichern; False, wenn sie nicht offen ist oder das Speichern
    /// scheitert.</summary>
    function Save(const AFileName: string): Boolean;
    /// <summary>Befunde und Compilermeldungen von AFileName; '' = aller offenen Dateien.</summary>
    function Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
    /// <summary>Text der Datei, wie sie gerade ist: Puffer, sonst Platte; '' für eine neue Datei.</summary>
    function CurrentText(const AFileName: string): string;
  end;

  /// <summary>Was die Kopplung von der IDE bekommt.</summary>
  TAtlasLinkHost = record
    Editor: IAtlasLinkEditor;
    NewDiff: TAtlasLinkDiffWindowFactory;
    Menu: IAtlasLinkMenu;
  end;

implementation

{ TAtlasLinkPosition }

class function TAtlasLinkPosition.At(ALine, ACharacter: Integer): TAtlasLinkPosition;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

{ TAtlasLinkSelection }

function TAtlasLinkSelection.IsEmpty: Boolean;
begin
  Result := (Start.Line = Stop.Line) and (Start.Character = Stop.Character);
end;

function TAtlasLinkSelection.Key: string;
begin
  if not Known then
  begin
    Result := '';
    Exit;
  end;
  Result := Format('%s|%d:%d-%d:%d|%d', [FileName, Start.Line, Start.Character, Stop.Line, Stop.Character,
    Length(Text)]);
end;

end.
