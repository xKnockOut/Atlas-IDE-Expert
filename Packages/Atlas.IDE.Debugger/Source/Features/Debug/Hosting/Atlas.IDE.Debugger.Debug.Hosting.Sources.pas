/// <summary>Quelltexte der Rahmen eines Aufrufstapels (#517, #578): Pfade auflösen und eigenen Code erkennen.</summary>
/// <remarks>
/// Quelltexte der Rahmen eines Aufrufstapels (#517, #578):
///   - Resolve: Die IDE nennt im Stapel oft nur den Dateinamen. Atlas nimmt
///     einen vorhandenen absoluten Pfad, sonst die gleichnamige Datei aus den
///     Dateien der Projektgruppe; Ergebnisse, auch „nicht gefunden“, je Sitzung
///     zwischengespeichert.
///   - OwnCode: Ordner der Projekte der Gruppe und debug.ownCodeFolders.
///   - MarkFrames: Pfad auflösen und Own setzen.
/// Mit jeder neuen Debug-Sitzung (SessionNumber) beginnt beides von vorn, denn die
/// Projektgruppe kann gewechselt haben (#4573); Clear nach geänderten Einstellungen.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Sources;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  TAtlasIdeDebugSources = class
  private class var
    FCache: IAtlasDebugSourceCache;
    FOwnCode: TAtlasDebugOwnCode;
    FOwnCodeReady: Boolean;
    /// <summary>Speicher der laufenden Sitzung; gehört der Stand zu einer früheren, sind er und die Ordner des
    /// eigenen Codes vorher vergessen.</summary>
    class function Cache: IAtlasDebugSourceCache; static;
  public
    /// <summary>Vollständiger Pfad zu AFileName; '' wenn die Datei weder vorhanden noch in der Projektgruppe ist.
    /// </summary>
    class function Resolve(const AFileName: string): string; static;
    /// <summary>Ordner des eigenen Codes (#578).</summary>
    class function OwnCode: TAtlasDebugOwnCode; static;
    /// <summary>Dateien der Rahmen auflösen (sofern gefunden) und eigenen Code markieren.</summary>
    class procedure MarkFrames(var AFrames: TAtlasDebugFrames); static;
    /// <summary>Leert den Zwischenspeicher und vergisst die Ordner des eigenen Codes.</summary>
    class procedure Clear; static;
    /// <summary>Gibt den Zwischenspeicher frei und vergisst die Ordner des eigenen Codes.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  ToolsAPI;

{ TAtlasIdeDebugSources }

class function TAtlasIdeDebugSources.Cache: IAtlasDebugSourceCache;
begin
  if FCache = nil then
  begin
    FCache := TAtlasDebugCallStackSlot.Get.NewSourceCache;
  end;
  if FCache.EnterSession(TAtlasIdeDebugSession.SessionNumber) then
  begin
    FOwnCodeReady := False;
    FOwnCode.Folders := nil;
  end;
  Result := FCache;
end;

class function TAtlasIdeDebugSources.OwnCode: TAtlasDebugOwnCode;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  // Neue Sitzung: Die Ordner können zu einer anderen Projektgruppe gehören.
  Cache;
  if not FOwnCodeReady then
  begin
    FOwnCode := TAtlasDebugCallStackSlot.Get.NewOwnCode(
      TAtlasDebugCallStackSlot.Get.ParseOwnFolders(TAtlasDebuggerSettings.Current.DebugOwnCodeFolders));
    if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
    begin
      mGroup := mModules.MainProjectGroup;
      if mGroup <> nil then
      begin
        for mIndex := 0 to mGroup.ProjectCount - 1 do
        begin
          TAtlasDebugCallStackSlot.Get.AddOwnFolder(FOwnCode, ExtractFileDir(mGroup.Projects[mIndex].FileName));
        end;
      end;
    end;
    FOwnCodeReady := True;
  end;
  Result := FOwnCode;
end;

class procedure TAtlasIdeDebugSources.MarkFrames(var AFrames: TAtlasDebugFrames);
var
  mIndex: Integer;
  mPath: string;
  mOwn: TAtlasDebugOwnCode;
begin
  mOwn := OwnCode;
  for mIndex := 0 to High(AFrames) do
  begin
    mPath := Resolve(AFrames[mIndex].FileName);
    if mPath <> '' then
    begin
      AFrames[mIndex].FileName := mPath;
    end;
    AFrames[mIndex].Own := TAtlasDebugCallStackSlot.Get.IsOwnFile(mOwn, mPath);
  end;
end;

/// <summary>Vorhandene Datei namens AName unter den Dateien von AProject; '' ohne.</summary>
function FindInProject(const AProject: IOTAProject; const AName: string): string;
var
  mFiles: TStringList;
  mIndex: Integer;
begin
  Result := '';
  mFiles := TStringList.Create;
  try
    AProject.GetCompleteFileList(mFiles);
    for mIndex := 0 to mFiles.Count - 1 do
    begin
      if SameText(ExtractFileName(mFiles[mIndex]), AName) and FileExists(mFiles[mIndex]) then
      begin
        Exit(mFiles[mIndex]);
      end;
    end;
  finally
    mFiles.Free;
  end;
end;

/// <summary>Vorhandene Datei namens AName in einem Projekt der Projektgruppe; '' ohne.</summary>
function FindInGroup(const AName: string): string;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mGroup := mModules.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  mIndex := 0;
  while (Result = '') and (mIndex < mGroup.ProjectCount) do
  begin
    Result := FindInProject(mGroup.Projects[mIndex], AName);
    Inc(mIndex);
  end;
end;

class function TAtlasIdeDebugSources.Resolve(const AFileName: string): string;
var
  mCache: IAtlasDebugSourceCache;
begin
  Result := '';
  if AFileName = '' then
  begin
    Exit;
  end;
  if TPath.IsPathRooted(AFileName) and FileExists(AFileName) then
  begin
    Exit(AFileName);
  end;
  mCache := Cache;
  if not mCache.TryGet(AFileName, Result) then
  begin
    Result := FindInGroup(ExtractFileName(AFileName));
    mCache.Put(AFileName, Result);
  end;
end;

class procedure TAtlasIdeDebugSources.Clear;
begin
  if FCache <> nil then
  begin
    FCache.Clear;
  end;
  FOwnCodeReady := False;
  FOwnCode.Folders := nil;
end;

class procedure TAtlasIdeDebugSources.Release;
begin
  FCache := nil;
  FOwnCodeReady := False;
  FOwnCode.Folders := nil;
end;

end.
