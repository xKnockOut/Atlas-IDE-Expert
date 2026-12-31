/// <summary>Erzeugte Datei im Editor: Skript und Befehl zur offenen Datei aus der Liste des Repositorys.</summary>
/// <remarks>
/// Hinweisleiste über erzeugten Dateien (#3855), ohne VCL, Open Tools API und Prozesse: Aus der Wurzel der
/// Arbeitskopie, der Liste Tools/CI/generated-files.json (Atlas.Text.GeneratedFiles, dieselbe wie check_ci und
/// Tools/Check-GeneratedUntouched.ps1) und dem Dateinamen folgt, welches Skript die Datei schreibt und mit welchem
/// Befehl sie neu entsteht. Gemischte Dateien (mixed, z. B. README.md) sind von Hand gepflegt und bekommen keinen
/// Hinweis.</remarks>
unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice;

interface

uses
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

type
  /// <summary>Hinweis zu einer erzeugten Datei.</summary>
  TAtlasGeneratedNotice = record
    /// <summary>Datei wie im Editor geöffnet (vollständiger Pfad).</summary>
    FileName: string;
    /// <summary>Wurzel der Arbeitskopie ohne Trenner am Ende.</summary>
    Root: string;
    /// <summary>Pfad der Datei relativ zur Wurzel, mit "/".</summary>
    Path: string;
    /// <summary>Erzeugendes Skript relativ zur Wurzel, mit "/".</summary>
    Script: string;
    /// <summary>Vollständiger Pfad des Skripts.</summary>
    function ScriptFile: string;
    /// <summary>Befehl, der die Datei neu erzeugt, für die Wurzel als aktuellen Ordner: pwsh vor .ps1, python vor
    /// .py, bash vor .sh, sonst das Skript selbst.</summary>
    function Command: string;
  end;

  /// <summary>Findet zu einer Datei das Skript, das sie erzeugt, und den Aufruf dafür.</summary>
  TAtlasGeneratedNotices = class
  public
    /// <summary>Liste der erzeugten Dateien unter ARoot (vollständiger Pfad).</summary>
    class function TableFile(const ARoot: string): string; static;
    /// <summary>Hinweis zu AFileName nach der Liste ATableJson; False ohne Eintrag, bei ungültiger Liste und
    /// außerhalb von ARoot. Groß-/Kleinschreibung zählt nicht (Dateinamen unter Windows).</summary>
    class function Find(const ATableJson, ARoot, AFileName: string; out ANotice: TAtlasGeneratedNotice): Boolean;
      static;
    /// <summary>Änderung im Editor, die den Text ACurrent von AFileName auf den Stand AStored bringt; die Zeilenenden
    /// von ACurrent bleiben. Leer, wenn sich keine Zeile unterscheidet.</summary>
    class function Restore(const AFileName, ACurrent, AStored: string): TLspWorkspaceEdit; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Text.GeneratedFiles,
  Atlas.Plugin.Lsp.WorkspaceEdits;

/// <summary>APath (relativ, mit "/") unter ARoot mit den Trennern der Plattform.</summary>
function Under(const ARoot, APath: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + APath.Replace('/', PathDelim);
end;

{ TAtlasGeneratedNotice }

function TAtlasGeneratedNotice.ScriptFile: string;
begin
  Result := Under(Root, Script);
end;

function TAtlasGeneratedNotice.Command: string;
const
  cInterpreters: array[0..2] of string = ('pwsh ', 'python ', 'bash ');
var
  mKind: Integer;
begin
  mKind := IndexText(ExtractFileExt(Script), ['.ps1', '.py', '.sh']);
  Result := Script;
  if mKind < 0 then
  begin
    // Batchdateien und Programme startet cmd nur mit "\".
    Result := Result.Replace('/', '\');
  end;
  if Result.Contains(' ') then
  begin
    Result := '"' + Result + '"';
  end;
  if mKind >= 0 then
  begin
    Result := cInterpreters[mKind] + Result;
  end;
end;

{ TAtlasGeneratedNotices }

class function TAtlasGeneratedNotices.TableFile(const ARoot: string): string;
begin
  Result := Under(ARoot, TTextGeneratedFiles.cTableFile);
end;

class function TAtlasGeneratedNotices.Find(const ATableJson, ARoot, AFileName: string;
  out ANotice: TAtlasGeneratedNotice): Boolean;
var
  mTable: TTextGeneratedTable;
  mFile: TTextGeneratedFile;
  mRoot: string;
begin
  ANotice := Default(TAtlasGeneratedNotice);
  mRoot := IncludeTrailingPathDelimiter(ARoot);
  Result := (ARoot <> '') and StartsText(mRoot, AFileName) and TTextGeneratedFiles.TryParse(ATableJson, mTable) and
    TTextGeneratedFiles.FindFile(mTable.Files, AFileName.Substring(mRoot.Length).Replace(PathDelim, '/'), mFile);
  if Result then
  begin
    ANotice.FileName := AFileName;
    ANotice.Root := ExcludeTrailingPathDelimiter(mRoot);
    ANotice.Path := mFile.Path;
    ANotice.Script := mFile.Script;
  end;
end;

class function TAtlasGeneratedNotices.Restore(const AFileName, ACurrent, AStored: string): TLspWorkspaceEdit;
var
  mStored: string;
begin
  Result := Default(TLspWorkspaceEdit);
  mStored := TTextLines.NormalizeLineBreaks(AStored, TTextLines.LineBreakOf(ACurrent));
  if mStored <> ACurrent then
  begin
    Result := TLspEdits.Between(AFileName, ACurrent, mStored);
  end;
end;

end.
