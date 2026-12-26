/// <summary>Testhilfe: nachgestelltes git mit Repository und Worktree im Temp-Ordner.</summary>
/// <remarks>
/// Für die Tests von find_breaking_change (#4003): „worktree add“ schreibt die Dateien des Ausgangsstands in den
/// Worktree, „diff“ und „ls-files“ nennen die eingestellten Pfade, „worktree remove“ löscht den Ordner. Vorangestellte
/// Einstellungen (-c) zählen nicht zum Aufruf.</remarks>
unit Atlas.Tests.FakeWorktreeGit;

interface

uses
  System.SysUtils,
  Core.GitCall;

type
  /// <summary>Repository mit nachgestelltem git.</summary>
  TFakeWorktreeGit = class
  public const
    /// <summary>Ausgabe eines scheiternden Aufrufs, ohne Zeilenumbruch.</summary>
    cFailure = 'fatal: kaputt';
    /// <summary>Text für eine fehlende Datei.</summary>
    cMissing = 'fehlt';
  private
    /// <summary>Ordner mit Repository und Worktree.</summary>
    FFolder: string;
    /// <summary>Dateien des Ausgangsstands.</summary>
    FBase: TArray<string>;
    /// <summary>Je Datei des Ausgangsstands ihr Inhalt.</summary>
    FContents: TArray<TBytes>;
    /// <summary>Geänderte und gelöschte Dateien.</summary>
    FChanged: TArray<string>;
    /// <summary>Neue Dateien.</summary>
    FUntracked: TArray<string>;
    /// <summary>Anfang der scheiternden Aufrufe.</summary>
    FFailing: string;
    /// <summary>Beantwortet den Aufruf AArgs.</summary>
    function Answer(const AArgs: TArray<string>; out AOutput: string): Boolean;
  public
    /// <summary>Leeres Repository in einem neuen Ordner.</summary>
    constructor Create;
    /// <summary>Löscht Repository und Worktree.</summary>
    destructor Destroy; override;
    /// <summary>AArgs ohne die vorangestellten Einstellungen „-c name=wert“.</summary>
    class function WithoutConfig(const AArgs: TArray<string>): TArray<string>; static;
    /// <summary>Zugang für die getesteten Klassen.</summary>
    function Git: TGitCall;
    /// <summary>Ordner des Repositorys.</summary>
    function Repo: string;
    /// <summary>Ordner des Worktrees; er entsteht erst mit „worktree add“.</summary>
    function Worktree: string;
    /// <summary>Datei APath mit dem Text AOld im Ausgangsstand und ANew jetzt.</summary>
    procedure Change(const APath, AOld, ANew: string);
    /// <summary>Datei APath mit den Bytes AOld im Ausgangsstand und ANew jetzt.</summary>
    procedure ChangeBytes(const APath: string; const AOld, ANew: TBytes);
    /// <summary>Neue Datei APath, noch nicht in Git.</summary>
    procedure AddNew(const APath: string; const ABytes: TBytes);
    /// <summary>Datei APath gibt es nur im Ausgangsstand.</summary>
    procedure Remove(const APath, AOld: string);
    /// <summary>Schreibt die Datei APath des Benutzers, ohne sie git zu melden.</summary>
    procedure Write(const APath: string; const ABytes: TBytes);
    /// <summary>Datei APath des Worktrees, UTF-8 oder Windows-1252; cMissing, wenn es sie nicht gibt.</summary>
    function Copied(const APath: string): string;
    /// <summary>Voller Name der Datei APath im Worktree.</summary>
    function CopyName(const APath: string): string;
    /// <summary>Anfang der Aufrufe, die scheitern; '' = keiner.</summary>
    property Failing: string read FFailing write FFailing;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Encoding,
  Atlas.Tests.FakeGit,
  Atlas.Tests.TempFolder;

/// <summary>Voller Name der Datei APath (Schrägstriche wie in Git) unter ARoot; legt ihren Ordner an.</summary>
function NameIn(const ARoot, APath: string): string;
begin
  Result := TPath.Combine(ARoot, APath.Replace('/', PathDelim));
  ForceDirectories(ExtractFileDir(Result));
end;

/// <summary>Ein Pfad je Zeile wie in der Ausgabe von git.</summary>
function Lines(const APaths: TArray<string>): string;
var
  mPath: string;
begin
  Result := '';
  for mPath in APaths do
  begin
    Result := Result + mPath + #10;
  end;
end;

{ TFakeWorktreeGit }

constructor TFakeWorktreeGit.Create;
begin
  inherited Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-worktree-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(Repo);
end;

destructor TFakeWorktreeGit.Destroy;
begin
  TTestTempFolder.Remove(FFolder);
  inherited;
end;

class function TFakeWorktreeGit.WithoutConfig(const AArgs: TArray<string>): TArray<string>;
begin
  Result := AArgs;
  while (Result <> nil) and (Result[0] = '-c') do
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
end;

function TFakeWorktreeGit.Repo: string;
begin
  Result := TPath.Combine(FFolder, 'repo');
end;

function TFakeWorktreeGit.Worktree: string;
begin
  Result := TPath.Combine(FFolder, 'kopie');
end;

function TFakeWorktreeGit.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      Result := Answer(WithoutConfig(AArgs), AOutput);
    end);
end;

function TFakeWorktreeGit.Answer(const AArgs: TArray<string>; out AOutput: string): Boolean;
var
  mIndex: Integer;
  mCall: string;
begin
  AOutput := '';
  mCall := string.Join(' ', AArgs);
  Result := (FFailing = '') or not mCall.StartsWith(FFailing);
  if not Result then
  begin
    AOutput := cFailure + #10;
  end
  else if mCall = 'rev-parse --show-toplevel' then
  begin
    AOutput := Repo + #10;
  end
  else if mCall.StartsWith('worktree add') then
  begin
    ForceDirectories(AArgs[3]);
    for mIndex := 0 to High(FBase) do
    begin
      TFile.WriteAllBytes(NameIn(AArgs[3], FBase[mIndex]), FContents[mIndex]);
    end;
  end
  else if mCall.StartsWith('worktree remove') then
  begin
    // Scheiterte „worktree add“, gibt es den Ordner nicht; git meldet das nur.
    if DirectoryExists(AArgs[High(AArgs)]) then
    begin
      TDirectory.Delete(AArgs[High(AArgs)], True);
    end;
  end
  else if mCall.StartsWith('diff') then
  begin
    AOutput := Lines(FChanged);
  end
  else if mCall.StartsWith('ls-files') then
  begin
    AOutput := Lines(FUntracked);
  end;
end;

procedure TFakeWorktreeGit.Write(const APath: string; const ABytes: TBytes);
begin
  TFile.WriteAllBytes(NameIn(Repo, APath), ABytes);
end;

procedure TFakeWorktreeGit.Change(const APath, AOld, ANew: string);
begin
  ChangeBytes(APath, TEncoding.UTF8.GetBytes(AOld), TEncoding.UTF8.GetBytes(ANew));
end;

procedure TFakeWorktreeGit.ChangeBytes(const APath: string; const AOld, ANew: TBytes);
begin
  FChanged := FChanged + [APath];
  FBase := FBase + [APath];
  SetLength(FContents, Length(FBase));
  FContents[High(FContents)] := AOld;
  Write(APath, ANew);
end;

procedure TFakeWorktreeGit.AddNew(const APath: string; const ABytes: TBytes);
begin
  FUntracked := FUntracked + [APath];
  Write(APath, ABytes);
end;

procedure TFakeWorktreeGit.Remove(const APath, AOld: string);
begin
  Change(APath, AOld, '');
  TFile.Delete(NameIn(Repo, APath));
end;

function TFakeWorktreeGit.CopyName(const APath: string): string;
begin
  Result := NameIn(Worktree, APath);
end;

function TFakeWorktreeGit.Copied(const APath: string): string;
var
  mBytes: TBytes;
begin
  Result := cMissing;
  if FileExists(CopyName(APath)) then
  begin
    mBytes := TFile.ReadAllBytes(CopyName(APath));
    if TTextEncodingProbe.IsValidUtf8(mBytes, 0) then
    begin
      // GetString lässt ein BOM am Anfang stehen; Tests prüfen es mit.
      Result := TEncoding.UTF8.GetString(mBytes);
    end
    else
    begin
      Result := TTextEncodingProbe.DecodeCp1252(mBytes, 0);
    end;
  end;
end;

end.
