/// <summary>Pfadregeln der MCP-Werkzeuge: auflösen, normalisieren und auf erlaubte Ordner prüfen.</summary>
/// <remarks>
/// Pfadregeln der MCP-Werkzeuge (#99): Jeder Pfadparameter wird aufgelöst
/// (relativ zum Arbeitsordner), normalisiert ("..", "." und Trenner) und – mit
/// dem hereingereichten Kanonisierer – von Junctions, Symlinks und subst-
/// Laufwerken befreit. Lesen ist erlaubt im Arbeitsordner und in den
/// Include-Pfaden des Arbeitsbereichs (Suchpfade des Projekts, Bibliothekspfade
/// des Compilers). Alles andere ergibt einen Werkzeugfehler mit Begründung.
/// Für Pfade, die nicht der Aufrufer, sondern eine Datei des Repositorys
/// nennt, fragt Allows dasselbe ohne Fehler. Beide Wege öffnen keinen fremden
/// Netzwerkpfad: Windows meldet den Benutzer dabei am genannten Rechner an.
/// Einer Verknüpfung im Arbeitsordner folgt der Kanonisierer auch dann, wenn
/// sie ins Netz zeigt. Liegt der Arbeitsordner selbst hinter einer Verknüpfung im
/// Netz, gelten seine Pfade wie geöffnet und wie aufgelöst. Der Vorsatz \\?\ für
/// lange Pfade zählt nicht.
/// Ohne Windows-Abhängigkeit: den Kanonisierer liefert die Shell.</remarks>
unit Mcp.Internals.Paths;

interface

uses
  System.SysUtils;

type
  TMcpPathGuard = class
  private
    FRoot: string;
    /// <summary>Arbeitsordner, wie ihn der Aufrufer nennt: Verknüpfungen sind nicht aufgelöst.</summary>
    FGivenRoot: string;
    FExtraRoots: TFunc<TArray<string>>;
    FCanonicalize: TFunc<string, string>;
    /// <summary>Vollständiger Pfad zu APath ohne abschließenden Trenner. Ohne AFollowLinks bleiben Verknüpfungen
    /// stehen, und der Pfad wird nicht geöffnet.</summary>
    function Normalize(const APath: string; AFollowLinks: Boolean = True): string;
    /// <summary>Liegt APath in einem der AFolders? Ohne AFollowLinks nur als Text verglichen, ohne einen der Pfade zu
    /// öffnen.</summary>
    function LiesIn(const APath: string; const AFolders: TArray<string>; AFollowLinks: Boolean): Boolean;
    /// <summary>Arbeitsordner (wie genannt und wie aufgelöst) und die weiteren erlaubten Ordner.</summary>
    function Folders: TArray<string>;
  public
    /// <summary>ARoot: Arbeitsordner; AExtraRoots: weitere erlaubte Ordner (zur Laufzeit, z. B. erst nach dem
    /// Laden des Projekts bekannt); ACanonicalize: optional, löst Verknüpfungen auf.</summary>
    constructor Create(const ARoot: string; const AExtraRoots: TFunc<TArray<string>>;
      const ACanonicalize: TFunc<string, string>); overload;
    /// <summary>Wie oben mit ACanonicalize = nil.</summary>
    constructor Create(const ARoot: string; const AExtraRoots: TFunc<TArray<string>>); overload;
    /// <summary>Wie oben nur mit ARoot (AExtraRoots = nil, ACanonicalize = nil).</summary>
    constructor Create(const ARoot: string); overload;
    /// <summary>Absoluter, geprüfter Pfad zu APath; EMcpToolError außerhalb der erlaubten Ordner. Ein Netzwerkpfad
    /// außerhalb wird schon als Text abgelehnt und nicht geöffnet.</summary>
    function Resolve(const APath: string): string;
    /// <summary>Darf ein Werkzeug APath öffnen, den eine Datei nennt (etwa ein Lesezeichen)? Ja für absolute Pfade in
    /// den erlaubten Ordnern und in AMoreRoots, ohne Ausnahme. Ohne Laufwerk (Netzwerkpfad in jeder Schreibweise)
    /// wird ein Pfad außerhalb schon als Text abgelehnt: Ihn zu öffnen meldet den Benutzer bei dem fremden Rechner
    /// an.</summary>
    function Allows(const APath: string; const AMoreRoots: TArray<string>): Boolean;
    /// <summary>APath (absolut, normalisiert) liegt in AFolder oder ist AFolder.</summary>
    class function IsInside(const AFolder, APath: string): Boolean; static;
    /// <summary>Wie IsInside, aber ARoot und AFileName dürfen relativ oder nicht normalisiert sein (".." zählt
    /// nicht als darin). False, wenn eins leer oder kein gültiger Pfad ist.</summary>
    class function Contains(const ARoot, AFileName: string): Boolean; static;
    /// <summary>Arbeitsordner.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  Mcp.Contract.Errors,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Text.PortablePaths;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TPathsText = (PathMissing, LiesOutsideTheWorkspaceAnd);

const
  cTexts: array[TPathsText] of TAtlasText = (
    (De: 'Pfad fehlt'; En: 'Path missing'),
    (De: '"%s" liegt außerhalb des Arbeitsbereichs (%s) und seiner Bibliothekspfade; MCP-Werkzeuge lesen nur dort ' +
      '(#99).';
     En: '"%s" lies outside the workspace (%s) and its library paths; MCP tools only read there (#99).'));

{$SCOPEDENUMS OFF}

/// <summary>APath ohne den Vorsatz für lange Pfade: X:\… statt \\?\X:\…, \\Rechner\… statt \\?\UNC\Rechner\…, mit
/// jedem Trenner. Andere Pfade bleiben, wie sie sind.</summary>
function WithoutLongPrefix(const APath: string): string;
const
  cPrefix = '\\?\';
  cNetwork = 'UNC\';
var
  mRest: string;
begin
  Result := APath;
  if not APath.Replace('/', '\').StartsWith(cPrefix) then
  begin
    Exit;
  end;
  mRest := APath.Substring(Length(cPrefix));
  if StartsText(cNetwork, mRest.Replace('/', '\')) then
  begin
    Result := APath.Substring(0, 2) + mRest.Substring(Length(cNetwork));
  end
  else if (Length(mRest) > 2) and (mRest[2] = ':') then
  begin
    Result := mRest;
  end;
end;

{ TMcpPathGuard }

constructor TMcpPathGuard.Create(const ARoot: string; const AExtraRoots: TFunc<TArray<string>>;
  const ACanonicalize: TFunc<string, string>);
begin
  inherited Create;
  FExtraRoots := AExtraRoots;
  FCanonicalize := ACanonicalize;
  FRoot := Normalize(ARoot);
  FGivenRoot := Normalize(ARoot, False);
end;

constructor TMcpPathGuard.Create(const ARoot: string; const AExtraRoots: TFunc<TArray<string>>);
begin
  Create(ARoot, AExtraRoots, nil);
end;

constructor TMcpPathGuard.Create(const ARoot: string);
begin
  Create(ARoot, nil, nil);
end;

function TMcpPathGuard.Normalize(const APath: string; AFollowLinks: Boolean): string;
begin
  Result := ExcludeTrailingPathDelimiter(TPath.GetFullPath(WithoutLongPrefix(APath).Replace('/', '\')));
  if AFollowLinks and Assigned(FCanonicalize) then
  begin
    Result := ExcludeTrailingPathDelimiter(FCanonicalize(Result));
  end;
end;

function TMcpPathGuard.LiesIn(const APath: string; const AFolders: TArray<string>; AFollowLinks: Boolean): Boolean;
var
  mPath, mFolder: string;
begin
  Result := False;
  mPath := Normalize(APath, AFollowLinks);
  for mFolder in AFolders do
  begin
    if (Trim(mFolder) <> '') and IsInside(Normalize(mFolder, AFollowLinks), mPath) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Beginnt APath mit Laufwerk und Ordner (C:\ oder C:/)? Alles andere kann ein Netzwerkpfad sein, auch
/// \\?\UNC\… und \??\UNC\….</summary>
function HasDrive(const APath: string): Boolean;
begin
  Result := (Length(APath) > 2) and CharInSet(APath[1], ['A'..'Z', 'a'..'z']) and (APath[2] = ':') and
    CharInSet(APath[3], ['\', '/']);
end;

/// <summary>Beginnt APath wie ein Netzwerkpfad (\\Rechner, auch \\?\UNC und \??\UNC, mit jedem Trenner)?</summary>
function LooksLikeNetwork(const APath: string): Boolean;
begin
  Result := (Length(APath) > 1) and CharInSet(APath[1], ['\', '/']) and CharInSet(APath[2], ['\', '/', '?']);
end;

function TMcpPathGuard.Folders: TArray<string>;
begin
  Result := TArray<string>.Create(FRoot, FGivenRoot);
  if Assigned(FExtraRoots) then
  begin
    Result := Result + FExtraRoots();
  end;
end;

function TMcpPathGuard.Allows(const APath: string; const AMoreRoots: TArray<string>): Boolean;
var
  mFolders: TArray<string>;
  mPath: string;
begin
  Result := False;
  mPath := WithoutLongPrefix(APath);
  if not TPortablePaths.IsAbsolute(mPath) then
  begin
    Exit;
  end;
  mFolders := Folders + AMoreRoots;
  try
    // Verknüpfungen aufzulösen öffnet den Pfad: vorher als Text prüfen, was ein Netzwerkpfad sein kann.
    Result := (HasDrive(mPath) or LiesIn(mPath, mFolders, False)) and LiesIn(mPath, mFolders, True);
  except
    // Kein gültiger Pfad (unzulässige Zeichen, zu lang): liegt nirgends.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

function TMcpPathGuard.Resolve(const APath: string): string;
var
  mPath: string;
begin
  if Trim(APath) = '' then
  begin
    raise EMcpToolError.Create(cTexts[TPathsText.PathMissing].Text);
  end;
  mPath := WithoutLongPrefix(APath);
  // Verknüpfungen aufzulösen öffnet den Pfad: einen Netzwerkpfad vorher als Text prüfen.
  if LooksLikeNetwork(mPath) and not LiesIn(mPath, Folders, False) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TPathsText.LiesOutsideTheWorkspaceAnd].Text, [APath, FRoot]);
  end;
  if TPath.IsRelativePath(mPath) then
  begin
    Result := Normalize(TPath.Combine(FRoot, mPath));
  end
  else
  begin
    Result := Normalize(mPath);
  end;
  if IsInside(FRoot, Result) or (Assigned(FExtraRoots) and LiesIn(Result, FExtraRoots(), True)) then
  begin
    Exit;
  end;
  raise EMcpToolError.CreateFmt(cTexts[TPathsText.LiesOutsideTheWorkspaceAnd].Text, [Result, FRoot]);
end;

class function TMcpPathGuard.IsInside(const AFolder, APath: string): Boolean;
begin
  Result := (AFolder <> '') and
    (TPathKeys.Same(APath, AFolder) or TPathKeys.IsInside(APath, AFolder));
end;

class function TMcpPathGuard.Contains(const ARoot, AFileName: string): Boolean;
var
  mRoot, mFileName: string;
begin
  if (Trim(ARoot) = '') or (Trim(AFileName) = '') then
  begin
    Exit(False);
  end;
  try
    mRoot := ExcludeTrailingPathDelimiter(TPath.GetFullPath(ARoot));
    mFileName := TPath.GetFullPath(AFileName);
  except
    // Kein gültiger Pfad (unzulässige Zeichen, zu lang): liegt nirgends.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Exit(False);
    end;
  end;
  Result := IsInside(mRoot, mFileName);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Paths', cTexts);

end.