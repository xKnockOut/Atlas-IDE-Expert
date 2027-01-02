/// <summary>Hänger-Sicherung je Funktion: zählt Hänger des Hauptthreads, bremst erst und schaltet dann ab.</summary>
/// <remarks>
/// Hänger-Sicherung (#4009), ohne VCL und Windows. Der Einfrier-Wächter (#501) nennt je Hänger die Funktion, die für
/// ihn einsteht (TAtlasHang.Feature), und ihren Anteil an seiner Dauer (FeatureMs); nur der zählt gegen die Schwelle.
/// Arbeit der IDE, modale Dialoge und fremder Code zählen nicht.
/// - Erster und zweiter Hänger ab der Schwelle innerhalb von zehn Minuten: Die Funktion verlängert ihren Takt
///   (IAtlasThrottle). Ohne diesen Vertrag wird nur gezählt.
/// - Dritter Hänger: Die Funktion ist bis zum Neustart abgeschaltet, über dieselbe Sicherung wie nach Ausnahmen (#493).
/// - Ein Hänger in einem ausdrücklichen Befehl (TAtlasCommandScope) steht nur im Protokoll: Menü, Palette und
///   Kontextmenü führen Befehle jeder Art unter je einer Funktion aus, abgeschaltet fielen auch unbeteiligte weg.
/// - Meldet sich ein Modul neu an, beginnt seine Bremse im normalen Takt; Reapply zieht die geltende Stufe nach.
/// - Die Bremse bleibt nach Ablauf des Zeitfensters bestehen, bis der Benutzer „Normaler Takt“ wählt (Release); ein
///   späterer Hänger lockert sie nicht.
/// - Schaltet der Benutzer eine abgeschaltete Funktion an anderer Stelle wieder ein, beginnt ihre Zählung neu.
/// - Während die IDE übersetzt, belegt der Compiler den Hauptthread; der Wächter meldet dann keine Hänger.
/// Uhr ist der Zeitpunkt des Hängers. Die Bremse wird bei jedem Hänger neu gesucht, damit nach dem Abmelden eines
/// Moduls kein Verweis auf sie bleibt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuard;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict;

type
  /// <summary>Was die Sicherung von der IDE braucht; setzt die Kompositionswurzel.</summary>
  TAtlasHangGuardHost = record
    /// <summary>diagnostics.hangGuard.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>diagnostics.hangGuardThresholdMs.</summary>
    ThresholdMs: TFunc<Integer>;
    /// <summary>Bremse der Funktion; nil ohne.</summary>
    Throttle: TFunc<TAtlasFeature, IAtlasThrottle>;
    /// <summary>Jeder gezählte Hänger mit seiner Folge.</summary>
    Judged: TAtlasHangVerdictProc;
  end;

  /// <summary>Hänger-Sicherung je Funktion.</summary>
  TAtlasHangGuard = class
  private type
    /// <summary>Ein gezählter Hänger.</summary>
    TEntry = record
      At: TDateTime;
      /// <summary>Anteil der Funktion an der Dauer.</summary>
      DurationMs: Int64;
      Report: string;
    end;
    /// <summary>Stand einer Funktion.</summary>
    TState = record
      Entries: TArray<TEntry>;
      /// <summary>Geltende Bremsstufe; 0 = normaler Takt.</summary>
      Level: Integer;
      /// <summary>Hat diese Sicherung die Funktion abgeschaltet?</summary>
      SwitchedOff: Boolean;
    end;
  private
    FHost: TAtlasHangGuardHost;
    FStates: array[TAtlasFeature] of TState;
    /// <summary>Zählt AHang? Einstellung, laufende Funktion und deren Anteil ab der Schwelle.</summary>
    function Counts(const AHang: TAtlasHang): Boolean;
    /// <summary>Nimmt den Hänger zum Stand seiner Funktion; Einträge vor dem Zeitfenster fallen weg.</summary>
    procedure Add(const AHang: TAtlasHang; const AReport: string);
    /// <summary>Stand der Funktion AFeature als Urteil, noch ohne Folge.</summary>
    function Verdict(AFeature: TAtlasFeature): TAtlasHangVerdict;
    /// <summary>Bremst nach der Zahl der Hänger, wenn die Funktion eine Bremse hat, und trägt den Takt in AVerdict ein.
    /// </summary>
    procedure Brake(var AVerdict: TAtlasHangVerdict);
    /// <summary>Hält einen Hänger fest, der zu einem Befehl des Benutzers gehört; er zählt nicht gegen die Funktion.
    /// </summary>
    procedure NoteCommand(const AHang: TAtlasHang; const AReport: string);
    /// <summary>Schreibt AVerdict ins Protokoll und meldet es.</summary>
    procedure Announce(const AVerdict: TAtlasHangVerdict);
    /// <summary>Schaltet die Funktion von AVerdict ab.</summary>
    procedure SwitchOff(var AVerdict: TAtlasHangVerdict);
    /// <summary>Bremse von AFeature lösen, wenn es eine gibt.</summary>
    procedure Loosen(AFeature: TAtlasFeature);
  public
    /// <summary>Sicherung für AHost.</summary>
    constructor Create(const AHost: TAtlasHangGuardHost);
    /// <summary>Beendeter Hänger des Wächters mit seinem Bericht AReport.</summary>
    procedure Hang(const AHang: TAtlasHang; const AReport: string);
    /// <summary>Neue Bremsen in der Registry (Modul neu angemeldet): gebremste Funktionen wieder auf ihre Stufe
    /// stellen.</summary>
    procedure Reapply;
    /// <summary>Zählung und Bremse von AFeature zurücknehmen („Normaler Takt“, „Wieder einschalten“).</summary>
    procedure Release(AFeature: TAtlasFeature);
    /// <summary>Release für alle Funktionen (Einstellung aus, Abbau).</summary>
    procedure ReleaseAll;
    /// <summary>Funktionen, die gerade in einem längeren Takt arbeiten.</summary>
    function Braked: TAtlasFeatures;
  end;

implementation

uses
  System.DateUtils,
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts;

{ TAtlasHangGuard }

constructor TAtlasHangGuard.Create(const AHost: TAtlasHangGuardHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasHangGuard.Counts(const AHang: TAtlasHang): Boolean;
begin
  Result := AHang.HasFeature and FHost.Enabled() and (AHang.FeatureMs >= FHost.ThresholdMs());
end;

procedure TAtlasHangGuard.Add(const AHang: TAtlasHang; const AReport: string);
var
  mRecent: TArray<TEntry>;
  mEntry: TEntry;
begin
  mRecent := nil;
  for mEntry in FStates[AHang.Feature].Entries do
  begin
    if SecondsBetween(AHang.At, mEntry.At) < TAtlasHangVerdict.cWindowMinutes * SecsPerMin then
    begin
      mRecent := mRecent + [mEntry];
    end;
  end;
  mEntry.At := AHang.At;
  mEntry.DurationMs := AHang.FeatureMs;
  mEntry.Report := AReport;
  FStates[AHang.Feature].Entries := mRecent + [mEntry];
end;

function TAtlasHangGuard.Verdict(AFeature: TAtlasFeature): TAtlasHangVerdict;
var
  mEntry: TEntry;
  mReports: TArray<string>;
begin
  Result := Default(TAtlasHangVerdict);
  Result.Feature := AFeature;
  mReports := nil;
  for mEntry in FStates[AFeature].Entries do
  begin
    Result.Durations := Result.Durations + [mEntry.DurationMs];
    Result.At := mEntry.At;
    mReports := mReports + [mEntry.Report];
  end;
  Result.Stacks := string.Join(sLineBreak + sLineBreak, mReports);
end;

procedure TAtlasHangGuard.Brake(var AVerdict: TAtlasHangVerdict);
var
  mThrottle: IAtlasThrottle;
  mLevel: Integer;
begin
  mThrottle := FHost.Throttle(AVerdict.Feature);
  if mThrottle = nil then
  begin
    Exit;
  end;
  mLevel := Max(FStates[AVerdict.Feature].Level, AVerdict.Count);
  FStates[AVerdict.Feature].Level := mLevel;
  mThrottle.Slow(mLevel);
  AVerdict.Stage := TAtlasHangStage.Braked;
  AVerdict.NormalMs := mThrottle.NormalMs;
  AVerdict.SlowMs := mThrottle.TickMs;
end;

procedure TAtlasHangGuard.SwitchOff(var AVerdict: TAtlasHangVerdict);
begin
  // Wieder eingeschaltet, läuft die Funktion im normalen Takt.
  Release(AVerdict.Feature);
  FStates[AVerdict.Feature].SwitchedOff := True;
  AVerdict.Stage := TAtlasHangStage.SwitchedOff;
  TAtlasGuard.Fuse.Trip(AVerdict.Feature);
end;

procedure TAtlasHangGuard.Loosen(AFeature: TAtlasFeature);
var
  mThrottle: IAtlasThrottle;
begin
  mThrottle := FHost.Throttle(AFeature);
  if mThrottle <> nil then
  begin
    mThrottle.Normal;
  end;
end;

procedure TAtlasHangGuard.Announce(const AVerdict: TAtlasHangVerdict);
begin
  TAtlasGuard.Log(TAtlasHangGuardTexts.LogLine(AVerdict));
  if Assigned(FHost.Judged) then
  begin
    FHost.Judged(AVerdict);
  end;
end;

procedure TAtlasHangGuard.NoteCommand(const AHang: TAtlasHang; const AReport: string);
var
  mVerdict: TAtlasHangVerdict;
begin
  mVerdict := Default(TAtlasHangVerdict);
  mVerdict.Feature := AHang.Feature;
  mVerdict.Command := True;
  mVerdict.Durations := [AHang.FeatureMs];
  mVerdict.At := AHang.At;
  mVerdict.Stacks := AReport;
  Announce(mVerdict);
end;

procedure TAtlasHangGuard.Reapply;
var
  mFeature: TAtlasFeature;
  mThrottle: IAtlasThrottle;
begin
  for mFeature in Braked do
  begin
    mThrottle := FHost.Throttle(mFeature);
    if mThrottle <> nil then
    begin
      mThrottle.Slow(FStates[mFeature].Level);
    end;
  end;
end;

procedure TAtlasHangGuard.Hang(const AHang: TAtlasHang; const AReport: string);
var
  mVerdict: TAtlasHangVerdict;
begin
  // Abgeschaltet und noch nicht wieder an: Der Hänger begann vorher und ändert nichts mehr.
  if not Counts(AHang) or TAtlasGuard.Disabled(AHang.Feature) then
  begin
    Exit;
  end;
  if AHang.Command then
  begin
    NoteCommand(AHang, AReport);
    Exit;
  end;
  if FStates[AHang.Feature].SwitchedOff then
  begin
    FStates[AHang.Feature] := Default(TState);
  end;
  Add(AHang, AReport);
  mVerdict := Verdict(AHang.Feature);
  if mVerdict.Count < TAtlasHangVerdict.cLimit then
  begin
    Brake(mVerdict);
  end
  else
  begin
    SwitchOff(mVerdict);
  end;
  Announce(mVerdict);
end;

procedure TAtlasHangGuard.Release(AFeature: TAtlasFeature);
begin
  if FStates[AFeature].Level > 0 then
  begin
    Loosen(AFeature);
  end;
  FStates[AFeature] := Default(TState);
end;

procedure TAtlasHangGuard.ReleaseAll;
var
  mFeature: TAtlasFeature;
begin
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    Release(mFeature);
  end;
end;

function TAtlasHangGuard.Braked: TAtlasFeatures;
var
  mFeature: TAtlasFeature;
begin
  Result := [];
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    if FStates[mFeature].Level > 0 then
    begin
      Include(Result, mFeature);
    end;
  end;
end;

end.
