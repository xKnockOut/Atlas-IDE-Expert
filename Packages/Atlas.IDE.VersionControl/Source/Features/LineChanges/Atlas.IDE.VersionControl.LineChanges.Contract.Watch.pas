/// <summary>Vertrag der Änderungsmarken: beobachtete Datei mit Vergleich, Zeilenhistorie und dem Commit einer
/// Zeile.</summary>
/// <remarks>
/// Stand der Änderungsmarken und der Zeilenhistorie (#507) für die Datei im oberen Editor als IAtlasLineWatch.
/// Umgesetzt in Atlas.IDE.VersionControl.LineChanges.Providers.Watch; die Shell reicht dem Hosting einen Erzeuger
/// (TAtlasNewLineWatch), weil jeder Neustart der Marken einen neuen Stand beginnt. Dienste kommen aus der Shell
/// (TAtlasLineWatchServices), Texte, Puffer und Neuzeichnen aus dem Hosting (TAtlasLineWatchHooks).</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Compared,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging;

type
  /// <summary>Text zur Vergleichsbasis ABase im System AKind; AMainBranch ist der Hauptbranch für den Abzweigpunkt, ''
  /// ohne.</summary>
  TAtlasLineBaseTextFunc = reference to function(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind;
    const AMainBranch: string): string;

  /// <summary>Datei und Text im oberen Editor; False ohne Editor.</summary>
  TAtlasTopTextFunc = reference to function(out AFileName, AText: string): Boolean;

  /// <summary>Ganze Nachrichten zu den Revisionen aus blame; läuft im Hintergrund.</summary>
  TAtlasLineMessagesFunc = reference to function(const AVcs: IAtlasVersionControl; const AFileName: string;
    const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>;

  /// <summary>Dienste des Stands, aus der Shell.</summary>
  TAtlasLineWatchServices = record
    /// <summary>Entscheidungen (#507).</summary>
    Plan: IAtlasLineChangesPlan;
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund (#571).</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Gewählte Vergleichsbasis und der Stand einer Datei darin (#898).</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>Staging-Bereich („Block stagen“, #898).</summary>
    Staging: IAtlasLineStaging;
  end;

  /// <summary>Was das Hosting zum Stand beiträgt.</summary>
  TAtlasLineWatchHooks = record
    /// <summary>Titel des alten Stands zu einer Basis.</summary>
    OldTitle: TAtlasLineBaseTextFunc;
    /// <summary>Basis in Worten, für BaseMissing.</summary>
    BaseText: TAtlasLineBaseTextFunc;
    /// <summary>Die gewählte Basis gibt es nicht; bekommt sie in Worten.</summary>
    BaseMissing: TProc<string>;
    /// <summary>Marken haben sich geändert: oberen Editor neu zeichnen.</summary>
    Repaint: TProc;
    /// <summary>Datei und Text, die jetzt im oberen Editor stehen.</summary>
    TopText: TAtlasTopTextFunc;
    /// <summary>Ganze Nachrichten laden (#1275)? Im Hauptthread; leer = nie.</summary>
    Wanted: TFunc<Boolean>;
    /// <summary>Lader der Nachrichten; im Hauptthread geholt, läuft im Hintergrund.</summary>
    Loader: TFunc<TAtlasLineMessagesFunc>;
  end;

  /// <summary>Abschnitt, für den ein Stand gilt: Er endet mit Reset und mit der Freigabe des Stands.</summary>
  IAtlasLineTurn = interface
    ['{7C0E9B52-3F6D-4A18-9D27-E1B84C5A60F3}']
    /// <summary>Lebt der Stand noch und gilt er für dieselbe Datei?</summary>
    function Valid: Boolean;
  end;

  /// <summary>Commit, der eine Zeile geändert hat, auch hinter einem Merge (#2588).</summary>
  TAtlasLineCommit = record
    /// <summary>Eintrag von blame, hinter einem Merge mit den Angaben des eigentlichen Commits.</summary>
    Entry: TAtlasVcsBlameLine;
    /// <summary>Ganze Nachricht dieses Commits, sofern geladen, sonst der Betreff.</summary>
    Message: string;
    /// <summary>Übersprungener Merge; '' ohne.</summary>
    Merge: string;
  end;

  /// <summary>Zeilenhistorie (blame) der beobachteten Datei auf der Platte und ihre Zuordnung zum Puffer. Nur im
  /// Hauptthread.</summary>
  IAtlasLineBlame = interface
    ['{3E6B0C94-7A1D-4F25-B8E3-92D5C10F7A6B}']
    /// <summary>blame ist geladen.</summary>
    function Ok: Boolean;
    /// <summary>Zeilenhistorie zur Pufferzeile ABufferLine; False ohne. AEntry: Eintrag von blame (-1 ohne), AUnsaved:
    /// Zeile nicht gespeichert.</summary>
    function EntryAt(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): Boolean;
    /// <summary>Gibt es den Eintrag AIndex von blame?</summary>
    function HasEntry(AIndex: Integer): Boolean;
    /// <summary>Eintrag AIndex von blame; vorher mit HasEntry prüfen.</summary>
    function Entry(AIndex: Integer): TAtlasVcsBlameLine;
    /// <summary>Ganze Nachricht, sofern geladen, sonst der Betreff aus blame.</summary>
    function MessageOf(const AEntry: TAtlasVcsBlameLine): string;
  end;

  /// <summary>Stand der Marken und der Zeilenhistorie für eine Datei. Nur im Hauptthread.</summary>
  IAtlasLineWatch = interface
    ['{6F41D8A2-05CE-4B93-A7F6-3D28E9B5C174}']
    /// <summary>Getter zu FileName.</summary>
    function GetFileName: string;
    /// <summary>Getter zu Compared.</summary>
    function GetCompared: TAtlasComparedLines;
    /// <summary>Getter zu Changes.</summary>
    function GetChanges: TAtlasLineChangeList;
    /// <summary>Getter zu Lines.</summary>
    function GetLines: TArray<string>;
    /// <summary>Alles vergessen; laufende Ergebnisse verfallen.</summary>
    procedure Reset;
    /// <summary>Nach Reset: Datei AFileName mit dem Text AText im Puffer beobachten.</summary>
    procedure Start(const AFileName, AText: string);
    /// <summary>Nach jedem Takt: Änderungen merken, Fälliges laden; True, wenn sich der Text geändert hat. AText liest
    /// den Puffer und läuft nur in einer Arbeitskopie.</summary>
    function Track(const AText: TFunc<string>; AGutterOn, ABlameOn: Boolean): Boolean;
    /// <summary>Jetziger Abschnitt; wer später antwortet, prüft ihn mit Valid.</summary>
    function Turn: IAtlasLineTurn;
    /// <summary>Ist AFileName die beobachtete Datei?</summary>
    function IsOf(const AFileName: string): Boolean;
    /// <summary>Art der Arbeitskopie; None ohne.</summary>
    function VcsKind: TAtlasVcsKind;
    /// <summary>Gehört der letzte Vergleich zum Text im Puffer?</summary>
    function Fresh: Boolean;
    /// <summary>Gibt es zum Text, der jetzt im Editor steht, noch keinen fertigen Vergleich? Anders als Fresh liest das
    /// den Puffer selbst und sieht auch eine Änderung seit dem letzten Takt.</summary>
    function Outdated: Boolean;
    /// <summary>Läuft der Vergleich zum selben Text neu? Bis er fertig ist, stehen die Blöcke noch dort.</summary>
    function Pending: Boolean;
    /// <summary>Ist der Stand der Vergleichsbasis gelesen?</summary>
    function HeadOk: Boolean;
    /// <summary>Titel für den alten Stand einer Änderung, mit der Basis, wenn es nicht die Arbeitskopie ist.</summary>
    function OldTitle: string;
    /// <summary>Basis, zu der der Stand gehört, wie in editor.gitGutter.base.</summary>
    function Base: string;
    /// <summary>Gehört der Stand zum letzten Commit der Arbeitskopie?</summary>
    function IsWorkingCopy: Boolean;
    /// <summary>Andere Basis gewählt: Fehlt auch sie, wird das wieder gemeldet.</summary>
    procedure ForgetMissingBase;
    /// <summary>Nimmt die Änderung AChange im Hintergrund in den Staging-Bereich auf, danach ADone im Hauptthread;
    /// False, wenn nichts gestartet wurde.</summary>
    function Stage(AChange: Integer; const ADone: TProc<TAtlasStageOutcome>): Boolean;
    /// <summary>Zeilenhistorie der beobachteten Datei; nach Reset leer.</summary>
    function Blame: IAtlasLineBlame;
    /// <summary>Commit zum Eintrag AEntry von blame (vorher mit HasEntry prüfen) an Pufferzeile ALine. Der Commit
    /// hinter einem Merge kommt beim ersten Mal später: Dann folgt AChanged im Hauptthread.</summary>
    function CommitOf(AEntry, ALine: Integer; const AChanged: TProc): TAtlasLineCommit;
    /// <summary>Beobachtete Datei; '' vor Start.</summary>
    property FileName: string read GetFileName;
    /// <summary>Letzter Vergleich.</summary>
    property Compared: TAtlasComparedLines read GetCompared;
    /// <summary>Änderungen des letzten Vergleichs.</summary>
    property Changes: TAtlasLineChangeList read GetChanges;
    /// <summary>Zeilen des Puffers beim letzten Vergleich.</summary>
    property Lines: TArray<string> read GetLines;
  end;

  /// <summary>Legt einen leeren Stand mit AHooks an.</summary>
  TAtlasNewLineWatch = reference to function(const AHooks: TAtlasLineWatchHooks): IAtlasLineWatch;

implementation

end.
