/// <summary>Handle-Lecks mit Namen finden: Unterschied der GDI- und USER-Objekte zwischen Öffnen und Schließen eines
/// Atlas-Fensters bzw. Laden und Entladen eines Moduls.</summary>
/// <remarks>
/// Lecksuche ohne Werkzeug (#4010), nur im Diagnosemodus, damit das Protokoll nicht wächst:
/// - Beim Öffnen merkt sich die Beobachtung den Stand, nach dem Schließen vergleicht der Takt. Zwischen Schließen und
///   Messen liegen mindestens cSettleMs, denn die IDE gibt Bild-Caches und Fenster verzögert frei. Öffnet jemand
///   dasselbe Fenster vorher wieder, zählt ein Unterschied über beide Durchgänge.
/// - Jede Messung gibt eine Zeile in atlas.log. Hat sich inzwischen ein anderes Atlas-Fenster geöffnet oder
///   geschlossen, sagt die Zeile das, und der Durchgang zählt nicht für den Verdacht.
/// - Verdacht (Growth, für den Tooltip): Ab dem zweiten gewerteten Durchgang nach dem ersten, wenn jeder davon mehr
///   Handles zurückließ. Der erste Durchgang zählt nie: Er legt Bilder und das nur versteckte Dockfenster an. Ein
///   Durchgang ohne Zuwachs nimmt den Verdacht zurück.
/// - Module merkt sich die Beobachtung auch ohne den Modus (ein Wert je Modul), sonst fehlte beim Entladen der
///   Ausgangswert. Module, die schon da sind, bekommen den Stand beim Start der Beobachtung.
/// Der Wert ist eine Schätzung: Was die IDE nebenbei anlegt, zählt mit. Ohne Windows und VCL, nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Base.Core.Diagnostics.HandleTrace;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.GuiHandles;

type
  /// <summary>Was die Beobachtung von der IDE braucht; setzt die Shell.</summary>
  TAtlasHandleTraceHost = record
    /// <summary>Stand der GDI- und USER-Objekte.</summary>
    Measure: TFunc<TAtlasGuiHandles>;
    /// <summary>Uhr in ms (monoton).</summary>
    NowMs: TFunc<Int64>;
    /// <summary>Diagnosemodus an?</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Zeile für atlas.log.</summary>
    Log: TProc<string>;
  end;

  /// <summary>Zuwachs eines Fensters je Öffnen und Schließen, Mittelwert der gewerteten Durchgänge.</summary>
  TAtlasHandleGrowth = record
    Name: string;
    Gdi: Integer;
    User: Integer;
  end;

  /// <summary>Beobachtung der Fenster und Module.</summary>
  TAtlasHandleTrace = class
  public const
    /// <summary>Mindestens so lange nach dem Schließen wird gemessen.</summary>
    cSettleMs = 2000;
  private type
    /// <summary>Ein Fenster oder Modul zwischen Öffnen und Messung.</summary>
    TRun = record
      Owner: TAtlasHandleOwner;
      Name: string;
      Before: TAtlasGuiHandles;
      /// <summary>Andere offene Atlas-Fenster beim Öffnen.</summary>
      Others: string;
      /// <summary>So oft gleichzeitig offen (derselbe Dialog zweimal).</summary>
      Depth: Integer;
      /// <summary>Durchgänge seit Before.</summary>
      Cycles: Integer;
      ClosedAt: Int64;
    end;
    /// <summary>Gewertete Durchgänge eines Fensters.</summary>
    TSum = record
      Cycles: Integer;
      Gdi: Integer;
      User: Integer;
    end;
  private
    FHost: TAtlasHandleTraceHost;
    FOpen: TDictionary<string, TRun>;
    FClosed: TDictionary<string, TRun>;
    FSums: TDictionary<string, TSum>;
    /// <summary>Schlüssel für AName; ein Modul und ein Fenster gleichen Namens stören sich nicht.</summary>
    class function KeyOf(AOwner: TAtlasHandleOwner; const AName: string): string; static;
    /// <summary>Offene Atlas-Fenster außer AKey, sortiert, als Text zum Vergleichen.</summary>
    function OtherWindows(const AKey: string): string;
    /// <summary>AName wird geöffnet bzw. geladen.</summary>
    procedure Opening(AOwner: TAtlasHandleOwner; const AName: string);
    /// <summary>AName ist geschlossen bzw. entladen; gemessen wird im Takt.</summary>
    procedure Closed(AOwner: TAtlasHandleOwner; const AName: string);
    /// <summary>Misst den Durchgang ARun und schreibt die Zeile.</summary>
    procedure Finish(const AKey: string; const ARun: TRun);
    /// <summary>Wertet einen Durchgang des Fensters AName mit dem Unterschied AGdi und AUser.</summary>
    procedure Count(const AName: string; ACycles, AGdi, AUser: Integer);
    /// <summary>Vergisst alle Fenster (Diagnosemodus aus); die Module bleiben.</summary>
    procedure ForgetWindows;
  public
    /// <summary>Beobachtung mit den Zugängen AHost.</summary>
    constructor Create(const AHost: TAtlasHandleTraceHost);
    destructor Destroy; override;
    /// <summary>Schon geladene Module ANames: Ausgangswert ist der Stand jetzt. Bekannte bleiben, wie sie sind.
    /// </summary>
    procedure Loaded(const ANames: TArray<string>);
    /// <summary>Meldung aus TAtlasHandleEvents.</summary>
    procedure Note(AOwner: TAtlasHandleOwner; const AName: string; AOpening: Boolean);
    /// <summary>Takt: misst, was lange genug zu ist.</summary>
    procedure Tick;
    /// <summary>Fenster mit Leckverdacht, der größte Zuwachs zuerst; nil ohne.</summary>
    function Growth: TArray<TAtlasHandleGrowth>;
  end;

implementation

uses
  System.Generics.Defaults;

const
  // So viele gewertete Durchgänge nach dem ersten machen einen Verdacht.
  cSuspiciousCycles = 2;
  cWindowKey = 'w:';
  cModuleKey = 'm:';
  cLogWindow = 'Fenster %s geschlossen%s: GDI %s, USER %s gegenüber dem Öffnen%s'; // german-ok: Protokollzeile
  cLogModule = 'Modul %s entladen%s: GDI %s, USER %s gegenüber dem Laden%s'; // german-ok: Protokollzeile
  cLogCycles = ' (%d-mal)'; // german-ok: Protokollzeile
  cLogOthers = ' (inzwischen andere Atlas-Fenster geöffnet oder geschlossen)'; // german-ok: Protokollzeile

/// <summary>ADifference mit Vorzeichen; 0 ohne.</summary>
function Signed(ADifference: Integer): string;
begin
  Result := IntToStr(ADifference);
  if ADifference > 0 then
  begin
    Result := '+' + Result;
  end;
end;

{ TAtlasHandleTrace }

constructor TAtlasHandleTrace.Create(const AHost: TAtlasHandleTraceHost);
begin
  inherited Create;
  FHost := AHost;
  FOpen := TDictionary<string, TRun>.Create;
  FClosed := TDictionary<string, TRun>.Create;
  FSums := TDictionary<string, TSum>.Create;
end;

destructor TAtlasHandleTrace.Destroy;
begin
  FSums.Free;
  FClosed.Free;
  FOpen.Free;
  inherited;
end;

class function TAtlasHandleTrace.KeyOf(AOwner: TAtlasHandleOwner; const AName: string): string;
begin
  if AOwner = TAtlasHandleOwner.Module then
  begin
    Result := cModuleKey + AName;
  end
  else
  begin
    Result := cWindowKey + AName;
  end;
end;

function TAtlasHandleTrace.OtherWindows(const AKey: string): string;
var
  mKey: string;
  mKeys: TArray<string>;
begin
  mKeys := nil;
  for mKey in FOpen.Keys do
  begin
    if mKey.StartsWith(cWindowKey) and (mKey <> AKey) then
    begin
      mKeys := mKeys + [mKey];
    end;
  end;
  TArray.Sort<string>(mKeys);
  Result := string.Join('|', mKeys);
end;

procedure TAtlasHandleTrace.Loaded(const ANames: TArray<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    if not FOpen.ContainsKey(KeyOf(TAtlasHandleOwner.Module, mName)) then
    begin
      Opening(TAtlasHandleOwner.Module, mName);
    end;
  end;
end;

procedure TAtlasHandleTrace.Note(AOwner: TAtlasHandleOwner; const AName: string; AOpening: Boolean);
begin
  if AOpening then
  begin
    Opening(AOwner, AName);
  end
  else
  begin
    Closed(AOwner, AName);
  end;
end;

procedure TAtlasHandleTrace.Opening(AOwner: TAtlasHandleOwner; const AName: string);
var
  mKey: string;
  mRun: TRun;
begin
  if (AOwner = TAtlasHandleOwner.Window) and not FHost.Enabled() then
  begin
    Exit;
  end;
  mKey := KeyOf(AOwner, AName);
  if FOpen.TryGetValue(mKey, mRun) then
  begin
    Inc(mRun.Depth);
  end
  else if FClosed.TryGetValue(mKey, mRun) then
  begin
    // Noch nicht gemessen: Der alte Ausgangswert gilt weiter.
    FClosed.Remove(mKey);
    mRun.Depth := 1;
    Inc(mRun.Cycles);
  end
  else
  begin
    mRun := Default(TRun);
    mRun.Owner := AOwner;
    mRun.Name := AName;
    mRun.Before := FHost.Measure();
    mRun.Others := OtherWindows(mKey);
    mRun.Depth := 1;
    mRun.Cycles := 1;
  end;
  FOpen.AddOrSetValue(mKey, mRun);
end;

procedure TAtlasHandleTrace.Closed(AOwner: TAtlasHandleOwner; const AName: string);
var
  mKey: string;
  mRun: TRun;
begin
  mKey := KeyOf(AOwner, AName);
  if not FOpen.TryGetValue(mKey, mRun) then
  begin
    Exit;
  end;
  Dec(mRun.Depth);
  if mRun.Depth > 0 then
  begin
    FOpen.AddOrSetValue(mKey, mRun);
    Exit;
  end;
  FOpen.Remove(mKey);
  if FHost.Enabled() then
  begin
    mRun.ClosedAt := FHost.NowMs();
    FClosed.AddOrSetValue(mKey, mRun);
  end;
end;

procedure TAtlasHandleTrace.Tick;
var
  mRun: TPair<string, TRun>;
  mNow: Int64;
begin
  if not FHost.Enabled() then
  begin
    ForgetWindows;
    Exit;
  end;
  if FClosed.Count = 0 then
  begin
    Exit;
  end;
  mNow := FHost.NowMs();
  for mRun in FClosed.ToArray do
  begin
    if mNow - mRun.Value.ClosedAt >= cSettleMs then
    begin
      FClosed.Remove(mRun.Key);
      Finish(mRun.Key, mRun.Value);
    end;
  end;
end;

procedure TAtlasHandleTrace.Finish(const AKey: string; const ARun: TRun);
var
  mNow: TAtlasGuiHandles;
  mGdi, mUser: Integer;
  mFormat, mCycles, mOthers: string;
begin
  mNow := FHost.Measure();
  mGdi := mNow.Gdi - ARun.Before.Gdi;
  mUser := mNow.User - ARun.Before.User;
  mCycles := '';
  if ARun.Cycles > 1 then
  begin
    mCycles := Format(cLogCycles, [ARun.Cycles]);
  end;
  mFormat := cLogModule;
  mOthers := '';
  if ARun.Owner = TAtlasHandleOwner.Window then
  begin
    mFormat := cLogWindow;
    if ARun.Others <> OtherWindows(AKey) then
    begin
      mOthers := cLogOthers;
    end
    else
    begin
      Count(ARun.Name, ARun.Cycles, mGdi, mUser);
    end;
  end;
  FHost.Log(Format(mFormat, [ARun.Name, mCycles, Signed(mGdi), Signed(mUser), mOthers]));
end;

procedure TAtlasHandleTrace.Count(const AName: string; ACycles, AGdi, AUser: Integer);
var
  mSum: TSum;
begin
  if not FSums.TryGetValue(AName, mSum) or ((AGdi <= 0) and (AUser <= 0)) then
  begin
    // Erster Durchgang oder keiner mehr übrig geblieben: von vorn zählen.
    mSum := Default(TSum);
  end
  else
  begin
    Inc(mSum.Cycles, ACycles);
    Inc(mSum.Gdi, AGdi);
    Inc(mSum.User, AUser);
  end;
  FSums.AddOrSetValue(AName, mSum);
end;

function TAtlasHandleTrace.Growth: TArray<TAtlasHandleGrowth>;
var
  mSum: TPair<string, TSum>;
  mGrowth: TAtlasHandleGrowth;
begin
  Result := nil;
  for mSum in FSums do
  begin
    if mSum.Value.Cycles >= cSuspiciousCycles then
    begin
      mGrowth.Name := mSum.Key;
      mGrowth.Gdi := mSum.Value.Gdi div mSum.Value.Cycles;
      mGrowth.User := mSum.Value.User div mSum.Value.Cycles;
      Result := Result + [mGrowth];
    end;
  end;
  TArray.Sort<TAtlasHandleGrowth>(Result, TComparer<TAtlasHandleGrowth>.Construct(
    function(const ALeft, ARight: TAtlasHandleGrowth): Integer
    begin
      Result := (ARight.Gdi + ARight.User) - (ALeft.Gdi + ALeft.User);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end;
    end));
end;

procedure TAtlasHandleTrace.ForgetWindows;
var
  mKey: string;
begin
  FClosed.Clear;
  FSums.Clear;
  for mKey in FOpen.Keys.ToArray do
  begin
    if mKey.StartsWith(cWindowKey) then
    begin
      FOpen.Remove(mKey);
    end;
  end;
end;

end.
