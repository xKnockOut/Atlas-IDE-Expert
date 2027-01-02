/// <summary>Einfrier-Wächter: laufende Atlas-Arbeit im Hauptthread und Auswertung von Hängern.</summary>
/// <remarks>
/// Einfrier-Wächter (#501), Teil ohne Windows und Open Tools API:
/// - TAtlasActivity: Atlas-Arbeit im Hauptthread meldet sich mit Scope an; der
///   Wächter liest den Namen aus seinem Thread (threadsicher, ohne zu warten).
///   Während des Starts zählt TimeInto die Dauer jeder äußersten Aktion zu den
///   Startanteilen. Running ergänzt die laufende Funktion
///   aus TAtlasGuard.Run, wenn keine Aktion angemeldet ist (#1988).
/// - TAtlasHangMonitor: Schwelle, Statistik je Sitzung und Bericht.
/// - TAtlasStackScan: ordnet Adressen eines rohen Stapelabzugs Modulen zu
///   (Modul+Offset), ohne Symbole; der Bericht zeigt so, ob Atlas beteiligt ist.
///   Angezeigt werden die obersten 24 Rahmen; ob Atlas beteiligt ist, sucht
///   AllIn über den ganzen Abzug (#1989). Vorher zählte ein Hänger ohne
///   Atlas-Rahmen unter den obersten 24 als „ohne Atlas“, etwa wenn Atlas eine
///   lange Arbeit der IDE aufrief und deren Stapel tiefer war.
///   Der Abzug ist roh: Neben Rücksprungadressen liegen dort Zeiger auf Daten
///   (Klassen, Konstanten, Modul-Handles). Zählen dürfen nur Adressen im Code
///   eines Moduls (CodeStart/CodeSize); sonst hieß „Atlas im Aufrufstapel“ oft
///   nur, dass ein Zeiger in die Daten von Atlas auf dem Stapel lag.
///   Ebenso wenig zählen Bereiche, die nur durchreichen (AIgnore, etwa der Hook
///   der Nachrichtenschleifen aus den Plugin-Zeiten): Er läuft bei jeder
///   gesendeten Nachricht, und seine Rücksprungadressen bleiben in Stapelresten
///   liegen; ein Hänger der IDE beim Öffnen eines großen Formulars hieß so
///   „Atlas im Aufrufstapel“ (#3504).
/// - Das Protokoll muss sich weitergeben lassen: Vom Vordergrundfenster steht
///   nur die Art darin (TAtlasHangWindow), nie der Titel; der nannte Projekt-
///   und Formularnamen oder den Titel eines fremden Programms. Module außerhalb
///   von IDE und Windows (Packages aus Nutzerprojekten, Fremdkomponenten)
///   heißen in Rahmen cOtherModule (TAtlasStackScan.PublicName).
/// </remarks>
unit Atlas.Plugin.Diagnostics.Hangs;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.StartTimes,
  Atlas.Plugin.Diagnostics.PluginTimings;

type
  TAtlasActivity = class
  public const
    /// <summary>Name der Aktion des künstlichen Hängers im Protokoll.</summary>
    cHangTestName = 'Watchdog test';
    /// <summary>Dauer des künstlichen Hängers; über der Schwelle des Wächters.</summary>
    cHangTestMs = 1000;
  private class var
    FLock: TCriticalSection;
    FNames: TArray<string>;
    FTimes: TAtlasStartTimes;
  private
    /// <summary>ATimed: äußerste Aktion, begonnen bei AStarted (Uhr der Startanteile).</summary>
    class procedure Leave(const AName: string; ATimed: Boolean; AStarted: Int64); static;
  public
    /// <summary>Sperre der angemeldeten Aktionen anlegen.</summary>
    class constructor Create;
    /// <summary>Sperre der angemeldeten Aktionen freigeben.</summary>
    class destructor Destroy;
    /// <summary>Meldet AName an, bis das Ergebnis freigegeben wird (Ende der Routine).</summary>
    class function Scope(const AName: string): IInterface; static;
    /// <summary>Ab jetzt die Dauer jeder äußersten Aktion als „Aktion Name“ zu ATimes addieren
    /// (Startanteile); nil beendet das. ATimes gehört dem Aufrufer und darf nach TimeInto(nil) freigegeben werden.
    /// </summary>
    class procedure TimeInto(ATimes: TAtlasStartTimes); static;
    /// <summary>Innerste laufende Aktion; '' ohne oder wenn gerade gesperrt.</summary>
    class function Current: string; static;
    /// <summary>Current, sonst die innerste Funktion aus TAtlasGuard.Run; für den Einfrier-Wächter.</summary>
    class function Running: string; static;
    /// <summary>Künstlicher Hänger für den Einfrier-Wächter (#501): blockiert den aufrufenden Thread AMs lang
    /// unter cHangTestName. Aus der Befehlspalette und den Einstellungen, beide nur im Diagnosemodus.</summary>
    class procedure HangTest(AMs: Cardinal); overload; static;
    /// <summary>HangTest mit cHangTestMs.</summary>
    class procedure HangTest; overload; static;
  end;

  /// <summary>Codebereich [Start, Start + Size) einer Routine.</summary>
  TAtlasCodeRange = record
    Start: UInt64;
    Size: UInt64;
    /// <summary>Liegt AAddress im Bereich?</summary>
    function Holds(AAddress: UInt64): Boolean;
  end;

  TAtlasModuleRange = record
    Name: string;
    Base: UInt64;
    Size: UInt64;
    /// <summary>Ausführbarer Teil ab Base (Abschnitte mit Code); CodeSize 0 = ganzes Abbild.</summary>
    CodeStart: UInt64;
    CodeSize: UInt64;
    /// <summary>Liegt AAddress im Abbild (für Modul+Offset)?</summary>
    function Holds(AAddress: UInt64): Boolean;
    /// <summary>Liegt AAddress im Code des Moduls? Nur solche Adressen können Rücksprungadressen sein.</summary>
    function HoldsCode(AAddress: UInt64): Boolean;
  end;

  TAtlasStackScan = class
  public const
    /// <summary>Name eines Moduls außerhalb von IDE und Windows in Rahmen.</summary>
    cOtherModule = '<modul>';
  public
    /// <summary>Name des Moduls APath für Rahmen: Atlas-Module sowie Module unter AIdeRoot (Installation der
    /// IDE) oder AWindowsRoot mit Dateinamen, alle anderen cOtherModule; ihr Name könnte ein Projekt oder eine
    /// Firma nennen.</summary>
    class function PublicName(const APath, AIdeRoot, AWindowsRoot: string): string; static;
    /// <summary>Adressen, die im Code eines Moduls liegen, als "Modul+Offset" (hex); höchstens AMax,
    /// gleiche Einträge direkt hintereinander nur einmal.</summary>
    class function Frames(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
      AMax: Integer): TArray<string>; overload; static;
    /// <summary>Wie oben mit AMax = 24.</summary>
    class function Frames(const AAddresses: TArray<UInt64>;
      const AModules: TArray<TAtlasModuleRange>): TArray<string>; overload; static;
    /// <summary>Erste Adresse (von oben) im Code eines Moduls, dessen Name mit APrefix beginnt, als "Modul+Offset";
    /// '' ohne. Durchsucht alle Adressen.</summary>
    class function FirstIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
      const APrefix: string): string; overload; static;
    /// <summary>Wie oben, ohne Adressen in einem der Bereiche AIgnore (Code, der nur durchreicht).</summary>
    class function FirstIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
      const APrefix: string; const AIgnore: TArray<TAtlasCodeRange>): string; overload; static;
    /// <summary>Wie FirstIn, aber die ersten AMax Adressen (von oben) in diesen Modulen; gleiche direkt
    /// hintereinander nur einmal.</summary>
    class function AllIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
      const APrefix: string; const AIgnore: TArray<TAtlasCodeRange>; AMax: Integer): TArray<string>; static;
  end;

  TAtlasHang = record
    DurationMs: Int64;
    At: TDateTime;
    Activity: string;
    /// <summary>Lief eine Funktion über TAtlasGuard.Run, die für den Hänger einsteht (#4009)? Nicht während Arbeit
    /// der IDE und im modalen Dialog.</summary>
    HasFeature: Boolean;
    /// <summary>Diese Funktion; nur mit HasFeature.</summary>
    Feature: TAtlasFeature;
    /// <summary>So lange lief sie während des Hängers selbst (TAtlasHangShare); nur mit HasFeature.</summary>
    FeatureMs: Int64;
    /// <summary>Lief sie dabei überwiegend in einem Befehl des Benutzers (TAtlasCommandScope)? Nur mit HasFeature.
    /// </summary>
    Command: Boolean;
    /// <summary>Art des Vordergrundfensters (TAtlasHangWindow.Kind), nie sein Titel.</summary>
    Window: string;
    Frames: TArray<string>;
    /// <summary>Oberster Rahmen aus einem Atlas-Modul im ganzen Abzug, auch unterhalb von Frames; '' ohne.
    /// </summary>
    AtlasFrame: string;
    /// <summary>Weitere Atlas-Rahmen unter AtlasFrame (seine Aufrufer), oberste zuerst; nil ohne.</summary>
    AtlasCallers: TArray<string>;
    /// <summary>Code-Insight-Kompilierungen bisher (#527).</summary>
    CodeInsightCount: Integer;
    CodeInsightMs: Int64;
    /// <summary>GDI, USER und Adressraum der IDE, gemessen, während der Hauptthread stand (#4010).</summary>
    Handles: TAtlasGuiHandles;
  end;

  /// <summary>Art des Vordergrundfensters für das Protokoll: Der Titel nennt Projekt-, Unit- und Formularnamen
  /// bzw. was ein fremdes Programm zeigt und bleibt deshalb draußen.</summary>
  TAtlasHangWindow = class
  public const
    cForeign = 'fremdes Programm';
    cMain = 'IDE-Hauptfenster';
    cEditor = 'Editorfenster';
    cSystemDialog = 'Systemdialog';
    cOther = 'anderes IDE-Fenster';
  public
    /// <summary>Art eines Fensters der Klasse AClassName; AOwnProcess: gehört es zur IDE? Fenster von Atlas
    /// (Klasse TAtlas…) behalten ihre Klasse, die übrigen Klassen der IDE nicht: Ein Formular im Designer hat
    /// die Klasse aus dem Nutzerprojekt.</summary>
    class function Kind(const AClassName: string; AOwnProcess: Boolean): string; static;
  end;

  TAtlasHangMonitor = class
  public const
    /// <summary>So viele Atlas-Rahmen je Hänger nennt der Diagnosebericht.</summary>
    cReportFrames = 8;
  private
    FThresholdMs: Integer;
    FCount: Integer;
    FWithAtlas: Integer;
    FLongestMs: Int64;
  public
    /// <summary>Wächter mit der Schwelle AThresholdMs für einen Hänger.</summary>
    constructor Create(AThresholdMs: Integer); overload;
    /// <summary>Wie oben mit AThresholdMs = 500.</summary>
    constructor Create; overload;
    /// <summary>Wertet einen beendeten Hänger aus: '' unter der Schwelle, sonst der Bericht; zählt mit.</summary>
    function Finish(const AHang: TAtlasHang): string;
    /// <summary>Statistik der Sitzung in einer Zeile.</summary>
    function Summary: string;
    /// <summary>Atlas beteiligt: laufende Aktion oder ein Rahmen aus einem Atlas-Modul.</summary>
    class function InvolvesAtlas(const AHang: TAtlasHang): Boolean; static;
    /// <summary>Atlas-Teil des Stapels für den Diagnosebericht (#3291): die Atlas-Rahmen aus Frames (höchstens
    /// cReportFrames), ohne einen darin AtlasFrame, und die Zahl der Rahmen anderer Module darüber.</summary>
    class function AtlasPart(const AHang: TAtlasHang): TAtlasHangFrames; static;
    /// <summary>Ab so vielen ms gilt ein Stillstand als Hänger.</summary>
    property ThresholdMs: Integer read FThresholdMs write FThresholdMs;
    /// <summary>Anzahl der Hänger in dieser Sitzung.</summary>
    property Count: Integer read FCount;
    /// <summary>Anzahl der Hänger, an denen Atlas beteiligt war.</summary>
    property WithAtlas: Integer read FWithAtlas;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

type
  TActivityScope = class(TInterfacedObject)
  private
    FName: string;
    FTimed: Boolean;
    FStarted: Int64;
    // Diagnose-Fenster, Reiter „Hauptthread“: Dauer der Aktion als Zeile der langsamen Aufrufe.
    FPluginStarted: Int64;
  public
    constructor Create(const AName: string; ATimed: Boolean; AStarted: Int64);
    destructor Destroy; override;
  end;

{ TActivityScope }

constructor TActivityScope.Create(const AName: string; ATimed: Boolean; AStarted: Int64);
begin
  inherited Create;
  FName := AName;
  FTimed := ATimed;
  FStarted := AStarted;
  FPluginStarted := TAtlasPluginTimings.StampIfEnabled;
end;

destructor TActivityScope.Destroy;
begin
  TAtlasPluginTimings.NoteActivity(FName, FPluginStarted);
  TAtlasActivity.Leave(FName, FTimed, FStarted);
  inherited;
end;

{ TAtlasActivity }

class constructor TAtlasActivity.Create;
begin
  FLock := TCriticalSection.Create;
end;

class destructor TAtlasActivity.Destroy;
begin
  FLock.Free;
end;

class procedure TAtlasActivity.Leave(const AName: string; ATimed: Boolean; AStarted: Int64);
begin
  FLock.Enter;
  try
    if Length(FNames) > 0 then
    begin
      SetLength(FNames, Length(FNames) - 1);
    end;
    // Unter der Sperre: Nach TimeInto(nil) schreibt keine Aktion mehr in die freigegebenen Startanteile.
    if ATimed and (FTimes <> nil) then
    begin
      FTimes.Add('Aktion ' + AName, FTimes.Clock - AStarted);
    end;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasActivity.Scope(const AName: string): IInterface;
var
  mTimed: Boolean;
  mStarted: Int64;
begin
  mStarted := 0;
  FLock.Enter;
  try
    // Nur die äußerste Aktion zählt: Verschachtelte stecken in ihrer Dauer.
    mTimed := (Length(FNames) = 0) and (FTimes <> nil);
    if mTimed then
    begin
      mStarted := FTimes.Clock;
    end;
    FNames := FNames + [AName];
  finally
    FLock.Leave;
  end;
  Result := TActivityScope.Create(AName, mTimed, mStarted);
end;

class procedure TAtlasActivity.TimeInto(ATimes: TAtlasStartTimes);
begin
  FLock.Enter;
  try
    FTimes := ATimes;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasActivity.Current: string;
begin
  Result := '';
  if not FLock.TryEnter then
  begin
    Exit;
  end;
  try
    if Length(FNames) > 0 then
    begin
      Result := FNames[High(FNames)];
    end;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasActivity.Running: string;
begin
  Result := Current;
  if Result = '' then
  begin
    Result := TAtlasGuard.CurrentFeatureName;
  end;
end;

class procedure TAtlasActivity.HangTest(AMs: Cardinal);
var
  mActivity: IInterface;
begin
  mActivity := Scope(cHangTestName);
  Sleep(AMs);
end;

class procedure TAtlasActivity.HangTest;
begin
  HangTest(cHangTestMs);
end;

{ TAtlasCodeRange }

function TAtlasCodeRange.Holds(AAddress: UInt64): Boolean;
begin
  Result := (AAddress >= Start) and (AAddress - Start < Size);
end;

{ TAtlasModuleRange }

function TAtlasModuleRange.Holds(AAddress: UInt64): Boolean;
begin
  Result := (AAddress >= Base) and (AAddress < Base + Size);
end;

function TAtlasModuleRange.HoldsCode(AAddress: UInt64): Boolean;
begin
  if CodeSize = 0 then
  begin
    Result := Holds(AAddress);
  end
  else
  begin
    Result := (AAddress >= Base + CodeStart) and (AAddress < Base + CodeStart + CodeSize);
  end;
end;

{ TAtlasStackScan }

/// <summary>AAddress als "Modul+Offset", wenn sie im Code eines Moduls liegt; '' sonst. Zeiger in die Daten eines
/// Moduls sind keine Rahmen.</summary>
function FrameOf(AAddress: UInt64; const AModules: TArray<TAtlasModuleRange>): string;
var
  mModule: TAtlasModuleRange;
begin
  Result := '';
  for mModule in AModules do
  begin
    if mModule.Holds(AAddress) then
    begin
      if mModule.HoldsCode(AAddress) then
      begin
        Result := Format('%s+%x', [mModule.Name, AAddress - mModule.Base]);
      end;
      Exit;
    end;
  end;
end;

class function TAtlasStackScan.Frames(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
  AMax: Integer): TArray<string>;
var
  mAddress: UInt64;
  mFrame: string;
begin
  Result := nil;
  for mAddress in AAddresses do
  begin
    if Length(Result) >= AMax then
    begin
      Break;
    end;
    mFrame := FrameOf(mAddress, AModules);
    if (mFrame <> '') and ((Length(Result) = 0) or (Result[High(Result)] <> mFrame)) then
    begin
      Result := Result + [mFrame];
    end;
  end;
end;

class function TAtlasStackScan.Frames(const AAddresses: TArray<UInt64>;
  const AModules: TArray<TAtlasModuleRange>): TArray<string>;
const
  cMaxFrames = 24;
begin
  Result := Frames(AAddresses, AModules, cMaxFrames);
end;

class function TAtlasStackScan.FirstIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
  const APrefix: string): string;
begin
  Result := FirstIn(AAddresses, AModules, APrefix, nil);
end;

class function TAtlasStackScan.FirstIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
  const APrefix: string; const AIgnore: TArray<TAtlasCodeRange>): string;
var
  mFound: TArray<string>;
begin
  Result := '';
  mFound := AllIn(AAddresses, AModules, APrefix, AIgnore, 1);
  if mFound <> nil then
  begin
    Result := mFound[0];
  end;
end;

/// <summary>Module, deren Name mit APrefix beginnt: Der Abzug hat bis zu 64K Adressen, die IDE Hunderte Module.
/// </summary>
function ModulesWithPrefix(const AModules: TArray<TAtlasModuleRange>;
  const APrefix: string): TArray<TAtlasModuleRange>;
var
  mModule: TAtlasModuleRange;
begin
  Result := nil;
  for mModule in AModules do
  begin
    if mModule.Name.StartsWith(APrefix, True) then
    begin
      Result := Result + [mModule];
    end;
  end;
end;

function IsIgnored(AAddress: UInt64; const AIgnore: TArray<TAtlasCodeRange>): Boolean;
var
  mRange: TAtlasCodeRange;
begin
  for mRange in AIgnore do
  begin
    if mRange.Holds(AAddress) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>AAddress als "Modul+Offset", wenn sie im Code eines der AModules liegt und nicht in AIgnore; sonst ''.
/// </summary>
function FrameIn(AAddress: UInt64; const AModules: TArray<TAtlasModuleRange>;
  const AIgnore: TArray<TAtlasCodeRange>): string;
var
  mModule: TAtlasModuleRange;
begin
  Result := '';
  if IsIgnored(AAddress, AIgnore) then
  begin
    Exit;
  end;
  for mModule in AModules do
  begin
    if mModule.HoldsCode(AAddress) then
    begin
      Exit(Format('%s+%x', [mModule.Name, AAddress - mModule.Base]));
    end;
  end;
end;

class function TAtlasStackScan.AllIn(const AAddresses: TArray<UInt64>; const AModules: TArray<TAtlasModuleRange>;
  const APrefix: string; const AIgnore: TArray<TAtlasCodeRange>; AMax: Integer): TArray<string>;
var
  mCandidates: TArray<TAtlasModuleRange>;
  mAddress: UInt64;
  mFrame: string;
begin
  Result := nil;
  mCandidates := ModulesWithPrefix(AModules, APrefix);
  if mCandidates = nil then
  begin
    Exit;
  end;
  for mAddress in AAddresses do
  begin
    mFrame := FrameIn(mAddress, mCandidates, AIgnore);
    // Gleiche Rahmen direkt hintereinander nur einmal.
    if (mFrame <> '') and ((Result = nil) or (Result[High(Result)] <> mFrame)) then
    begin
      Result := Result + [mFrame];
      if Length(Result) >= AMax then
      begin
        Exit;
      end;
    end;
  end;
end;

class function TAtlasStackScan.PublicName(const APath, AIdeRoot, AWindowsRoot: string): string;

  function Under(const ARoot: string): Boolean;
  var
    mRoot: string;
  begin
    mRoot := ARoot;
    if (mRoot <> '') and not CharInSet(mRoot[Length(mRoot)], ['\', '/']) then
    begin
      mRoot := mRoot + '\';
    end;
    Result := (mRoot <> '') and APath.StartsWith(mRoot, True);
  end;

begin
  Result := Copy(APath, LastDelimiter('\/:', APath) + 1, MaxInt);
  if not Result.StartsWith('Atlas', True) and not Under(AIdeRoot) and not Under(AWindowsRoot) then
  begin
    Result := cOtherModule;
  end;
end;

{ TAtlasHangWindow }

class function TAtlasHangWindow.Kind(const AClassName: string; AOwnProcess: Boolean): string;
begin
  if not AOwnProcess then
  begin
    Result := cForeign;
  end
  else if SameText(AClassName, 'TAppBuilder') then
  begin
    Result := cMain;
  end
  else if SameText(AClassName, 'TEditWindow') then
  begin
    Result := cEditor;
  end
  else if AClassName = '#32770' then
  begin
    Result := cSystemDialog;
  end
  else if AClassName.StartsWith('TAtlas', True) then
  begin
    Result := AClassName;
  end
  else
  begin
    Result := cOther;
  end;
end;

{ TAtlasHangMonitor }

function Shown(const AFrames: TArray<string>; const AFrame: string): Boolean;
var
  mFrame: string;
begin
  Result := False;
  for mFrame in AFrames do
  begin
    if mFrame = AFrame then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasHangMonitor }

constructor TAtlasHangMonitor.Create(AThresholdMs: Integer);
begin
  inherited Create;
  FThresholdMs := AThresholdMs;
end;

const
  // Ab dieser Dauer zählt ein blockierter Hauptthread als Hänger.
  cDefaultThresholdMs = 500;
  cHangLine = 'Hänger %d ms um %s';
  cHangActivity = '; Atlas: %s, %d ms';
  cHangInStack = '; Atlas im Aufrufstapel';
  cHangWindow = '; Fenster: %s';
  cHangMemory = '; Speicher: %s'; // german-ok: Protokollzeile
  cHangCodeInsight = '; Code Insight bisher %d-mal, %d ms';
  cHangSummary = 'Sitzung: %d Hänger, längster %d ms, %d mit Atlas';

constructor TAtlasHangMonitor.Create;
begin
  Create(cDefaultThresholdMs);
end;

/// <summary>Zustand der IDE beim Hänger, soweit gemessen: Fenster, Speicher und Code Insight, je Teil mit
/// führendem Strichpunkt.</summary>
procedure AppendState(ALines: TStringBuilder; const AHang: TAtlasHang);
begin
  if AHang.Window <> '' then
  begin
    ALines.AppendFormat(cHangWindow, [AHang.Window]);
  end;
  if AHang.Handles.Measured then
  begin
    ALines.AppendFormat(cHangMemory, [AHang.Handles.LogText]);
  end;
  if AHang.CodeInsightCount > 0 then
  begin
    ALines.AppendFormat(cHangCodeInsight, [AHang.CodeInsightCount, AHang.CodeInsightMs]);
  end;
end;

function TAtlasHangMonitor.Finish(const AHang: TAtlasHang): string;
var
  mLines: TStringBuilder;
  mFrame: string;
begin
  Result := '';
  if AHang.DurationMs < FThresholdMs then
  begin
    Exit;
  end;
  Inc(FCount);
  if AHang.DurationMs > FLongestMs then
  begin
    FLongestMs := AHang.DurationMs;
  end;
  if InvolvesAtlas(AHang) then
  begin
    Inc(FWithAtlas);
  end;
  // Diagnose-Fenster, Reiter „Hänger“.
  TAtlasPluginTimings.NoteHang(AHang.At, AHang.DurationMs, AHang.Activity, InvolvesAtlas(AHang), AtlasPart(AHang));
  mLines := TStringBuilder.Create;
  try
    mLines.AppendFormat(cHangLine, [AHang.DurationMs, FormatDateTime('hh":"nn":"ss', AHang.At)]);
    if AHang.Activity <> '' then
    begin
      mLines.AppendFormat(cHangActivity, [AHang.Activity, AHang.DurationMs]);
    end
    else if InvolvesAtlas(AHang) then
    begin
      mLines.Append(cHangInStack);
    end;
    AppendState(mLines, AHang);
    for mFrame in AHang.Frames do
    begin
      mLines.Append(sLineBreak).Append('    ').Append(mFrame);
    end;
    if (AHang.AtlasFrame <> '') and not Shown(AHang.Frames, AHang.AtlasFrame) then
    begin
      mLines.Append(sLineBreak).Append('    … ').Append(AHang.AtlasFrame);
      for mFrame in AHang.AtlasCallers do
      begin
        mLines.Append(sLineBreak).Append('      ').Append(mFrame);
      end;
    end;
    mLines.Append(sLineBreak).Append('    ').Append(Summary);
    Result := mLines.ToString;
  finally
    mLines.Free;
  end;
end;

function IsAtlasFrame(const AFrame: string): Boolean;
begin
  Result := AFrame.StartsWith('Atlas', True);
end;

class function TAtlasHangMonitor.AtlasPart(const AHang: TAtlasHang): TAtlasHangFrames;
var
  mFrame: string;
begin
  Result := Default(TAtlasHangFrames);
  for mFrame in AHang.Frames do
  begin
    if not IsAtlasFrame(mFrame) then
    begin
      if Result.Frames = nil then
      begin
        Inc(Result.ForeignAbove);
      end;
    end
    else if Length(Result.Frames) < cReportFrames then
    begin
      Result.Frames := Result.Frames + [mFrame];
    end;
  end;
  if (Result.Frames = nil) and (AHang.AtlasFrame <> '') then
  begin
    Result.Frames := Copy(TArray<string>.Create(AHang.AtlasFrame) + AHang.AtlasCallers, 0, cReportFrames);
    Result.Deeper := True;
  end
  else if Result.Frames = nil then
  begin
    Result.ForeignAbove := 0;
  end;
end;

function TAtlasHangMonitor.Summary: string;
begin
  Result := Format(cHangSummary, [FCount, FLongestMs, FWithAtlas]);
end;

class function TAtlasHangMonitor.InvolvesAtlas(const AHang: TAtlasHang): Boolean;
var
  mFrame: string;
begin
  Result := (AHang.Activity <> '') or (AHang.AtlasFrame <> '');
  for mFrame in AHang.Frames do
  begin
    if mFrame.StartsWith('Atlas', True) then
    begin
      Result := True;
    end;
  end;
end;

end.