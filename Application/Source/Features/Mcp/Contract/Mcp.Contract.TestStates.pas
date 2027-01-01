/// <summary>Was die Suche nach der Ursache eines roten Tests je Stand braucht: bauen und die Tests laufen lassen.
/// </summary>
/// <remarks>
/// Je Stand eine Arbeitskopie (Worktree oder Kopie) bauen und nur die gewählten Tests laufen lassen: Probe für
/// find_breaking_commit (#3932). Die Probe selbst liefert Mcp.Internals.TestStates; den Bau über die Kommandozeile stellt der
/// Host (Adapters.Mcp.CommandLineBuild), ohne nutzbaren Kommandozeilen-Compiler baut die laufende IDE.</remarks>
unit Mcp.Contract.TestStates;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis eines Stands: Tests grün, mindestens einer rot oder unbekannt (baut nicht, Test fehlt,
  /// Zeitlimit).</summary>
  TMcpTestOutcome = (Green, Red, Unknown);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Stand, den die Probe bauen und testen soll.</summary>
  TMcpTestState = record
    /// <summary>Wurzel der Arbeitskopie mit diesem Stand.</summary>
    Folder: string;
    /// <summary>Wurzel des Repositorys, zu der Folder gehört.</summary>
    Origin: string;
    /// <summary>Testnamen (Unit.Fixture.Methode oder Unit.Fixture).</summary>
    Tests: TArray<string>;
  end;

  /// <summary>Baut AState und lässt nur seine Tests laufen; ADetail: kurzer Grund (Build-Fehler, roter Test).
  /// </summary>
  TMcpTestStateProbe = reference to function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;

  /// <summary>Auftrag für den Kommandozeilen-Compiler.</summary>
  TMcpCommandLineBuildRequest = record
    /// <summary>Projektdatei (.dproj, voller Pfad).</summary>
    Project: string;
    /// <summary>Konfiguration; '' = Vorgabe der Projektdatei.</summary>
    Configuration: string;
    /// <summary>Plattform; '' = Vorgabe der Projektdatei.</summary>
    Platform: string;
    /// <summary>Ordner für EXE und DCUs.</summary>
    OutputDir: string;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Folder: string;
    /// <summary>Wurzel des Repositorys zu Folder: Suchpfade dorthin gelten in der Arbeitskopie.</summary>
    Origin: string;
    /// <summary>Alles neu bauen statt nur Geändertes: Die Projektoptionen sind andere als beim vorigen Bau.</summary>
    Full: Boolean;
    /// <summary>Abbruchwunsch; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Ergebnis eines Baus über die Kommandozeile.</summary>
  TMcpCommandLineBuild = record
    /// <summary>False: kein nutzbarer Kommandozeilen-Compiler (Starter Edition, keine Installation, abgeschaltet);
    /// dann wurde nicht gebaut.</summary>
    Usable: Boolean;
    /// <summary>Ohne Fehler gebaut.</summary>
    Success: Boolean;
    /// <summary>Meldungen des Compilers.</summary>
    Messages: TArray<TCompilerMessage>;
    /// <summary>Bibliothekspfade der Installation, mit denen die IDE statt der Units des Stands die des Repositorys
    /// Origin baute; auch gefüllt, wenn nicht gebaut wurde.</summary>
    RepositorySources: TArray<string>;
  end;

  /// <summary>Bau über die Kommandozeile, vom Host gestellt.</summary>
  IMcpCommandLineBuilds = interface
    ['{2B7E4D19-5C83-4A6F-9D02-7E1A3C5B8F46}']
    /// <summary>Baut ein Projekt mit dcc32/dcc64 (nur Geändertes, mit Full alles) und wartet auf das Ende.</summary>
    function Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
  end;

implementation

end.
