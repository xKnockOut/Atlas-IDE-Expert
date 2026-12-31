/// <summary>Messpunkte der Hauptthread-Zeit je Modul: Beginn und Ende jedes Eintrags in den Hauptthread.</summary>
/// <remarks>
/// Hauptthread-Zeit je Modul (#3925), Messpunkte ohne VCL und Open Tools API:
/// - Ein Eintrag ist ein Aufruf über TAtlasGuard.Run (Notifier, Befehle und die
///   meisten Timer und Ereignisse laufen darüber), ein eingereihter Aufruf von
///   TAtlasMainThread oder eine Serverantwort an ein Modul (TAtlasModuleAnswer
///   in Base). Start und Stop klammern ihn; das Modul ist das Package, in dem
///   der Code der anonymen Methode liegt, der Name die Methode, die sie anlegte
///   (TAtlasCodeOwner). Beides merkt sich die Uhr je Codeadresse. Timer und
///   Ereignisse, die ohne TAtlasGuard laufen, fehlen in den Zeiten.
/// - Gezählt wird die eigene Zeit: Ein Eintrag eines anderen Moduls im laufenden
///   zählt nur für das andere. Ein Aufruf desselben Moduls im laufenden Eintrag
///   ist kein neuer Eintrag und zählt zum äußeren.
/// - Arbeit der IDE (TAtlasGuard.RunIde) und modale Dialoge zählen für niemanden.
///   Offene Kontextmenüs sind nur ausgenommen, solange der Diagnosemodus die
///   Plugin-Zeiten misst (diagnosticMode.pluginTimings; was vorher war, bleibt
///   drin):
///   Den Hook dafür setzt nur er (MenusExcluded); sonst sagt der Stand, dass sie
///   mitzählen. Einen zweiten modalen Dialog im ersten meldet die VCL nicht:
///   Seine Zeit zählt zum Eintrag, der ihn öffnete.
/// - Modulregel 3: CloseModule verwirft das Modul, auch wenn gerade einer seiner
///   Einträge läuft; OpenModule nimmt es wieder auf.
/// Nur aus dem Hauptthread; aus anderen Threads und ausgeschaltet
/// (diagnostics.mainThreadByModule) tun die Messpunkte nichts.
/// </remarks>
unit Atlas.Plugin.Diagnostics.ModuleTime;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.ModuleLoad;

type
  /// <summary>Wem ein Eintrag gehört: Package (HInstance und Name) und Methode.</summary>
  TAtlasModuleSpot = class
  private
    FHandle: NativeUInt;
    FModule: string;
    FEntry: string;
  public
    /// <summary>Methode AEntry des Packages AModule mit dem HInstance AHandle.</summary>
    constructor Create(AHandle: NativeUInt; const AModule, AEntry: string);
    /// <summary>HInstance des Packages.</summary>
    property Handle: NativeUInt read FHandle;
    /// <summary>Name des Packages; '' = zählt für niemanden.</summary>
    property Module: string read FModule;
    /// <summary>Methode, die den Eintrag anlegte.</summary>
    property Entry: string read FEntry;
  end;

  /// <summary>Ein laufender Eintrag, von Start bis Stop beim Aufrufer.</summary>
  /// <remarks>Ohne Strings und Interfaces: Sie bei jedem Eintrag anzulegen, zu kopieren und freizugeben kostete mehr
  /// als die übrige Buchführung. Die Besitzer gehören der Uhr und leben bis zum Neubeginn der Messung.</remarks>
  TAtlasModuleTick = record
    /// <summary>Zählt Stop ihn? False bei ausgeschalteter Messung und im laufenden Eintrag desselben Moduls.
    /// </summary>
    Measured: Boolean;
    /// <summary>Messung, in der er begann; nach einem Neubeginn zählt Stop ihn nicht mehr.</summary>
    Generation: Integer;
    /// <summary>Wem der Eintrag gehört; nil für niemanden. Nach einem Neubeginn nicht mehr gültig.</summary>
    Spot: TAtlasModuleSpot;
    /// <summary>Beginn in Mikrosekunden der Uhr.</summary>
    StartUs: Int64;
    /// <summary>Besitzer und verschachtelte Zeit des umgebenden Eintrags.</summary>
    OuterSpot: TAtlasModuleSpot;
    OuterNestedUs: Int64;
  end;

  /// <summary>Uhr der Einträge: verschachtelt gemessen, je Modul gesammelt.</summary>
  TAtlasModuleClock = class
  private
    FClock: TFunc<Int64>;
    FNameOf: TFunc<NativeUInt, string>;
    FLoad: TAtlasModuleLoad;
    /// <summary>Alle ermittelten Besitzer, auch vergessene: Ein laufender Eintrag kann noch auf sie zeigen.</summary>
    FOwned: TObjectList<TAtlasModuleSpot>;
    /// <summary>Besitzer je Codeadresse.</summary>
    FSpots: TDictionary<NativeUInt, TAtlasModuleSpot>;
    /// <summary>Offene modale Dialoge.</summary>
    FModals: TList<TAtlasModuleTick>;
    /// <summary>Besitzer des innersten Eintrags; nil ohne, bei Arbeit der IDE und im modalen Dialog.</summary>
    FRunning: TAtlasModuleSpot;
    /// <summary>Zeit, die im innersten Eintrag schon für andere zählte.</summary>
    FNestedUs: Int64;
    /// <summary>Zählt jeden Neubeginn der Messung.</summary>
    FGeneration: Integer;
    FVersion: Integer;
    /// <summary>Besitzer von AReference mit dem Code an AAddress; beim ersten Mal ermittelt.</summary>
    function SpotOf(AAddress: NativeUInt; const AReference): TAtlasModuleSpot;
    /// <summary>Läuft gerade ein Eintrag des Moduls von ASpot?</summary>
    function IsRunning(ASpot: TAtlasModuleSpot): Boolean;
    /// <summary>Codeadressen von AHandle vergessen.</summary>
    procedure DropSpots(AHandle: NativeUInt);
    /// <summary>Läuft die Messung?</summary>
    function GetEnabled: Boolean;
    /// <summary>Bei einem Wechsel verwirft er alle Werte und offenen Klammern.</summary>
    procedure SetEnabled(AValue: Boolean);
  public
    /// <summary>AClock: Mikrosekunden einer stetigen Uhr; ANameOf: Name des Packages zum HInstance.</summary>
    constructor Create(const AClock: TFunc<Int64>; const ANameOf: TFunc<NativeUInt, string>); overload;
    /// <summary>Stoppuhr und Dateiname des Packages.</summary>
    constructor Create; overload;
    /// <summary>Gibt Werte und Besitzer frei.</summary>
    destructor Destroy; override;
    /// <summary>Der Aufruf der Methodenreferenz AReference beginnt.</summary>
    procedure Start(const AReference; out ATick: TAtlasModuleTick);
    /// <summary>Wie Start mit bekanntem Besitzer; nil ist Zeit, die für niemanden zählt. ASpot bleibt beim Aufrufer
    /// und muss bis zum Stop leben.</summary>
    procedure StartSpot(ASpot: TAtlasModuleSpot; out ATick: TAtlasModuleTick);
    /// <summary>Der Eintrag, der mit ATick begann, ist zu Ende (auch nach einem Fehler).</summary>
    procedure Stop(const ATick: TAtlasModuleTick);
    /// <summary>Ein modaler Dialog oder eine eigene Nachrichtenschleife beginnt.</summary>
    procedure ModalBegin;
    /// <summary>Der zuletzt begonnene Dialog ist zu Ende; ohne Beginn ohne Wirkung.</summary>
    procedure ModalEnd;
    /// <summary>Modul AHandle meldet sich ab: alles dazu verwerfen, nichts mehr annehmen. 0 wird übergangen.
    /// </summary>
    procedure CloseModule(AHandle: NativeUInt);
    /// <summary>Modul AHandle meldet sich (wieder) an.</summary>
    procedure OpenModule(AHandle: NativeUInt);
    /// <summary>Package AHandle wird entladen, sein Name steht noch fest: alles dazu verwerfen (seine Codeadressen
    /// kann danach ein anderes bekommen); neu geladen beginnt es offen.</summary>
    procedure ModuleUnloaded(AHandle: NativeUInt);
    /// <summary>Die Messung beginnt neu: alle Werte, Besitzer und offenen Klammern verwerfen.</summary>
    procedure Reset;
    /// <summary>Stand je Modul zur Zeit der Uhr.</summary>
    function Snapshot: TAtlasModuleLoadSnapshot;
    /// <summary>Steigt mit jeder Änderung des Stands (Eintrag, Neubeginn, abgemeldetes Modul).</summary>
    property Version: Integer read FVersion;
    /// <summary>Messung an; nach dem Anlegen an.</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
  end;

  /// <summary>Schalter und Messpunkte für den übrigen Code.</summary>
  TAtlasModuleTime = class
  private class var
    FShared: TAtlasModuleClock;
    FMenusExcluded: Boolean;
    /// <summary>Läuft die gemeinsame Messung?</summary>
    class function GetEnabled: Boolean; static;
    /// <summary>Messung an- bzw. ausschalten; beim Einschalten beginnt sie neu.</summary>
    class procedure SetEnabled(AValue: Boolean); static;
    /// <summary>Wird gemessen und läuft der Aufrufer im Hauptthread?</summary>
    class function Active: Boolean; static;
  public
    /// <summary>Gemeinsame Uhr mit dem Laden des Packages anlegen, ausgeschaltet.</summary>
    class constructor Create;
    /// <summary>Uhr freigeben; danach tun die Messpunkte nichts.</summary>
    class destructor Destroy;
    /// <summary>Messpunkt vor dem Aufruf der Methodenreferenz AReference.</summary>
    class procedure Start(const AReference; out ATick: TAtlasModuleTick); static;
    /// <summary>Messpunkt vor Arbeit der IDE in einem Eintrag (TAtlasGuard.RunIde).</summary>
    class procedure StartIde(out ATick: TAtlasModuleTick); static;
    /// <summary>Gegenstück zu Start und StartIde, im finally.</summary>
    class procedure Stop(const ATick: TAtlasModuleTick); static;
    /// <summary>Ein modaler Dialog oder eine eigene Nachrichtenschleife beginnt.</summary>
    class procedure ModalBegin; static;
    /// <summary>Gegenstück zu ModalBegin.</summary>
    class procedure ModalEnd; static;
    /// <summary>Modul AHandle meldet sich ab (Modulregel 3), auch bei ausgeschalteter Messung.</summary>
    class procedure CloseModule(AHandle: NativeUInt); static;
    /// <summary>Modul AHandle meldet sich (wieder) an.</summary>
    class procedure OpenModule(AHandle: NativeUInt); static;
    /// <summary>Package AHandle wird entladen.</summary>
    class procedure ModuleUnloaded(AHandle: NativeUInt); static;
    /// <summary>Die laufende Messung beginnt neu („Zurücksetzen“ im Diagnose-Fenster).</summary>
    class procedure Reset; static;
    /// <summary>Stand je Modul; leer bei ausgeschalteter Messung.</summary>
    class function Snapshot: TAtlasModuleLoadSnapshot; static;
    /// <summary>Steigt mit jeder Änderung des Stands; 0 bei ausgeschalteter Messung.</summary>
    class function Version: Integer; static;
    /// <summary>Messung an (diagnostics.mainThreadByModule); vor den Einstellungen aus.</summary>
    class property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>Meldet jemand auch Kontextmenüs und Verschieben über ModalBegin (der Hook des Diagnosemodus)?</summary>
    class property MenusExcluded: Boolean read FMenusExcluded write FMenusExcluded;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  Atlas.Plugin.Diagnostics.Internals.CodeOwner;

const
  cUsPerSecond = 1000000;
  /// <summary>Anfangsgrößen: So wachsen die Tabellen im üblichen Betrieb nicht.</summary>
  cSpotCapacity = 512;
  cModalCapacity = 8;

/// <summary>Mikrosekunden der Stoppuhr.</summary>
function StopwatchUs: Int64;
begin
  Result := Round(TStopwatch.GetTimeStamp * (cUsPerSecond / TStopwatch.Frequency));
end;

/// <summary>Beim Entladen jedes Packages (AddModuleUnloadProc), solange sein Name noch feststeht.</summary>
procedure AtlasModuleTimeUnload(AInstance: NativeInt);
begin
  TAtlasModuleTime.ModuleUnloaded(NativeUInt(AInstance));
end;

/// <summary>Name des geladenen Packages mit dem HInstance AHandle; ohne Dateinamen der Handle, damit seine Zeit
/// nicht als Arbeit der IDE verschwindet.</summary>
function LoadedName(AHandle: NativeUInt): string;
const
  cUnknown = '$%x';
begin
  Result := TAtlasCodeOwner.PackageName(GetModuleName(HMODULE(AHandle)));
  if Result = '' then
  begin
    Result := Format(cUnknown, [AHandle]);
  end;
end;

{ TAtlasModuleSpot }

constructor TAtlasModuleSpot.Create(AHandle: NativeUInt; const AModule, AEntry: string);
begin
  inherited Create;
  FHandle := AHandle;
  FModule := AModule;
  FEntry := AEntry;
end;

{ TAtlasModuleClock }

constructor TAtlasModuleClock.Create(const AClock: TFunc<Int64>; const ANameOf: TFunc<NativeUInt, string>);
begin
  inherited Create;
  FClock := AClock;
  FNameOf := ANameOf;
  FLoad := TAtlasModuleLoad.Create(TAtlasModuleLoad.cDefaultSlowUs);
  FOwned := TObjectList<TAtlasModuleSpot>.Create;
  FOwned.Capacity := cSpotCapacity;
  FSpots := TDictionary<NativeUInt, TAtlasModuleSpot>.Create(cSpotCapacity);
  FModals := TList<TAtlasModuleTick>.Create;
  FModals.Capacity := cModalCapacity;
end;

constructor TAtlasModuleClock.Create;
begin
  Create(
    function: Int64
    begin
      Result := StopwatchUs;
    end,
    function(AHandle: NativeUInt): string
    begin
      Result := LoadedName(AHandle);
    end);
end;

destructor TAtlasModuleClock.Destroy;
begin
  FModals.Free;
  FSpots.Free;
  FOwned.Free;
  FLoad.Free;
  inherited Destroy;
end;

function TAtlasModuleClock.SpotOf(AAddress: NativeUInt; const AReference): TAtlasModuleSpot;
var
  mHandle: NativeUInt;
begin
  if FSpots.TryGetValue(AAddress, Result) then
  begin
    Exit;
  end;
  mHandle := TAtlasCodeOwner.ModuleOf(AReference);
  Result := TAtlasModuleSpot.Create(mHandle, FNameOf(mHandle), TAtlasCodeOwner.EntryName(AReference));
  FOwned.Add(Result);
  FSpots.Add(AAddress, Result);
end;

function TAtlasModuleClock.IsRunning(ASpot: TAtlasModuleSpot): Boolean;
begin
  Result := (ASpot <> nil) and (FRunning <> nil) and (ASpot.Module <> '') and (ASpot.Module = FRunning.Module);
end;

procedure TAtlasModuleClock.DropSpots(AHandle: NativeUInt);
var
  mPair: TPair<NativeUInt, TAtlasModuleSpot>;
begin
  for mPair in FSpots.ToArray do
  begin
    if mPair.Value.Handle = AHandle then
    begin
      FSpots.Remove(mPair.Key);
    end;
  end;
end;

procedure TAtlasModuleClock.Start(const AReference; out ATick: TAtlasModuleTick);
var
  mAddress: NativeUInt;
begin
  ATick.Measured := False;
  mAddress := TAtlasCodeOwner.CodeOf(AReference);
  if mAddress <> 0 then
  begin
    StartSpot(SpotOf(mAddress, AReference), ATick);
  end;
end;

procedure TAtlasModuleClock.StartSpot(ASpot: TAtlasModuleSpot; out ATick: TAtlasModuleTick);
begin
  // Im Eintrag desselben Moduls beginnt kein neuer; seine Zeit gehört schon dazu.
  ATick.Measured := not IsRunning(ASpot);
  if not ATick.Measured then
  begin
    Exit;
  end;
  ATick.Generation := FGeneration;
  ATick.Spot := ASpot;
  ATick.OuterSpot := FRunning;
  ATick.OuterNestedUs := FNestedUs;
  FRunning := ASpot;
  FNestedUs := 0;
  ATick.StartUs := FClock();
end;

procedure TAtlasModuleClock.Stop(const ATick: TAtlasModuleTick);
var
  mStop, mSpent: Int64;
begin
  // Begann die Messung im Eintrag neu, sind seine Zeiten und sein Umfeld schon verworfen.
  if not ATick.Measured or (ATick.Generation <> FGeneration) then
  begin
    Exit;
  end;
  mStop := FClock();
  mSpent := mStop - ATick.StartUs;
  // Arbeit der IDE zählt für niemanden; für ein Modul, das sich in seinem Eintrag abgemeldet hat, zählt FLoad nichts.
  if ATick.Spot <> nil then
  begin
    FLoad.Add(ATick.Spot.Module, ATick.Spot.Entry, mStop, mSpent - FNestedUs);
    Inc(FVersion);
  end;
  FRunning := ATick.OuterSpot;
  FNestedUs := ATick.OuterNestedUs + mSpent;
end;

procedure TAtlasModuleClock.ModalBegin;
var
  mTick: TAtlasModuleTick;
begin
  StartSpot(nil, mTick);
  FModals.Add(mTick);
end;

procedure TAtlasModuleClock.ModalEnd;
var
  mTick: TAtlasModuleTick;
begin
  if FModals.Count = 0 then
  begin
    Exit;
  end;
  mTick := FModals.Last;
  FModals.Delete(FModals.Count - 1);
  Stop(mTick);
end;

procedure TAtlasModuleClock.CloseModule(AHandle: NativeUInt);
begin
  if AHandle <> 0 then
  begin
    FLoad.CloseModule(FNameOf(AHandle));
    DropSpots(AHandle);
    Inc(FVersion);
  end;
end;

procedure TAtlasModuleClock.OpenModule(AHandle: NativeUInt);
begin
  if AHandle <> 0 then
  begin
    FLoad.OpenModule(FNameOf(AHandle));
  end;
end;

procedure TAtlasModuleClock.ModuleUnloaded(AHandle: NativeUInt);
begin
  CloseModule(AHandle);
  OpenModule(AHandle);
end;

function TAtlasModuleClock.GetEnabled: Boolean;
begin
  Result := FLoad.Enabled;
end;

procedure TAtlasModuleClock.SetEnabled(AValue: Boolean);
begin
  if AValue = FLoad.Enabled then
  begin
    Exit;
  end;
  FLoad.Enabled := AValue;
  Reset;
end;

procedure TAtlasModuleClock.Reset;
begin
  FLoad.Clear;
  FModals.Clear;
  // Laufende Einträge zeigen noch auf ihre Besitzer; Stop erkennt sie an der Messung und liest sie nicht mehr.
  FRunning := nil;
  if FOwned.Count > 0 then
  begin
    FSpots.Clear;
    FOwned.Clear;
  end;
  FNestedUs := 0;
  Inc(FGeneration);
  Inc(FVersion);
end;

function TAtlasModuleClock.Snapshot: TAtlasModuleLoadSnapshot;
begin
  Result := FLoad.Snapshot(FClock());
end;

{ TAtlasModuleTime }

class constructor TAtlasModuleTime.Create;
begin
  FShared := TAtlasModuleClock.Create;
  FShared.Enabled := False;
  AddModuleUnloadProc(AtlasModuleTimeUnload);
end;

class destructor TAtlasModuleTime.Destroy;
begin
  RemoveModuleUnloadProc(AtlasModuleTimeUnload);
  FreeAndNil(FShared);
end;

class function TAtlasModuleTime.GetEnabled: Boolean;
begin
  Result := (FShared <> nil) and FShared.Enabled;
end;

class function TAtlasModuleTime.Active: Boolean;
begin
  // Zuerst der Thread: Die gemeinsame Uhr gehört dem Hauptthread, andere lesen sie nicht.
  Result := (TThread.CurrentThread.ThreadID = MainThreadID) and Enabled;
end;

class procedure TAtlasModuleTime.SetEnabled(AValue: Boolean);
begin
  if FShared <> nil then
  begin
    FShared.Enabled := AValue;
  end;
end;

class procedure TAtlasModuleTime.Start(const AReference; out ATick: TAtlasModuleTick);
begin
  ATick.Measured := False;
  if Active then
  begin
    FShared.Start(AReference, ATick);
  end;
end;

class procedure TAtlasModuleTime.StartIde(out ATick: TAtlasModuleTick);
begin
  ATick.Measured := False;
  if Active then
  begin
    FShared.StartSpot(nil, ATick);
  end;
end;

class procedure TAtlasModuleTime.Stop(const ATick: TAtlasModuleTick);
begin
  // Mitten im Eintrag ausgeschaltet: Der Stand ist schon verworfen.
  // Measured setzt nur Start im Hauptthread.
  if ATick.Measured and Enabled then
  begin
    FShared.Stop(ATick);
  end;
end;

class procedure TAtlasModuleTime.ModalBegin;
begin
  if Active then
  begin
    FShared.ModalBegin;
  end;
end;

class procedure TAtlasModuleTime.ModalEnd;
begin
  if Active then
  begin
    FShared.ModalEnd;
  end;
end;

class procedure TAtlasModuleTime.CloseModule(AHandle: NativeUInt);
begin
  if FShared <> nil then
  begin
    FShared.CloseModule(AHandle);
  end;
end;

class procedure TAtlasModuleTime.OpenModule(AHandle: NativeUInt);
begin
  if FShared <> nil then
  begin
    FShared.OpenModule(AHandle);
  end;
end;

class procedure TAtlasModuleTime.ModuleUnloaded(AHandle: NativeUInt);
begin
  if FShared <> nil then
  begin
    FShared.ModuleUnloaded(AHandle);
  end;
end;

class procedure TAtlasModuleTime.Reset;
begin
  if Enabled then
  begin
    FShared.Reset;
  end;
end;

class function TAtlasModuleTime.Snapshot: TAtlasModuleLoadSnapshot;
begin
  Result := Default(TAtlasModuleLoadSnapshot);
  if Enabled then
  begin
    Result := FShared.Snapshot;
    Result.MenusCounted := not FMenusExcluded;
  end;
end;

class function TAtlasModuleTime.Version: Integer;
begin
  Result := 0;
  if Enabled then
  begin
    Result := FShared.Version;
  end;
end;

end.
