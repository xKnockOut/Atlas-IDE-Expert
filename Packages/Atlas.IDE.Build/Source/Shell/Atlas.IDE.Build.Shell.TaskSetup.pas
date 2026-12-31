/// <summary>Projektaufgaben einrichten in der IDE: verbindet den Kern mit Platte, Projektgruppe und Dialog.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298) in der IDE: verbindet den Kern (Atlas.IDE.Build.Tasks.Providers.Setup, ohne VCL)
/// mit der Platte, der Projektgruppe der IDE und dem Dialog (Atlas.IDE.Build.Tasks.Hosting.SetupDialog).
/// - Offered: Gibt es für das Projekt noch keine Aufgabe, die Suche aber Vorschläge? Die Willkommensseite fragt bei
///   jedem Neuaufbau; gemerkt wird die Antwort in Atlas.IDE.Build.Tasks.Providers.SetupOffer. Sie gilt
///   nur bei taskRunner.suggestSetup.
/// - Run: Dialog zeigen, die gewählten Aufgaben in die atlas.json schreiben und das Ergebnis in der Meldungsansicht
///   (Gruppe Atlas) melden.
/// Den Dateizugriff samt Kodierung übernimmt Atlas.IDE.Build.Tasks.Providers.SetupDisk. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskSetup;

interface

type
  TAtlasBuildShellTaskSetup = class
  public
    /// <summary>Hat AProject keine Projektaufgabe und fände die Suche Vorschläge (und ist die Einrichtung
    /// angeboten)?</summary>
    class function Offered(const AProject: string): Boolean; static;
    /// <summary>Dialog für AProject zeigen; False mit Grund, wenn er nicht geöffnet werden konnte (kein Projekt,
    /// Aufgaben aus, nichts gefunden). Abbrechen im Dialog ist kein Fehler.</summary>
    class function Run(const AProject: string; out AReason: string): Boolean; static;
    /// <summary>Gemerkte Antworten von Offered verwerfen (nach dem Schreiben).</summary>
    class procedure Forget; static;
    /// <summary>Speicher der Antworten freigeben (Ende des Teils Tasks).</summary>
    class procedure Stop; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Providers.Setup,
  Atlas.IDE.Build.Tasks.Providers.SetupDisk,
  Atlas.IDE.Build.Tasks.Providers.SetupOffer,
  Atlas.IDE.Build.Tasks.Hosting.SetupTexts,
  Atlas.IDE.Build.Tasks.Hosting.SetupDialog,
  Atlas.IDE.Build.Shell.Tasks;

var
  /// <summary>Gemerkte Antworten von Offered; nil, solange keine gebraucht wurde.</summary>
  GOffer: IAtlasTaskSetupOffer;

{ Hilfen }

/// <summary>Läuft der Läufer der Projektaufgaben (Teil Tasks an, tasks.enabled)?</summary>
function TasksAvailable: Boolean;
begin
  Result := TAtlasSettings.Current.TasksEnabled and (TAtlasBuildShellTasks.Current <> nil);
end;

function ScanOf(const ASetup: IAtlasTaskSetup; const AProject: string;
  const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan;
begin
  Result := ASetup.Scan(AProject, TAtlasIdeFiles.GroupOfProject(AProject),
    TAtlasBuildShellTasks.Current.TaskNamesOf(AProject), AFiles);
end;

/// <summary>Findet die Suche für AProject Vorschläge und gibt es noch keine Aufgabe? Ein Fehler zählt als nein.
/// </summary>
function ComputeOffered(const AProject: string): Boolean;
var
  mValue: Boolean;
begin
  mValue := False;
  TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    var
      mDisk: IAtlasTaskSetupDisk;
      mSetup: IAtlasTaskSetup;
    begin
      mSetup := TAtlasTaskSetup.Create;
      mDisk := TAtlasTaskSetupDisk.Create;
      mValue := mSetup.Offered(ScanOf(mSetup, AProject, mDisk.Files));
    end);
  Result := mValue;
end;

/// <summary>Speicher der Antworten von Offered; entsteht beim ersten Aufruf.</summary>
function Offer: IAtlasTaskSetupOffer;
var
  mHost: TAtlasTaskSetupOfferHost;
begin
  if GOffer = nil then
  begin
    mHost := Default(TAtlasTaskSetupOfferHost);
    mHost.Compute :=
      function(AProject: string): Boolean
      begin
        Result := ComputeOffered(AProject);
      end;
    mHost.Clock :=
      function: UInt64
      begin
        Result := TThread.GetTickCount64;
      end;
    GOffer := TAtlasTaskSetupOffer.Create(mHost);
  end;
  Result := GOffer;
end;

{ TAtlasBuildShellTaskSetup }

class function TAtlasBuildShellTaskSetup.Offered(const AProject: string): Boolean;
begin
  Result := False;
  if (AProject = '') or not TasksAvailable or not TAtlasSettings.Current.TasksSuggestSetup then
  begin
    Exit;
  end;
  Result := Offer.Offered(AProject);
end;

class function TAtlasBuildShellTaskSetup.Run(const AProject: string; out AReason: string): Boolean;
var
  mDisk: IAtlasTaskSetupDisk;
  mFiles: TAtlasTaskSetupFiles;
  mPlan: TAtlasTaskSetupPlan;
  mSetup: IAtlasTaskSetup;
  mModel: IAtlasTaskSetupModel;
  mResult: TAtlasTaskSetupResult;
  mWritten: Boolean;
begin
  AReason := '';
  if AProject = '' then
  begin
    AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.NoProject);
    Exit(False);
  end;
  if not TasksAvailable then
  begin
    AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.TasksOff);
    Exit(False);
  end;
  mWritten := False;
  mResult := Default(TAtlasTaskSetupResult);
  mSetup := TAtlasTaskSetup.Create;
  mDisk := TAtlasTaskSetupDisk.Create;
  mFiles := mDisk.Files;
  mPlan := ScanOf(mSetup, AProject, mFiles);
  if Length(mPlan.Candidates) = 0 then
  begin
    AReason := TAtlasTaskSetupTexts.Fmt(TAtlasTaskSetupTextId.NoCandidates, [mPlan.Root]);
    Exit(False);
  end;
  if mPlan.NewCount = 0 then
  begin
    AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.NothingNew);
    Exit(False);
  end;
  mModel := mSetup.NewModel(mPlan);
  if TAtlasTaskSetupDialog.Execute(mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, mSetup),
    TAtlasTaskSetupTexts.Fmt(TAtlasTaskSetupTextId.Title, [ExtractFileName(mPlan.Targets[0].Beside)]),
    TAtlasTaskSetupTexts.FoundIn(mSetup.Locations(mPlan.Candidates))) then
  begin
    mResult := mSetup.Apply(mPlan, mModel.Target, mModel.Selected, mModel.BeforeBuildWarn, mFiles);
    mWritten := True;
  end;
  Result := True;
  if mWritten then
  begin
    Forget;
    TAtlasBuildShellTasks.Announce(TAtlasTaskSetupTexts.ResultLine(mResult), not mResult.Succeeded);
  end;
end;

class procedure TAtlasBuildShellTaskSetup.Forget;
begin
  if GOffer <> nil then
  begin
    GOffer.Forget;
  end;
end;

class procedure TAtlasBuildShellTaskSetup.Stop;
begin
  GOffer := nil;
end;

end.
