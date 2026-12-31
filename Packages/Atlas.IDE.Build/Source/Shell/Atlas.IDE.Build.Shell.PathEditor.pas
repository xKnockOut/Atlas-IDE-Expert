/// <summary>Pfad-Editor in der IDE: setzt die Dienste aus Pfadlisten, Makros, Ordnerprüfung, Ordnerwahl und
/// Zwischenablage zusammen.</summary>
/// <remarks>
/// Pfad-Editor (#781) in der IDE: setzt die Dienste des Fensters (Atlas.IDE.Build.PathEditor.Hosting.Service) mit allem
/// zusammen, was nur die IDE kann:
/// - Listen lesen und schreiben: der Suchpfad (DCC_UnitSearchPath) je Ebene des aktiven Projekts über
///   Atlas.ToolsApi.Files.ProjectPaths, der Bibliothekspfad je Plattform der IDE über dieselbe Unit (Registry);
/// - $(…) einsetzen wie die IDE (Makros je Plattform und Konfiguration der Ebene, einmal je Fenster berechnet);
/// - Ordner prüfen (gibt es ihn, wie viele .pas und .dcu/.dcp liegen darin), Ordner wählen, Zwischenablage, Meldungen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.PathEditor;

interface

type
  TAtlasBuildShellPathEditor = class
  public
    /// <summary>Dienste an den Teil anmelden.</summary>
    class procedure Start; static;
    /// <summary>Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Suchpfad bearbeiten …“ (Suchpfad des aktiven Projekts).</summary>
    class procedure ShowSearch; static;
    /// <summary>Befehl „Bibliothekspfad bearbeiten …“ (Bibliothekspfad der IDE je Plattform).</summary>
    class procedure ShowLibrary; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Winapi.Windows,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Text.Files,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.Plugin.Projects.PathList.Contract,
  Atlas.Plugin.Projects.PathList,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.Context,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectPaths,
  Atlas.IDE.Build.PathEditor.Contract,
  Atlas.IDE.Build.PathEditor.Hosting.Texts,
  Atlas.IDE.Build.PathEditor.Hosting.Service;

const
  /// <summary>Option, deren Wert der Suchpfad ist.</summary>
  cSearchOption = 'DCC_UnitSearchPath';
  /// <summary>Gruppe der Gegenstücke: Konfigurationen (je Plattform) bzw. Plattformen des Bibliothekspfads.</summary>
  cConfigGroup = 'cfg:';
  cLibraryGroup = 'lib';
  cCaptionSeparator = ' · ';
  cSourceExtension = '.pas';
  cUnitExtension = '.dcu';
  cPackageExtension = '.dcp';

var
  GStarted: Boolean;
  /// <summary>Aktives Projekt mit Konfiguration und Plattform; ohne Projekt nur die Version der IDE.</summary>
  GContext: TAtlasProjectContext;
  /// <summary>Ordner, zu dem relative Einträge gerechnet werden (Ordner der .dproj), '' ohne.</summary>
  GFolder: string;
  /// <summary>Werte für $(…) je Plattform und Konfiguration; Load leert sie.</summary>
  GVariables: TDictionary<string, TAtlasPathVariable>;

/// <summary>„Basis“ oder der Name der Konfiguration, bei einer Plattformebene mit Plattform dahinter.</summary>
function CaptionOf(const ALevel: TAtlasIdePathLevel): string;
begin
  if ALevel.IsBase then
  begin
    Result := TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.LevelBase);
  end
  else
  begin
    Result := ALevel.Config;
  end;
  if ALevel.Platform <> '' then
  begin
    Result := Result + cCaptionSeparator + ALevel.Platform;
  end;
end;

function ToEditorLevel(const ALevel: TAtlasIdePathLevel): TAtlasPathLevel;
begin
  Result := Default(TAtlasPathLevel);
  Result.Caption := CaptionOf(ALevel);
  Result.IsBase := ALevel.IsBase;
  Result.Config := ALevel.Config;
  Result.Platform := ALevel.Platform;
  // Konfigurationen derselben Plattform sind Gegenstücke (Debug und Release), die Basis hat keine.
  if not ALevel.IsBase then
  begin
    Result.Group := cConfigGroup + ALevel.Platform;
  end;
  Result.Entries := TAtlasPathList.Split(ALevel.Value);
end;

function LoadSearch(out ASource: TAtlasPathSource): Boolean;
var
  mFile: string;
  mProject: IOTAProject;
  mLevels: TAtlasIdePathLevels;
  mIndex: Integer;
begin
  ASource := Default(TAtlasPathSource);
  mFile := TAtlasIdeFiles.ActiveProjectFile;
  mProject := TAtlasIdeFiles.GroupProject(mFile);
  Result := (mProject <> nil) and TAtlasIdeProjectPaths.Levels(mFile, cSearchOption, mLevels, ASource.Active);
  if not Result then
  begin
    Exit;
  end;
  GContext := TAtlasIdeProjectContext.Read(mProject);
  GFolder := ExtractFileDir(mFile);
  ASource.Kind := TAtlasPathKind.Search;
  ASource.Project := mFile;
  ASource.Folder := GFolder;
  ASource.Option := cSearchOption;
  SetLength(ASource.Levels, Length(mLevels));
  for mIndex := 0 to High(mLevels) do
  begin
    ASource.Levels[mIndex] := ToEditorLevel(mLevels[mIndex]);
  end;
end;

function LoadLibrary(out ASource: TAtlasPathSource): Boolean;
var
  mPlatforms: TArray<string>;
  mActive: string;
  mIndex: Integer;
begin
  ASource := Default(TAtlasPathSource);
  mPlatforms := TAtlasIdeLibraryPaths.Platforms;
  mActive := TAtlasIdeLibraryPaths.ActivePlatform;
  ASource.Kind := TAtlasPathKind.Libraries;
  SetLength(ASource.Levels, Length(mPlatforms));
  for mIndex := 0 to High(mPlatforms) do
  begin
    ASource.Levels[mIndex].Caption := mPlatforms[mIndex];
    ASource.Levels[mIndex].Platform := mPlatforms[mIndex];
    ASource.Levels[mIndex].Group := cLibraryGroup;
    ASource.Levels[mIndex].Entries := TAtlasPathList.Split(TAtlasIdeLibraryPaths.Read(mPlatforms[mIndex]));
    if SameText(mPlatforms[mIndex], mActive) then
    begin
      ASource.Active := mIndex;
    end;
  end;
  Result := Length(mPlatforms) > 0;
end;

function LoadPaths(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;
begin
  GVariables.Clear;
  GContext := Default(TAtlasProjectContext);
  GContext.BdsVersion := TAtlasProjectOptionValues.VersionOfRegistryKey(TAtlasIdeRegistry.BaseKey);
  GFolder := '';
  if AKind = TAtlasPathKind.Search then
  begin
    Result := LoadSearch(ASource);
  end
  else
  begin
    Result := LoadLibrary(ASource);
  end;
end;

/// <summary>Werte für $(…) auf der Ebene: ihre Plattform und Konfiguration, sonst die des Projekts.</summary>
function VariableFor(const ALevel: TAtlasPathLevel): TAtlasPathVariable;
var
  mContext: TAtlasProjectContext;
  mKey: string;
begin
  mContext := GContext;
  if ALevel.Platform <> '' then
  begin
    mContext.Platform := ALevel.Platform;
  end;
  if ALevel.Config <> '' then
  begin
    mContext.Configuration := ALevel.Config;
  end;
  mKey := mContext.Platform + '|' + mContext.Configuration;
  if not GVariables.TryGetValue(mKey, Result) then
  begin
    Result := TAtlasIdeProjectContext.Macros(mContext).Variable();
    GVariables.Add(mKey, Result);
  end;
end;

function ExpandFor(const ALevel: TAtlasPathLevel; const AText: string; out AResolved: string): Boolean;
var
  mUnknown: string;
begin
  AResolved := TAtlasPathCheck.ExpandPath(AText, GFolder, VariableFor(ALevel), mUnknown);
  Result := mUnknown = '';
end;

procedure CountFile(const AFile: string; var AFacts: TAtlasPathFolderFacts);
var
  mExtension: string;
begin
  mExtension := ExtractFileExt(AFile);
  if SameText(mExtension, cSourceExtension) then
  begin
    Inc(AFacts.Sources);
  end
  else if SameText(mExtension, cUnitExtension) or SameText(mExtension, cPackageExtension) then
  begin
    Inc(AFacts.Binaries);
  end;
end;

/// <summary>Zählt .pas und .dcu/.dcp unmittelbar im Ordner (über die Endung, denn die Suchmaske "*.pas" träfe unter
/// Windows auch längere Endungen).</summary>
function ProbeFolder(const AFolder: string): TAtlasPathFolderFacts;
var
  mFile: string;
begin
  Result := Default(TAtlasPathFolderFacts);
  Result.Exists := TDirectory.Exists(AFolder);
  if not Result.Exists then
  begin
    Exit;
  end;
  try
    for mFile in TDirectory.GetFiles(AFolder) do
    begin
      CountFile(mFile, Result);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      // Ordner nicht lesbar (Rechte, Netzlaufwerk fort): gezählt wird, was bis dahin gefunden war.
    end;
  end;
end;

function PickFolder(const AStart: string; out AFolder: string): Boolean;
var
  mDialog: TFileOpenDialog;
begin
  AFolder := '';
  mDialog := TFileOpenDialog.Create(nil);
  try
    mDialog.Options := mDialog.Options + [fdoPickFolders, fdoPathMustExist];
    mDialog.Title := TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.PickFolder);
    if (AStart <> '') and TDirectory.Exists(AStart) then
    begin
      mDialog.DefaultFolder := AStart;
    end;
    Result := mDialog.Execute;
    if Result then
    begin
      AFolder := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

function ReadClipboard: string;
begin
  Result := '';
  if Clipboard.HasFormat(CF_UNICODETEXT) then
  begin
    Result := Clipboard.AsText;
  end;
end;

procedure WriteClipboard(AText: string);
begin
  Clipboard.AsText := AText;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Schreibt die Ebene: den eigenen Wert der Option im Projekt bzw. den Bibliothekspfad der Plattform.
/// </summary>
function WriteLevel(const ASource: TAtlasPathSource; const ALevel: TAtlasPathLevel): Boolean;
var
  mLevel: TAtlasIdePathLevel;
begin
  if ASource.Kind = TAtlasPathKind.Libraries then
  begin
    Result := TAtlasIdeLibraryPaths.Write(ALevel.Platform, TAtlasPathList.Join(ALevel.Entries));
    Exit;
  end;
  mLevel := Default(TAtlasIdePathLevel);
  mLevel.IsBase := ALevel.IsBase;
  mLevel.Config := ALevel.Config;
  mLevel.Platform := ALevel.Platform;
  mLevel.Value := TAtlasPathList.Join(ALevel.Entries);
  Result := TAtlasIdeProjectPaths.Write(ASource.Project, ASource.Option, mLevel);
end;

/// <summary>Schreibt alle geänderten Ebenen; schlägt eine fehl, bleibt der Rest geschrieben und das Ergebnis ist
/// False (die Meldung nennt es).</summary>
function WriteLevels(const ASource: TAtlasPathSource; const AChanged: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex in AChanged do
  begin
    if not WriteLevel(ASource, ASource.Levels[mIndex]) then
    begin
      Result := False;
    end;
  end;
end;

{ TAtlasBuildShellPathEditor }

class procedure TAtlasBuildShellPathEditor.Start;
var
  mServices: TAtlasPathEditorServices;
begin
  GVariables := TDictionary<string, TAtlasPathVariable>.Create;
  mServices := Default(TAtlasPathEditorServices);
  mServices.Load := LoadPaths;
  mServices.Store := WriteLevels;
  mServices.Expand := ExpandFor;
  mServices.Probe := ProbeFolder;
  mServices.Pick := PickFolder;
  mServices.ClipboardText := ReadClipboard;
  mServices.Copy := WriteClipboard;
  mServices.Message := HostMessage;
  TAtlasIdePathEditor.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellPathEditor.Stop;
begin
  TAtlasIdePathEditor.Uninstall;
  FreeAndNil(GVariables);
  GContext := Default(TAtlasProjectContext);
  GStarted := False;
end;

class function TAtlasBuildShellPathEditor.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellPathEditor.ShowSearch;
begin
  TAtlasIdePathEditor.Execute(TAtlasPathKind.Search);
end;

class procedure TAtlasBuildShellPathEditor.ShowLibrary;
begin
  TAtlasIdePathEditor.Execute(TAtlasPathKind.Libraries);
end;

end.
