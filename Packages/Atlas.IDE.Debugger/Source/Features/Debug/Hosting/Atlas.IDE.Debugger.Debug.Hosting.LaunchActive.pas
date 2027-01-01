/// <summary>Aktiver Startverbund je Projektgruppe, persönlich gespeichert.</summary>
/// <remarks>
/// Aktiver Startverbund (#867) je Projektgruppe, persönlich gespeichert in
/// %LOCALAPPDATA%\Atlas\debug-launchgroups.json. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LaunchActive;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Aktiver Verbund je Projektgruppe, persönlich gespeichert.</summary>
  TAtlasIdeLaunchActive = class
  private
    FDebug: TAtlasDebugContext;
  public const
    cFileName = 'debug-launchgroups.json';
  private
    FStore: IAtlasExpressionHistory;
    FKept: Boolean;
    /// <summary>Ablage der aktiven Verbünde; beim ersten Zugriff geladen.</summary>
    function Store: IAtlasExpressionHistory;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Name des aktiven Verbunds der Projektgruppe ('' = keiner).</summary>
    function Name: string;
    /// <summary>Setzt AName als aktiven Verbund der Projektgruppe; leer entfernt ihn. Speichert bei Änderung.</summary>
    procedure SetName(const AName: string);
    /// <summary>Vergisst die Ablage.</summary>
    procedure Release;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.Text.AppData;

const
  cActiveWhat = 'debug launch groups';

function ActiveFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeLaunchActive.cFileName);
end;

{ TAtlasIdeLaunchActive }

constructor TAtlasIdeLaunchActive.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeLaunchActive.Store: IAtlasExpressionHistory;
begin
  if FStore = nil then
  begin
    FStore := FDebug.ValueLogic.Dialogs.NewHistory(1);
    FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(ActiveFile, cActiveWhat,
      function(const AText: string): Boolean
      begin
        Result := FStore.LoadFromText(AText);
      end));
  end;
  Result := FStore;
end;

function TAtlasIdeLaunchActive.Name: string;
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

procedure TAtlasIdeLaunchActive.SetName(const AName: string);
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

procedure TAtlasIdeLaunchActive.Release;
begin
  FStore := nil;
  FKept := False;
end;

end.
