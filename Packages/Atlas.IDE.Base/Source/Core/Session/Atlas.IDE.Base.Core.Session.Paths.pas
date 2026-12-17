/// <summary>Pfade und Protokoll des Code-Insight-Managers: Server und Argumente aus der Registry.</summary>
/// <remarks>
/// Pfade und Protokoll des Code Insight-Managers: Server aus HKCU\Software\Atlas\IdePlugin (ServerPath,
/// ServerArguments), ersatzweise aus dem früheren Schlüssel HKCU\Software\BetterDelphiLSP\IdePlugin (#403). Ohne
/// Eintrag (DefaultServerPathIn): im Release-Ordner (BPL in &lt;Ziel&gt;\Win32 bzw. \Win64) der Server in &lt;Ziel&gt;,
/// den auch das Update ersetzt; eine Kopie neben der BPL verdeckt ihn nicht (#3164). Sonst AtlasServer.exe neben dem
/// Plugin, eine Ebene darüber, zuletzt der Ausgabeordner des Repos in derselben Konfiguration wie die BPL
/// (Output\Win32\Release\Bpl → Output\Win64\Release\Bin), dann Debug.
/// Diagnose = 1 (DWORD) im selben Schlüssel protokolliert die Aufrufe der IDE in Atlas.IDE.Expert&lt;Version&gt;.log
/// neben dem Plugin (Name der BPL bis 1.x).</remarks>
unit Atlas.IDE.Base.Core.Session.Paths;

interface

uses
  System.SysUtils;

type
  /// <summary>Pfade von Server und Protokoll und Zeilen im Protokoll des Managers.</summary>
  TAtlasCodeInsightPaths = record
  public
    /// <summary>Pfad zu AtlasServer.exe aus den Einstellungen, sonst DefaultServerPath; AArguments: zusätzliche
    /// Argumente aus der Registry. Auch für die Aufrufe der Optionsseite (#227).</summary>
    class function ServerPath(out AArguments: string): string; static;
    /// <summary>Server ohne eingestellten Pfad (DefaultServerPathIn mit dem Ordner der geladenen BPL).</summary>
    class function DefaultServerPath: string; static;
    /// <summary>Server ohne eingestellten Pfad für die BPL in APluginDir: der erste vorhandene der Kandidaten
    /// (Release-Ordner, neben dem Plugin, eine Ebene darüber, Ausgabeordner des Repos); keiner vorhanden: der Pfad
    /// im Ausgabeordner (Win64, Konfiguration der BPL).</summary>
    class function DefaultServerPathIn(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
      static;
    /// <summary>Protokolldatei neben dem Plugin.</summary>
    class function DiagnoseLog: string; static;
    /// <summary>Diagnose = 1 (DWORD): Aufrufe der IDE und Ergebnisse in DiagnoseLog.</summary>
    class function DiagnoseEnabled: Boolean; static;
    /// <summary>Pfade, Benutzername und Namen von Dateien aus Projekten (Unit1.pas → &lt;datei&gt;.pas; Atlas-Units
    /// bleiben) aus einer Zeile des Diagnoselogs (#647); Meldungen wie „Server nicht gefunden: C:\…“ dürfen so
    /// weitergegeben werden.</summary>
    class function WithoutPaths(const AText: string): string; static;
    /// <summary>Zeile mit Uhrzeit und ohne Pfade ins Protokoll; ein gesperrtes Protokoll stört die IDE nie.</summary>
    class procedure Append(const AMessage: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  System.Win.Registry,
  Atlas.Text.Reporting;

const
  cRegistryKey = 'Software\Atlas\IdePlugin';
  // Schlüssel vor der Umbenennung in Atlas (#403), wird nur noch gelesen.
  cLegacyRegistryKey = 'Software\BetterDelphiLSP\IdePlugin';

/// <summary>Öffnet den Schlüssel der Einstellungen, ersatzweise den früheren; liefert den geöffneten Schlüssel oder
/// ''.</summary>
function OpenSettingsKey(ARegistry: TRegistry): string;
begin
  ARegistry.RootKey := HKEY_CURRENT_USER;
  if ARegistry.OpenKeyReadOnly(cRegistryKey) then
  begin
    Result := cRegistryKey;
  end
  else if ARegistry.OpenKeyReadOnly(cLegacyRegistryKey) then
  begin
    Result := cLegacyRegistryKey;
  end
  else
  begin
    Result := '';
  end;
end;

{ TAtlasCodeInsightPaths }

class function TAtlasCodeInsightPaths.ServerPath(out AArguments: string): string;
var
  mRegistry: TRegistry;
  mKey: string;
begin
  Result := '';
  AArguments := '';
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mKey := OpenSettingsKey(mRegistry);
    if (mKey <> '') and mRegistry.ValueExists('ServerPath') then
    begin
      Result := mRegistry.ReadString('ServerPath');
    end;
    if (mKey <> '') and mRegistry.ValueExists('ServerArguments') then
    begin
      AArguments := mRegistry.ReadString('ServerArguments');
    end;
  finally
    mRegistry.Free;
  end;
  // Der alte Schlüssel zeigt meist noch auf BetterDelphiLSP.exe; fehlt sie, gelten die Vorgaben.
  if (mKey = cLegacyRegistryKey) and (Result <> '') and not FileExists(Result) then
  begin
    Result := '';
  end;
  if Result = '' then
  begin
    Result := DefaultServerPath;
  end;
end;

class function TAtlasCodeInsightPaths.DefaultServerPath: string;
begin
  Result := DefaultServerPathIn(ExtractFilePath(GetModuleName(HInstance)),
    function(APath: string): Boolean
    begin
      Result := FileExists(APath);
    end);
end;

/// <summary>True, wenn ADir (ohne abschließenden Trenner) Win32 oder Win64 heißt.</summary>
function IsPlatformFolder(const ADir: string): Boolean;
var
  mName: string;
begin
  mName := ExtractFileName(ExcludeTrailingPathDelimiter(ADir));
  Result := SameText(mName, 'Win32') or SameText(mName, 'Win64');
end;

class function TAtlasCodeInsightPaths.DefaultServerPathIn(const APluginDir: string;
  const AExists: TFunc<string, Boolean>): string;
const
  cExe = 'AtlasServer.exe';
var
  mPluginDir, mParent, mOutput, mConfig, mCandidate: string;
  mCandidates: TArray<string>;
begin
  mPluginDir := IncludeTrailingPathDelimiter(APluginDir);
  mParent := ExtractFilePath(ExcludeTrailingPathDelimiter(mPluginDir));
  // Release-Paket (#495): Den Server in <Ziel> ersetzt das Update; eine liegengebliebene Kopie neben der BPL
  // hielte das Plugin nach dem Update sonst beim alten Server (#3164).
  if IsPlatformFolder(mPluginDir) then
  begin
    mCandidates := TArray<string>.Create(mParent + cExe, mPluginDir + cExe);
  end
  else
  begin
    mCandidates := TArray<string>.Create(mPluginDir + cExe, mParent + cExe);
  end;
  // Ausgabeordner des Repos (Output\<Plattform>\<Konfiguration>\Bpl): zuerst dieselbe Konfiguration wie die BPL,
  // ein Release-Bau fand seinen Server sonst nicht und verlangte einen festen Pfad.
  mOutput := IncludeTrailingPathDelimiter(ExpandFileName(mPluginDir + '..\..\..'));
  mConfig := 'Debug';
  if SameText(ExtractFileName(ExcludeTrailingPathDelimiter(mPluginDir)), 'Bpl') then
  begin
    mConfig := ExtractFileName(ExcludeTrailingPathDelimiter(mParent));
  end;
  if not SameText(mConfig, 'Debug') then
  begin
    mCandidates := mCandidates + [mOutput + 'Win64\' + mConfig + '\Bin\' + cExe,
      mOutput + 'Win32\' + mConfig + '\Bin\' + cExe];
  end;
  mCandidates := mCandidates + [mOutput + 'Win64\Debug\Bin\' + cExe, mOutput + 'Win32\Debug\Bin\' + cExe];
  for mCandidate in mCandidates do
  begin
    if AExists(mCandidate) then
    begin
      Exit(mCandidate);
    end;
  end;
  Result := mOutput + 'Win64\' + mConfig + '\Bin\' + cExe;
end;

class function TAtlasCodeInsightPaths.DiagnoseLog: string;
const
  cBaseName = 'Atlas.IDE.Base';
  cLogName = 'Atlas.IDE.Expert';
var
  mModule, mName: string;
begin
  // Neben dem Plugin, nicht im Temp-Ordner: Den hat die IDE nicht in jedem Fall gemeinsam mit uns.
  mModule := GetModuleName(HInstance);
  mName := ChangeFileExt(ExtractFileName(mModule), '.log');
  // Der Name bleibt trotz neuem BPL-Namen (#1456): Atlas.IDE.Base370.bpl schreibt Atlas.IDE.Expert370.log.
  if SameText(Copy(mName, 1, Length(cBaseName)), cBaseName) then
  begin
    mName := cLogName + Copy(mName, Length(cBaseName) + 1, MaxInt);
  end;
  Result := ExtractFilePath(mModule) + mName;
end;

class function TAtlasCodeInsightPaths.DiagnoseEnabled: Boolean;
var
  mRegistry: TRegistry;
begin
  Result := False;
  mRegistry := TRegistry.Create(KEY_READ);
  try
    if (OpenSettingsKey(mRegistry) <> '') and mRegistry.ValueExists('Diagnose') and
      (mRegistry.GetDataType('Diagnose') = rdInteger) then
    begin
      Result := mRegistry.ReadInteger('Diagnose') <> 0;
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasCodeInsightPaths.WithoutPaths(const AText: string): string;
const
  // Kürzere Namen kämen in zu vielen gewöhnlichen Wörtern vor
  cMinUserName = 3;
  // Name vor einer Endung aus Delphi-Projekten, nicht mitten im Wort, nicht hinter einer Marke, ohne Atlas-Units.
  cProjectFileName = '(?i)(?<![\p{L}\p{N}_.<>-])(?!atlas\.)[\p{L}\p{N}_-]+(?:\.[\p{L}\p{N}_-]+)*' +
    '(?=\.(?:pas|dfm|fmx|dpr|dpk|dproj|groupproj|inc|dcu)\b)';
var
  mUserName: string;
begin
  Result := TRegEx.Replace(AText, '(?:\b[A-Za-z]:|\\\\)[\\/]\S*|file:\S+|\S*\\\S*', '<pfad>');
  // Dateinamen ohne Pfad (Meldungsfenster, Editor): Der Name einer Unit oder eines Projekts nennt die Arbeit.
  Result := TRegEx.Replace(Result, cProjectFileName, '<datei>');
  mUserName := GetEnvironmentVariable('USERNAME');
  if Length(mUserName) >= cMinUserName then
  begin
    Result := StringReplace(Result, mUserName, '<benutzer>', [rfReplaceAll, rfIgnoreCase]);
  end;
end;

class procedure TAtlasCodeInsightPaths.Append(const AMessage: string);
begin
  // Protokoll ist Beiwerk; ein gesperrtes Log darf die IDE nicht stören.
  TReporting.Quietly(
    procedure
    begin
      TFile.AppendAllText(DiagnoseLog, FormatDateTime('hh":"nn":"ss.zzz', Now) + ' ' + WithoutPaths(AMessage) +
        sLineBreak, TEncoding.UTF8);
    end);
end;

end.
