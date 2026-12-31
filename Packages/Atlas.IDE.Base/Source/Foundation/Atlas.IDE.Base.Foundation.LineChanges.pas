/// <summary>Vertrag zwischen Modulen: Änderungsmarken und Zeilenhistorie im Editor.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#1905, Modulregeln 4 und 6): Änderungsmarken und Zeilenhistorie im Editor (#507).
/// Das Modul Versionsverwaltung zeichnet sie und meldet für die Zeit, in der sein Teil läuft, ein IAtlasLineChanges bei
/// TAtlasLineChangeMarks (Atlas.IDE.Base.Core.LineChanges) an (Provide über seinen Scope). Base fragt darüber die
/// Übersichtsleiste (Snapshot), die Tasten und die Palette (Enabled, GoToChange); ohne Modul antwortet ein
/// Null-Objekt: keine Marken, Tasten ohne Wirkung. Der Tracker ergänzt die Zeilenhistorie um Issues (#1275): Er
/// legt seine Haken mit ProvideBlameHooks bei Base ab und löst sie beim Stoppen (Regel 3); das Modul holt sie über
/// BlameHooks, sobald es läuft oder BlameHooksChanged kommt. So kennen sich Tracker und Versionsverwaltung nicht.
/// Die Editor-Funktionen fragen die Marken über IAtlasLineChangesLookup, das Base bereitstellt (#2929).
/// Nur Interfaces, Records und Methodenreferenzen; alle Aufrufe im Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.LineChanges;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Commit der Zeilenhistorie (#1275), wie ihn Randanzeige und Hover zeigen.</summary>
  TAtlasBlameCommit = record
    FileName: string;
    Kind: TAtlasVcsKind;
    Revision: string;
    Author: string;
    /// <summary>UTC.</summary>
    Date: TDateTime;
    /// <summary>Ganze Nachricht, sofern geladen (Haken Messages), sonst der Betreff aus blame (SVN: leer).</summary>
    Message: string;
    /// <summary>Zeile im Puffer, 0-basiert.</summary>
    Line: Integer;
    /// <summary>Datei im Commit wie in TAtlasVcsBlameLine.RepositoryPath; '' = wie FileName.</summary>
    RepositoryPath: string;
  end;

  /// <summary>Ganze Nachrichten zu den Revisionen aus blame; läuft im Hintergrund.</summary>
  TAtlasBlameMessagesHook = reference to function(const AVcs: IAtlasVersionControl; const AFileName: string;
    const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>;
  /// <summary>Hover ergänzen: AText erweitern, Links setzen; False = Hover wie bisher.</summary>
  TAtlasBlameDescribeHook = reference to function(const ACommit: TAtlasBlameCommit; var AText: string;
    out ALinks: TArray<string>): Boolean;
  /// <summary>Klick auf den Link AIndex des Hovers.</summary>
  TAtlasBlameLinkHook = reference to procedure(const ACommit: TAtlasBlameCommit; AIndex: Integer);

  /// <summary>Ergänzungen der Zeilenhistorie (Issues, #1275); der Tracker legt sie bei Base ab.</summary>
  TAtlasBlameHooks = record
    /// <summary>Ganze Nachrichten laden? Vor jedem blame und einmal je Sekunde gefragt (Hauptthread).</summary>
    Wanted: TFunc<Boolean>;
    Messages: TAtlasBlameMessagesHook;
    /// <summary>Anhang hinter der Zeit in der Randanzeige (" · ATL-97") zur Nachricht; '' ohne.</summary>
    Suffix: TFunc<string, string>;
    Describe: TAtlasBlameDescribeHook;
    Link: TAtlasBlameLinkHook;
  end;

  /// <summary>Änderungsmarken und Zeilenhistorie des Moduls Versionsverwaltung.</summary>
  IAtlasLineChanges = interface
    ['{7C2E4A91-5B3D-4F68-9E0A-1D6C8B4F2A37}']
    /// <summary>Sind die Änderungsmarken eingeschaltet (für Palette und Tastenkürzel)?</summary>
    function Enabled: Boolean;
    /// <summary>Cursor auf die erste Zeile der nächsten (AForward) bzw. vorigen Änderung, reihum.</summary>
    procedure GoToChange(AForward: Boolean);
    /// <summary>Letzter Vergleich für AFileName (Übersichtsleiste #519); False ohne.</summary>
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    /// <summary>Commit der Randanzeige unter X, Y (Fensterkoordinaten von AWnd); False ohne.</summary>
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    /// <summary>Hover der Zeilenhistorie neu aufbauen, falls er offen ist.</summary>
    procedure RefreshBlameTip;
    /// <summary>Schließt den Hover der Zeilenhistorie, falls er offen ist.</summary>
    procedure HideBlameTip;
    /// <summary>Die Haken bei Base haben sich geändert (TAtlasLineChangeMarks.BlameHooks neu lesen).</summary>
    procedure BlameHooksChanged;
  end;

  /// <summary>Stellt Base bereit (#2929): die gerade angemeldeten Marken, ohne Modul ein Null-Objekt. Der Aufrufer
  /// hält das Ergebnis nicht über den Aufruf hinaus.</summary>
  IAtlasLineChangesLookup = interface
    ['{1E635F8F-F6E7-4200-85C8-94B00FA5EAD5}']
    /// <summary>Die gerade angemeldeten Marken; ohne Modul ein Null-Objekt.</summary>
    function Current: IAtlasLineChanges;
  end;

implementation

end.
