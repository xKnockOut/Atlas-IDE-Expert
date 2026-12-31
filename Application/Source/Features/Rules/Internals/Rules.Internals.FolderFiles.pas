/// <summary>Dateien neben einer geprüften Unit, wie dcc sie findet.</summary>
/// <remarks>
/// Zugriff der Prüfregeln auf Dateien und Ordner relativ zur Unit (.dfm, .dcr, {$I}, Suchpfade der .dproj), für
/// TFileChecker und den Anbieter Rules.Providers.FolderFiles.
/// </remarks>
unit Rules.Internals.FolderFiles;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  /// <summary>Dateien neben der geprüften Unit, wie dcc sie findet: Unter Windows zählt die Groß-/Kleinschreibung
  /// nicht ({$R *.DFM} neben X.dfm), auf Dateisystemen, die sie unterscheiden, sucht OnDisk die Datei im Ordner
  /// ohne Rücksicht darauf.</summary>
  TRuleFolderFiles = class
  public
    /// <summary>AFileName, wenn es die Datei gibt; sonst die Datei im selben Ordner, deren Name sich nur in der
    /// Groß-/Kleinschreibung unterscheidet; sonst AFileName unverändert.</summary>
    class function OnDisk(const AFileName: string): string; static;
    /// <summary>Liest Dateien relativ zu AFolder; False, wenn sie fehlen oder nicht lesbar sind. Namen mit "\" oder
    /// "/" (in '..\Src\X.pas') gelten auf jedem System.</summary>
    class function Reader(const AFolder: string): TRuleFileReader; static;
    /// <summary>Prüft, ob es eine Datei relativ zu AFolder gibt (fehlende Dateien aus {$I} und {$R}, #1379).
    /// </summary>
    class function Exists(const AFolder: string): TRuleFileExists; static;
    /// <summary>Prüft, ob es einen Ordner relativ zu AFolder oder absolut gibt (Suchpfade der .dproj, #3127).
    /// </summary>
    class function FolderExists(const AFolder: string): TRuleFileExists; static;
    /// <summary>.pas-Dateien unter einem Ordner relativ zu AFolder oder absolut, ohne Ordner "__…" (#3124).
    /// </summary>
    class function ListUnits(const AFolder: string): TRuleListUnits; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Projects.Paths;

{ TRuleFolderFiles }

class function TRuleFolderFiles.OnDisk(const AFileName: string): string;
var
  mFolder, mName, mCandidate: string;
begin
  Result := AFileName;
  mFolder := ExtractFileDir(AFileName);
  if (PathDelim = '\') or TFile.Exists(AFileName) or (mFolder = '') or not TDirectory.Exists(mFolder) then
  begin
    Exit;
  end;
  mName := ExtractFileName(AFileName);
  try
    for mCandidate in TDirectory.GetFiles(mFolder) do
    begin
      if SameText(ExtractFileName(mCandidate), mName) then
      begin
        Exit(mCandidate);
      end;
    end;
  except
    on EInOutError do
      Result := AFileName;
  end;
end;

class function TRuleFolderFiles.Reader(const AFolder: string): TRuleFileReader;
begin
  Result :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mFileName: string;
    begin
      mFileName := TRuleFolderFiles.OnDisk(TProjectPaths.Combine(AFolder, AName));
      Result := TFile.Exists(mFileName);
      if Result then
      try
        AData := TFile.ReadAllBytes(mFileName);
      except
        on EInOutError do
          Result := False;
        on EStreamError do
          Result := False;
      end;
    end;
end;

class function TRuleFolderFiles.Exists(const AFolder: string): TRuleFileExists;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := TFile.Exists(TRuleFolderFiles.OnDisk(TProjectPaths.Combine(AFolder, AName)));
    end;
end;

/// <summary>.pas unter AFolder samt Unterordnern ohne "__history", "__recovery" und andere Ordner mit "__".</summary>
procedure AddUnits(const AFolder: string; var AFiles: TArray<string>);
var
  mFolder: string;
begin
  AFiles := AFiles + TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soTopDirectoryOnly);
  for mFolder in TDirectory.GetDirectories(AFolder) do
  begin
    if not ExtractFileName(mFolder).StartsWith('__') then
    begin
      AddUnits(mFolder, AFiles);
    end;
  end;
end;

class function TRuleFolderFiles.ListUnits(const AFolder: string): TRuleListUnits;
begin
  Result :=
    function(const AName: string): TArray<string>
    var
      mFolder: string;
    begin
      Result := nil;
      mFolder := TProjectPaths.Combine(AFolder, AName);
      if TDirectory.Exists(mFolder) then
      begin
        try
          AddUnits(mFolder, Result);
        except
          // Ein Ordner ohne Leserecht: die Liste ist unvollständig, also lieber keine.
          on EInOutError do
          begin
            Result := nil;
          end;
        end;
      end;
    end;
end;

class function TRuleFolderFiles.FolderExists(const AFolder: string): TRuleFileExists;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := TDirectory.Exists(TProjectPaths.Combine(AFolder, AName));
    end;
end;

end.
