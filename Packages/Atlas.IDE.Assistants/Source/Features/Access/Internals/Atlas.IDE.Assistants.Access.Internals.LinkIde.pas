/// <summary>Assistenten-Kopplung, Vertrag zwischen Protokoll und Kopplung: was die IDE dem verbundenen Assistenten
/// liefert und für ihn tut.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377): Atlas.IDE.Assistants.Access.Internals.LinkProtocol ruft IAtlasLinkIde,
/// Atlas.IDE.Assistants.Access.Internals.Link setzt es um; IAtlasLinkPeer ist der Ausgang einer Verbindung. Beides
/// bleibt im Feature, die gemeinsamen Records liegen in Atlas.IDE.Assistants.Access.Contract.Link.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.LinkIde;

interface

uses
  Atlas.IDE.Assistants.Access.Contract.Link;

type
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

implementation

end.
