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
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.NoSourcePopup,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.NoSource;

type
  TAtlasIdeDebugNoSource = class
  public const
    cIntervalMs = 150;
    cStackRetries = 10;
    cMaxReturns = 20;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
  private class var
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
    class procedure Say(const AText: string); static;
    /// <summary>Merkt den aktuellen Halt und startet die Prüfung über den Zeitgeber.</summary>
    class procedure Schedule; static;
    /// <summary>Liest den Aufrufstapel des aktuellen Halts (mit Wiederholungen, solange der Debugger noch nicht bereit
    /// ist) und bewertet ihn.</summary>
    class procedure Check; static;
    /// <summary>Bewertet die Rahmen: Rückkehr läuft oder Quelltext da, dann verbergen; ignorierte Unit überspringen;
    /// sonst Fenster zeigen.</summary>
    class procedure Judge(const AFrames: TAtlasDebugFrames); static;
    /// <summary>Ein Schritt von „Zurück zum eigenen Code“ ist angekommen: fertig oder weiter.</summary>
    class procedure Returned(const AFrames: TAtlasDebugFrames); static;
    /// <summary>Zeigt das Fenster mit Ort, Grund und den passenden Auswegen; AHasOwnFrame: eigener Code weiter oben im
    /// Stapel.</summary>
    class procedure Show(const AFacts: TAtlasNoSourceFacts; AHasOwnFrame: Boolean); static;
    /// <summary>Verbirgt das Fenster.</summary>
    class procedure Hide; static;
    /// <summary>Führt den gewählten Ausweg AWay aus.</summary>
    class procedure Choose(AWay: TAtlasNoSourceWay); static;
    /// <summary>Läuft bis zur Rückkehr in eigenen Code weiter.</summary>
    class procedure ReturnToOwnCode; static;
    /// <summary>Schaltet Debug-DCUs in der Debug-Konfiguration ein und baut neu, wenn die Option danach an
    /// ist.</summary>
    class procedure EnableDebugDcus; static;
    /// <summary>Lässt den Ordner des Quelltexts wählen, merkt ihn und öffnet die Datei; sonst Meldung.</summary>
    class procedure FindSource; static;
    /// <summary>Nimmt die Unit des Halts in die ignorierten Units auf und meldet es.</summary>
    class procedure Ignore; static;
    /// <summary>Baut das aktive Projekt neu und startet es bei Erfolg wieder.</summary>
    class procedure RebuildAndRun; static;
  public
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Beendet den Teil: Beobachter abmelden, Zeitgeber und Fenster freigeben.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Übernimmt die Farben des IDE-Themas in das sichtbare Fenster.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  System.Types,
  System.IOUtils,
  Vcl.FileCtrl,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Window,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.NoSourceFacts,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.StepsBar,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

const
  cDebugConfiguration = 'Debug';

{ TAtlasIdeDebugNoSource.TListener }

procedure TAtlasIdeDebugNoSource.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  // Mit „Nur eigener Code“ übernimmt #578 die Schritte; dann nur Exceptions.
  if not TAtlasDebugNoSourceSlot.Get.Watches(TAtlasDebuggerSettings.Current.DebugNoSourcePage, FReturning,
    AStop = TAtlasDebugStop.Paused, TAtlasDebuggerSettings.Current.DebugJustMyCode) then
  begin
    Exit;
  end;
  TAtlasIdeDebugNoSource.Schedule;
end;

procedure TAtlasIdeDebugNoSource.TListener.DebugResumed;
begin
  TAtlasIdeDebugNoSource.Hide;
end;

procedure TAtlasIdeDebugNoSource.TListener.DebugEnded;
begin
  FReturning := False;
  TAtlasIdeDebugNoSource.Hide;
  if FRebuild then
  begin
    FRebuild := False;
    TAtlasIdeDebugNoSource.RebuildAndRun;
  end;
end;

{ TAtlasIdeDebugNoSource }

class procedure TAtlasIdeDebugNoSource.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

class procedure TAtlasIdeDebugNoSource.Schedule;
begin
  FStop := TAtlasIdeDebugSession.StopCount;
  FRetries := 0;
  FPace.Timer.Enabled := True;
end;

class procedure TAtlasIdeDebugNoSource.Check;
var
  mThread: IOTAThread;
  mFrames: TAtlasDebugFrames;
begin
  FPace.Timer.Enabled := False;
  // Weitergelaufen oder neuer Halt: dieser Halt gilt nicht mehr.
  if FStop <> TAtlasIdeDebugSession.StopCount then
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
        TAtlasIdeDebugSources.MarkFrames(mFrames);
        Judge(mFrames);
      end;
  else
    FReturning := False;
  end;
end;

class procedure TAtlasIdeDebugNoSource.Hide;
begin
  if FPopup <> nil then
  begin
    FPopup.Dismiss;
  end;
end;

class procedure TAtlasIdeDebugNoSource.Choose(AWay: TAtlasNoSourceWay);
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

class procedure TAtlasIdeDebugNoSource.ReturnToOwnCode;
begin
  FReturning := True;
  FReturns := 1;
  Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.NoSourceReturning));
  if not TAtlasIdeDebugSession.RunMode(ormRunUntilReturn) then
  begin
    FReturning := False;
  end;
end;

class procedure TAtlasIdeDebugNoSource.EnableDebugDcus;
var
  mProject: IOTAProject;
begin
  TAtlasIdeDebugUnavailableFixes.UseDebugDcus(cDebugConfiguration, FMessage);
  mProject := GetActiveProject;
  // Abgelehnt oder nicht gesetzt: Sitzung läuft weiter.
  if (mProject = nil) or not TAtlasDebugUnavailableSlot.Get.OptionOn(
    TAtlasDebugHostSlot.Get.ConfigurationValue(mProject, cDebugConfiguration, '',
    TAtlasIdeDebugUnavailableFixes.cDebugDcusOption), False) then
  begin
    Exit;
  end;
  FRebuild := TAtlasIdeDebugUnavailableFixes.Reset(FMessage);
end;

/// <summary>Steht weiter unten im Stapel eigener Code?</summary>
class procedure TAtlasIdeDebugNoSource.Judge(const AFrames: TAtlasDebugFrames);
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
  mFacts := TAtlasIdeNoSourceFacts.Collect(AFrames[0].Header);
  if TAtlasDebugNoSourceSlot.Get.Ignored(mFacts, TAtlasDebuggerSettings.Current.DebugNoSourceIgnoredUnits) then
  begin
    Exit;
  end;
  Show(mFacts, TAtlasDebugNoSourceSlot.Get.HasOwnFrame(AFrames));
end;

class procedure TAtlasIdeDebugNoSource.Returned(const AFrames: TAtlasDebugFrames);
begin
  // „Zurück zum eigenen Code“: weiter, bis der oberste Rahmen eigener Code ist.
  if not TAtlasDebugNoSourceSlot.Get.KeepsReturning(AFrames, FReturns, cMaxReturns) then
  begin
    FReturning := False;
    Exit;
  end;
  Inc(FReturns);
  if not TAtlasIdeDebugSession.RunMode(ormRunUntilReturn) then
  begin
    FReturning := False;
  end;
end;

/// <summary>„Modul … · Adresse … · Unit …“; Unbekanntes als „unbekannt“.</summary>
function PlaceText(const AFacts: TAtlasNoSourceFacts): string;
var
  mUnknown: string;
begin
  mUnknown := TAtlasSteppingStrings.Text(TAtlasSteppingTextId.NoSourceUnknown);
  Result := TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourcePlace,
    [TAtlasDebugNoSourceSlot.Get.OrUnknown(AFacts.Place.Module,
    mUnknown), TAtlasDebugNoSourceSlot.Get.OrUnknown(AFacts.Place.Address, mUnknown)]);
  if AFacts.UnitName <> '' then
  begin
    Result := Result + ' · ' + TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceUnit, [AFacts.UnitName]);
  end;
end;

class procedure TAtlasIdeDebugNoSource.Show(const AFacts: TAtlasNoSourceFacts; AHasOwnFrame: Boolean);
var
  mReason: TAtlasNoSourceReason;
  mPoint: TPoint;
begin
  FFacts := AFacts;
  mReason := TAtlasDebugNoSourceSlot.Get.Decide(AFacts);
  if FPopup = nil then
  begin
    FPopup := TAtlasNoSourcePopup.Create(nil);
    FPopup.OnWay :=
      procedure(AWay: TAtlasNoSourceWay)
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger,
          procedure
          begin
            TAtlasIdeDebugNoSource.Choose(AWay);
          end);
      end;
    FPopup.OnIgnore :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugNoSource.Ignore);
      end;
  end;
  mPoint := TAtlasStepsBar.ActiveCorner;
  FPopup.Colors := TAtlasIdeStyle.Colors;
  FPopup.SetScaling(TAtlasPopupWindow.MonitorPPI(mPoint), 1, '', 10);
  FPopup.ShowFor(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceTitle, [AFacts.Place.Routine]),
    PlaceText(AFacts),
    TAtlasNoSourcePopup.ReasonText(mReason), TAtlasDebugNoSourceSlot.Get.WaysFor(mReason, AHasOwnFrame,
    SameText(TAtlasIdeDebugSession.LaunchConfiguration, cDebugConfiguration)),
    (AFacts.UnitName <> '') or (AFacts.Place.Module <> ''), mPoint);
end;

class procedure TAtlasIdeDebugNoSource.FindSource;
var
  mFolder, mName, mFile: string;
begin
  mName := TAtlasDebugNoSourceSlot.Get.SourceName(FFacts);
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
  TAtlasIdeNoSourceFacts.RememberFolder(mFolder);
  Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceFound, [mFolder]));
  TAtlasIdeNavigation.ShowFile(mFile);
end;

class procedure TAtlasIdeDebugNoSource.Ignore;
var
  mNext: TAtlasDebuggerValues;
  mUnit: string;
begin
  mUnit := TAtlasDebugNoSourceSlot.Get.IgnoreName(FFacts);
  if mUnit = '' then
  begin
    Exit;
  end;
  mNext := TAtlasDebuggerSettings.Stored;
  mNext.DebugNoSourceIgnoredUnits := TAtlasDebugNoSourceSlot.Get.AddIgnored(mNext.DebugNoSourceIgnoredUnits, mUnit);
  TAtlasDebuggerSettings.Update(mNext);
  Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.NoSourceIgnored, [mUnit]));
end;

class procedure TAtlasIdeDebugNoSource.RebuildAndRun;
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

class procedure TAtlasIdeDebugNoSource.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FPace = nil then
  begin
    FPace := TAtlasIdeDebugPace.Create(cIntervalMs, Check);
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugNoSource.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FPace);
  FreeAndNil(FPopup);
  TAtlasIdeNoSourceFacts.Release;
  FMessage := nil;
  FReturning := False;
  FRebuild := False;
end;

class function TAtlasIdeDebugNoSource.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugNoSource.ThemeChanged;
begin
  if (FPopup <> nil) and FPopup.IsShown then
  begin
    FPopup.Colors := TAtlasIdeStyle.Colors;
    FPopup.Invalidate;
  end;
end;

end.
