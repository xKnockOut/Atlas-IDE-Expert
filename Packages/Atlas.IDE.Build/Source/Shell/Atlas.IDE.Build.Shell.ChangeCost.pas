/// <summary>Kosten der tatsächlichen Änderung in der IDE: Verfolger, Serverbefehl beim Speichern und
/// Statusfeld.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung (#2636) in der IDE: setzt den Verfolger
/// (Atlas.IDE.Build.ChangeCost.Providers.Tracking) mit allem zusammen, was nur die IDE und Base wissen:
/// - Speichern einer Quelldatei (.pas, .dpr, .dpk) fragt den Server (atlas.interfaceChange, nebenläufig zu anderen
///   Befehlen, im Hintergrund) nach Fingerabdruck und Neuübersetzungsmenge; die Antwort setzt das Statusfeld
///   „Neu übersetzen: n Units (~s)“.
/// - Beendeter Build (Hörer auf beendete Compilerläufe, auf nach dem Lauf verschoben): Der Verfolger setzt die
///   Baselines neu, das Feld verschwindet; ein erfolgreicher Build mit Dauer wird als Messung gemerkt. Neu
///   übersetzte Units zählt die Shell an den .dcu-Dateien im Ausgabeordner, die während des Laufs entstanden.
/// - Messungen liegen in %LOCALAPPDATA%\Atlas\change-cost.json.
/// Die Einstellung build.interfaceChangeCost schaltet den Teil ein und aus. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ChangeCost;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellChangeCost = class
  public
    /// <summary>Verfolger anlegen und den Hörer anmelden; AScope bindet Hörer und Serverantworten an das Modul.
    /// </summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen, Feld entfernen, Messungen sichern und den Verfolger freigeben.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Verfolger angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Datei gespeichert (voller Pfad): bei einer Quelldatei den Server nach den Kosten fragen.</summary>
    class procedure FileSaved(const AFileName: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.ChangeCost.Contract,
  Atlas.IDE.Build.ChangeCost.Hosting.Texts,
  Atlas.IDE.Build.ChangeCost.Providers.Tracking,
  Atlas.IDE.Build.Shell.InternalActions,
  Atlas.Text.AppData;

const
  cStatusId = 'atlas.changeCost';
  cCommand = 'atlas.interfaceChange';
  cTimeoutMs = 20000;
  cProtocolName = 'Kosten einer Änderung'; // german-ok Protokoll
  /// <summary>Spielraum für den Start des Laufs, wenn .dcu-Dateien dem Lauf zugerechnet werden.</summary>
  cSlackMs = 3000;
  cSourceExtensions: array[0..2] of string = ('.pas', '.dpr', '.dpk');

var
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;
  GTracker: IAtlasChangeCostTracker;

function MeasureFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'change-cost.json');
end;

procedure SaveMeasures;
begin
  if GTracker = nil then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(MeasureFile, GTracker.MeasuresJson);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

procedure LoadMeasures;
var
  mText: string;
begin
  if TAtlasDataFile.TryRead(MeasureFile, mText) then
  begin
    GTracker.LoadMeasures(mText);
  end;
end;

procedure ShowHint;
var
  mText, mTooltip: string;
begin
  if GTracker = nil then
  begin
    Exit;
  end;
  TAtlasChangeCostStrings.Compose(GTracker.Hint, mText, mTooltip);
  if mText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId, mText, mTooltip,
    procedure(APoint: TPoint)
    begin
      TAtlasIdeHost.Message(mTooltip);
    end);
end;

function IsSource(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), cSourceExtensions);
end;

/// <summary>Neu übersetzte Units: .dcu-Dateien im Ausgabeordner, die seit dem Start des Laufs geschrieben wurden.
/// </summary>
function CountRecompiled(const AProject: TAtlasCompileProject; ADurationMs: Int64): Integer;
var
  mFile: string;
  mSince: TDateTime;
begin
  Result := 0;
  mSince := IncMilliSecond(Now, -(ADurationMs + cSlackMs));
  for mFile in TAtlasBuildShellInternalActions.ListDcus(AProject, '') do
  begin
    if TFile.GetLastWriteTime(mFile) >= mSince then
    begin
      Inc(Result);
    end;
  end;
end;

function RunLength(const AProject: TAtlasCompileProject): Int64;
begin
  Result := AProject.DurationMs;
  if Result <= 0 then
  begin
    Result := AProject.GroupDurationMs;
  end;
end;

procedure Finished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean);
var
  mDuration: Int64;
  mUnits: Integer;
begin
  if GTracker = nil then
  begin
    Exit;
  end;
  // Hintergrundprüfungen (#548) sind kein Build; Bereinigen und Linken übersetzen nichts.
  if AProject.Background or not (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    Exit;
  end;
  if ASucceeded then
  begin
    mDuration := RunLength(AProject);
    mUnits := CountRecompiled(AProject, mDuration);
    GTracker.BuildFinished(mDuration, mUnits);
    SaveMeasures;
  end;
  ShowHint;
end;

{ TAtlasBuildShellChangeCost }

class procedure TAtlasBuildShellChangeCost.Start(const AScope: IAtlasModuleScope);
var
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  GScope := AScope;
  GTracker := TAtlasChangeCostTracker.Create;
  LoadMeasures;
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := Finished;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellChangeCost.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
  SaveMeasures;
  GTracker := nil;
  GScope := nil;
end;

class function TAtlasBuildShellChangeCost.Started: Boolean;
begin
  Result := GTracker <> nil;
end;

class procedure TAtlasBuildShellChangeCost.FileSaved(const AFileName: string);
var
  mUri: string;
begin
  if (GTracker = nil) or not IsSource(AFileName) or (TAtlasIdeHost.ActiveSession = nil) then
  begin
    Exit;
  end;
  mUri := TLspSession.PathToUri(AFileName);
  TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand, '[' + GTracker.Request(mUri) + ']',
    cTimeoutMs,
    procedure(AReply: string)
    begin
      if (GTracker <> nil) and GTracker.Apply(AReply) then
      begin
        ShowHint;
      end;
    end);
end;

end.
