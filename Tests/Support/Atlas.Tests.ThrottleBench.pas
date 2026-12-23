/// <summary>Prüfbank für die Bremsen eines Moduls (#4009): Registry, angemeldetes Modul und echte Hänger-Sicherung.
/// </summary>
/// <remarks>
/// Prüfbank für die Bremsen eines Moduls (#4009): Ein Modul ohne eigene Arbeit meldet sich bei einer eigenen Registry
/// an; der Test stellt darüber seine Bremsen bereit. Hang lässt die echte Hänger-Sicherung einen Hänger der Funktion
/// zählen, TickMs nennt den Takt, den die Funktion danach nimmt. Das Protokoll geht in einen eigenen Ordner.
/// </remarks>
unit Atlas.Tests.ThrottleBench;

interface

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Diagnostics.HangGuard;

type
  /// <summary>Registry mit einem angemeldeten Modul und der Hänger-Sicherung darüber.</summary>
  TThrottleBench = class
  private
    FRegistry: IAtlasModuleRegistry;
    FScope: IAtlasModuleScope;
    FGuard: TAtlasHangGuard;
    FFolder: string;
    FOldFolder: string;
    FHangs: Integer;
    /// <summary>Einstellungen an, Schwelle 1 s, Bremsen aus der Registry.</summary>
    function Host: TAtlasHangGuardHost;
  public
    /// <summary>Meldet das Modul an und legt die Sicherung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ein Hänger von 1,4 s in AFeature, jeder eine Sekunde nach dem vorigen.</summary>
    procedure Hang(AFeature: TAtlasFeature);
    /// <summary>Geltender Takt der Bremse von AFeature in ms; 0, wenn keine angemeldet ist.</summary>
    function TickMs(AFeature: TAtlasFeature): Integer;
    /// <summary>Meldet das Modul ab; seine Bremsen gehen mit.</summary>
    procedure UnregisterModule;
    /// <summary>Scope des angemeldeten Moduls.</summary>
    property Scope: IAtlasModuleScope read FScope;
    /// <summary>Die Sicherung.</summary>
    property Guard: TAtlasHangGuard read FGuard;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Base.Core.Diagnostics.Throttle,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Tests.TempFolder;

const
  cModuleId = 'Atlas.Tests.Throttles';
  cThresholdMs = 1000;
  cHangMs = 1400;

type
  /// <summary>Modul ohne eigene Arbeit.</summary>
  TBenchModule = class(TInterfacedObject, IAtlasModule)
  public
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
  end;

{ TBenchModule }

function TBenchModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := cModuleId;
end;

procedure TBenchModule.Start;
begin
  // Nichts zu starten.
end;

procedure TBenchModule.Stop;
begin
  // Nichts zu stoppen.
end;

function TBenchModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TThrottleBench }

constructor TThrottleBench.Create;
var
  mModule: IAtlasModule;
begin
  inherited Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasThrottle' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FOldFolder := TAtlasGuard.RotatingLog.Folder;
  TAtlasGuard.RotatingLog.Folder := FFolder;
  TAtlasGuard.EnableAll;
  FRegistry := TAtlasModuleRegistry.Create;
  mModule := TBenchModule.Create;
  FScope := FRegistry.RegisterModule(mModule);
  FGuard := TAtlasHangGuard.Create(Host);
end;

destructor TThrottleBench.Destroy;
begin
  FGuard.Free;
  UnregisterModule;
  FRegistry := nil;
  TAtlasGuard.EnableAll;
  TAtlasGuard.RotatingLog.Folder := FOldFolder;
  TTestTempFolder.Remove(FFolder);
  inherited Destroy;
end;

function TThrottleBench.Host: TAtlasHangGuardHost;
begin
  Result := Default(TAtlasHangGuardHost);
  Result.Enabled :=
    function: Boolean
    begin
      Result := True;
    end;
  Result.ThresholdMs :=
    function: Integer
    begin
      Result := cThresholdMs;
    end;
  Result.Throttle :=
    function(AFeature: TAtlasFeature): IAtlasThrottle
    begin
      Result := TAtlasTickThrottle.Find(FRegistry, AFeature);
    end;
end;

procedure TThrottleBench.Hang(AFeature: TAtlasFeature);
var
  mHang: TAtlasHang;
begin
  mHang := Default(TAtlasHang);
  mHang.HasFeature := True;
  mHang.Feature := AFeature;
  mHang.DurationMs := cHangMs;
  mHang.FeatureMs := cHangMs;
  mHang.At := IncSecond(EncodeDate(2026, 12, 22), FHangs);
  Inc(FHangs);
  FGuard.Hang(mHang, '');
end;

function TThrottleBench.TickMs(AFeature: TAtlasFeature): Integer;
var
  mThrottle: IAtlasThrottle;
begin
  Result := 0;
  mThrottle := TAtlasTickThrottle.Find(FRegistry, AFeature);
  if mThrottle <> nil then
  begin
    Result := mThrottle.TickMs;
  end;
end;

procedure TThrottleBench.UnregisterModule;
begin
  if FScope <> nil then
  begin
    FScope := nil;
    FRegistry.UnregisterModule(cModuleId);
  end;
end;

end.
