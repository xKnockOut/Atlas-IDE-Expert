/// <summary>Vertrag des Bau-Zwillings: was der Ablauf von der IDE braucht, als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag des Bau-Zwillings (#2303): was der Ablauf von der IDE braucht, als Methodenreferenzen. Die Shell setzt den
/// Prozess (Skript Tools/Build-Ide.ps1), das Statusfeld und das Ergebnisfenster zusammen, Tests nehmen Fälschungen.
/// </remarks>
unit Atlas.IDE.Build.Twin.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Matrix;

type
  /// <summary>Ende eines Laufs des Skripts: AOutput = stdout (JSON), AExitCode, AError &lt;&gt; '' = gar nicht gelaufen
  /// oder abgebrochen (Grund).</summary>
  TAtlasTwinDone = reference to procedure(const AOutput: string; AExitCode: Integer; const AError: string);

  /// <summary>Startet pwsh mit AArguments; False mit Grund, wenn nichts startet; sonst kommt das Ende über
    /// ADone.</summary>
  TAtlasTwinRun = reference to function(const AArguments: string; const ADone: TAtlasTwinDone;
    out AReason: string): Boolean;

  /// <summary>ADone von ATotal Zielen fertig, AName das laufende; ATotal = 0 nimmt die Anzeige weg.</summary>
  TAtlasTwinProgress = reference to procedure(ADone, ATotal: Integer; const AName: string);

  /// <summary>Ergebnis (alle Zeilen); ACancelled: der Benutzer hat abgebrochen.</summary>
  TAtlasTwinFinished = reference to procedure(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean);

  TAtlasTwinServices = record
    /// <summary>Gruppe oder Projekt, das gebaut wird; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Pfad von Build-Ide.ps1; '' = nicht gefunden.</summary>
    Script: TFunc<string>;
    /// <summary>Einstellung build.twin.targets.</summary>
    Targets: TFunc<string>;
    /// <summary>Läuft in der eigenen IDE ein Build?</summary>
    Busy: TFunc<Boolean>;
    Run: TAtlasTwinRun;
    /// <summary>Beendet den laufenden Prozess samt der Bau-IDE (nur den eigenen Prozessbaum).</summary>
    Stop: TProc;
    Progress: TAtlasTwinProgress;
    Finished: TAtlasTwinFinished;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
  end;

implementation

end.
