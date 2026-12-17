/// <summary>Vertrag von „Alle Kombinationen bauen“: die Dienste der IDE als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Alle Kombinationen bauen“ (#553): was der Ablauf von der IDE braucht, als Methodenreferenzen. Die
/// Shell setzt die Dienste aus Base (Builds auf Auftrag, Projektoptionen, Statusleiste) zusammen, Tests aus
/// Fälschungen.</remarks>
unit Atlas.IDE.Build.Matrix.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Build.Contract.Matrix;

type
  /// <summary>Startet den Build einer Kombination; False mit Grund, wenn nicht gebaut wird, sonst kommt das Ergebnis
  /// über ADone (auch bei einem Fehler unterwegs).</summary>
  TAtlasMatrixBuild = reference to function(const AProject: string; const ACombo: TAtlasMatrixCombo;
    const ADone: TAtlasBuildDoneProc; out AReason: string): Boolean;

  /// <summary>Die Kombinationen, die das Projekt kennt (Konfiguration × Plattform); leer ohne.</summary>
  TAtlasMatrixAvailable = reference to function(const AProject: string): TArray<TAtlasMatrixCombo>;

  /// <summary>Stand des Laufs: ADone von ATotal Kombinationen gebaut, AName die laufende; ATotal = 0 nimmt die
  /// Anzeige weg.</summary>
  TAtlasMatrixProgress = reference to procedure(ADone, ATotal: Integer; const AName: string);

  /// <summary>Ergebnis des Laufs (alle Zeilen); ACancelled: der Benutzer hat abgebrochen.</summary>
  TAtlasMatrixFinished = reference to procedure(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean);

  TAtlasMatrixServices = record
    /// <summary>.dproj des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    Available: TAtlasMatrixAvailable;
    /// <summary>.dproj aller Projekte der Projektgruppe (in Gruppenreihenfolge); leer ohne Gruppe.</summary>
    GroupProjects: TFunc<TArray<string>>;
    /// <summary>Die .groupproj; '' ohne.</summary>
    GroupFile: TFunc<string>;
    /// <summary>Einstellung build.matrix.</summary>
    Selection: TFunc<string>;
    /// <summary>Läuft schon ein Build (oder Auftrag)?</summary>
    Busy: TFunc<Boolean>;
    Build: TAtlasMatrixBuild;
    Progress: TAtlasMatrixProgress;
    Finished: TAtlasMatrixFinished;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
  end;

implementation

end.
