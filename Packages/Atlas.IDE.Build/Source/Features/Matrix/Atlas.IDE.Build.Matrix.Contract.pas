/// <summary>Vertrag von „Alle Kombinationen bauen“: Ablauf und Dienste der IDE als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Alle Kombinationen bauen“ (#553): der Ablauf (IAtlasMatrixRun, umgesetzt in
/// Atlas.IDE.Build.Matrix.Providers.Run) und was er von der IDE braucht, als Methodenreferenzen. Die Shell setzt die
/// Dienste aus Base (Builds auf Auftrag, Projektoptionen, Statusleiste) zusammen, Tests aus Fälschungen.</remarks>
unit Atlas.IDE.Build.Matrix.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Build.Framework.MatrixRows.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Meldungen des Ablaufs; Started mit Anzahl und Projekt, Done mit gelungenen, allen und Projekt,
  /// DoneCancelled mit gebauten, allen, gelungenen und Projekt, die übrigen ohne Platzhalter.</summary>
  TAtlasMatrixNote = (Running, NoProject, NothingSelected, Busy, Started, CancelRequested, Done, DoneCancelled);

  /// <summary>Text der Meldung ANote in der jetzigen Sprache, mit Platzhaltern wie Format.</summary>
  TAtlasMatrixNoteText = reference to function(ANote: TAtlasMatrixNote): string;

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
    /// <summary>Texte der Meldungen.</summary>
    NoteText: TAtlasMatrixNoteText;
  end;

  /// <summary>Der Lauf über alle Kombinationen; höchstens einer zur Zeit. Wird er freigegeben, während ein Build
  /// läuft, gilt dessen spätere Antwort nichts mehr. Nur im Hauptthread.</summary>
  IAtlasMatrixRun = interface
    ['{5B1F8C27-94D3-4E6A-A2F0-7C3E61D9B805}']
    /// <summary>Lauf beginnen; False mit einer Meldung, wenn nichts zu bauen ist oder schon ein Build läuft.
    /// AGroup: alle Projekte der Projektgruppe statt nur des aktiven.</summary>
    function Start(AGroup: Boolean): Boolean;
    /// <summary>Nach dem laufenden Build abbrechen (nichts, wenn nichts läuft).</summary>
    procedure Cancel;
    /// <summary>Läuft gerade ein Lauf?</summary>
    function Running: Boolean;
    /// <summary>Kopie der Zeilen des Laufs.</summary>
    function Rows: TArray<TAtlasMatrixRow>;
  end;

implementation

end.
