/// <summary>Datentypen und Verträge für das Neuladen von Design-Packages nach dem Build, ohne Open Tools API und
/// VCL.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534): Datentypen und Verträge des Features, ohne Open Tools API und ohne
/// VCL. Die IDE-Schicht liefert die installierten Packages und die offenen Formulare als Funktionen (Services), die
/// Regeln (welches Projekt ein installiertes Package baut, welche Formulare dessen Komponenten nutzen) kommen als
/// Logic aus Providers.View und gehen durch denselben Vertrag zum Ablauf (IAtlasPackageReload, umgesetzt in
/// Providers.Reload).</remarks>
unit Atlas.IDE.Build.PackageReload.Contract;

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Ein offenes Formular mit den Klassennamen seiner Komponenten.</summary>
  TAtlasPackageReloadForm = record
    /// <summary>Datei des Formulars (Modul) in der IDE.</summary>
    Name: string;
    Classes: TArray<string>;
  end;

  /// <summary>Was die IDE über ein installiertes Package sagt.</summary>
  TAtlasPackageReloadInfo = record
    /// <summary>Ist es geladen?</summary>
    Loaded: Boolean;
    /// <summary>Package der IDE selbst; der Benutzer kann es nicht entladen.</summary>
    IdePackage: Boolean;
    /// <summary>Klassennamen der Komponenten, die es in die Palette bringt.</summary>
    Components: TArray<string>;
  end;

  /// <summary>Warum ein Build kein Package austauscht; None = es wird getauscht.</summary>
  TAtlasPackageReloadSkip = (None, NotPackage, NotInstalled, AtlasItself);

  /// <summary>Meldungen des Ablaufs, alle mit dem Namen des Packages; SkippedForms dazu mit den Formularen,
  /// FormNotClosed mit dem Formular, AtlasNote ganz ohne Platzhalter.</summary>
  TAtlasPackageReloadNote = (Reloaded, ReloadedOld, ReloadFailed, UnloadFailed, SkippedForms, FormNotClosed,
    AtlasNote);

  /// <summary>Text der Meldung ANote in der jetzigen Sprache, mit Platzhaltern wie Format.</summary>
  TAtlasPackageReloadNoteText = reference to function(ANote: TAtlasPackageReloadNote): string;

  TAtlasPackageReloadFilesFunc = reference to function: TArray<string>;
  TAtlasPackageReloadDescribeFunc = reference to function(AIndex: Integer; out AInfo: TAtlasPackageReloadInfo): Boolean;
  TAtlasPackageReloadFormsFunc = reference to function: TArray<TAtlasPackageReloadForm>;
  TAtlasPackageReloadCloseFunc = reference to function(const AFormFile: string): Boolean;
  TAtlasPackageReloadLoadFunc = reference to function(AIndex: Integer; ALoaded: Boolean): Boolean;
  TAtlasPackageReloadAskFunc = reference to function(const APackage: string; const AForms: TArray<string>): Boolean;
  TAtlasPackageReloadText = reference to procedure(const AText: string);

  /// <summary>Regeln der View, vom Ablauf benutzt.</summary>
  IAtlasPackageReloadLogic = interface
    ['{18E6F891-BC9C-4EF4-A5D1-429C6D41EE20}']
    /// <summary>Endet die Ausgabedatei auf .bpl?</summary>
    function IsPackage(const AOutputFile: string): Boolean;
    /// <summary>Warum ein Build kein Package austauscht; None mit AIndex = Stelle des Packages in AFiles.</summary>
    function Skip(const AOutputFile: string; const AFiles: TArray<string>; out AIndex: Integer):
      TAtlasPackageReloadSkip;
    /// <summary>Dateien der Formulare, die eine Klasse aus AComponents nutzen (Groß- und Kleinschreibung egal), je
    /// Formular einmal, in der Reihenfolge von AForms.</summary>
    function FormsUsing(const AForms: TArray<TAtlasPackageReloadForm>; const AComponents: TArray<string>):
      TArray<string>;
    /// <summary>Dateiname ohne Ordner (beide Trennzeichen).</summary>
    function NameOf(const AFile: string): string;
  end;

  TAtlasPackageReloadServices = record
    Logic: IAtlasPackageReloadLogic;
    /// <summary>Dateien der installierten Packages in der Reihenfolge der IDE.</summary>
    Files: TAtlasPackageReloadFilesFunc;
    Describe: TAtlasPackageReloadDescribeFunc;
    Forms: TAtlasPackageReloadFormsFunc;
    /// <summary>Schließt das Formular; False, wenn es offen bleibt (etwa weil der Benutzer abbricht).</summary>
    CloseForm: TAtlasPackageReloadCloseFunc;
    /// <summary>Entlädt (False) oder lädt (True) das Package; False, wenn der Zustand danach nicht stimmt.</summary>
    SetLoaded: TAtlasPackageReloadLoadFunc;
    /// <summary>Fragt den Benutzer, ob die Formulare geschlossen werden sollen; True = ja, austauschen.</summary>
    Ask: TAtlasPackageReloadAskFunc;
    Message: TAtlasPackageReloadText;
    /// <summary>Texte der Meldungen.</summary>
    NoteText: TAtlasPackageReloadNoteText;
  end;

  /// <summary>Entlädt ein installiertes Package vor dem Build und lädt es danach wieder. Nur im Hauptthread.</summary>
  IAtlasPackageReload = interface
    ['{C3A97E15-6B42-4D08-9F5E-1A7D30B8E264}']
    /// <summary>Vor dem Compile von AOutputFile: bei Bedarf Formulare schließen und das Package entladen. AAsk = False
    /// bei einem Auftrag ohne Benutzer: Formulare werden nie geschlossen.</summary>
    procedure Before(const AOutputFile: string; AAsk: Boolean);
    /// <summary>Nach dem Compile (oder einem Abbruch) von AOutputFile: das entladene Package wieder laden.</summary>
    procedure After(const AOutputFile: string; ASucceeded: Boolean);
    /// <summary>Teil angehalten: lädt wieder, was noch entladen ist; Before und After tun danach nichts mehr.</summary>
    procedure Finish;
    /// <summary>Anzahl der Packages, die gerade entladen sind.</summary>
    function Unloaded: Integer;
  end;

implementation

end.
