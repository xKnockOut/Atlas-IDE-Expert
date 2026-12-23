/// <summary>Liest die Ausgaben von svn --xml (info, status, blame, log und weitere) für die
/// Versionsverwaltung.</summary>
/// <remarks>
/// Liest die Ausgaben von svn für die Versionsverwaltung (#571, Weg aus #276).
/// Alle Aufrufe mit --xml: Die Ausgabe ist dann UTF-8, unabhängig von Sprache
/// und Codepage der Konsole.
///   svn info --xml        Wurzel der Arbeitskopie, Pfad im Repository, Revision
///   svn status --xml      geänderte, neue und unversionierte Dateien
///   svn diff --summarize --xml  geänderte Dateien gegenüber einer Revision (#2055)
///   svn blame --xml       Zeilenherkunft
///   svn log -g -v --xml   Merge mit den übernommenen Revisionen als Einträge im Eintrag (#2588)
///   svn log --xml         Revisionen mit Autor, Zeit und Nachricht (#1275)
/// Nur „svn log --diff“ (#1275) gibt es nicht als XML: Je Revision eine Zeile
/// aus 72 „-“, der Kopf „r12 | autor | zeit | 3 lines“ (die Anzahl der
/// Nachrichtenzeilen steht vorn im letzten Feld, das Wort ist übersetzt), eine
/// Leerzeile, die Nachricht und der Unterschied. Den Unterschied liest der
/// Parser nach seinen Blockgrößen; eine gelöschte Zeile aus lauter „-“ beendet
/// die Revision deshalb nicht. Der Text kommt in der Kodierung der Konsole;
/// gebraucht werden nur Revision und Unterschied.
/// Der Branch ist der Pfad im Repository: "^/trunk" wird "trunk",
/// "^/projekt/branches/x/src" wird "branches/x"; ohne übliche Ablage
/// (trunk, branches, tags) der ganze Pfad ohne "^/".
/// Für die Entwicklung zu einem Issue (#1269):
///   svn log --xml -v --search &lt;Text&gt; -l &lt;N&gt; ^/   Commits mit Dateien im ganzen
///                                                Repository; Pfade im Repository
///                                                ("/branches/x/src/A.pas")
///   svn list --xml ^/branches                     Branches mit letztem Commit
/// Ein Pfad im Repository gehört zur Arbeitskopie, wenn er im selben Projekt
/// liegt (Teil vor trunk/branches/tags) und hinter dem Branch mit dem Unterordner
/// der Arbeitskopie beginnt: "/branches/x/src/A.pas" ist bei einer Arbeitskopie von
/// "^/trunk" die Datei "src\A.pas" unter der Wurzel.</remarks>
unit Atlas.VersionControl.Repository.Internals.SvnParser;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Ein Eintrag aus svn status mit seiner Änderungsliste (#2589).</summary>
  TAtlasSvnListedPath = record
    /// <summary>Vollständiger Pfad.</summary>
    Path: string;
    /// <summary>Name der Änderungsliste; '' ohne.</summary>
    ChangeList: string;
    /// <summary>Kennt svn die Datei (auch neu, gelöscht oder verschoben)?</summary>
    Versioned: Boolean;
    /// <summary>Gilt der Eintrag eines Ordners auch für alles darunter? Nicht bei geänderten Eigenschaften oder einem
    /// Konflikt des Ordners selbst.</summary>
    Covers: Boolean;
    /// <summary>Hinzugefügt, gelöscht oder ersetzt: Unterhalb eines solchen Ordners überträgt svn nur mit ihm.
    /// </summary>
    Scheduled: Boolean;
    /// <summary>Fehlt auf der Platte ohne svn delete, oder etwas anderes steht an der Stelle; svn commit übergeht den
    /// Eintrag.</summary>
    Missing: Boolean;
  end;

  TAtlasSvnInfo = record
    /// <summary>Wurzel der Arbeitskopie (wcroot-abspath).</summary>
    Root: string;
    /// <summary>Pfad im Repository ohne "^/", z. B. "projekt/branches/x".</summary>
    RelativeUrl: string;
    /// <summary>Revision der Arbeitskopie.</summary>
    Revision: string;
  end;

  /// <summary>Revision aus svn log --diff (#1275).</summary>
  TAtlasSvnLogDiff = record
    Revision: string;
    /// <summary>Zeilen des Unterschieds (ab „Index:“).</summary>
    Patch: TArray<string>;
  end;

  /// <summary>Übernommene Revision eines Merges (#2588).</summary>
  TAtlasSvnMerged = record
    /// <summary>Revision, Autor, Zeit und Nachricht.</summary>
    Commit: TAtlasVcsLineCommit;
    /// <summary>Geänderte Dateien als Pfade im Repository ("/branches/x/src/A.pas").</summary>
    Files: TArray<string>;
  end;

  /// <summary>Merge aus svn log -g (#2588).</summary>
  TAtlasSvnMergeLog = record
    /// <summary>Pfade im Repository, deren Eigenschaften der Merge geändert hat; darunter der, in den er übernommen hat
    /// (svn:mergeinfo).</summary>
    Targets: TArray<string>;
    /// <summary>Übernommene Revisionen, auch die eines Merges im Branch; ohne zurückgenommene.</summary>
    Merged: TArray<TAtlasSvnMerged>;
  end;

  TAtlasSvnParser = class
  public const
    /// <summary>Trennzeile vor jeder Revision in svn log.</summary>
    cLogSeparator = '------------------------------------------------------------------------';
  public
    /// <summary>Ausgabe von "svn info --xml" (erster Eintrag).</summary>
    class function ParseInfo(const AText: string): TAtlasSvnInfo; static;
    /// <summary>Branch aus dem Pfad im Repository (siehe Kopf der Unit).</summary>
    class function BranchOf(const ARelativeUrl: string): string; static;
    /// <summary>Ausgabe von "svn status --xml"; relative Pfade gelten unter ARoot. Unveränderte, ignorierte
    /// und externe Einträge entfallen.</summary>
    class function ParseStatus(const AText, ARoot: string): TArray<TAtlasVcsChange>; static;
    /// <summary>Alle Einträge aus svn status --xml mit ihrer Änderungsliste (#2589), auch unveränderte Dateien, die nur
    /// wegen ihrer Liste genannt werden.</summary>
    class function ParseChangeLists(const AText, ARoot: string): TArray<TAtlasSvnListedPath>; static;
    /// <summary>Ausgabe von svn diff --summarize --xml in der Wurzel ARoot: Dateien ohne Ordner und ohne reine
    /// Änderungen an Eigenschaften (#2055).</summary>
    class function ParseSummary(const AText, ARoot: string): TArray<TAtlasVcsChange>; static;
    /// <summary>Ignorierte Einträge aus "svn status --xml --no-ignore" (#2303), wie svn sie nennt, mit "/".</summary>
    class function ParseIgnored(const AText: string): TArray<string>; static;
    /// <summary>Ausgabe von "svn blame --xml".</summary>
    class function ParseBlame(const AText: string): TArray<TAtlasVcsBlameLine>; static;
    /// <summary>Ausgabe von "svn log -g -v --xml -c &lt;Revision&gt;" (#2588): der Merge mit allem, was er übernommen
    /// hat; Merged ist leer, wenn die Revision kein Merge ist.</summary>
    class function ParseMergeLog(const AText: string): TAtlasSvnMergeLog; static;
    /// <summary>Art aus wc-status item und props; False für Einträge ohne Änderung.</summary>
    class function KindOf(const AItem, AProps: string; out AKind: TAtlasVcsChangeKind): Boolean; static;
    /// <summary>Ausgabe von "svn log --xml" (#1275): Revision, Autor, Zeit und Nachricht, ohne Patch.</summary>
    class function ParseLog(const AText: string): TArray<TAtlasVcsLineCommit>; overload; static;
    /// <summary>Ausgabe von "svn log --diff" (#1275): je Revision ihr Unterschied, in der Reihenfolge der Ausgabe.
    /// Löst EAtlasVcsParse aus, wenn ein Kopf fehlt.</summary>
    class function ParseLogDiff(const AText: string): TArray<TAtlasSvnLogDiff>; static;
    /// <summary>Ausgabe von "svn log --xml -v"; ARelativeUrl: Pfad der Arbeitskopie im Repository (ohne "^/"),
    /// ARoot ihre Wurzel. Dateien außerhalb der Arbeitskopie behalten nur RepositoryPath.</summary>
    class function ParseLog(const AText, ARoot, ARelativeUrl: string): TArray<TAtlasVcsLogEntry>; overload; static;
    /// <summary>Ausgabe von "svn list --xml": Einträge mit Name und letztem Commit; ACurrent ist der Name des
    /// Branchs, auf dem die Arbeitskopie steht ('' außerhalb).</summary>
    class function ParseList(const AText, ACurrent: string): TArray<TAtlasVcsRef>; static;
    /// <summary>Vollständiger Pfad in der Arbeitskopie zu ARepositoryPath; '' außerhalb (siehe Kopf der Unit).
    /// </summary>
    class function LocalPath(const ARoot, ARelativeUrl, ARepositoryPath: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Internals.Text,
  Atlas.VersionControl.Repository.Internals.LineTrace;

const
  /// <summary>Meldungen zu unerwarteter Ausgabe der Werkzeuge: nur für Tests und Fehlersuche, die Aufrufer
  /// werten EAtlasVcsParse als Fehlschlag aus, ohne den Text zu zeigen.</summary>
  cLogRevisionMissing = 'svn log: revision fehlt';
  cBlameLineMissing = 'svn blame: line-number fehlt';
  cLogDiffHeaderMissing = 'svn log --diff: Kopf erwartet';
  cInfoEntryMissing = 'svn info: kein Eintrag';
  /// <summary>Trenner der Felder im Kopf eines Eintrags von svn log ("r12 | autor | datum | 3 lines").</summary>
  cLogFieldBar = ' | ';
  /// <summary>Höchstzahl der Ziffern der Zeilenzahl im Kopf; längere gelten als ungültig.</summary>
  cMaxLineCountDigits = 6;
  /// <summary>Platz für die ersten Zeilen bzw. Einträge, bevor die Liste wächst.</summary>
  cInitialPatchLines = 16;
  cInitialLogEntries = 4;

function ActionKind(const AAction: string): TAtlasVcsChangeKind;
begin
  if AAction = 'A' then
  begin
    Result := TAtlasVcsChangeKind.Added;
  end
  else if AAction = 'D' then
  begin
    Result := TAtlasVcsChangeKind.Deleted;
  end
  else if AAction = 'R' then
  begin
    Result := TAtlasVcsChangeKind.Replaced;
  end
  else
  begin
    Result := TAtlasVcsChangeKind.Modified;
  end;
end;

/// <summary>Kopf "r12 | autor | zeit | 3 lines": Revision und Anzahl der Nachrichtenzeilen.</summary>
function ReadLogHeader(const ALine: string; out ARevision: string; out ALines: Integer): Boolean;
var
  mBar, mPos: Integer;
  mLast: string;
begin
  ARevision := '';
  ALines := 0;
  mBar := Pos(cLogFieldBar, ALine);
  Result := (Length(ALine) > 1) and (ALine[1] = 'r') and (mBar > 2);
  if not Result then
  begin
    Exit;
  end;
  ARevision := Copy(ALine, 2, mBar - 2);
  for mPos := 1 to Length(ARevision) do
  begin
    if not CharInSet(ARevision[mPos], ['0'..'9']) then
    begin
      Exit(False);
    end;
  end;
  mLast := ALine;
  while Pos(cLogFieldBar, mLast) > 0 do
  begin
    mLast := Copy(mLast, Pos(cLogFieldBar, mLast) + Length(cLogFieldBar), MaxInt);
  end;
  mPos := 1;
  while (mPos <= Length(mLast)) and CharInSet(mLast[mPos], ['0'..'9']) do
  begin
    Inc(mPos);
  end;
  if (mPos = 1) or (mPos - 1 > cMaxLineCountDigits) or not TryStrToInt(Copy(mLast, 1, mPos - 1), ALines) then
  begin
    ALines := 0;
  end;
end;

/// <summary>Zerlegt einen Pfad im Repository in Projekt (vor trunk/branches/x/tags/x), Branch und Rest; False ohne
/// übliche Ablage.</summary>
function SplitLayout(const APath: string; out AProject, ABranch, ARest: string): Boolean;
var
  mParts: TArray<string>;
  mIndex, mStart: Integer;
  mPart: string;
begin
  AProject := '';
  ABranch := '';
  ARest := '';
  mParts := APath.Split(['/'], TStringSplitOptions.ExcludeEmpty);
  for mIndex := 0 to High(mParts) do
  begin
    mPart := LowerCase(mParts[mIndex]);
    mStart := -1;
    if mPart = 'trunk' then
    begin
      mStart := mIndex + 1;
    end
    else if ((mPart = 'branches') or (mPart = 'tags')) and (mIndex < High(mParts)) then
    begin
      mStart := mIndex + 2;
    end;
    if mStart < 0 then
    begin
      Continue;
    end;
    AProject := string.Join('/', Copy(mParts, 0, mIndex));
    ABranch := string.Join('/', Copy(mParts, mIndex, mStart - mIndex));
    ARest := string.Join('/', Copy(mParts, mStart, Length(mParts) - mStart));
    Exit(True);
  end;
  Result := False;
end;

type
  /// <summary>Grundgerüst der Leser für svn --xml: verteilt die Knoten auf OnStart, OnEnd und OnText.</summary>
  TSvnXmlScan = class
  strict protected
    FReader: TAtlasVcsXmlReader;
    /// <summary>Offenes Element für Text; die Leser setzen es selbst.</summary>
    FElement: string;
    /// <summary>True beendet den Lauf vor dem nächsten Knoten.</summary>
    FDone: Boolean;
    procedure OnStart; virtual;
    procedure OnEnd; virtual;
    procedure OnText; virtual;
    /// <summary>Merkt sich das Element des StartTag, wenn es nicht leer ist.</summary>
    procedure KeepElement;
  public
    procedure Run(const AText: string);
  end;

  TSvnInfoScan = class(TSvnXmlScan)
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  strict private
    FInfo: TAtlasSvnInfo;
    FEntryCount: Integer;
    FUrl, FRepositoryRoot: string;
  public
    property Info: TAtlasSvnInfo read FInfo;
    /// <summary>Gelesene entry-Elemente; 0 = keine Ausgabe von svn info.</summary>
    property EntryCount: Integer read FEntryCount;
    property Url: string read FUrl;
    property RepositoryRoot: string read FRepositoryRoot;
  end;

  TSvnStatusScan = class(TSvnXmlScan)
  strict private
    FRoot, FPath: string;
    FInEntry: Boolean;
    /// <summary>Nimmt den Eintrag FPath mit dem Stand AItem (Eigenschaften AProps) auf; AMovedFrom ist der bisherige
    /// Pfad nach svn move, sonst ''.</summary>
    procedure AddChange(const AItem, AProps, AMovedFrom: string);
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
  strict private
    FChanges: TArray<TAtlasVcsChange>;
    /// <summary>Pfade der ignorierten Einträge mit "/".</summary>
    FIgnored: TArray<string>;
  public
    constructor Create(const ARoot: string);
    property Changes: TArray<TAtlasVcsChange> read FChanges;
    /// <summary>Pfade der ignorierten Einträge mit "/" (nur mit --no-ignore).</summary>
    property Ignored: TArray<string> read FIgnored;
  end;

  /// <summary>Einträge und Änderungslisten aus svn status --xml.</summary>
  TSvnChangeListScan = class(TSvnXmlScan)
  strict private
    FRoot, FPath, FChangeList: string;
    FPaths: TArray<TAtlasSvnListedPath>;
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
  public
    /// <summary>Leser für eine Ausgabe, deren Pfade unter ARoot gelten.</summary>
    constructor Create(const ARoot: string);
    /// <summary>Gelesene Einträge.</summary>
    property Paths: TArray<TAtlasSvnListedPath> read FPaths;
  end;

  /// <summary>Dateien aus svn diff --summarize --xml.</summary>
  TSvnSummaryScan = class(TSvnXmlScan)
  strict private
    FRoot, FItem: string;
    FChanges: TArray<TAtlasVcsChange>;
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  public
    /// <summary>Leser für eine Ausgabe, deren Pfade unter ARoot gelten.</summary>
    constructor Create(const ARoot: string);
    /// <summary>Gelesene Dateien.</summary>
    property Changes: TArray<TAtlasVcsChange> read FChanges;
  end;

  TSvnLogScan = class(TSvnXmlScan)
  strict private
    FRoot, FRelativeUrl, FKind: string;
    FInEntry: Boolean;
    FEntry: TAtlasVcsLogEntry;
    FFile: TAtlasVcsLogFile;
    FFiles: TList<TAtlasVcsLogFile>;
    FEntries: TList<TAtlasVcsLogEntry>;
    procedure StartEntry;
    procedure StartPath;
    procedure SetMessage(const AText: string);
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  public
    constructor Create(const ARoot, ARelativeUrl: string);
    destructor Destroy; override;
    function Entries: TArray<TAtlasVcsLogEntry>;
  end;

  TSvnListScan = class(TSvnXmlScan)
  strict private
    FCurrent: string;
    FRef: TAtlasVcsRef;
    FInEntry: Boolean;
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  strict private
    FRefs: TArray<TAtlasVcsRef>;
  public
    constructor Create(const ACurrent: string);
    property Refs: TArray<TAtlasVcsRef> read FRefs;
  end;

  TSvnBlameScan = class(TSvnXmlScan)
  strict private
    FItem: TAtlasVcsBlameLine;
    FInEntry, FInMerged: Boolean;
    procedure StartEntry;
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  strict private
    FLines: TArray<TAtlasVcsBlameLine>;
  public
    property Lines: TArray<TAtlasVcsBlameLine> read FLines;
  end;

  /// <summary>Liest svn log -g -v --xml mit verschachtelten Einträgen (#2588). Pfade und Nachricht eines Eintrags
  /// stehen vor den Einträgen darin; gelesen wird deshalb immer in den zuletzt begonnenen.</summary>
  TSvnMergeScan = class(TSvnXmlScan)
  strict private
    /// <summary>Tiefe der offenen Einträge; der äußere ist der Merge.</summary>
    FDepth: Integer;
    /// <summary>Der zuletzt begonnene Eintrag ist eine übernommene Revision.</summary>
    FInMerged: Boolean;
    /// <summary>Art des offenen Pfads und ob sich Eigenschaften geändert haben.</summary>
    FIsFile, FHasProps: Boolean;
    FLog: TAtlasSvnMergeLog;
    /// <summary>Beginnt einen Eintrag.</summary>
    procedure StartEntry;
    /// <summary>Pfad APath des Merges bzw. der übernommenen Revision.</summary>
    procedure AddPath(const APath: string);
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  public
    /// <summary>Gelesener Merge.</summary>
    property Log: TAtlasSvnMergeLog read FLog;
  end;

  TSvnLineLogScan = class(TSvnXmlScan)
  strict private
    FItem: TAtlasVcsLineCommit;
    FInEntry: Boolean;
  strict protected
    procedure OnStart; override;
    procedure OnEnd; override;
    procedure OnText; override;
  strict private
    FCommits: TArray<TAtlasVcsLineCommit>;
  public
    property Commits: TArray<TAtlasVcsLineCommit> read FCommits;
  end;

  /// <summary>Liest svn log --diff Revision für Revision (#1275).</summary>
  TSvnLogDiffReader = class
  strict private
    FLines, FPatch: TArray<string>;
    FIndex, FCount: Integer;
    procedure Add(const ALine: string);
    function AtSeparator: Boolean;
    procedure ReadHunk(const AHunk: TAtlasVcsHunk);
    function ReadPatch: TArray<string>;
  public
    constructor Create(const AText: string);
    /// <summary>Nächste Revision; False am Ende. Löst EAtlasVcsParse aus, wenn ein Kopf fehlt.</summary>
    function Next(out AItem: TAtlasSvnLogDiff): Boolean;
  end;

{ TSvnXmlScan }

procedure TSvnXmlScan.OnStart;
begin
  // Ohne Wirkung, wenn der Leser StartTag nicht braucht.
end;

procedure TSvnXmlScan.OnEnd;
begin
  // Ohne Wirkung, wenn der Leser EndTag nicht braucht.
end;

procedure TSvnXmlScan.OnText;
begin
  // Ohne Wirkung, wenn der Leser keinen Text braucht.
end;

procedure TSvnXmlScan.KeepElement;
begin
  if not FReader.EmptyElement then
  begin
    FElement := FReader.Name;
  end;
end;

procedure TSvnXmlScan.Run(const AText: string);
begin
  FReader := TAtlasVcsXmlReader.Create(AText);
  try
    while not FDone and FReader.Next do
    begin
      case FReader.Node of
        TAtlasVcsXmlNode.StartTag:
          OnStart;
        TAtlasVcsXmlNode.EndTag:
          OnEnd;
        TAtlasVcsXmlNode.Text:
          OnText;
      end;
    end;
  finally
    FreeAndNil(FReader);
  end;
end;

{ TSvnInfoScan }

procedure TSvnInfoScan.OnStart;
begin
  if FReader.Name = 'entry' then
  begin
    Inc(FEntryCount);
    // Nur der erste Eintrag zählt.
    if FEntryCount = 1 then
    begin
      FInfo.Revision := FReader.Attr('revision');
    end;
  end;
  KeepElement;
end;

procedure TSvnInfoScan.OnEnd;
begin
  FElement := '';
  FDone := FReader.Name = 'entry';
end;

procedure TSvnInfoScan.OnText;
const
  // Elemente in der Reihenfolge von cElements.
  cElements: array[0..3] of string = ('wcroot-abspath', 'relative-url', 'url', 'root');
  cWorkingRoot = 0;
  cRelativeUrl = 1;
  cUrl = 2;
  cRepositoryRoot = 3;
begin
  case IndexStr(FElement, cElements) of
    cWorkingRoot:
      FInfo.Root := VcsNormalizeDir(FReader.Value);
    cRelativeUrl:
      FInfo.RelativeUrl := Trim(FReader.Value);
    cUrl:
      FUrl := Trim(FReader.Value);
    cRepositoryRoot:
      FRepositoryRoot := Trim(FReader.Value);
  end;
end;

/// <summary>Pfad im Repository ohne "^/"; svn vor 1.8 kennt relative-url nicht: dann aus url und root.</summary>
function InfoRelativeUrl(const ARelativeUrl, AUrl, ARepositoryRoot: string): string;
begin
  Result := ARelativeUrl;
  if (Result = '') and (ARepositoryRoot <> '') and (Copy(AUrl, 1, Length(ARepositoryRoot)) = ARepositoryRoot) then
  begin
    Result := '^' + Copy(AUrl, Length(ARepositoryRoot) + 1, MaxInt);
  end;
  if Copy(Result, 1, 1) = '^' then
  begin
    Delete(Result, 1, 1);
  end;
  while Copy(Result, 1, 1) = '/' do
  begin
    Delete(Result, 1, 1);
  end;
end;

{ TSvnStatusScan }

constructor TSvnStatusScan.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
end;

/// <summary>Absoluter Pfad (Laufwerk, "/" oder UNC)?</summary>
function IsAbsolutePath(const APath: string): Boolean;
begin
  Result := (Pos(':', APath) = 2) or (Copy(APath, 1, 1) = '/') or (Copy(APath, 1, 2) = '\\');
end;

procedure TSvnStatusScan.OnStart;
var
  mItem: string;
begin
  if FReader.Name = 'entry' then
  begin
    FInEntry := True;
    FPath := FReader.Attr('path');
  end
  else if (FReader.Name = 'wc-status') and FInEntry then
  begin
    if FReader.Attr('item') = 'ignored' then
    begin
      FIgnored := FIgnored + [FPath.Replace('\', '/')];
    end;
    // Baumkonflikt: Der Zustand der Datei heißt dabei added, deleted, replaced oder missing.
    mItem := FReader.Attr('item');
    if FReader.Attr('tree-conflicted') = 'true' then
    begin
      mItem := 'conflicted';
    end;
    AddChange(mItem, FReader.Attr('props'), FReader.Attr('moved-from'));
    // Nur der erste wc-status je Eintrag; repos-status (mit --show-updates) folgt getrennt.
    FInEntry := False;
  end;
end;

procedure TSvnStatusScan.OnEnd;
begin
  if FReader.Name = 'entry' then
  begin
    FInEntry := False;
  end;
end;

/// <summary>APath aus der Ausgabe von svn in der Wurzel ARoot als vollständiger Pfad.</summary>
function FullSvnPath(const ARoot, APath: string): string;
begin
  // Absolute Pfade (bei absolutem Ziel) bleiben, relative gelten unter der Wurzel.
  if IsAbsolutePath(APath) then
  begin
    Result := VcsNormalizeDir(APath);
  end
  else
  begin
    Result := VcsFullPath(ARoot, APath);
  end;
end;

procedure TSvnStatusScan.AddChange(const AItem, AProps, AMovedFrom: string);
var
  mChange: TAtlasVcsChange;
  mKind: TAtlasVcsChangeKind;
begin
  if not TAtlasSvnParser.KindOf(AItem, AProps, mKind) or (FPath = '') then
  begin
    Exit;
  end;
  mChange := Default(TAtlasVcsChange);
  mChange.Path := FullSvnPath(FRoot, FPath);
  if AMovedFrom <> '' then
  begin
    mChange.OldPath := FullSvnPath(FRoot, AMovedFrom);
  end;
  mChange.Kind := mKind;
  mChange.Staged := False;
  mChange.Unstaged := True;
  FChanges := FChanges + [mChange];
end;

{ TSvnSummaryScan }

constructor TSvnSummaryScan.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
end;

procedure TSvnSummaryScan.OnStart;
begin
  FItem := '';
  if (FReader.Name = 'path') and (FReader.Attr('kind') = 'file') then
  begin
    FItem := FReader.Attr('item');
  end;
end;

procedure TSvnSummaryScan.OnEnd;
begin
  FItem := '';
end;

procedure TSvnSummaryScan.OnText;
var
  mChange: TAtlasVcsChange;
begin
  mChange := Default(TAtlasVcsChange);
  if (FItem <> '') and TAtlasSvnParser.KindOf(FItem, '', mChange.Kind) then
  begin
    mChange.Path := FullSvnPath(FRoot, FReader.Value);
    mChange.Unstaged := True;
    FChanges := FChanges + [mChange];
  end;
end;

{ TSvnChangeListScan }

constructor TSvnChangeListScan.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
end;

procedure TSvnChangeListScan.OnStart;
const
  cNotVersioned: array[0..3] of string = ('unversioned', 'ignored', 'none', 'external');
  cScheduled: array[0..2] of string = ('added', 'deleted', 'replaced');
  cMissing: array[0..1] of string = ('missing', 'obstructed');
var
  mPath: TAtlasSvnListedPath;
  mItem: string;
begin
  if FReader.Name = 'changelist' then
  begin
    FChangeList := FReader.Attr('name');
  end
  else if FReader.Name = 'entry' then
  begin
    FPath := FReader.Attr('path');
  end
  else if (FReader.Name = 'wc-status') and (FPath <> '') then
  begin
    mItem := FReader.Attr('item');
    mPath.Path := FullSvnPath(FRoot, FPath);
    mPath.ChangeList := FChangeList;
    mPath.Versioned := IndexStr(mItem, cNotVersioned) < 0;
    mPath.Scheduled := IndexStr(mItem, cScheduled) >= 0;
    mPath.Missing := IndexStr(mItem, cMissing) >= 0;
    mPath.Covers := not mPath.Versioned or mPath.Scheduled or mPath.Missing;
    FPaths := FPaths + [mPath];
    FPath := '';
  end;
end;

procedure TSvnChangeListScan.OnEnd;
begin
  if FReader.Name = 'changelist' then
  begin
    FChangeList := '';
  end;
end;

{ TSvnLogScan }

constructor TSvnLogScan.Create(const ARoot, ARelativeUrl: string);
begin
  inherited Create;
  FRoot := ARoot;
  FRelativeUrl := ARelativeUrl;
  FFiles := TList<TAtlasVcsLogFile>.Create;
  FEntries := TList<TAtlasVcsLogEntry>.Create;
end;

destructor TSvnLogScan.Destroy;
begin
  FreeAndNil(FFiles);
  FreeAndNil(FEntries);
  inherited;
end;

procedure TSvnLogScan.OnStart;
begin
  if FReader.Name = 'logentry' then
  begin
    StartEntry;
  end
  else if FInEntry and (FReader.Name = 'path') then
  begin
    StartPath;
  end
  else
  begin
    KeepElement;
  end;
end;

procedure TSvnLogScan.OnEnd;
begin
  if FInEntry and (FReader.Name = 'path') and (FFile.RepositoryPath <> '') and (FKind <> 'dir') then
  begin
    FFile.Path := TAtlasSvnParser.LocalPath(FRoot, FRelativeUrl, FFile.RepositoryPath);
    FFiles.Add(FFile);
  end
  else if FInEntry and (FReader.Name = 'logentry') then
  begin
    FEntry.Files := FFiles.ToArray;
    FEntries.Add(FEntry);
    FInEntry := False;
  end;
  FElement := '';
end;

procedure TSvnLogScan.OnText;
var
  mDate: TDateTime;
begin
  if not FInEntry then
  begin
    Exit;
  end;
  if FElement = 'author' then
  begin
    FEntry.Author := FReader.Value;
  end
  else if (FElement = 'date') and VcsParseIsoDate(FReader.Value, mDate) then
  begin
    FEntry.Date := mDate;
  end
  else if FElement = 'path' then
  begin
    FFile.RepositoryPath := Trim(FReader.Value);
  end
  else if FElement = 'msg' then
  begin
    SetMessage(FReader.Value);
  end;
end;

procedure TSvnLogScan.StartEntry;
begin
  FEntry := Default(TAtlasVcsLogEntry);
  FEntry.Revision := FReader.Attr('revision');
  if FEntry.Revision = '' then
  begin
    raise EAtlasVcsParse.Create(cLogRevisionMissing);
  end;
  FFiles.Clear;
  FInEntry := not FReader.EmptyElement;
  if not FInEntry then
  begin
    FEntries.Add(FEntry);
  end;
end;

procedure TSvnLogScan.StartPath;
begin
  FFile := Default(TAtlasVcsLogFile);
  FFile.Kind := ActionKind(FReader.Attr('action'));
  FKind := FReader.Attr('kind');
  KeepElement;
end;

procedure TSvnLogScan.SetMessage(const AText: string);
var
  mBreak: Integer;
begin
  FEntry.Message := StringReplace(AText, #13#10, #10, [rfReplaceAll]).TrimRight([#10, #13, ' ']);
  mBreak := Pos(#10, FEntry.Message);
  if mBreak > 0 then
  begin
    FEntry.Summary := Copy(FEntry.Message, 1, mBreak - 1);
  end
  else
  begin
    FEntry.Summary := FEntry.Message;
  end;
end;

function TSvnLogScan.Entries: TArray<TAtlasVcsLogEntry>;
begin
  Result := FEntries.ToArray;
end;

{ TSvnListScan }

constructor TSvnListScan.Create(const ACurrent: string);
begin
  inherited Create;
  FCurrent := ACurrent;
end;

procedure TSvnListScan.OnStart;
begin
  if FReader.Name = 'entry' then
  begin
    FRef := Default(TAtlasVcsRef);
    FRef.Remote := True;
    // Nur Ordner sind Branches.
    FInEntry := (FReader.Attr('kind') = 'dir') and not FReader.EmptyElement;
  end
  else if (FReader.Name = 'commit') and FInEntry then
  begin
    FRef.Revision := FReader.Attr('revision');
  end
  else
  begin
    KeepElement;
  end;
end;

procedure TSvnListScan.OnEnd;
begin
  if FInEntry and (FReader.Name = 'entry') then
  begin
    FInEntry := False;
    if FRef.Name <> '' then
    begin
      FRef.LocalName := FRef.Name;
      FRef.Current := SameText(FRef.Name, FCurrent);
      FRefs := FRefs + [FRef];
    end;
  end;
  FElement := '';
end;

procedure TSvnListScan.OnText;
var
  mDate: TDateTime;
begin
  if not FInEntry then
  begin
    Exit;
  end;
  if FElement = 'name' then
  begin
    FRef.Name := Trim(FReader.Value);
  end
  else if FElement = 'author' then
  begin
    FRef.Author := Trim(FReader.Value);
  end
  else if (FElement = 'date') and VcsParseIsoDate(FReader.Value, mDate) then
  begin
    FRef.TipDate := mDate;
  end;
end;

{ TSvnBlameScan }

procedure TSvnBlameScan.OnStart;
begin
  if FReader.Name = 'entry' then
  begin
    StartEntry;
  end
  else if FReader.Name = 'merged' then
  begin
    FInMerged := not FReader.EmptyElement;
  end
  else if (FReader.Name = 'commit') and FInEntry and not FInMerged then
  begin
    FItem.Revision := FReader.Attr('revision');
  end
  else
  begin
    KeepElement;
  end;
end;

procedure TSvnBlameScan.OnEnd;
begin
  FElement := '';
  if FReader.Name = 'merged' then
  begin
    FInMerged := False;
  end
  else if (FReader.Name = 'entry') and FInEntry then
  begin
    FLines := FLines + [FItem];
    FInEntry := False;
  end;
end;

procedure TSvnBlameScan.OnText;
var
  mDate: TDateTime;
begin
  if not FInEntry or FInMerged then
  begin
    Exit;
  end;
  if FElement = 'author' then
  begin
    FItem.Author := FReader.Value;
  end
  else if (FElement = 'date') and VcsParseIsoDate(FReader.Value, mDate) then
  begin
    FItem.Date := mDate;
  end;
end;

procedure TSvnBlameScan.StartEntry;
var
  mNumber: Integer;
begin
  FItem := Default(TAtlasVcsBlameLine);
  if not TryStrToInt(FReader.Attr('line-number'), mNumber) then
  begin
    raise EAtlasVcsParse.Create(cBlameLineMissing);
  end;
  FItem.Line := mNumber;
  FInEntry := not FReader.EmptyElement;
  if not FInEntry then
  begin
    FLines := FLines + [FItem];
  end;
end;

{ TSvnMergeScan }

procedure TSvnMergeScan.OnStart;
begin
  if FReader.Name = 'logentry' then
  begin
    StartEntry;
  end
  else
  begin
    if FReader.Name = 'path' then
    begin
      FIsFile := FReader.Attr('kind') <> 'dir';
      FHasProps := FReader.Attr('prop-mods') = 'true';
    end;
    KeepElement;
  end;
end;

procedure TSvnMergeScan.OnEnd;
begin
  FElement := '';
  if FReader.Name = 'logentry' then
  begin
    Dec(FDepth);
    FInMerged := False;
  end;
end;

procedure TSvnMergeScan.StartEntry;
var
  mItem: TAtlasSvnMerged;
begin
  FInMerged := (FDepth > 0) and (FReader.Attr('reverse-merge') <> 'true');
  if FInMerged then
  begin
    mItem := Default(TAtlasSvnMerged);
    mItem.Commit.Revision := FReader.Attr('revision');
    if mItem.Commit.Revision = '' then
    begin
      raise EAtlasVcsParse.Create(cLogRevisionMissing);
    end;
    FLog.Merged := FLog.Merged + [mItem];
  end;
  if not FReader.EmptyElement then
  begin
    Inc(FDepth);
  end;
end;

procedure TSvnMergeScan.AddPath(const APath: string);
var
  mLast: Integer;
begin
  if FInMerged then
  begin
    mLast := High(FLog.Merged);
    if FIsFile then
    begin
      FLog.Merged[mLast].Files := FLog.Merged[mLast].Files + [APath];
    end;
  end
  else if (FDepth = 1) and (FLog.Merged = nil) and FHasProps then
  begin
    FLog.Targets := FLog.Targets + [APath];
  end;
end;

procedure TSvnMergeScan.OnText;
var
  mDate: TDateTime;
  mLast: Integer;
begin
  if FElement = 'path' then
  begin
    AddPath(Trim(FReader.Value));
  end;
  if not FInMerged then
  begin
    Exit;
  end;
  mLast := High(FLog.Merged);
  if FElement = 'author' then
  begin
    FLog.Merged[mLast].Commit.Author := FReader.Value;
  end
  else if (FElement = 'date') and VcsParseIsoDate(FReader.Value, mDate) then
  begin
    FLog.Merged[mLast].Commit.Date := mDate;
  end
  else if FElement = 'msg' then
  begin
    FLog.Merged[mLast].Commit.Message := TrimRight(FReader.Value);
  end;
end;

{ TSvnLineLogScan }

procedure TSvnLineLogScan.OnStart;
begin
  if FReader.Name <> 'logentry' then
  begin
    KeepElement;
    Exit;
  end;
  FItem := Default(TAtlasVcsLineCommit);
  FItem.Revision := FReader.Attr('revision');
  if FItem.Revision = '' then
  begin
    raise EAtlasVcsParse.Create(cLogRevisionMissing);
  end;
  FInEntry := not FReader.EmptyElement;
  if not FInEntry then
  begin
    FCommits := FCommits + [FItem];
  end;
end;

procedure TSvnLineLogScan.OnEnd;
begin
  FElement := '';
  if (FReader.Name = 'logentry') and FInEntry then
  begin
    FItem.Message := TrimRight(FItem.Message);
    FCommits := FCommits + [FItem];
    FInEntry := False;
  end;
end;

procedure TSvnLineLogScan.OnText;
var
  mDate: TDateTime;
begin
  if not FInEntry then
  begin
    Exit;
  end;
  if FElement = 'author' then
  begin
    FItem.Author := FReader.Value;
  end
  else if (FElement = 'date') and VcsParseIsoDate(FReader.Value, mDate) then
  begin
    FItem.Date := mDate;
  end
  else if FElement = 'msg' then
  begin
    FItem.Message := FItem.Message + FReader.Value;
  end;
end;

{ TSvnLogDiffReader }

constructor TSvnLogDiffReader.Create(const AText: string);
var
  mIndex: Integer;
begin
  inherited Create;
  FLines := AText.Split([#10]);
  for mIndex := 0 to High(FLines) do
  begin
    FLines[mIndex] := FLines[mIndex].TrimRight([#13]);
  end;
  FIndex := 0;
  while (FIndex <= High(FLines)) and not AtSeparator do
  begin
    Inc(FIndex);
  end;
end;

procedure TSvnLogDiffReader.Add(const ALine: string);
begin
  // Die Länge ist vorher unbekannt: Platz verdoppeln, am Ende kürzen.
  if FCount = Length(FPatch) then
  begin
    SetLength(FPatch, FCount * 2 + cInitialPatchLines);
  end;
  FPatch[FCount] := ALine;
  Inc(FCount);
end;

function TSvnLogDiffReader.AtSeparator: Boolean;
begin
  Result := FLines[FIndex] = TAtlasSvnParser.cLogSeparator;
end;

procedure TSvnLogDiffReader.ReadHunk(const AHunk: TAtlasVcsHunk);
var
  mOld, mNew: Integer;
  mLine: string;
begin
  // Block nach seinen Größen lesen: Auch "-----…" ist hier eine Zeile des Unterschieds.
  mOld := AHunk.OldCount;
  mNew := AHunk.NewCount;
  while (FIndex <= High(FLines)) and ((mOld > 0) or (mNew > 0)) do
  begin
    mLine := FLines[FIndex] + ' ';
    case mLine[1] of
      ' ':
        begin
          Dec(mOld);
          Dec(mNew);
        end;
      '-':
        Dec(mOld);
      '+':
        Dec(mNew);
      '\':
        ;
    else
      Break;
    end;
    Add(FLines[FIndex]);
    Inc(FIndex);
  end;
end;

function TSvnLogDiffReader.ReadPatch: TArray<string>;
var
  mLine: string;
  mHunk: TAtlasVcsHunk;
begin
  FPatch := nil;
  FCount := 0;
  while (FIndex <= High(FLines)) and not AtSeparator do
  begin
    mLine := FLines[FIndex];
    Inc(FIndex);
    if (FCount > 0) or (mLine <> '') then
    begin
      Add(mLine);
      if TAtlasVcsLineTrace.ParseHunkHeader(mLine, mHunk) then
      begin
        ReadHunk(mHunk);
      end;
    end;
  end;
  while (FCount > 0) and (FPatch[FCount - 1] = '') do
  begin
    Dec(FCount);
  end;
  Result := Copy(FPatch, 0, FCount);
end;

function TSvnLogDiffReader.Next(out AItem: TAtlasSvnLogDiff): Boolean;
var
  mMessage: Integer;
begin
  AItem := Default(TAtlasSvnLogDiff);
  // FLines[FIndex] ist eine Trennzeile; danach ein Kopf oder das Ende.
  Inc(FIndex);
  Result := (FIndex <= High(FLines)) and (FLines[FIndex] <> '');
  if not Result then
  begin
    Exit;
  end;
  if not ReadLogHeader(FLines[FIndex], AItem.Revision, mMessage) then
  begin
    raise EAtlasVcsParse.Create(cLogDiffHeaderMissing);
  end;
  Inc(FIndex);
  // Leerzeile, dann die Nachricht.
  if (FIndex <= High(FLines)) and (FLines[FIndex] = '') then
  begin
    Inc(FIndex);
  end;
  Inc(FIndex, mMessage);
  AItem.Patch := ReadPatch;
end;

{ TAtlasSvnParser }

class function TAtlasSvnParser.ParseInfo(const AText: string): TAtlasSvnInfo;
var
  mScan: TSvnInfoScan;
begin
  mScan := TSvnInfoScan.Create;
  try
    mScan.Run(AText);
    if mScan.EntryCount = 0 then
    begin
      raise EAtlasVcsParse.Create(cInfoEntryMissing);
    end;
    Result := mScan.Info;
    Result.RelativeUrl := InfoRelativeUrl(Result.RelativeUrl, mScan.Url, mScan.RepositoryRoot);
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.BranchOf(const ARelativeUrl: string): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
  mPart: string;
begin
  mParts := ARelativeUrl.Split(['/'], TStringSplitOptions.ExcludeEmpty);
  for mIndex := 0 to High(mParts) do
  begin
    mPart := LowerCase(mParts[mIndex]);
    if mPart = 'trunk' then
    begin
      Exit(mParts[mIndex]);
    end;
    if ((mPart = 'branches') or (mPart = 'tags')) and (mIndex < High(mParts)) then
    begin
      Exit(mParts[mIndex] + '/' + mParts[mIndex + 1]);
    end;
  end;
  Result := string.Join('/', mParts);
end;

class function TAtlasSvnParser.ParseChangeLists(const AText, ARoot: string): TArray<TAtlasSvnListedPath>;
var
  mScan: TSvnChangeListScan;
begin
  mScan := TSvnChangeListScan.Create(ARoot);
  try
    mScan.Run(AText);
    Result := mScan.Paths;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseStatus(const AText, ARoot: string): TArray<TAtlasVcsChange>;
var
  mScan: TSvnStatusScan;
begin
  mScan := TSvnStatusScan.Create(ARoot);
  try
    mScan.Run(AText);
    Result := mScan.Changes;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseSummary(const AText, ARoot: string): TArray<TAtlasVcsChange>;
var
  mScan: TSvnSummaryScan;
begin
  mScan := TSvnSummaryScan.Create(ARoot);
  try
    mScan.Run(AText);
    Result := mScan.Changes;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseIgnored(const AText: string): TArray<string>;
var
  mScan: TSvnStatusScan;
begin
  mScan := TSvnStatusScan.Create('');
  try
    mScan.Run(AText);
    Result := mScan.Ignored;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseBlame(const AText: string): TArray<TAtlasVcsBlameLine>;
var
  mScan: TSvnBlameScan;
begin
  mScan := TSvnBlameScan.Create;
  try
    mScan.Run(AText);
    Result := mScan.Lines;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseMergeLog(const AText: string): TAtlasSvnMergeLog;
var
  mScan: TSvnMergeScan;
begin
  mScan := TSvnMergeScan.Create;
  try
    mScan.Run(AText);
    Result := mScan.Log;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.KindOf(const AItem, AProps: string; out AKind: TAtlasVcsChangeKind): Boolean;
const
  cItems: array[0..8] of string = ('modified', 'added', 'deleted', 'replaced', 'unversioned', 'conflicted', 'missing',
    'obstructed', 'merged');
  cKinds: array[0..8] of TAtlasVcsChangeKind = (TAtlasVcsChangeKind.Modified, TAtlasVcsChangeKind.Added,
    TAtlasVcsChangeKind.Deleted, TAtlasVcsChangeKind.Replaced, TAtlasVcsChangeKind.Untracked,
    TAtlasVcsChangeKind.Conflicted, TAtlasVcsChangeKind.Missing, TAtlasVcsChangeKind.TypeChanged,
    TAtlasVcsChangeKind.Modified);
  cConflicted = 5;
var
  mItem: Integer;
begin
  mItem := IndexStr(AItem, cItems);
  // Ein Konflikt der Eigenschaften geht jedem Zustand des Inhalts vor.
  if AProps = 'conflicted' then
  begin
    mItem := cConflicted;
  end;
  // Ohne bekannten Zustand: nur Eigenschaften geändert (svn:eol-style und ähnliche) oder normal, none, ignored,
  // external. Auch incomplete: Das hinterlässt ein abgebrochenes Update, geändert hat dort niemand etwas.
  AKind := TAtlasVcsChangeKind.Modified;
  Result := (mItem >= 0) or (AProps = 'modified');
  if mItem >= 0 then
  begin
    AKind := cKinds[mItem];
  end;
end;

class function TAtlasSvnParser.ParseLog(const AText: string): TArray<TAtlasVcsLineCommit>;
var
  mScan: TSvnLineLogScan;
begin
  mScan := TSvnLineLogScan.Create;
  try
    mScan.Run(AText);
    Result := mScan.Commits;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseLogDiff(const AText: string): TArray<TAtlasSvnLogDiff>;
var
  mReader: TSvnLogDiffReader;
  mItem: TAtlasSvnLogDiff;
  mFound: Integer;
begin
  // Die Zahl der Revisionen ist vorher unbekannt: Platz verdoppeln, am Ende kürzen.
  Result := nil;
  mFound := 0;
  mReader := TSvnLogDiffReader.Create(AText);
  try
    while mReader.Next(mItem) do
    begin
      if mFound = Length(Result) then
      begin
        SetLength(Result, mFound * 2 + cInitialLogEntries);
      end;
      Result[mFound] := mItem;
      Inc(mFound);
    end;
  finally
    mReader.Free;
  end;
  SetLength(Result, mFound);
end;

class function TAtlasSvnParser.ParseLog(const AText, ARoot, ARelativeUrl: string): TArray<TAtlasVcsLogEntry>;
var
  mScan: TSvnLogScan;
begin
  mScan := TSvnLogScan.Create(ARoot, ARelativeUrl);
  try
    mScan.Run(AText);
    Result := mScan.Entries;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.ParseList(const AText, ACurrent: string): TArray<TAtlasVcsRef>;
var
  mScan: TSvnListScan;
begin
  mScan := TSvnListScan.Create(ACurrent);
  try
    mScan.Run(AText);
    Result := mScan.Refs;
  finally
    mScan.Free;
  end;
end;

class function TAtlasSvnParser.LocalPath(const ARoot, ARelativeUrl, ARepositoryPath: string): string;
var
  mProject, mBranch, mRest, mWcProject, mWcBranch, mWcRest: string;
begin
  Result := '';
  if not SplitLayout(ARepositoryPath, mProject, mBranch, mRest) then
  begin
    Exit;
  end;
  if not SplitLayout(ARelativeUrl, mWcProject, mWcBranch, mWcRest) or not SameText(mProject, mWcProject) then
  begin
    Exit;
  end;
  // Arbeitskopie eines Unterordners: nur Dateien darunter, relativ dazu.
  if mWcRest <> '' then
  begin
    if not SameText(Copy(mRest, 1, Length(mWcRest) + 1), mWcRest + '/') then
    begin
      Exit;
    end;
    mRest := Copy(mRest, Length(mWcRest) + 2, MaxInt);
  end;
  if mRest <> '' then
  begin
    Result := VcsFullPath(ARoot, mRest);
  end;
end;

end.
