/// <summary>Gemeinsame Suche nach Include-Dateien in der Reihenfolge des Compilers.</summary>
/// <remarks>
/// Gemeinsame Suche nach Include-Dateien (#264) für Präprozessor, Index,
/// Abblenden und Verweise. Reihenfolge wie beim Compiler:
///   1. absoluter Pfad, so wie angegeben;
///   2. Ordner der einbindenden Datei;
///   3. die Suchpfade in ihrer Reihenfolge (Projekt-Suchpfade, dann Bibliothekspfade).
/// Ohne Endung wird zusätzlich ".inc" und ".pas" probiert. Gelesen wird über
/// TFileEncoding, damit ANSI- und UTF-8-Dateien ohne BOM richtig ankommen.</remarks>
unit Atlas.Common.Pascal.IncludeFiles;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Documents.Contract;

type
  TIncludeFileExists = reference to function(const AFileName: string): Boolean;
  TIncludeReadText = TDocumentReadText;

  TIncludeFiles = class
  public
    /// <summary>Datei zu AName (z. B. aus $R oder $I) ohne Endungsergänzung; ABaseDir ist der Ordner der einbindenden
    /// Datei.</summary>
    class function FindFile(const AName, ABaseDir: string; const ASearchPaths: TArray<string>;
      const AFileExists: TIncludeFileExists; out AFileName: string): Boolean; static;
    /// <summary>Include-Datei zu AName aus $I/$INCLUDE in AFromFile, mit ".inc"/".pas" bei fehlender Endung.</summary>
    class function FindInclude(const AName, AFromFile: string; const ASearchPaths: TArray<string>;
      const AFileExists: TIncludeFileExists; out AFileName: string): Boolean; static;
    /// <summary>Resolver für den Präprozessor. Ohne AFileExists gilt das Dateisystem; AReadText ist Pflicht.</summary>
    class function Resolver(const ASearchPaths: TArray<string>; const AFileExists: TIncludeFileExists;
      const AReadText: TIncludeReadText): TIncludeResolver; overload; static;
    /// <summary>Wie oben über das Dateisystem mit der Vorgabe-Codepage aus AEncodings (nil = UTF-8).</summary>
    class function Resolver(const ASearchPaths: TArray<string>; const AEncodings: IFileEncodings): TIncludeResolver;
      overload; static;
    /// <summary>Dateiprüfung über das Dateisystem (TFile.Exists).</summary>
    class function DiskExists: TIncludeFileExists; static;
    /// <summary>Lesen über das Dateisystem (ReadFile).</summary>
    class function DiskReadText(const AEncodings: IFileEncodings): TIncludeReadText; static;
    /// <summary>Liest eine Datei über TFileEncoding; False, wenn sie fehlt oder nicht lesbar ist.</summary>
    class function ReadFile(const AFileName: string; const AEncodings: IFileEncodings; out AText: string): Boolean;
      static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Text.PascalScan;

{ TIncludeFiles }

class function TIncludeFiles.FindFile(const AName, ABaseDir: string; const ASearchPaths: TArray<string>;
  const AFileExists: TIncludeFileExists; out AFileName: string): Boolean;
var
  mName, mDir: string;
begin
  AFileName := '';
  mName := TPascalScan.WithoutQuotes(AName);
  if mName = '' then
  begin
    Exit(False);
  end;
  if (ExtractFileDrive(mName) <> '') or mName.StartsWith('\') or mName.StartsWith('/') then
  begin
    AFileName := mName;
    Exit(AFileExists(AFileName));
  end;
  if ABaseDir <> '' then
  begin
    AFileName := ExpandFileName(IncludeTrailingPathDelimiter(ABaseDir) + mName);
    if AFileExists(AFileName) then
    begin
      Exit(True);
    end;
  end;
  for mDir in ASearchPaths do
  begin
    if mDir <> '' then
    begin
      AFileName := ExpandFileName(IncludeTrailingPathDelimiter(mDir) + mName);
      if AFileExists(AFileName) then
      begin
        Exit(True);
      end;
    end;
  end;
  AFileName := '';
  Result := False;
end;

class function TIncludeFiles.FindInclude(const AName, AFromFile: string; const ASearchPaths: TArray<string>;
  const AFileExists: TIncludeFileExists; out AFileName: string): Boolean;
var
  mName, mBaseDir: string;
begin
  mName := TPascalScan.WithoutQuotes(AName);
  mBaseDir := ExtractFileDir(AFromFile);
  if FindFile(mName, mBaseDir, ASearchPaths, AFileExists, AFileName) then
  begin
    Exit(True);
  end;
  Result := (ExtractFileExt(mName) = '') and
    (FindFile(mName + '.inc', mBaseDir, ASearchPaths, AFileExists, AFileName) or
     FindFile(mName + '.pas', mBaseDir, ASearchPaths, AFileExists, AFileName));
end;

class function TIncludeFiles.Resolver(const ASearchPaths: TArray<string>;
  const AEncodings: IFileEncodings): TIncludeResolver;
begin
  Result := Resolver(ASearchPaths, nil, DiskReadText(AEncodings));
end;

// Die Vorgaben stehen in eigenen Routinen: Im selben Rahmen wie der Resolver hielte
// dieser sich über die eingefangenen Variablen selbst fest (Referenzzyklus, Leck).
class function TIncludeFiles.DiskExists: TIncludeFileExists;
begin
  Result :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
end;

class function TIncludeFiles.DiskReadText(const AEncodings: IFileEncodings): TIncludeReadText;
var
  mEncodings: IFileEncodings;
begin
  mEncodings := AEncodings;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TIncludeFiles.ReadFile(AFileName, mEncodings, AText);
    end;
end;

class function TIncludeFiles.Resolver(const ASearchPaths: TArray<string>; const AFileExists: TIncludeFileExists;
  const AReadText: TIncludeReadText): TIncludeResolver;
var
  mPaths: TArray<string>;
  mExists: TIncludeFileExists;
  mRead: TIncludeReadText;
begin
  mPaths := ASearchPaths;
  mExists := AFileExists;
  if not Assigned(mExists) then
  begin
    mExists := DiskExists();
  end;
  mRead := AReadText;
  Result :=
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    begin
      AText := '';
      Result := TIncludeFiles.FindInclude(AName, AFromFile, mPaths, mExists, AFileName) and mRead(AFileName, AText);
    end;
end;

class function TIncludeFiles.ReadFile(const AFileName: string; const AEncodings: IFileEncodings;
  out AText: string): Boolean;
var
  mFileFormat: TFileFormat;
begin
  AText := '';
  try
    AText := TFileEncoding.LoadFromFile(AFileName, AEncodings, mFileFormat);
    Result := True;
  except
    // Gesperrt, gelöscht oder nicht lesbar: wie eine fehlende Datei behandeln.
    on EFOpenError do
      Result := False;
    on EReadError do
      Result := False;
    on EInOutError do
      Result := False;
  end;
end;

end.
