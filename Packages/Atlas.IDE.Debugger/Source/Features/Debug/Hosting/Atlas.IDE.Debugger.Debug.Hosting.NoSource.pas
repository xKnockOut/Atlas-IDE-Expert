/// <summary>Fenster „Kein Quelltext“ (#869) in der IDE: Hält der Debugger ohne Quelltext im obersten Rahmen, zeigt
/// Atlas Ort, Grund und Auswege.</summary>
/// <remarks>
/// Fenster „Kein Quelltext“ (#869) in der IDE: Hält der Debugger und hat der
/// oberste Rahmen keinen Quelltext (die IDE zeigt das CPU-Fenster), zeigt
/// Atlas oben rechts im aktiven Fenster der IDE ein kleines Fenster ohne
/// Fokus mit Routine, Modul, Adresse, Grund und Auswegen
/// (TAtlasNoSourcePopup). Das CPU-Fenster bleibt unverändert.
/// - Ist „Nur eigener Code“ (#578) an, gilt nur ein Halt durch Exception;
///   Schritte in Code ohne Quelltext übernimmt dort #578.
/// - Debug-DCUs einschalten und neu bauen: DCC_DebugDCUs in „Debug“ (mit
///   Rückfrage, TAtlasIdeDebugUnavailableFixes), Sitzung beenden, nach ihrem
///   Ende bauen und starten.
/// - Zurück zum eigenen Code: „Bis zur Rückkehr“, bis der oberste Rahmen
///   eigener Code ist (höchstens cMaxReturns-mal).
/// - Quelltext suchen …: Ordner wählen; liegt die Unit darin, merkt Atlas ihn
///   für das Projekt und öffnet die Datei.
/// - Für diese Unit nicht mehr zeigen: debug.noSourcePage.ignoredUnits.
/// Weiterlaufen und Ende der Sitzung schließen das Fenster.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.NoSource;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Pace,
  Atlas.IDE.Debugger.Debug.Hosting.NoSourcePopup,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.NoSourceFacts;

type
  TAtlasIdeDebugNoSource = class
  private
    FDebug: TAtlasDebugContext;
    FNoSourceFacts: TAtlasIdeNoSourceFacts;
  public const
    cIntervalMs = 150;
    cStackRetries = 10;
    cMaxReturns = 20;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugNoSource;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugNoSource);
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
  private
    FListener: IAtlasDebugListener;
    FPace: TAtlasIdeDebugPace;
    FPopup: TAtlasNoSourcePopup;
    FMessage: TProc<string>;
    FStop: Integer;
    FRetries: Integer;
    FReturning: Boolean;
    FReturns: Integer;
    FRebuild: Boolean;
    FFacts: TAtlasNoSourceFacts;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Merkt den aktuellen Halt und startet die Prüfung über den Zeitgeber.</summary>
    procedure Schedule;
    /// <summary>Liest den Aufrufstapel des aktuellen Halts (mit Wiederholungen, solange der Debugger noch nicht bereit
    /// ist) und bewertet ihn.</summary>
    procedure Check;
    /// <summary>Bewertet die Rahmen: Rückkehr läuft oder Quelltext da, dann verbergen; ignorierte Unit überspringen;
    /// sonst Fenster zeigen.</summary>
    procedure Judge(const AFrames: TAtlasDebugFrames);
    /// <summary>Ein Schritt von „Zurück zum eigenen Code“ ist angekommen: fertig oder weiter.</summary>
    procedure Returned(const AFrames: TAtlasDebugFrames);
    /// <summary>Zeigt das Fenster mit Ort, Grund und den passenden Auswegen; AHasOwnFrame: eigener Code weiter oben im
    /// Stapel.</summary>
    procedure Show(const AFacts: TAtlasNoSourceFacts; AHasOwnFrame: Boolean);
    /// <summary>Verbirgt das Fenster.</summary>
    procedure Hide;
    /// <summary>Führt den gewählten Ausweg AWay aus.</summary>
    procedure Choose(AWay: TAtlasNoSourceWay);
    /// <summary>Läuft bis zur Rückkehr in eigenen Code weiter.</summary>
    procedure ReturnToOwnCode;
    /// <summary>Schaltet Debug-DCUs in der Debug-Konfiguration ein und baut neu, wenn die Option danach an
    /// ist.</summary>
    procedure EnableDebugDcus;
    /// <summary>Lässt den Ordner des Quelltexts wählen, merkt ihn und öffnet die Datei; sonst Meldung.</summary>
    procedure FindSource;
    /// <summary>Nimmt die Unit des Halts in die ignorierten Units auf und meldet es.</summary>
    procedure Ignore;
    /// <summary>Baut das aktive Projekt neu und startet es bei Erfolg wieder.</summary>
    procedure RebuildAndRun;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ANoSourceFacts: TAtlasIdeNoSourceFacts);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil: Beobachter abmelden, Zeitgeber und Fenster freigeben.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Übernimmt die Farben des IDE-Themas in das sichtbare Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.Types,
  System.IOUtils,
  Vcl.FileCtrl,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Window,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.StepsBar,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.Plugin.Calls.Optional;

const
  cDebugConfiguration = 'Debug';

{ TAtlasIdeDebugNoSource.TListener }

constructor TAtlasIdeDebugNoSource.TListener.Create(AOwner: TAtlasIdeDebugNoSource);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugNoSource.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  // Mit „Nur eigener Code“ übernimmt #578 die Schritte; dann nur Exceptions.
  if not FOwner.FDebug.StopLogic.NoSource.Watches(TAtlasDebuggerSettings.Current.DebugNoSourcePage, FOwner.FReturning,
    AStop = TAtlasDebugStop.Paused, TAtlasDebuggerSettings.Current.DebugJustMyCode) then
  begin
    Exit;
  end;
  FOwner.Schedule;
end;

procedure TAtlasIdeDebugNoSource.TListener.DebugResumed;
begin
  FOwner.Hide;
end;

procedure TAtlasIdeDebugNoSource.TListener.DebugEnded;
begin
  FOwner.FReturning := False;
  FOwner.Hide;
  if FOwner.FRebuild then
  begin
    FOwner.FRebuild := False;
    FOwner.RebuildAndRun;
  end;
end;

{ TAtlasIdeDebugNoSource }

constructor TAtlasIdeDebugNoSource.Create(ADebug: TAtlasDebugContext; ANoSourceFacts: TAtlasIdeNoSourceFacts);
begin
  inherited Create;
  FDebug := ADebug;
  FNoSourceFacts := ANoSourceFacts;
end;

procedure TAtlasIdeDebugNoSource.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

procedure TAtlasIdeDebugNoSource.Schedule;
begin
  FStop := FDebug.Session.StopCount;
  FRetries := 0;
  FPace.Timer.Enabled := True;
end;

procedure TAtlasIdeDebugNoSource.Check;
var
  mThread: IOTAThread;
  mFrames: TAtlasDebugFrames;
begin
  FPace.Timer.Enabled := False;
  // Weitergelaufen oder neuer Halt: dieser Halt gilt nicht mehr.
  if FStop <> FDebug.Session.StopCount then
  begin
    Exit;
  end;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    FReturning := False;
    Exit;
  end;
  case TAtlasIdeDebugSession.ReadStack(mThread, cAtlasDebugMaxFrames, mFrames) of
    TAtlasDebugStackRead.Wait:
      begin
        Inc(FRetries);
        FPace.Timer.Enabled := FRetries <= cStackRetries;
        // Aufgegeben: „Zurück zum eigenen Code“ endet hier, sonst liefe das Programm nach einem späteren Halt weiter.
        FReturning := FReturning and FPace.Timer.Enabled;
      end;
    TAtlasDebugStackRead.Ready:
      begin
        FDebug.Sources.MarkFrames(mFrames);
        Judge(mFrames);
      end;
  else
    FReturning := False;
  end;
end;

procedure TAtlasIdeDebugNoSource.Hide;
begin
  if FPopup <> nil then
  begin
    FPopup.Dismiss;
  end;
end;

procedure TAtlasIdeDebugNoSource.Choose(AWay: TAtlasNoSourceWay);
begin
  case AWay of
    TAtlasNoSourceWay.EnableDebugDcus:
      EnableDebugDcus;
    TAtlasNoSourceWay.ReturnToOwnCode:
      ReturnToOwnCode;
    TAtlasNoSourceWay.FindSource:
      FindSource;
    TAtlasNoSourceWay.KeepCpu:
      ;
  end;
end;

procedure TAtlasIdeDebugNoSource.ReturnToOwnCode;
begin
  FReturning := True;
  FReturns := 1;
  Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.NoSourceReturning));
  if not FDebug.Session.RunMode(ormRunUntilReturn) then
  begin
    FReturning := False;
  end;
end;

procedure TAtlasIdeDebugNoSource.EnableDebugDcus;
var
  mProject: IOTAProject;
begin
  FDebug.UnavailableFixes.UseDebugDcus(cDebugConfiguration, FMessage);
  mProject := GetActiveProject;
  // Abgelehnt oder nicht gesetzt: Sitzung läuft weiter.
  if (mProject = nil) or not FDebug.ValueLogic.Unavailable.OptionOn(
    FDebug.Host.ConfigurationValue(mProject, cDebugConfiguration, '',
    TAtlasIdeDebugUnavailableFixes.cDebugDcusOption), False) then
  begin
    Exit;
  end;
  FRebuild := TAtlasIdeDebugUnavailableFixes.Reset(FMessage);
end;

/// <summary>Steht weiter unten im Stapel eigener Code?</summary>
procedure TAtlasIdeDebugNoSource.Judge(const AFrames: TAtlasDebugFrames);
var
  mFacts: TAtlasNoSourceFacts;
begin
  if (Length(AFrames) = 0) or FReturning then
  begin
    Returned(AFrames);
    Exit;
  end;
  if AFrames[0].HasSource then
  begin
    Hide;
    Exit;
  end;
  mFacts := FNoSourceFacts.Collect(AFrames[0].Header);
  if FDebug.StopLogic.NoSource.Ignored(mFacts, TAtlasDebuggerSettings.Current.DebugNoSourceIgnoredUnits) then
  begin
    Exit;
  end;
  Show(mFacts, FDebug.StopLogic.NoSource.HasOwnFrame(AFrames));
end;

procedure TAtlasIdeDebugNoSource.Returned(const AFrames: TAtlasDebugFrames);
begin
  // „Zurück zum eigenen Code“: weiter, bis der oberste Rahmen eigener Code ist.
  if not FDebug.StopLogic.NoSource.KeepsReturning(AFrames, FReturns, cMaxReturns) then
  begin
    FReturning := False;
    Exit;
  end;
  Inc(FReturns);
  if not FDebug.Session.RunMode(ormRunUntilReturn) then
  begin
    FReturning := False;
  end;
end;

/// <summary>„Modul … · Adresse … · Unit …“; Unbekanntes als „unbekannt“.</summary>
function PlaceText(ADebug: TAtlasDebugContext; const AFacts: TAtlasNoSourceFacts): string;
var
  mUnknown: string;
begin
  mUnknown := TAtlasSteppingStrings.Text(TAtlasSteppingTextId.NoSourceUnknown);
  Result := TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourcePlace,
    [ADebug.StopLogic.NoSource.OrUnknown(AFacts.Place.Module,
    mUnknown), ADebug.StopLogic.NoSource.OrUnknown(AFacts.Place.Address, mUnknown)]);
  if AFacts.UnitName <> '' then
  begin
    Result := Result + ' · ' + TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceUnit, [AFacts.UnitName]);
  end;
end;

{ TAtlasIdeDebugNoSource }

procedure TAtlasIdeDebugNoSource.Show(const AFacts: TAtlasNoSourceFacts; AHasOwnFrame: Boolean);
var
  mReason: TAtlasNoSourceReason;
  mPoint: TPoint;
begin
  FFacts := AFacts;
  mReason := FDebug.StopLogic.NoSource.Decide(AFacts);
  if FPopup = nil then
  begin
    FPopup := TAtlasNoSourcePopup.Create(nil);
    FPopup.OnWay :=
      procedure(AWay: TAtlasNoSourceWay)
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            Choose(AWay);
          end);
      end;
    FPopup.OnIgnore :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger, Ignore);
      end;
  end;
  mPoint := TAtlasStepsBar.ActiveCorner;
  FPopup.Colors := TAtlasIdeStyle.Colors;
  FPopup.SetScaling(TAtlasAreaMonitor.PPIAt(mPoint), 1, '', 10);
  FPopup.ShowFor(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceTitle, [AFacts.Place.Routine]),
    PlaceText(FDebug, AFacts),
    TAtlasNoSourcePopup.ReasonText(mReason), FDebug.StopLogic.NoSource.WaysFor(mReason, AHasOwnFrame,
    SameText(FDebug.Session.Launch.Configuration, cDebugConfiguration)),
    (AFacts.UnitName <> '') or (AFacts.Place.Module <> ''), mPoint);
end;

procedure TAtlasIdeDebugNoSource.FindSource;
var
  mFolder, mName, mFile: string;
begin
  mName := FDebug.StopLogic.NoSource.SourceName(FFacts);
  mFolder := ExtractFileDir(FFacts.PasPath);
  if not SelectDirectory(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceFindTitle, [mName]), '', mFolder) then
  begin
    Exit;
  end;
  mFile := TPath.Combine(mFolder, mName);
  if (FFacts.UnitName = '') or not FileExists(mFile) then
  begin
    Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceNotFound, [mName, mFolder]));
    Exit;
  end;
  FNoSourceFacts.RememberFolder(mFolder);
  Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceFound, [mFolder]));
  TAtlasIdeNavigation.ShowFile(mFile);
end;

procedure TAtlasIdeDebugNoSource.Ignore;
var
  mNext: TAtlasDebuggerValues;
  mUnit: string;
begin
  mUnit := FDebug.StopLogic.NoSource.IgnoreName(FFacts);
  if mUnit = '' then
  begin
    Exit;
  end;
  mNext := TAtlasDebuggerSettings.Stored;
  mNext.DebugNoSourceIgnoredUnits := FDebug.StopLogic.NoSource.AddIgnored(mNext.DebugNoSourceIgnoredUnits, mUnit);
  TAtlasDebuggerSettings.Update(mNext);
  Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceIgnored, [mUnit]));
end;

procedure TAtlasIdeDebugNoSource.RebuildAndRun;
var
  mProject: IOTAProject;
begin
  mProject := GetActiveProject;
  if (mProject = nil) or (mProject.ProjectBuilder = nil) then
  begin
    Exit;
  end;
  if mProject.ProjectBuilder.BuildProject(cmOTABuild, True, True) then
  begin
    TAtlasIdeDebugUnavailableFixes.Run(FMessage);
  end;
end;

procedure TAtlasIdeDebugNoSource.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FPace = nil then
  begin
    FPace := TAtlasIdeDebugPace.Create(cIntervalMs, Check);
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugNoSource.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FPace);
  FreeAndNil(FPopup);
  FNoSourceFacts.Release;
  FMessage := nil;
  FReturning := False;
  FRebuild := False;
end;

function TAtlasIdeDebugNoSource.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugNoSource.ThemeChanged;
begin
  if (FPopup <> nil) and FPopup.IsShown then
  begin
    FPopup.Colors := TAtlasIdeStyle.Colors;
    FPopup.Invalidate;
  end;
end;

end.
