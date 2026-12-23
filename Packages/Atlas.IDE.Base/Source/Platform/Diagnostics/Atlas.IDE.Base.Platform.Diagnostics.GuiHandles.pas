/// <summary>GDI- und USER-Objekte der IDE aus Windows lesen: Stand, Grenzen aus der Registry und der Takt der
/// Speicheranzeige.</summary>
/// <remarks>
/// Messung der Speicheranzeige (#4010):
/// - Measure liest mit GetGuiResources und GlobalMemoryStatusEx (Mikrosekunden); aus jedem Thread, auch während der
///   Hauptthread hängt.
/// - Die Grenzen stehen unter HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows. Windows liest dort für alle
///   Prozesse; die 32-Bit-IDE sähe ohne KEY_WOW64_64KEY nur die Kopie unter WOW6432Node, die nichts bewirkt. Eine
///   Änderung gilt erst nach einem Neustart von Windows, deshalb liest Atlas sie einmal.
/// - TAtlasGuiHandleProbe misst für den Takt dazu den größten freien Block: Dafür geht VirtualQuery durch den ganzen
///   Adressraum (Millisekunden), also nur in der 32-Bit-IDE und nur einmal je Minute.
/// Die Bewertung steht in Atlas.IDE.Base.Core.Diagnostics.GuiHandles.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.GuiHandles;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Diagnostics.GuiHandles;

type
  /// <summary>Stand der eigenen IDE.</summary>
  TAtlasIdeGuiHandles = class
  private
    class var FLimits: TAtlasGuiHandles;
    /// <summary>Wert AName der Grenzen in der Registry; 0 ohne Eintrag oder ohne Zugriff.</summary>
    class function ReadQuota(AName: string): Integer; static;
  public
    /// <summary>GDI, USER, Grenzen und belegter Adressraum; ohne den größten freien Block. Aus jedem Thread.
    /// </summary>
    class function Measure: TAtlasGuiHandles; static;
  end;

  /// <summary>Messung für den Takt der Anzeige, mit dem größten freien Block. Nur im Hauptthread.</summary>
  TAtlasGuiHandleProbe = class
  public const
    /// <summary>Bei jedem sovielten Aufruf wird der größte freie Block neu gesucht (Takt 5 s: einmal je Minute).
    /// </summary>
    cBlockEvery = 12;
  private
    FCalls: Integer;
    FLargestFreeMb: Int64;
  public
    /// <summary>Stand jetzt; der freie Block ist höchstens cBlockEvery Aufrufe alt.</summary>
    function Read: TAtlasGuiHandles;
  end;

  /// <summary>Takt der Anzeige; Fehler darin fängt die Absturzsicherung.</summary>
  TAtlasGuiHandleTicker = class
  private
    FTimer: TTimer;
    FTick: TProc;
    /// <summary>Ereignis des Zeitgebers.</summary>
    procedure TimerTick(ASender: TObject);
  public
    /// <summary>Ruft ATick alle AIntervalMs im Hauptthread.</summary>
    constructor Create(AIntervalMs: Integer; const ATick: TProc);
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows,
  System.Win.Registry,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Platform.Diagnostics.AddressSpace;

const
  cQuotaKey = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows';
  // Fehlt in Delphis Winapi.Windows nicht überall; selbst deklariert.
  cGrGdiObjects = 0;
  cGrUserObjects = 1;

function AtlasGuiResources(AProcess: THandle; AFlags: DWORD): DWORD; stdcall;
  external user32 name 'GetGuiResources';

{ TAtlasIdeGuiHandles }

class function TAtlasIdeGuiHandles.ReadQuota(AName: string): Integer;
var
  mRegistry: TRegistry;
begin
  Result := 0;
  mRegistry := TRegistry.Create(KEY_READ or KEY_WOW64_64KEY);
  try
    mRegistry.RootKey := HKEY_LOCAL_MACHINE;
    try
      if mRegistry.OpenKeyReadOnly(cQuotaKey) and mRegistry.ValueExists(AName) then
      begin
        Result := mRegistry.ReadInteger(AName);
      end;
    except
      // Falscher Typ oder kein Zugriff: Vorgabe von Windows annehmen.
      on E: ERegistryException do
        TAtlasGuard.Log('Handle quota ' + AName + ': ' + TAtlasGuard.ErrorText(E));
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasIdeGuiHandles.Measure: TAtlasGuiHandles;
var
  mSpace: TAtlasAddressSpace;
begin
  if FLimits.GdiLimit = 0 then
  begin
    FLimits.ReadLimits(ReadQuota);
  end;
  Result := FLimits;
  Result.Gdi := Integer(AtlasGuiResources(GetCurrentProcess, cGrGdiObjects));
  Result.User := Integer(AtlasGuiResources(GetCurrentProcess, cGrUserObjects));
  mSpace := TAtlasAddressSpace.Usage;
  Result.UsedMb := mSpace.UsedMb;
  Result.TotalMb := mSpace.TotalMb;
end;

{ TAtlasGuiHandleProbe }

function TAtlasGuiHandleProbe.Read: TAtlasGuiHandles;
begin
  Result := TAtlasIdeGuiHandles.Measure;
  if not Result.Bounded then
  begin
    Exit;
  end;
  if FCalls mod cBlockEvery = 0 then
  begin
    FLargestFreeMb := TAtlasAddressSpace.LargestFree;
  end;
  FCalls := (FCalls + 1) mod cBlockEvery;
  Result.LargestFreeMb := FLargestFreeMb;
end;

{ TAtlasGuiHandleTicker }

constructor TAtlasGuiHandleTicker.Create(AIntervalMs: Integer; const ATick: TProc);
begin
  inherited Create;
  FTick := ATick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasGuiHandleTicker.Destroy;
begin
  FTimer.Free;
  inherited;
end;

procedure TAtlasGuiHandleTicker.TimerTick(ASender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Status, FTick);
end;

end.
