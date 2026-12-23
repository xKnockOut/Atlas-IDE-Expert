/// <summary>Arbeitskopie von find_breaking_change: Ausgangsstand mit einer Auswahl der lokalen Änderungen.</summary>
/// <remarks>
/// Host-Rolle Core: Arbeitskopie von find_breaking_change (#4003). Load legt einen Worktree auf dem Ausgangsstand an
/// und liest einmal, was sich seitdem geändert hat (git diff und neue, nicht ignorierte Dateien). Danach arbeitet die
/// Suche nur noch mit dieser Momentaufnahme; die Dateien des Benutzers werden nie geschrieben, und spätere Änderungen
/// an ihnen stören nicht. Apply stellt eine Auswahl von Blöcken her und schreibt nur Dateien, deren Auswahl sich
/// geändert hat, damit der Compiler nur diese neu übersetzt. Eine Datei ganz ohne oder ganz mit ihren Blöcken bekommt
/// genau die alten bzw. neuen Bytes, sonst Kodierung und Zeilenenden der neuen Fassung; FormatChanged sagt, ob diese
/// anders sind, denn dann kann auch das Format die Ursache sein. Die Freigabe entfernt den
/// Worktree, auch nach einem Abbruch.
/// Submodule bleiben außen vor. Erzeugte Dateien ohne Eintrag in .gitignore (DCU, EXE …) und neue Dateien über
/// cMaxNewFileSize, die kein Quelltext sind, zählen nicht als Änderung.</remarks>
unit Core.BreakingChange.WorkingCopy;

interface

uses
  System.SysUtils,
  Core.BreakingChange.Blocks,
  Core.CheckCi,
  Core.TemporaryWorktree;

type
  /// <summary>Eine Fassung einer Datei: ihre Bytes oder „fehlt“.</summary>
  TBreakingChangeVersion = record
    /// <summary>Die Datei gibt es in dieser Fassung.</summary>
    Exists: Boolean;
    /// <summary>Inhalt; nil, wenn sie fehlt.</summary>
    Bytes: TBytes;
    /// <summary>Fassung aus der Datei AFileName.</summary>
    class function Load(const AFileName: string): TBreakingChangeVersion; static;
    /// <summary>Gleicher Inhalt wie AOther?</summary>
    function Same(const AOther: TBreakingChangeVersion): Boolean;
    /// <summary>Schreibt die Fassung nach AFileName oder löscht die Datei dort.</summary>
    procedure Store(const AFileName: string);
  end;

  /// <summary>Arbeitskopie mit einer Auswahl der Änderungen.</summary>
  TBreakingChangeWorkingCopy = class
  public const
    /// <summary>Größte neue Datei in Byte, die ohne Quelltext zu sein als Änderung zählt.</summary>
    cMaxNewFileSize = 20 * 1024 * 1024;
  private
    /// <summary>Aufruf von git.</summary>
    FGit: TCheckCiGit;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Worktree mit dem Ausgangsstand und der Auswahl.</summary>
    FWorktree: TTemporaryWorktree;
    /// <summary>Geänderte Dateien.</summary>
    FFiles: TArray<TBreakingChangeFile>;
    /// <summary>Je Datei der Ausgangsstand.</summary>
    FOld: TArray<TBreakingChangeVersion>;
    /// <summary>Je Datei der Stand beim Laden.</summary>
    FNew: TArray<TBreakingChangeVersion>;
    /// <summary>Blöcke aller Dateien.</summary>
    FBlocks: TArray<TBreakingChangeBlock>;
    /// <summary>Je Datei die zuletzt hergestellte Auswahl ihrer Blöcke, ein Zeichen je Block.</summary>
    FApplied: TArray<string>;
    /// <summary>Nimmt die Datei APath auf, wenn sie sich vom Ausgangsstand unterscheidet; ANewFile: noch nicht in
    /// Git.</summary>
    procedure AddFile(const APath: string; ANewFile: Boolean);
    /// <summary>Nimmt die Dateien APaths auf; False, wenn sich eine nicht lesen lässt, mit Name und Grund in
    /// AError.</summary>
    function AddFiles(const APaths: TArray<string>; ANewFiles: Boolean; out AError: string): Boolean;
    /// <summary>Schreibt die Datei AFile mit den Blöcken AKept, von denen einige, aber nicht alle neu sind.</summary>
    procedure StoreMixed(AFile: Integer; const AKept: TArray<Boolean>);
    /// <summary>Name der Datei AFile in der Arbeitskopie.</summary>
    function CopyName(AFile: Integer): string;
    /// <summary>Ordner der Arbeitskopie.</summary>
    function GetFolder: string;
  public
    /// <summary>Arbeitskopie des Repositorys ARoot im noch nicht vorhandenen Ordner AFolder.</summary>
    constructor Create(const AGit: TCheckCiGit; const ARoot, AFolder: string);
    /// <summary>Entfernt die Arbeitskopie.</summary>
    destructor Destroy; override;
    /// <summary>Legt die Arbeitskopie auf dem Stand ABase an und liest die Änderungen seitdem; False mit der Ausgabe
    /// von git in AError. Danach steht der Ausgangsstand darin.</summary>
    function Load(const ABase: string; out AError: string): Boolean;
    /// <summary>Hat die Datei AFile (Index in Files) neben ihrem Text eine andere Kodierung, ein anderes BOM oder
    /// andere Zeilenenden? Nicht bei neuen und gelöschten Dateien und nicht, wenn erst Umlaute dazukamen.</summary>
    function FormatChanged(AFile: Integer): Boolean;
    /// <summary>Stellt die Arbeitskopie so her, dass genau die Blöcke mit AKept[Block] geändert sind.</summary>
    procedure Apply(const AKept: TArray<Boolean>);
    /// <summary>Ordner der Arbeitskopie.</summary>
    property Folder: string read GetFolder;
    /// <summary>Geänderte Dateien, Pfade wie in Git.</summary>
    property Files: TArray<TBreakingChangeFile> read FFiles;
    /// <summary>Änderungsblöcke aller Dateien.</summary>
    property Blocks: TArray<TBreakingChangeBlock> read FBlocks;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.History.ChangedFiles;

const
  /// <summary>Dateien, deren Text die Kopplung braucht; alle anderen zählen nur als Ganzes.</summary>
  cTextExtensions: array[0..8] of string = ('.pas', '.dpr', '.dpk', '.inc', '.pp', '.lpr', '.dfm', '.fmx', '.dproj');
  /// <summary>Erzeugte Dateien, die ohne .gitignore als neu gelten würden.</summary>
  cBuildOutput: array[0..12] of string = ('.bpl', '.dcp', '.dcu', '.dll', '.drc', '.exe', '.identcache', '.local',
    '.map', '.ppu', '.rsm', '.so', '.stat');
  /// <summary>Anfang einer binären Formulardatei.</summary>
  cBinaryForm = 'TPF0';
  /// <summary>Zeichen eines behaltenen Blocks in FApplied.</summary>
  cKept = '1';
  /// <summary>Zeichen eines zurückgenommenen Blocks in FApplied.</summary>
  cReverted = '0';

/// <summary>Endung von APath, klein.</summary>
function ExtOf(const APath: string): string;
begin
  Result := LowerCase(ExtractFileExt(APath));
end;

/// <summary>Zählt die neue Datei AFileName als Änderung (nicht erzeugt, nicht zu groß)?</summary>
function CountsAsNew(const AFileName: string): Boolean;
begin
  Result := MatchStr(ExtOf(AFileName), cTextExtensions) or (not MatchStr(ExtOf(AFileName), cBuildOutput) and
    FileExists(AFileName) and (TFile.GetSize(AFileName) <= TBreakingChangeWorkingCopy.cMaxNewFileSize));
end;

/// <summary>Zeilen von AVersion der Datei APath für Zerlegung und Kopplung; nil, wenn die Datei fehlt. Dateien ohne
/// lesbaren Text haben eine leere Zeile, sie sind nur als Ganzes ein Block.</summary>
function LinesOf(const APath: string; const AVersion: TBreakingChangeVersion): TArray<string>;
var
  mText: string;
  mFormat: TFileFormat;
begin
  Result := nil;
  if not AVersion.Exists then
  begin
    Exit;
  end;
  mText := '';
  if MatchStr(ExtOf(APath), cTextExtensions) then
  begin
    mText := TFileEncoding.Decode(AVersion.Bytes, mFormat);
    if mText.StartsWith(cBinaryForm) then
    begin
      mText := '';
    end;
  end;
  Result := TTextLines.SplitLines(mText);
end;

/// <summary>Pfade aus der Ausgabe von git, einer je Zeile.</summary>
function PathsOf(const AOutput: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in TTextLines.SplitLines(AOutput) do
  begin
    if mLine <> '' then
    begin
      Result := Result + [TChangedFiles.UnquotePath(mLine)];
    end;
  end;
end;

{ TBreakingChangeVersion }

class function TBreakingChangeVersion.Load(const AFileName: string): TBreakingChangeVersion;
begin
  Result.Exists := FileExists(AFileName);
  Result.Bytes := nil;
  if Result.Exists then
  begin
    Result.Bytes := TFileEncoding.ReadAllBytes(AFileName);
  end;
end;

function TBreakingChangeVersion.Same(const AOther: TBreakingChangeVersion): Boolean;
begin
  Result := (Exists = AOther.Exists) and (Length(Bytes) = Length(AOther.Bytes)) and
    ((Bytes = nil) or CompareMem(@Bytes[0], @AOther.Bytes[0], Length(Bytes)));
end;

procedure TBreakingChangeVersion.Store(const AFileName: string);
begin
  if Exists then
  begin
    ForceDirectories(ExtractFileDir(AFileName));
    TAtomicFile.WriteBytes(AFileName, Bytes);
  end
  else if FileExists(AFileName) then
  begin
    TFile.Delete(AFileName);
  end;
end;

{ TBreakingChangeWorkingCopy }

constructor TBreakingChangeWorkingCopy.Create(const AGit: TCheckCiGit; const ARoot, AFolder: string);
begin
  inherited Create;
  FGit := AGit;
  FRoot := ARoot;
  FWorktree := TTemporaryWorktree.Create(AGit, ARoot, AFolder);
end;

destructor TBreakingChangeWorkingCopy.Destroy;
begin
  FWorktree.Free;
  inherited;
end;

function TBreakingChangeWorkingCopy.GetFolder: string;
begin
  Result := FWorktree.Folder;
end;

function TBreakingChangeWorkingCopy.CopyName(AFile: Integer): string;
begin
  Result := TChangedFiles.FullPath(Folder, FFiles[AFile].Path);
end;

procedure TBreakingChangeWorkingCopy.AddFile(const APath: string; ANewFile: Boolean);
var
  mName: string;
  mFile: TBreakingChangeFile;
  mOld: TBreakingChangeVersion;
  mNew: TBreakingChangeVersion;
begin
  mName := TChangedFiles.FullPath(FRoot, APath);
  // Ein Submodul nennt git mit seinem Ordner.
  if DirectoryExists(mName) or DirectoryExists(TChangedFiles.FullPath(Folder, APath)) or
    (ANewFile and not CountsAsNew(mName)) then
  begin
    Exit;
  end;
  mOld := TBreakingChangeVersion.Load(TChangedFiles.FullPath(Folder, APath));
  mNew := TBreakingChangeVersion.Load(mName);
  if mOld.Same(mNew) then
  begin
    Exit;
  end;
  mFile := Default(TBreakingChangeFile);
  mFile.Path := APath;
  mFile.OldLines := LinesOf(APath, mOld);
  mFile.NewLines := LinesOf(APath, mNew);
  mFile.Whole := not MatchStr(ExtOf(APath), cTextExtensions) or
    (string.Join(#10, mFile.OldLines) = string.Join(#10, mFile.NewLines));
  FFiles := FFiles + [mFile];
  FOld := FOld + [mOld];
  FNew := FNew + [mNew];
end;

function TBreakingChangeWorkingCopy.AddFiles(const APaths: TArray<string>; ANewFiles: Boolean; out AError: string):
  Boolean;
var
  mPath: string;
begin
  AError := '';
  for mPath in APaths do
  begin
    try
      AddFile(mPath, ANewFiles);
    except
      // Gesperrt oder ohne Leserecht: Ohne sie wäre das Ergebnis falsch.
      on E: EStreamError do
      begin
        AError := mPath + ': ' + E.Message;
      end;
      on E: EInOutError do
      begin
        AError := mPath + ': ' + E.Message;
      end;
    end;
    if AError <> '' then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Pfade aus APaths, die nicht in AKnown stehen (Vergleich wie das Dateisystem).</summary>
function Without(const APaths, AKnown: TArray<string>): TArray<string>;
var
  mPath: string;
  mKnown: string;
  mFound: Boolean;
begin
  Result := nil;
  for mPath in APaths do
  begin
    mFound := False;
    for mKnown in AKnown do
    begin
      mFound := mFound or SameFileName(mPath, mKnown);
    end;
    if not mFound then
    begin
      Result := Result + [mPath];
    end;
  end;
end;

function TBreakingChangeWorkingCopy.Load(const ABase: string; out AError: string): Boolean;
var
  mChanged: string;
  mUntracked: string;
begin
  Result := FWorktree.Add(ABase, AError);
  if not Result then
  begin
    Exit;
  end;
  if not FGit(FRoot, ['diff', '--name-only', '--no-renames', ABase, '--'], mChanged) then
  begin
    AError := Trim(mChanged);
    Exit(False);
  end;
  if not FGit(FRoot, ['ls-files', '--others', '--exclude-standard'], mUntracked) then
  begin
    AError := Trim(mUntracked);
    Exit(False);
  end;
  // Eine Datei, die nur aus dem Index entfernt ist, nennen beide.
  Result := AddFiles(PathsOf(mChanged), False, AError) and
    AddFiles(Without(PathsOf(mUntracked), PathsOf(mChanged)), True, AError);
  if not Result then
  begin
    Exit;
  end;
  FBlocks := TBreakingChangeBlocks.Split(FFiles);
  SetLength(FApplied, Length(FFiles));
end;

/// <summary>Kodierung für reines ASCII neben einer Datei in AFormat: dieselbe, ein BOM hat ASCII aber nicht.</summary>
function PlainOf(const AFormat: TFileFormat): TFileEncodingKind;
begin
  Result := TFileEncodingKind.Utf8;
  if AFormat.Encoding = TFileEncodingKind.Ansi1252 then
  begin
    Result := AFormat.Encoding;
  end;
end;

function TBreakingChangeWorkingCopy.FormatChanged(AFile: Integer): Boolean;
var
  mOld: TFileFormat;
  mNew: TFileFormat;
begin
  Result := (FFiles[AFile].OldLines <> nil) and (FFiles[AFile].NewLines <> nil) and
    MatchStr(ExtOf(FFiles[AFile].Path), cTextExtensions);
  if not Result then
  begin
    Exit;
  end;
  // Reines ASCII sagt nichts über die Kodierung: Es bekommt die der anderen Fassung.
  TFileEncoding.Decode(FOld[AFile].Bytes, mOld);
  TFileEncoding.Decode(FNew[AFile].Bytes, mNew, PlainOf(mOld));
  TFileEncoding.Decode(FOld[AFile].Bytes, mOld, PlainOf(mNew));
  Result := (mOld.Encoding <> mNew.Encoding) or (mOld.LineBreak <> mNew.LineBreak) or
    (mOld.MixedLineBreaks <> mNew.MixedLineBreaks);
end;

procedure TBreakingChangeWorkingCopy.StoreMixed(AFile: Integer; const AKept: TArray<Boolean>);
var
  mFormat: TFileFormat;
  mOldFormat: TFileFormat;
  mVersion: TBreakingChangeVersion;
begin
  // Reines ASCII jetzt, Umlaute vorher: Zurückgenommene Zeilen behalten die Kodierung des Ausgangsstands.
  TFileEncoding.Decode(FOld[AFile].Bytes, mOldFormat);
  TFileEncoding.Decode(FNew[AFile].Bytes, mFormat, mOldFormat.Encoding);
  mVersion.Exists := True;
  mVersion.Bytes := TFileEncoding.Encode(string.Join(#10,
    TBreakingChangeBlocks.Compose(FFiles[AFile], AFile, FBlocks, AKept)), mFormat);
  mVersion.Store(CopyName(AFile));
end;

procedure TBreakingChangeWorkingCopy.Apply(const AKept: TArray<Boolean>);
var
  mWanted: TArray<string>;
  mFile: Integer;
  mBlock: Integer;
begin
  SetLength(mWanted, Length(FFiles));
  for mBlock := 0 to High(FBlocks) do
  begin
    mFile := FBlocks[mBlock].FileIndex;
    mWanted[mFile] := mWanted[mFile] + IfThen(AKept[mBlock], cKept, cReverted);
  end;
  for mFile := 0 to High(FFiles) do
  begin
    if Pos(cKept, mWanted[mFile]) = 0 then
    begin
      // Der Ausgangsstand steht nach dem Anlegen schon da.
      mWanted[mFile] := '';
    end;
    if mWanted[mFile] = FApplied[mFile] then
    begin
      Continue;
    end;
    if mWanted[mFile] = '' then
    begin
      FOld[mFile].Store(CopyName(mFile));
    end
    else if Pos(cReverted, mWanted[mFile]) = 0 then
    begin
      FNew[mFile].Store(CopyName(mFile));
    end
    else
    begin
      StoreMixed(mFile, AKept);
    end;
    FApplied[mFile] := mWanted[mFile];
  end;
end;

end.
