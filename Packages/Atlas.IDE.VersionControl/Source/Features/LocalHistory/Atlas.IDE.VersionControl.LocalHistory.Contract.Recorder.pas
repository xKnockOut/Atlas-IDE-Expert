/// <summary>Vertrag des Aufzeichners im lokalen Verlauf: Ort, Zugänge und die Ereignisse, die er annimmt.</summary>
unit Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract;

type
  /// <summary>Welcher Ordner aufgezeichnet wird und nach welchen Regeln.</summary>
  TAtlasLocalHistoryPlace = record
    /// <summary>Ist der Verlauf eingeschaltet (vcs.localHistory)?</summary>
    Enabled: Boolean;
    /// <summary>Ordner mit vollem Pfad; '' ohne gespeichertes Projekt.</summary>
    Root: string;
    /// <summary>Regeln der Ablage.</summary>
    Rules: TAtlasLocalHistoryRules;
  end;

  /// <summary>Was der Aufzeichner von außen braucht.</summary>
  TAtlasLocalHistoryServices = record
    /// <summary>Package, in dem der Code der Arbeiten liegt (HInstance).</summary>
    Module: HMODULE;
    /// <summary>Öffnet die Ablage des Ordners; liest und schreibt dabei noch nichts.</summary>
    Open: TFunc<string, IAtlasLocalHistory>;
    /// <summary>Uhrzeit, aus jedem Thread.</summary>
    UtcNow: TFunc<TDateTime>;
    /// <summary>Texte der ungespeicherten Puffer unter dem Ordner, im Hauptthread; nil = keine.</summary>
    Buffers: TFunc<string, TArray<TAtlasLocalHistoryBuffer>>;
    /// <summary>Projektdateien der geöffneten Projekte und im Editor offene Dateien für eine Marke, im Hauptthread;
    /// nil = keine. Es dürfen auch welche dabei sein, die es nicht gibt.</summary>
    ProjectFiles: TFunc<TArray<string>>;
    /// <summary>Zeile ins Protokoll, aus jedem Thread.</summary>
    Log: TProc<string>;
    /// <summary>Stempel einer Datei samt Formular, '' ohne Datei; aus dem Hintergrund gerufen.</summary>
    Stamp: TFunc<string, string>;
    /// <summary>So lange wartet ein Befehl der Versionsverwaltung auf die Puffer aus dem Hauptthread.</summary>
    BuffersWaitMs: Cardinal;
    /// <summary>So lange wartet er danach auf die Marke.</summary>
    MarkWaitMs: Cardinal;
  end;

  /// <summary>Zugang zum Verlauf mit den Ereignissen der IDE. Nur im Hauptthread, außer BeforeVcs.</summary>
  IAtlasLocalHistoryRecorder = interface(IAtlasLocalHistoryAccess)
    ['{3D7C1F52-8E04-4B6A-9A25-C0F4E7B1D836}']
    /// <summary>Zeichnet ab jetzt APlace auf. Gleicher Ort und gleiche Regeln ändern nichts.</summary>
    procedure Use(const APlace: TAtlasLocalHistoryPlace);
    /// <summary>AFiles sind alle zurzeit im Editor offenen Dateien. Neu geöffnete merkt sich der Verlauf, gespeicherte
    /// hält er als Stand fest; gehört in den Takt.</summary>
    procedure Opened(const AFiles: TArray<string>);
    /// <summary>AFiles sind alle zurzeit ungespeicherten Dateien. Neu dazugekommene werden so gesichert, wie sie auf
    /// der Platte stehen.</summary>
    procedure Modified(const AFiles: TArray<string>);
    /// <summary>Setzt die Marke AMark, ergänzt um Zeit, Puffer und Projektdateien, wenn AWanted im Hintergrund zustimmt
    /// (nil = immer). Ohne Verlauf passiert nichts.</summary>
    procedure Mark(const AMark: TAtlasLocalHistoryMark; const AWanted: TFunc<Boolean>);
    /// <summary>Setzt ein Umbau gerade eine Marke? Nicht innerhalb von WithoutEditMark.</summary>
    function EditsAreMarked: Boolean;
    /// <summary>Gleich läuft der Befehl ACommand („git pull“) im Ordner AFolder: setzt die Marke und wartet kurz auf
    /// sie. Aus dem Thread des Befehls; im Hauptthread und in einem Ordner ohne Bezug zum Verlauf passiert nichts.
    /// </summary>
    procedure BeforeVcs(const ACommand, AFolder: string);
    /// <summary>Beendet das Aufzeichnen: Gemeldetes kommt noch hinein, solange die Zeit reicht.</summary>
    procedure Stop;
  end;

implementation

end.
