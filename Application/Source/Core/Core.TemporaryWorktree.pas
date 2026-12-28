/// <summary>Eigener Git-Worktree im temporären Verzeichnis, den die Freigabe wieder entfernt.</summary>
/// <remarks>
/// Host-Rolle Core: Arbeitskopie für find_breaking_commit (#3932) und find_breaking_change (#4003). Der Arbeitsstand
/// des Benutzers bleibt unberührt. Freigeben entfernt den Worktree auch nach einem Abbruch oder einer Ausnahme:
///   git worktree add --detach &lt;Ordner&gt; &lt;Stand&gt;
///   git checkout --detach --force &lt;Stand&gt;
///   git worktree remove --force --force &lt;Ordner&gt;
/// Hooks des Repositorys laufen dabei nicht (core.hooksPath): Ein post-checkout, das scheitert oder lange läuft, hielte
/// jeden Stand auf. Ebenso wechselt git keine Submodule (submodule.recurse=false): Im Worktree sind sie nicht geholt,
/// und mit dem Schalter des Benutzers scheiterte daran jeder Wechsel.
/// Aufgeräumt wird auch nach einem gescheiterten Anlegen, denn git lässt dann Ordner und Eintrag liegen, nach einem
/// beendeten git sogar gesperrt. Bleiben Dateien liegen (noch gesperrt vom Testprogramm), löscht die
/// Freigabe den Ordner, soweit es geht, und lässt git den Eintrag vergessen. Nie „git worktree prune“: Das vergäße auch
/// Worktrees des Benutzers, deren Ordner gerade fehlt (USB- oder Netzlaufwerk). Was ein hart beendeter Prozess
/// zurückließ, räumt das nächste Anlegen nach einem Tag weg.
/// RootOf nennt die Wurzel des Repositorys so, wie der Aufrufer seine Pfade schreibt: git löst Verknüpfungen auf und
/// nennt auch Windows-Pfade mit Schrägstrichen, der Vergleich mit Projektdateien und Symbolindex ist aber
/// textlich.</remarks>
unit Core.TemporaryWorktree;

interface

uses
  Core.GitCall;

type
  /// <summary>Ein Worktree von der Anlage bis zum Entfernen.</summary>
  TTemporaryWorktree = class
  private
    /// <summary>Aufruf von git.</summary>
    FGit: TGitCall;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Ordner des Worktrees.</summary>
    FFolder: string;
    /// <summary>Wurde das Anlegen versucht? Dann räumt die Freigabe auf.</summary>
    FTried: Boolean;
    /// <summary>git mit AArgs in AFolder, ohne Hooks und ohne Wechsel der Submodule; AOutput ohne Leerraum am
    /// Rand.</summary>
    function RunGit(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean;
    /// <summary>Lässt git den Worktree AFolder samt Eintrag entfernen; der Ordner darf schon fehlen.</summary>
    function Forget(const AFolder: string): Boolean;
    /// <summary>Entfernt den Worktree AFolder samt Eintrag, notfalls selbst.</summary>
    procedure Remove(const AFolder: string);
    /// <summary>Entfernt Worktrees mit demselben Namensanfang, die seit cForgottenHours niemand mehr
    /// anfasst.</summary>
    procedure RemoveForgotten;
  public
    /// <summary>Neuer Ordnername im temporären Verzeichnis: APrefix und eine GUID. Der Ordner besteht noch nicht,
    /// git worktree add legt ihn selbst an.</summary>
    class function NewFolder(const APrefix: string): string; static;
    /// <summary>Fehlt APath aus dem Repository ARoot in jedem Worktree, weil git ihn ignoriert (geholte
    /// Abhängigkeiten) oder er zu einem Submodul gehört?</summary>
    class function Lacks(const AGit: TGitCall; const ARoot, APath: string): Boolean; static;
    /// <summary>Wurzel ARoot des Repositorys um AFolder mit den Trennern der Plattform und, wenn AFolder hinter einer
    /// Verknüpfung liegt, in dessen Schreibweise; False ohne Repository.</summary>
    class function RootOf(const AGit: TGitCall; const AFolder: string; out ARoot: string): Boolean; static;
    /// <summary>Worktree des Repositorys ARoot im noch nicht vorhandenen Ordner AFolder; Add legt ihn an.</summary>
    constructor Create(const AGit: TGitCall; const ARoot, AFolder: string);
    /// <summary>Entfernt den Worktree samt Ordner.</summary>
    destructor Destroy; override;
    /// <summary>Legt den Worktree auf dem Stand ARef an; False mit der Ausgabe von git in AError.</summary>
    function Add(const ARef: string; out AError: string): Boolean;
    /// <summary>Wechselt den Worktree auf den Stand ARef und verwirft Änderungen darin; False mit der Ausgabe von git
    /// in AError.</summary>
    function Checkout(const ARef: string; out AError: string): Boolean;
    /// <summary>Ordner des Worktrees.</summary>
    property Folder: string read FFolder;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Files,
  Atlas.Text.PathKeys;

const
  /// <summary>Länge der GUID am Ende des Ordnernamens (NewFolder).</summary>
  cGuidLength = 36;
  /// <summary>So lange bleibt ein fremder Worktree unberührt: Eine andere Suche könnte ihn noch brauchen.</summary>
  cForgottenHours = 24;

{ TTemporaryWorktree }

class function TTemporaryWorktree.NewFolder(const APrefix: string): string;
begin
  Result := TPath.Combine(TPath.GetTempPath, APrefix + TGUID.NewGuid.ToString.Trim(['{', '}']));
end;

constructor TTemporaryWorktree.Create(const AGit: TGitCall; const ARoot, AFolder: string);
begin
  inherited Create;
  FGit := AGit;
  FRoot := ARoot;
  FFolder := AFolder;
end;

destructor TTemporaryWorktree.Destroy;
begin
  if FTried then
  begin
    Remove(FFolder);
  end;
  inherited;
end;

function TTemporaryWorktree.RunGit(const AFolder: string; const AArgs: TArray<string>; out AOutput: string): Boolean;
var
  mArgs: TArray<string>;
begin
  mArgs := ['-c', 'core.hooksPath=/dev/null', '-c', 'submodule.recurse=false'];
  Result := FGit(AFolder, mArgs + AArgs).Ok(AOutput);
  AOutput := Trim(AOutput);
end;

function TTemporaryWorktree.Forget(const AFolder: string): Boolean;
var
  mOutput: string;
begin
  // Zweimal --force: auch einen gesperrten Worktree.
  Result := RunGit(FRoot, ['worktree', 'remove', '--force', '--force', AFolder], mOutput);
end;

procedure TTemporaryWorktree.Remove(const AFolder: string);
begin
  if Forget(AFolder) and not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  TTextFiles.DeleteFolder(AFolder);
  // Ohne den Ordner entfernt git nur noch den Eintrag, falls er noch da ist.
  Forget(AFolder);
end;

class function TTemporaryWorktree.Lacks(const AGit: TGitCall; const ARoot, APath: string): Boolean;
const
  /// <summary>Dateiart eines Submoduls in „git ls-files -s“.</summary>
  cSubmoduleMode = '160000 ';
var
  mOutput: string;
begin
  // check-ignore endet mit 1 für „nicht ignoriert“ und scheitert für Pfade in einem Submodul (Meldung englisch oder
  // deutsch); ls-files nennt nur das Submodul selbst.
  Result := AGit(ARoot, ['check-ignore', '-q', '--', APath]).Ok(mOutput) or
    (Pos('submodul', mOutput.ToLower) > 0) or
    (AGit(ARoot, ['ls-files', '-s', '--', APath]).Ok(mOutput) and Trim(mOutput).StartsWith(cSubmoduleMode));
end;

/// <summary>Wurzel ATop aus der Ausgabe von git mit den Trennern, die AFolder und die Dateien des Projekts haben:
/// Laufwerk und Freigabe mit „\“, sonst „/“.</summary>
function NativeRoot(const ATop, AFolder: string): string;
begin
  Result := Trim(ATop);
  if Result.StartsWith('//') and AFolder.StartsWith('\\') then
  begin
    Result := Result.Replace('/', '\');
  end;
  Result := TProjectPaths.Normalize(Result);
end;

class function TTemporaryWorktree.RootOf(const AGit: TGitCall; const AFolder: string; out ARoot: string): Boolean;
var
  mTop, mUp, mLinked, mAnswer: string;
begin
  ARoot := '';
  Result := AGit(AFolder, ['rev-parse', '--show-toplevel']).Ok(mTop);
  if not Result then
  begin
    Exit;
  end;
  ARoot := NativeRoot(mTop, AFolder);
  if TPathKeys.Same(ARoot, TProjectPaths.Normalize(AFolder)) or
    not TProjectPaths.IsAbsolute(TProjectPaths.RelativeTo(ARoot, AFolder)) or
    not AGit(AFolder, ['rev-parse', '--show-cdup']).Ok(mUp) then
  begin
    Exit;
  end;
  mLinked := TProjectPaths.Combine(AFolder, Trim(mUp));
  // Zeigt die Verknüpfung mitten ins Repository, liegt über ihr ein fremder Ordner: Nur die Wurzel selbst nennt
  // dieselbe Wurzel und einen leeren Weg dorthin.
  if AGit(mLinked, ['rev-parse', '--show-toplevel', '--show-cdup']).Ok(mAnswer) and (Trim(mAnswer) = Trim(mTop)) then
  begin
    ARoot := mLinked;
  end;
end;

procedure TTemporaryWorktree.RemoveForgotten;
var
  mName: string;
  mFolder: string;
  mChanged: TDateTime;
begin
  mName := ExtractFileName(FFolder);
  if (Length(mName) <= cGuidLength) or not TDirectory.Exists(ExtractFileDir(FFolder)) then
  begin
    Exit;
  end;
  mName := Copy(mName, 1, Length(mName) - cGuidLength);
  for mFolder in TDirectory.GetDirectories(ExtractFileDir(FFolder), mName + '*') do
  begin
    if (Length(ExtractFileName(mFolder)) = Length(mName) + cGuidLength) and
      TTextFiles.LastWriteUtc(mFolder, mChanged) and
      (HoursBetween(TTimeZone.Local.ToUniversalTime(Now), mChanged) >= cForgottenHours) then
    begin
      Remove(mFolder);
    end;
  end;
end;

function TTemporaryWorktree.Add(const ARef: string; out AError: string): Boolean;
begin
  RemoveForgotten;
  FTried := True;
  Result := RunGit(FRoot, ['worktree', 'add', '--detach', FFolder, ARef], AError);
end;

function TTemporaryWorktree.Checkout(const ARef: string; out AError: string): Boolean;
begin
  Result := RunGit(FFolder, ['checkout', '--detach', '--force', ARef], AError);
end;

end.
