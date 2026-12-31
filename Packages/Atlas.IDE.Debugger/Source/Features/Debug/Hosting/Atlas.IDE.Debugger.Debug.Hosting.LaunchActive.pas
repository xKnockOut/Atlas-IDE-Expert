/// <summary>Aktiver Startverbund je Projektgruppe, persönlich gespeichert.</summary>
/// <remarks>
/// Aktiver Startverbund (#867) je Projektgruppe, persönlich gespeichert in
/// %LOCALAPPDATA%\Atlas\debug-launchgroups.json. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LaunchActive;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Aktiver Verbund je Projektgruppe, persönlich gespeichert.</summary>
  TAtlasIdeLaunchActive = class
  public const
    cFileName = 'debug-launchgroups.json';
  private class var
    FStore: IAtlasExpressionHistory;
    FKept: Boolean;
    /// <summary>Ablage der aktiven Verbünde; beim ersten Zugriff geladen.</summary>
    class function Store: IAtlasExpressionHistory; static;
  public
    /// <summary>Name des aktiven Verbunds der Projektgruppe ('' = keiner).</summary>
    class function Name: string; static;
    /// <summary>Setzt AName als aktiven Verbund der Projektgruppe; leer entfernt ihn. Speichert bei Änderung.</summary>
    class procedure SetName(const AName: string); static;
    /// <summary>Vergisst die Ablage.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.Text.AppData;

const
  cActiveWhat = 'debug launch groups';

function ActiveFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeLaunchActive.cFileName);
end;

{ TAtlasIdeLaunchActive }

class function TAtlasIdeLaunchActive.Store: IAtlasExpressionHistory;
begin
  if FStore = nil then
  begin
    FStore := TAtlasDebugDialogsSlot.Get.NewHistory(1);
    FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(ActiveFile, cActiveWhat,
      function(const AText: string): Boolean
      begin
        Result := FStore.LoadFromText(AText);
      end));
  end;
  Result := FStore;
end;

class function TAtlasIdeLaunchActive.Name: string;
var
  mItems: TArray<string>;
begin
  Result := '';
  mItems := Store.Items(TAtlasIdeFiles.GroupFile);
  if mItems <> nil then
  begin
    Result := mItems[0];
  end;
end;

class procedure TAtlasIdeLaunchActive.SetName(const AName: string);
var
  mChanged: Boolean;
begin
  if AName = '' then
  begin
    mChanged := Store.Remove(TAtlasIdeFiles.GroupFile, Name);
  end
  else
  begin
    mChanged := Store.Add(TAtlasIdeFiles.GroupFile, AName);
  end;
  if not mChanged or FKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(ActiveFile, FStore.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cActiveWhat, E);
  end;
end;

class procedure TAtlasIdeLaunchActive.Release;
begin
  FStore := nil;
  FKept := False;
end;

end.
