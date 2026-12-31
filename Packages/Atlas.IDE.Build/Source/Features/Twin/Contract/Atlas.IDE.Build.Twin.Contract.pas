/// <summary>Vertrag des Bau-Zwillings: der Ablauf und was er von außen braucht.</summary>
/// <remarks>
/// Vertrag des Bau-Zwillings (#2303): der Ablauf (IAtlasTwinFlow), was er von außen braucht, als Methodenreferenzen,
/// und der Stand eines Laufs für Statusfeld und Fenster. Die Shell setzt den Prozess (AtlasServer --build), das
/// Statusfeld und das Fenster zusammen, Tests nehmen Fälschungen.</remarks>
unit Atlas.IDE.Build.Twin.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run;

type
  /// <summary>Ende eines Laufs des Servers: AOutput = stdout (JSON), AExitCode, AError &lt;&gt; '' = gar nicht gelaufen
  /// oder abgebrochen (Grund).</summary>
  TAtlasTwinDone = reference to procedure(const AOutput: string; AExitCode: Integer; const AError: string);

  /// <summary>Startet AtlasServer mit AArguments; False mit Grund, wenn nichts startet; sonst kommt das Ende über
  /// ADone.</summary>
  TAtlasTwinRun = reference to function(const AArguments: string; const ADone: TAtlasTwinDone;
    out AReason: string): Boolean;

  {$SCOPEDENUMS ON}
  /// <summary>Was der Lauf gerade tut: nichts, den Arbeitsstand kopieren, darauf warten, dass ein anderer Lauf die
  /// Kopie freigibt, vor einem Ziel auf den eigenen Build warten, ein Ziel beginnen, ein Projekt bauen, Tests
  /// ausführen.</summary>
  TAtlasTwinPhase = (Idle, Copying, CopyInUse, Waiting, Target, Project, Tests);
  {$SCOPEDENUMS OFF}

  /// <summary>Stand des laufenden bzw. letzten Laufs.</summary>
  TAtlasTwinRunState = record
    /// <summary>Gruppe oder Projekt des Originals; '' = noch kein Lauf.</summary>
    Project: string;
    /// <summary>Revision des gebauten Stands; '' = unbekannt.</summary>
    Revision: string;
    /// <summary>Dateien des gebauten Stands, die von der Revision abweichen.</summary>
    Changed: Integer;
    /// <summary>Davon ungespeichert.</summary>
    Unsaved: Integer;
    /// <summary>Weg des Baus; Unknown, solange der Server keinen gemeldet hat.</summary>
    Way: TAtlasTwinWay;
    /// <summary>Was gerade läuft; Idle = nichts.</summary>
    Phase: TAtlasTwinPhase;
    /// <summary>Laufendes Projekt; '' beim Kopieren und zu Beginn eines Ziels.</summary>
    Step: string;
    /// <summary>Ziel des Schritts („Win64/Debug“); '' = eingestellte Plattform und Konfiguration.</summary>
    StepTarget: string;
    /// <summary>Beginn des Schritts.</summary>
    StepStartedAt: TDateTime;
    /// <summary>Laufendes Ziel, ab 1.</summary>
    Target: Integer;
    /// <summary>Zahl der Ziele.</summary>
    Targets: Integer;
    /// <summary>Fertige Projekte über alle Ziele.</summary>
    Done: Integer;
    /// <summary>Projekte über alle Ziele; 0, solange der Server keine nennt.</summary>
    Total: Integer;
    /// <summary>Beginn des Laufs; 0 = noch keiner in dieser Sitzung.</summary>
    StartedAt: TDateTime;
    /// <summary>Ende des letzten Laufs; 0 = er läuft noch oder es gab keinen.</summary>
    FinishedAt: TDateTime;
    /// <summary>Der Lauf wurde abgebrochen.</summary>
    Cancelled: Boolean;
    /// <summary>Warum der letzte Lauf nicht startete, abbrach oder ein Ziel kein Ergebnis hat; '' = alles gut.
    /// </summary>
    Error: string;
    /// <summary>Alle Zeilen: fertige, die laufende und wartende.</summary>
    Rows: TArray<TAtlasMatrixRow>;
  end;

  /// <summary>Neuer Stand des Laufs.</summary>
  TAtlasTwinChanged = reference to procedure(const AState: TAtlasTwinRunState);

  /// <summary>Woraus der Lauf baut: eine Kopie des Arbeitsstands oder der Arbeitsordner selbst.</summary>
  TAtlasTwinPrepared = record
    /// <summary>Gruppe oder Projekt, das gebaut wird.</summary>
    Project: string;
    /// <summary>Wurzel des Originals; '' = gebaut wird ohne Kopie.</summary>
    Root: string;
    /// <summary>Ordner der Kopie von Root.</summary>
    Copy: string;
    /// <summary>Revision der Arbeitskopie; '' = unbekannt.</summary>
    Revision: string;
    /// <summary>Dateien, die davon abweichen.</summary>
    Changed: Integer;
    /// <summary>Davon ungespeichert.</summary>
    Unsaved: Integer;
    /// <summary>Zeile für das Meldungsfenster; '' = keine.</summary>
    Note: string;
    /// <summary>Warum der Lauf nicht starten kann; '' = er kann.</summary>
    Error: string;
    /// <summary>Error steht nur da, weil ein anderer Lauf gerade dieselbe Kopie benutzt; später geht es.</summary>
    CopyInUse: Boolean;
    /// <summary>Sperre der Kopie; der Ablauf gibt sie am Ende des Laufs frei. nil ohne Kopie.</summary>
    Lock: IAtlasTwinCopyLock;
  end;

  /// <summary>Ende der Vorbereitung.</summary>
  TAtlasTwinPreparedProc = reference to procedure(const APrepared: TAtlasTwinPrepared);

  /// <summary>Bereitet den Lauf für AProject vor und meldet das Ende immer über ADone, auch nach Stop.</summary>
  TAtlasTwinPrepare = reference to procedure(const AProject: string; const ADone: TAtlasTwinPreparedProc);

  /// <summary>Ende eines Testlaufs mit seiner Zeile.</summary>
  TAtlasTwinTested = reference to procedure(const ARow: TAtlasMatrixRow);

  /// <summary>Führt das Testprogramm aus, das die Zeile ABuilt gebaut hat, und meldet das Ende immer über ADone, auch
  /// nach Stop.</summary>
  TAtlasTwinTest = reference to procedure(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);

  /// <summary>Was der Ablauf von der IDE braucht. Enden Prepare, Run oder Test mit einer Ausnahme, gilt der Lauf als
  /// gescheitert, und der Ablauf wartet nicht auf ihr ADone.</summary>
  TAtlasTwinServices = record
    /// <summary>Gruppe oder Projekt, das gebaut wird; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Einstellung build.twin.way.</summary>
    Way: TFunc<string>;
    /// <summary>Pfad von Build-Ide.ps1 für die zweite IDE; '' = nicht gefunden.</summary>
    Script: TFunc<string>;
    /// <summary>Einstellung build.twin.targets.</summary>
    Targets: TFunc<string>;
    /// <summary>Läuft in der eigenen IDE ein Build? Der Zwilling fragt vor jedem Ziel und wartet dann.</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Kopiert den Arbeitsstand vor dem ersten Ziel; nil = im Arbeitsordner bauen.</summary>
    Prepare: TAtlasTwinPrepare;
    /// <summary>Baut ein Ziel.</summary>
    Run: TAtlasTwinRun;
    /// <summary>Einstellung build.twin.tests: Testprojekte, die nach ihrem Bau laufen.</summary>
    Tests: TFunc<string>;
    /// <summary>Führt ein Testprogramm aus; nil = keine Tests.</summary>
    Test: TAtlasTwinTest;
    /// <summary>Beendet Vorbereitung, Testlauf bzw. Prozess samt allem, was er gestartet hat (nur den eigenen
    /// Prozessbaum).
    /// </summary>
    Stop: TProc;
    /// <summary>Hört jede Änderung am Stand des Laufs; nil = niemand.</summary>
    Changed: TAtlasTwinChanged;
    /// <summary>Uhr für Beginn und Ende; nil = Now.</summary>
    Clock: TFunc<TDateTime>;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Ablauf des Bau-Zwillings: ein Lauf über alle Ziele, höchstens einer zur selben Zeit. Mit der letzten
  /// Referenz endet auch ein laufender Lauf. Nur im Hauptthread.</summary>
  IAtlasTwinFlow = interface
    ['{5B0E7C1D-94A2-4F36-8D17-C2E6A03B9F54}']
    /// <summary>Lauf über alle Ziele beginnen; False mit einer Meldung, wenn nichts zu bauen ist oder schon etwas
    /// läuft.</summary>
    function Start: Boolean;
    /// <summary>Prozess samt allem, was er gestartet hat, beenden (nichts, wenn nichts läuft).</summary>
    procedure Cancel;
    /// <summary>Automatischer Auslöser: Lauf beginnen; läuft schon einer, ihn abbrechen und danach neu beginnen.
    /// </summary>
    procedure Retrigger;
    /// <summary>Takt der Anzeige: Wartet ein Ziel auf den eigenen Build, startet es, sobald er fertig ist.</summary>
    procedure Tick;
    /// <summary>Fortschritt AText, den der Server seit seinem Start auf stderr geschrieben hat.</summary>
    procedure TakeProgress(const AText: string);
    /// <summary>Läuft der Zwilling?</summary>
    function Running: Boolean;
    /// <summary>Stand des laufenden bzw. letzten Laufs.</summary>
    function State: TAtlasTwinRunState;
  end;

implementation

end.
