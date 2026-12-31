/// <summary>Vertrag der Kosten einer Änderung im interface: Verfolger, Auswertung der Compilerläufe, Ablage der
/// Messungen und der Hinweis, den die Statusleiste zeigt.</summary>
/// <remarks>
/// Vertrag der Kosten einer Änderung im interface (#2636): was die Statusleiste zeigt. Der Verfolger
/// (Atlas.IDE.Build.ChangeCost.Providers.Tracking) füllt den Hinweis, die Texte (…Hosting.Texts) setzen ihn zu Feld und
/// Tooltip zusammen. Welche Läufe zählen und was sie gekostet haben, bestimmt …Providers.Runs; die Messungen liegen in
/// der Datei von …Providers.MeasureFile.</remarks>
unit Atlas.IDE.Build.ChangeCost.Contract;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  TAtlasChangeHint = record
    /// <summary>Es gibt etwas zu zeigen: mindestens eine Datei mit geändertem interface seit dem letzten Build.
    /// </summary>
    Visible: Boolean;
    /// <summary>Der Server baut den Uses-Graphen noch auf: Zahl und Zeit folgen.</summary>
    Pending: Boolean;
    /// <summary>Dateien mit geändertem interface.</summary>
    Files: Integer;
    /// <summary>Units, die neu übersetzt werden (vereinigt).</summary>
    Units: Integer;
    /// <summary>Die ersten Namen davon.</summary>
    Names: TArray<string>;
    /// <summary>Erste geänderte Datei ohne Pfad und Endung, für „Änderung im interface von X“.</summary>
    FirstUnit: string;
    /// <summary>Zeit geschätzt (nach mindestens einem gemessenen Build).</summary>
    EstimateKnown: Boolean;
    /// <summary>Sekunden dürfen genannt werden; sonst nur Level.</summary>
    EstimateReliable: Boolean;
    Seconds: Integer;
    /// <summary>low, medium oder high.</summary>
    Level: string;
    /// <summary>units oder lines.</summary>
    Basis: string;
    /// <summary>Zahl der Messungen, aus denen geschätzt wurde.</summary>
    Samples: Integer;
  end;

  /// <summary>Verfolgt die geänderten interface-Teile seit dem letzten Build.</summary>
  IAtlasChangeCostTracker = interface
    ['{7C1E5B0A-3D42-4F0B-9E57-2B6A8C9D4E13}']
    /// <summary>Argument für atlas.interfaceChange (ein JSON-Objekt) nach dem Speichern von AFileName.</summary>
    function Request(const AFileName: string): string;
    /// <summary>Antwort des Servers einlesen; False bei leerem oder unlesbarem Text.</summary>
    function Apply(const AJson: string): Boolean;
    /// <summary>Ein erfolgreicher Build mit Messung (ADurationMs, AUnits neu übersetzt; 0 = keine Messung).</summary>
    procedure BuildFinished(ADurationMs: Int64; AUnits: Integer);
    /// <summary>Der zuletzt gelesene Hinweis für die Statusleiste.</summary>
    function Hint: TAtlasChangeHint;
    /// <summary>Gemessene Builds als JSON; LoadMeasures liest sie wieder und ersetzt die jetzigen.</summary>
    function MeasuresJson: string;
    /// <summary>Ersetzt die Messwerte durch die aus dem JSON AJson; ungültiges JSON lässt sie leer.</summary>
    procedure LoadMeasures(const AJson: string);
  end;

  /// <summary>Messung eines Laufs: Dauer und neu übersetzte Units.</summary>
  TAtlasChangeMeasure = record
    DurationMs: Int64;
    Units: Integer;
  end;

  /// <summary>.dcu-Dateien (Pfade) im Ausgabeordner von AProject.</summary>
  TAtlasChangeCostDcus = reference to function(const AProject: TAtlasCompileProject): TArray<string>;

  /// <summary>Regeln der Compilerläufe und gespeicherten Dateien.</summary>
  IAtlasChangeCostRuns = interface
    ['{2F6B9D74-81C3-4E5A-B0D2-7A94C6E13F58}']
    /// <summary>Ist AFileName ein Quelltext (.pas, .dpr, .dpk), nach dessen Speichern der Server gefragt wird?
    /// </summary>
    function IsSource(const AFileName: string): Boolean;
    /// <summary>Zählt der Lauf als Build (Make oder Build des Benutzers)? Hintergrundprüfungen, Bereinigen und Linken
    /// zählen nicht.</summary>
    function CountsAsBuild(const AProject: TAtlasCompileProject): Boolean;
    /// <summary>Messung des gerade beendeten Laufs: seine Dauer (ohne die des Projekts die der Gruppe) und die
    /// .dcu-Dateien, die er geschrieben hat.</summary>
    function Measure(const AProject: TAtlasCompileProject): TAtlasChangeMeasure;
  end;

  /// <summary>Ablage der gemessenen Builds (JSON-Text des Verfolgers) über die Sitzung hinaus.</summary>
  IAtlasChangeCostMeasureFile = interface
    ['{E3A5C017-6D48-4B92-8F1C-05B7D29E4A6F}']
    /// <summary>Gespeicherter Text; False ohne lesbare Datei.</summary>
    function TryRead(out AJson: string): Boolean;
    /// <summary>Speichert AJson; ein Schreibfehler steht nur im Protokoll.</summary>
    procedure Write(const AJson: string);
  end;

implementation

end.
