/// <summary>SDK und Bereitstellung vor dem Bauen prüfen: zwei Schritte der Build-Pipeline vor dem Compile, ohne VCL und
/// Open Tools API.</summary>
/// <remarks>
/// SDK und Bereitstellung vor dem Bauen prüfen (#2659), ohne VCL und Open Tools API: zwei Schritte der Build-Pipeline,
/// die vor dem Compile laufen (Teilnehmer der Compile-Ereignisse #527). Was die IDE über SDKs, Bereitstellung und
/// Ausgabeordner sagt und was der Server an Bibliotheken liest, reicht die IDE-Schicht herein (Hosting:
/// Atlas.IDE.BuildPipeline.Pipeline.Hosting.Delivery); hier liegen Entscheidung und Prüfungen, testbar mit gefälschten
/// Angaben.
/// - SDK (buildPipeline.sdkCheck): Für Plattformen außer Win32 und Win64 meldet die Prüfung ein fehlendes SDK, ein dem
///   Profil nicht zugeordnetes und Pfade des SDKs, die es nicht gibt. Weiß die IDE nichts (Starter-Edition), gibt es
///   keinen Befund. Mit build.gate = block bricht ein Befund den Build ab.
/// - Bereitstellung (buildPipeline.deploymentCheck = off, warn, block): Bibliotheken, die der Quelltext zur Laufzeit
///   lädt, und Pflichtdateien aus deployment.required (der Server liest sie, nur Literale) gegen die Bereitstellung des
///   Projekts. Plattformen mit Bereitstellung (alle außer Windows) prüft der Schritt vor dem Bauen gegen deren Liste
///   (Dateiname, Groß-/Kleinschreibung egal; "sqlite3" passt auf "sqlite3.dll", "libfoo.so.1" auf "libfoo.so"); unter
///   Windows prüft er nach erfolgreichem Bauen den Ordner neben der EXE, wo es nichts mehr abzubrechen gibt (nur
///   Meldung).
/// - Wie der Release-Wächter (#533): Mit block bricht ein Befund den Build ab; einmal übersteuern (#2639) über
///   Erlaubnis (Grants) und Frage nach dem Abbruch (OnBlocked, Quelle Delivery), ohne build.gateOverride läuft ein
///   zweiter Build mit denselben Befunden binnen 10 s (TAtlasGateRepeat). Aufträge ohne Benutzer werden blockiert, ohne
///   dass gefragt wird.
/// - Läuft nie für Hintergrundprüfungen (#548), Syntaxprüfung und Clean.
/// - Regel-IDs: delivery-sdk, delivery-files (cRules).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Delivery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride;

type
  /// <summary>Einstellungen eines der beiden Schritte, aus den Plugin-Einstellungen zusammengesetzt.</summary>
  TAtlasDeliverySettings = record
    /// <summary>Der Schritt läuft: buildPipeline.sdkCheck an bzw. buildPipeline.deploymentCheck nicht off.</summary>
    Enabled: Boolean;
    /// <summary>Stufe des Schritts: bei SDK build.gate (nach Branch), bei Bereitstellung deploymentCheck.</summary>
    Gate: TAtlasBuildGate;
    /// <summary>Woher die Stufe kommt: build.gate, die Zuordnung nach Branch (#2634) oder deploymentCheck.</summary>
    Level: TAtlasGateLevel;
    /// <summary>build.gateOverride (#2639): Ein blockierter Build wird nach dem Abbruch zur Frage.</summary>
    OverrideOffered: Boolean;
    /// <summary>SDK-Schritt: AEnabled = buildPipeline.sdkCheck, ALevel = die Stufe von build.gate für das Projekt.
    /// </summary>
    class function ForSdk(AEnabled: Boolean; const ALevel: TAtlasGateLevel; AOverride: Boolean): TAtlasDeliverySettings;
      static;
    /// <summary>Bereitstellungsschritt: ACheck = buildPipeline.deploymentCheck (off, warn, block).</summary>
    class function ForFiles(const ACheck: string; AOverride: Boolean): TAtlasDeliverySettings; static;
  end;

  /// <summary>Gibt es die Datei? Windows-Pfad mit Ordner.</summary>
  TAtlasDeliveryExistsFunc = reference to function(const APath: string): Boolean;

  TAtlasDelivery = class
  public const
    cRules: array[TAtlasDeliveryPart] of string = ('delivery-sdk', 'delivery-files');
    /// <summary>Anfang aller Windows-Plattformen (Win32, Win64); sie brauchen kein SDK und keine Bereitstellung.
    /// </summary>
    cWindowsPrefix = 'Win';
    cLibraryExtension = '.dll';
    cWindowsSeparator = '\';
  public
    /// <summary>Ist APlatform eine Windows-Plattform (Win32, Win64 …)?</summary>
    class function IsWindows(const APlatform: string): Boolean; static;
    /// <summary>Braucht die Plattform ein SDK? Jede außer Windows; ohne Plattform nein.</summary>
    class function NeedsSdk(const APlatform: string): Boolean; static;
    /// <summary>Läuft ein Schritt vor dem Bauen? Beide für die Plattformen mit SDK und Bereitstellung (alle außer
    /// Windows).</summary>
    class function RunsBefore(const APlatform: string): Boolean; static;
    /// <summary>Läuft der Schritt nach dem Bauen? Die Bereitstellungsprüfung unter Windows.</summary>
    class function RunsAfter(APart: TAtlasDeliveryPart; const APlatform: string): Boolean; static;
    /// <summary>Kommt der Lauf für AProject in Frage? Schritt eingeschaltet, make oder build, keine
    /// Hintergrundprüfung.</summary>
    class function Applies(const ASettings: TAtlasDeliverySettings; const AProject: TAtlasCompileProject): Boolean;
      static;
    /// <summary>Steht die Datei AName (Name oder Pfad) in der Liste der Bereitstellung?</summary>
    class function IsDeployed(const AName: string; const ADeployed: TArray<string>): Boolean; static;
    /// <summary>Befunde zum SDK: fehlt, ist dem Projekt nicht zugeordnet oder sein Pfad fehlt; leer, wenn die Plattform
    /// keins braucht oder die IDE nichts darüber weiß.</summary>
    class function EvaluateSdk(const AInput: TAtlasDeliveryInput): TAtlasDeliveryFindings; static;
    /// <summary>Fehlende Dateien: bei HasDeployment gegen die Liste der Bereitstellung, sonst mit OutputFolder gegen
    /// den Ordner (AExists nil: nicht bestimmbar). Jede Datei höchstens einmal, mit ihrer ersten Fundstelle.</summary>
    class function EvaluateFiles(const AInput: TAtlasDeliveryInput; const AExists: TAtlasDeliveryExistsFunc):
      TAtlasDeliveryFindings; static;
    /// <summary>Befunde des Teils APart: SDK (EvaluateSdk) oder Dateien der Bereitstellung (EvaluateFiles).</summary>
    class function Evaluate(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput;
      const AExists: TAtlasDeliveryExistsFunc): TAtlasDeliveryFindings; static;
    /// <summary>Schlüssel der Befunde: derselbe Befund zweimal ergibt denselben Schlüssel.</summary>
    class function FindingsKey(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput;
      const AFindings: TAtlasDeliveryFindings): string; static;
  end;

  /// <summary>Einstellungen für AProject; die Stufe des SDK-Schritts hängt vom Branch der Arbeitskopie ab.</summary>
  TAtlasDeliverySettingsFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasDeliverySettings;
  /// <summary>Angaben zum Lauf aus der IDE bzw. vom Server; False, wenn nicht lesbar (dann keine Prüfung).</summary>
  TAtlasDeliveryReadFunc = reference to function(const AProject: TAtlasCompileProject; APart: TAtlasDeliveryPart;
    out AInput: TAtlasDeliveryInput): Boolean;
  /// <summary>Meldet das Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch. AAsking: Atlas
  /// fragt nach dem Abbruch (#2639), die Meldung nennt dann nicht das Übergehen binnen 10 s.</summary>
  TAtlasDeliveryReportFunc = reference to function(const AProject: TAtlasCompileProject;
    const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
  /// <summary>Schritt für die Schrittübersicht (#2302); ARan = False: ein Teilnehmer davor hat abgebrochen.</summary>
  TAtlasDeliveryStepFunc = reference to function(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
    ARan: Boolean): TAtlasBuildStep;
  /// <summary>Hängt den Schritt an den Ablauf des gerade beendeten Builds.</summary>
  TAtlasDeliveryAddStepProc = reference to procedure(const AProject: TAtlasCompileProject;
    const AStep: TAtlasBuildStep);

  /// <summary>Teilnehmer an den Compile-Ereignissen (#527) für einen der beiden Schritte.</summary>
  TAtlasDeliveryParticipant = class(TAtlasCompileParticipant)
  private
    FPart: TAtlasDeliveryPart;
    FSettings: TAtlasDeliverySettingsFunc;
    FRead: TAtlasDeliveryReadFunc;
    FReport: TAtlasDeliveryReportFunc;
    FExists: TAtlasDeliveryExistsFunc;
    FClock: TAtlasClockFunc;
    FStep: TAtlasDeliveryStepFunc;
    FAddStep: TAtlasDeliveryAddStepProc;
    /// <summary>Ergebnis des letzten Laufs und ob er den Schritt betraf (#2302).</summary>
    FInfo: TAtlasDeliveryRunInfo;
    FInfoApplies: Boolean;
    FInfoLevel: TAtlasGateLevel;
    FRepeat: TAtlasGateRepeat;
    FGrants: TAtlasGateOverrideGrants;
    FOnBlocked: TAtlasGateOverrideAskProc;
    FTicket: TAtlasGateOverrideTicket;
    function OutcomeOf(const AProject: TAtlasCompileProject; const ASettings: TAtlasDeliverySettings;
      const AInput: TAtlasDeliveryInput; const AFindings: TAtlasDeliveryFindings): TAtlasDeliveryOutcome;
    /// <summary>Erlaubnis zum einmaligen Übersteuern für AProject zurücknehmen (nach Abbruch oder Ende des
    /// Builds).</summary>
    procedure Revoke(const AProject: TAtlasCompileProject);
    procedure CheckAfterBuild(const AProject: TAtlasCompileProject);
  public
    /// <summary>AExists und AClock nil = Dateisystem bzw. Uhr des Systems.</summary>
    constructor Create(APart: TAtlasDeliveryPart; const ASettings: TAtlasDeliverySettingsFunc;
      const ARead: TAtlasDeliveryReadFunc; const AReport: TAtlasDeliveryReportFunc;
      const AExists: TAtlasDeliveryExistsFunc; const AClock: TAtlasClockFunc);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Wer den Schritt der Schrittübersicht baut (Texte, Hosting); ohne ihn meldet der Teilnehmer keinen.
    /// </summary>
    property OnStep: TAtlasDeliveryStepFunc read FStep write FStep;
    /// <summary>Wer den Schritt nach dem Bauen an den Ablauf hängt (Windows); ohne ihn bleibt es bei der Meldung.
    /// </summary>
    property OnAddStep: TAtlasDeliveryAddStepProc read FAddStep write FAddStep;
    /// <summary>Erlaubnisse zum einmaligen Übersteuern (#2639); gehören dem Aufrufer. Ohne sie gibt es keine.
    /// </summary>
    property Grants: TAtlasGateOverrideGrants read FGrants write FGrants;
    /// <summary>Wer die Frage „Build blockiert“ stellt, sobald die IDE den Abbruch gemeldet hat (#2639).</summary>
    property OnBlocked: TAtlasGateOverrideAskProc read FOnBlocked write FOnBlocked;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.LibraryNames,
  Atlas.Text.PathKeys;

{ TAtlasDeliverySettings }

class function TAtlasDeliverySettings.ForSdk(AEnabled: Boolean; const ALevel: TAtlasGateLevel;
  AOverride: Boolean): TAtlasDeliverySettings;
begin
  Result := Default(TAtlasDeliverySettings);
  Result.Enabled := AEnabled;
  Result.Gate := ALevel.Gate;
  Result.Level := ALevel;
  Result.OverrideOffered := AOverride;
end;

class function TAtlasDeliverySettings.ForFiles(const ACheck: string; AOverride: Boolean): TAtlasDeliverySettings;
begin
  Result := Default(TAtlasDeliverySettings);
  Result.Gate := TAtlasBuildPipelineSettings.GateOf(ACheck);
  Result.Enabled := Result.Gate <> TAtlasBuildGate.Off;
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Result.Gate);
  Result.OverrideOffered := AOverride;
end;

{ TAtlasDelivery }

class function TAtlasDelivery.IsWindows(const APlatform: string): Boolean;
begin
  Result := StartsText(cWindowsPrefix, APlatform);
end;

class function TAtlasDelivery.NeedsSdk(const APlatform: string): Boolean;
begin
  Result := (APlatform <> '') and not IsWindows(APlatform);
end;

class function TAtlasDelivery.RunsBefore(const APlatform: string): Boolean;
begin
  Result := NeedsSdk(APlatform);
end;

class function TAtlasDelivery.RunsAfter(APart: TAtlasDeliveryPart; const APlatform: string): Boolean;
begin
  Result := (APart = TAtlasDeliveryPart.Files) and IsWindows(APlatform);
end;

class function TAtlasDelivery.Applies(const ASettings: TAtlasDeliverySettings;
  const AProject: TAtlasCompileProject): Boolean;
begin
  Result := ASettings.Enabled and not AProject.Background and (AProject.FileName <> '') and
    ((AProject.Kind = TAtlasCompileKind.Make) or (AProject.Kind = TAtlasCompileKind.Build));
end;

class function TAtlasDelivery.IsDeployed(const AName: string; const ADeployed: TArray<string>): Boolean;
var
  mDeployed: string;
begin
  Result := False;
  for mDeployed in ADeployed do
  begin
    if TTextLibraryNames.Same(AName, mDeployed) then
    begin
      Exit(True);
    end;
  end;
end;

function SdkFinding(AIssue: TAtlasDeliveryIssue; const AInput: TAtlasDeliveryInput;
  const AValue: string): TAtlasDeliveryFinding;
begin
  Result := Default(TAtlasDeliveryFinding);
  Result.Issue := AIssue;
  Result.Rule := TAtlasDelivery.cRules[TAtlasDeliveryPart.Sdk];
  Result.Platform := AInput.Platform;
  Result.Value := AValue;
  if AIssue = TAtlasDeliveryIssue.SdkPathMissing then
  begin
    Result.Profile := AInput.Sdk.Profile;
  end;
end;

class function TAtlasDelivery.EvaluateSdk(const AInput: TAtlasDeliveryInput): TAtlasDeliveryFindings;
var
  mPath: string;
begin
  Result := nil;
  if not (AInput.Sdk.Needed and AInput.Sdk.Known) then
  begin
    Exit;
  end;
  if not AInput.Sdk.Present then
  begin
    Result := [SdkFinding(TAtlasDeliveryIssue.SdkMissing, AInput, '')];
    Exit;
  end;
  if not AInput.Sdk.Assigned then
  begin
    Result := [SdkFinding(TAtlasDeliveryIssue.SdkNotAssigned, AInput, '')];
  end;
  for mPath in AInput.Sdk.MissingPaths do
  begin
    Result := Result + [SdkFinding(TAtlasDeliveryIssue.SdkPathMissing, AInput, mPath)];
  end;
end;

/// <summary>Ist AFile neben der EXE (Ordner AFolder) vorhanden? Ein Name ohne Endung gilt als .dll.</summary>
function ExistsInFolder(const AFolder, AName: string; const AExists: TAtlasDeliveryExistsFunc): Boolean;
var
  mBase, mName: string;
begin
  mBase := TrimRight(AFolder);
  while (mBase <> '') and CharInSet(mBase[Length(mBase)], ['\', '/']) do
  begin
    Delete(mBase, Length(mBase), 1);
  end;
  mName := StringReplace(AName, '/', TAtlasDelivery.cWindowsSeparator, [rfReplaceAll]);
  Result := AExists(mBase + TAtlasDelivery.cWindowsSeparator + mName);
  if not Result and (ExtractFileExt(mName) = '') then
  begin
    Result := AExists(mBase + TAtlasDelivery.cWindowsSeparator + mName + TAtlasDelivery.cLibraryExtension);
  end;
end;

/// <summary>Fehlt AFile? Bei einer Bereitstellung gilt ihre Liste, sonst der Ordner neben der EXE; ohne beides ist es
/// nicht bestimmbar (nicht fehlend).</summary>
function IsMissing(const AInput: TAtlasDeliveryInput; const AFile: TAtlasDeliveryFile;
  const AExists: TAtlasDeliveryExistsFunc): Boolean;
begin
  if AInput.HasDeployment then
  begin
    Result := not TAtlasDelivery.IsDeployed(AFile.Name, AInput.Deployed);
  end
  else
  begin
    Result := (AInput.OutputFolder <> '') and Assigned(AExists) and
      not ExistsInFolder(AInput.OutputFolder, AFile.Name, AExists);
  end;
end;

function FileFinding(const AInput: TAtlasDeliveryInput; const AFile: TAtlasDeliveryFile): TAtlasDeliveryFinding;
begin
  Result := Default(TAtlasDeliveryFinding);
  Result.Rule := TAtlasDelivery.cRules[TAtlasDeliveryPart.Files];
  Result.Platform := AInput.Platform;
  Result.Value := AFile.Name;
  Result.Origin := AFile.Origin;
  Result.FileName := AFile.FileName;
  Result.Line := AFile.Line;
  if AInput.HasDeployment then
  begin
    Result.Issue := TAtlasDeliveryIssue.NotDeployed;
  end
  else
  begin
    Result.Issue := TAtlasDeliveryIssue.NotInOutput;
    Result.Folder := AInput.OutputFolder;
  end;
end;

/// <summary>Steht ein Name, den AName meint, schon unter den Befunden?</summary>
function IsListed(const AFindings: TAtlasDeliveryFindings; const AName: string): Boolean;
var
  mFinding: TAtlasDeliveryFinding;
begin
  Result := False;
  for mFinding in AFindings do
  begin
    if TTextLibraryNames.Same(mFinding.Value, AName) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasDelivery.EvaluateFiles(const AInput: TAtlasDeliveryInput;
  const AExists: TAtlasDeliveryExistsFunc): TAtlasDeliveryFindings;
var
  mFile: TAtlasDeliveryFile;
begin
  Result := nil;
  for mFile in AInput.Files do
  begin
    if (mFile.Name <> '') and not IsListed(Result, mFile.Name) and IsMissing(AInput, mFile, AExists) then
    begin
      Result := Result + [FileFinding(AInput, mFile)];
    end;
  end;
end;

class function TAtlasDelivery.Evaluate(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput;
  const AExists: TAtlasDeliveryExistsFunc): TAtlasDeliveryFindings;
begin
  if APart = TAtlasDeliveryPart.Sdk then
  begin
    Result := EvaluateSdk(AInput);
  end
  else
  begin
    Result := EvaluateFiles(AInput, AExists);
  end;
end;

class function TAtlasDelivery.FindingsKey(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput;
  const AFindings: TAtlasDeliveryFindings): string;
var
  mFinding: TAtlasDeliveryFinding;
begin
  Result := TPathKeys.KeyOf(AInput.Project) + '|' + cRules[APart] + '|' + AInput.Platform;
  for mFinding in AFindings do
  begin
    Result := Result + '|' + IntToStr(Ord(mFinding.Issue)) + '=' + mFinding.Value;
  end;
end;

{ TAtlasDeliveryParticipant }

constructor TAtlasDeliveryParticipant.Create(APart: TAtlasDeliveryPart; const ASettings: TAtlasDeliverySettingsFunc;
  const ARead: TAtlasDeliveryReadFunc; const AReport: TAtlasDeliveryReportFunc;
  const AExists: TAtlasDeliveryExistsFunc; const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FPart := APart;
  FSettings := ASettings;
  FRead := ARead;
  FReport := AReport;
  FExists := AExists;
  FClock := AClock;
  if not Assigned(FExists) then
  begin
    FExists :=
      function(const APath: string): Boolean
      begin
        Result := FileExists(APath);
      end;
  end;
end;

function TAtlasDeliveryParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
var
  mSettings: TAtlasDeliverySettings;
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
  mAsking: Boolean;
begin
  AReason := '';
  Result := False;
  FInfo := Default(TAtlasDeliveryRunInfo);
  FInfoApplies := False;
  mSettings := FSettings(AProject);
  FInfoLevel := mSettings.Level;
  if not TAtlasDelivery.Applies(mSettings, AProject) or not TAtlasDelivery.RunsBefore(AProject.Platform) or
    not FRead(AProject, FPart, mInput) then
  begin
    Exit;
  end;
  FInfoApplies := True;
  mFindings := TAtlasDelivery.Evaluate(FPart, mInput, FExists);
  FInfo.Part := FPart;
  FInfo.Platform := mInput.Platform;
  FInfo.Findings := mFindings;
  FInfo.Outcome := OutcomeOf(AProject, mSettings, mInput, mFindings);
  mAsking := TAtlasGateOverride.Offered(mSettings.OverrideOffered, AProject);
  AReason := FReport(AProject, FInfo, mSettings.Level, mAsking);
  if FInfo.Outcome <> TAtlasDeliveryOutcome.Blocked then
  begin
    Exit;
  end;
  if mAsking then
  begin
    FTicket.Put(TAtlasGateOverride.Ask(TAtlasGateOverrideSource.Delivery, AProject, Length(mFindings),
      TAtlasGateOverride.KindsOfDelivery(mFindings)));
  end;
  Result := True;
end;

procedure TAtlasDeliveryParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  // Abgebrochen (von uns oder einem anderen Teilnehmer): eine Erlaubnis zum einmaligen Übersteuern gilt nicht mehr.
  Revoke(AProject);
  // Erst jetzt fragen: Die IDE hat den Abbruch hinter sich, im Compile-Ereignis darf kein Dialog stehen.
  FTicket.Deliver(AProject, FOnBlocked);
end;

procedure TAtlasDeliveryParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  Revoke(AProject);
  if ASucceeded and TAtlasDelivery.RunsAfter(FPart, AProject.Platform) then
  begin
    CheckAfterBuild(AProject);
  end;
end;

function TAtlasDeliveryParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mSettings: TAtlasDeliverySettings;
begin
  AStep := Default(TAtlasBuildStep);
  Result := False;
  if not Assigned(FStep) then
  begin
    Exit;
  end;
  if ARan then
  begin
    Result := FInfoApplies;
    if Result then
    begin
      AStep := FStep(FInfo, FInfoLevel, True);
    end;
    Exit;
  end;
  mSettings := FSettings(AProject);
  Result := TAtlasDelivery.Applies(mSettings, AProject) and TAtlasDelivery.RunsBefore(AProject.Platform);
  if Result then
  begin
    AStep := FStep(Default(TAtlasDeliveryRunInfo), mSettings.Level, False);
  end;
end;

procedure TAtlasDeliveryParticipant.Revoke(const AProject: TAtlasCompileProject);
begin
  if FGrants <> nil then
  begin
    FGrants.Revoke(AProject.FileName);
  end;
end;

/// <summary>Ausgang der Prüfung. Mit Stufe block lässt eine Erlaubnis den Build durch (#2639); ohne build.gateOverride
/// lässt derselbe Befund kurz nach dem Abbruch den zweiten Versuch durch (bewusst übergangen).</summary>
function TAtlasDeliveryParticipant.OutcomeOf(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasDeliverySettings; const AInput: TAtlasDeliveryInput;
  const AFindings: TAtlasDeliveryFindings): TAtlasDeliveryOutcome;
begin
  if Length(AFindings) = 0 then
  begin
    Exit(TAtlasDeliveryOutcome.Passed);
  end;
  if ASettings.Gate <> TAtlasBuildGate.Block then
  begin
    Exit(TAtlasDeliveryOutcome.Reported);
  end;
  if (FGrants <> nil) and FGrants.Active(AProject.FileName) then
  begin
    Exit(TAtlasDeliveryOutcome.Overridden);
  end;
  Result := TAtlasDeliveryOutcome.Blocked;
  if not ASettings.OverrideOffered and
    FRepeat.Passes(TAtlasDelivery.FindingsKey(FPart, AInput, AFindings), TAtlasClocks.Millis(FClock)) then
  begin
    Result := TAtlasDeliveryOutcome.Overridden;
  end;
end;

/// <summary>Windows nach dem Bauen: Dateien neben der EXE prüfen, melden und den Schritt anhängen. Es gibt nichts mehr
/// abzubrechen; auch die Stufe block meldet nur.</summary>
procedure TAtlasDeliveryParticipant.CheckAfterBuild(const AProject: TAtlasCompileProject);
var
  mSettings: TAtlasDeliverySettings;
  mInput: TAtlasDeliveryInput;
  mInfo: TAtlasDeliveryRunInfo;
begin
  mSettings := FSettings(AProject);
  if not TAtlasDelivery.Applies(mSettings, AProject) or not FRead(AProject, FPart, mInput) then
  begin
    Exit;
  end;
  mInfo := Default(TAtlasDeliveryRunInfo);
  mInfo.Part := FPart;
  mInfo.Platform := mInput.Platform;
  mInfo.Findings := TAtlasDelivery.Evaluate(FPart, mInput, FExists);
  if Length(mInfo.Findings) > 0 then
  begin
    mInfo.Outcome := TAtlasDeliveryOutcome.Reported;
    FReport(AProject, mInfo, mSettings.Level, False);
  end;
  if Assigned(FStep) and Assigned(FAddStep) then
  begin
    FAddStep(AProject, FStep(mInfo, mSettings.Level, True));
  end;
end;

end.
