/// <summary>Dateien, die Atlas im Git-Verzeichnis einer Arbeitskopie ablegt: Commit-Präfix und begonnenes
/// Issue.</summary>
/// <remarks>
/// Dateien, die Atlas im Git-Verzeichnis einer Arbeitskopie ablegt (#3092), ohne VCL und Open Tools API: der
/// Commit-Präfix für den Hook (Atlas.VersionControl.GitDir.CommitPrefix) und das begonnene Issue für
/// KI-Assistenten (Atlas.VersionControl.GitDir.CurrentIssue). Das Plugin schreibt sie (Modul Tracker), der Server
/// liest sie (prepare_commit, get_current_issue). Beide Seiten bilden den Pfad und lesen den Text hier, damit eine
/// Änderung am Format beide erreicht. &lt;gitdir&gt; ist bei Worktrees der eigene Ordner des Worktrees.
/// - Gelesen wird UTF-8 mit übergangenem BOM (TTextEncodingProbe.DecodeUtf8). Das Plugin liest die Bytes über
///   den Dateizugriff seines Moduls, der nach dem Abmelden nichts mehr erreicht.
/// - Read liest direkt von der Platte, für Hosts ohne eigenen Dateizugriff (Server). Eine fehlende, gesperrte, zu
///   große oder nicht als UTF-8 lesbare Datei gilt als leer.</remarks>
unit Atlas.VersionControl.GitDir.Files;

interface

uses
  System.SysUtils;

type
  TAtlasGitDirFiles = class
  public
    /// <summary>Datei AName im Ordner AGitDir (nur Text, ohne Plattenzugriff).</summary>
    class function FileOf(const AGitDir, AName: string): string; static;
    /// <summary>Datei AName aus AGitDir als UTF-8 (BOM übergangen), höchstens AMaxBytes; '' ohne AGitDir, ohne
    /// Datei, wenn sie gesperrt ist, größer als AMaxBytes oder kein gültiges UTF-8 (Delphi wirft dann
    /// EEncodingError, FPC ersetzt die Zeichen).</summary>
    class function Read(const AGitDir, AName: string; AMaxBytes: Integer): string; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.Encoding;

{ TAtlasGitDirFiles }

class function TAtlasGitDirFiles.FileOf(const AGitDir, AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AGitDir) + AName;
end;

/// <summary>Höchstens AMaxBytes; False, wenn die Datei größer ist oder sich nicht öffnen lässt.</summary>
function ReadBytes(const AFileName: string; AMaxBytes: Integer; out ABytes: TBytes): Boolean;
var
  mStream: TFileStream;
begin
  ABytes := nil;
  Result := False;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      if mStream.Size > AMaxBytes then
      begin
        Exit;
      end;
      SetLength(ABytes, mStream.Size);
      if Length(ABytes) > 0 then
      begin
        mStream.ReadBuffer(ABytes[0], Length(ABytes));
      end;
      Result := True;
    finally
      mStream.Free;
    end;
  except
    // Gesperrt oder gerade ersetzt: wie ohne Datei.
    on EStreamError do
      ABytes := nil;
    on EOSError do
      ABytes := nil;
  end;
end;

class function TAtlasGitDirFiles.Read(const AGitDir, AName: string; AMaxBytes: Integer): string;
var
  mFile: string;
  mBytes: TBytes;
begin
  Result := '';
  if AGitDir = '' then
  begin
    Exit;
  end;
  mFile := FileOf(AGitDir, AName);
  if FileExists(mFile) and ReadBytes(mFile, AMaxBytes, mBytes) then
  begin
    try
      Result := TTextEncodingProbe.DecodeUtf8(mBytes);
    except
      on EEncodingError do
        Result := '';
    end;
  end;
end;

end.
