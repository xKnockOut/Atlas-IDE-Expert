/// <summary>Baut einen Stand in seiner Arbeitskopie und lässt nur die gewählten Tests laufen.</summary>
/// <remarks>
/// Hosted-Feature Mcp: Probe für die Suche nach der Ursache eines roten Tests (find_breaking_commit, #3932). Je Stand:
/// - Testprojekt des Repositorys in der Arbeitskopie suchen (gleicher Pfad unter der Wurzel) und auswerten.
/// - Eine fehlende .res neben der Projektdatei aus dem Repository übernehmen; sie steht oft nicht in Git.
/// - DCUs von Units löschen, die es im vorigen Stand gab und in diesem nicht mehr: Sonst baut ein Stand, dem eine Unit
///   fehlt, mit ihrer alten DCU.
/// - Bauen (nur Geändertes): mit dem Kommandozeilen-Compiler des Hosts, ohne nutzbaren über die laufende IDE. Liegt
///   der Ausgabeordner des Projekts außerhalb der Arbeitskopie, wird nicht gebaut: Der Bau überschriebe das Programm
///   des Benutzers. Für die IDE gilt das auch für DCU-, OBJ- und HPP-Dateien, und weder Suchpfade noch
///   Bibliothekspfade dürfen Quelltexte des Repositorys bringen; der Kommandozeilen-Compiler bekommt eigene Ordner
///   und umgelenkte Pfade.
/// - Ändern sich die Projektoptionen (bedingte Symbole, Pfade …) gegenüber dem vorigen Bau, alles neu bauen: Der
///   Compiler vergleicht nur Zeitstempel und nähme DCUs mit den alten Optionen.
/// - Zwei Stände liegen mindestens zwei Sekunden auseinander: Genauer hält die DCU den Zeitstempel des Quelltexts nicht
///   fest, und zwei schnell aufeinanderfolgende Fassungen einer Unit sähen für den Compiler gleich aus.
/// - Nur die gewählten Tests mit Zeitlimit laufen lassen.
/// Rot heißt: mindestens ein Test fehlgeschlagen. Was keine Antwort gibt (baut nicht, Tests fehlen, Zeitlimit, kein
/// Bericht), ist unbekannt mit Grund. Kann gar nicht gebaut werden (keine IDE, Benutzer lehnt ab), endet die Suche mit
/// EMcpToolError statt mit lauter übersprungenen Ständen. Fällt die IDE erst nach einem Bau aus (geschlossen, lange
/// beschäftigt), sind die übrigen Stände unbekannt mit diesem Grund und das bisherige Ergebnis bleibt. Ein Bau in der
/// IDE lässt sich nicht abbrechen; der Abbruchwunsch wirkt nach seinem Ende.</remarks>
unit Mcp.Internals.TestStates;

interface

uses
  System.SysUtils,
  Atlas.Common.Process.Contract,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Contract.TestStates,
  Mcp.Internals.TestTools,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was an jedem Stand gleich bleibt.</summary>
  TMcpTestStateOptions = record
    /// <summary>Testprojekt im Repository (voller Pfad).</summary>
    Project: string;
    /// <summary>Konfiguration; '' = Vorgabe der Projektdatei.</summary>
    Configuration: string;
    /// <summary>Plattform; '' = Vorgabe der Projektdatei.</summary>
    Platform: string;
    /// <summary>Zeitlimit eines Testlaufs in Millisekunden; 0 = keines.</summary>
    TimeoutMs: Int64;
    /// <summary>Abbruchwunsch; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Baut ATarget in der laufenden IDE. AFull: alles neu statt nur Geändertes. APatient: Die IDE hat schon
  /// einen Stand gebaut; baut sie gerade für den Benutzer, auf sie warten. EMcpToolError, wenn keine IDE baut.
  /// </summary>
  TMcpIdeStateBuild = reference to function(const ATarget: TMcpTestTarget; AFull, APatient: Boolean): TIdeBuild;

  /// <summary>Womit gebaut und getestet wird.</summary>
  TMcpTestStateServices = record
    /// <summary>Neuer Prozess je Testlauf.</summary>
    NewProcess: TFunc<IProcessRunner>;
    /// <summary>Codepages je Ordner für die Projektdateien; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    /// <summary>Bau mit dem Kommandozeilen-Compiler.</summary>
    CommandLine: IMcpCommandLineBuilds;
    /// <summary>Bau in der laufenden IDE, wenn der Kommandozeilen-Compiler nicht nutzbar ist.</summary>
    IdeBuild: TMcpIdeStateBuild;
    /// <summary>Uhr in Millisekunden, die nie zurückgeht.</summary>
    Ticks: TFunc<UInt64>;
    /// <summary>Wartet so viele Millisekunden.</summary>
    Wait: TProc<Cardinal>;
  end;

  /// <summary>Stellt die Probe einer Suche her.</summary>
  TMcpTestStates = class
  public
    /// <summary>Probe für alle Stände einer Suche.</summary>
    class function Probe(const AOptions: TMcpTestStateOptions; const AServices: TMcpTestStateServices):
      TMcpTestStateProbe; static;
  end;

implementation

uses
  System.Classes,
  System.Types,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.LimitedRun,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Text.TestResults,
  Mcp.Contract.Errors,
  Mcp.Internals.TestRuns;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpTestStatesText = (ProjectMissing, OutputOutside, PathIntoRepository, BuildFailed, ExeMissing, TimedOut,
    NoReport, NoTests);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte in beiden Sprachen.</summary>
  cTexts: array[TMcpTestStatesText] of TAtlasText = (
    (De: 'Testprojekt fehlt in diesem Stand: %s'; En: 'Test project missing in this state: %s'),
    (De: 'Der Ausgabeordner des Testprojekts liegt außerhalb der Arbeitskopie: %s';
    En: 'The output folder of the test project lies outside the working copy: %s'),
    (De: 'Ein Such- oder Bibliothekspfad zeigt ins Repository statt in die Arbeitskopie, die IDE baute die ' +
      'falschen Units: %s';
    En: 'A search or library path points into the repository instead of the working copy, the IDE would build the ' +
      'wrong units: %s'),
    (De: 'baut nicht: %s'; En: 'does not build: %s'),
    (De: 'gebaut, aber die Test-EXE fehlt: %s'; En: 'built, but the test EXE is missing: %s'),
    (De: 'Testlauf nach %d s beendet'; En: 'Test run stopped after %d s'),
    (De: 'das Testprogramm hat keinen Bericht geschrieben (Exit-Code %d)';
    En: 'the test program wrote no report (exit code %d)'),
    (De: 'keiner der gewählten Tests lief in diesem Stand'; En: 'none of the chosen tests ran in this state'));

  /// <summary>Kein Wert von OptionsOf: Die Arbeitskopie enthält DCUs verschiedener Projektoptionen.</summary>
  cMixedOptions = '*';
  /// <summary>So lange liegen die Dateien zweier Stände auseinander: DCUs kennen den Zeitstempel ihres Quelltexts nur
  /// auf zwei Sekunden genau, dazu die Ungenauigkeit von Uhr und Warten.</summary>
  cStampMs = 2100;
  /// <summary>Takt, in dem das Warten ein Abbrechen bemerkt.</summary>
  cWaitMs = 100;

type
  /// <summary>Hält die Probe zwischen den Ständen zusammen.</summary>
  IStateProbe = interface
    ['{6E0F3B58-1D94-4C27-8A7B-52C9E4D1F0A3}']
    /// <summary>Baut AState und lässt seine Tests laufen.</summary>
    function Run(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;
  end;

  /// <summary>Was in einem Stand gebaut wird.</summary>
  TStateTarget = record
    /// <summary>Der Stand mit seiner Arbeitskopie.</summary>
    State: TMcpTestState;
    /// <summary>Projekt, EXE und Ausgabeordner in der Arbeitskopie.</summary>
    Target: TMcpTestTarget;
    /// <summary>Ausgewertete Projektdatei.</summary>
    Info: TProjectInfo;
  end;

  /// <summary>Probe einer Suche; merkt sich, ob die IDE schon einen Stand gebaut hat, und die Units des vorigen
  /// Stands.</summary>
  TStateProbe = class(TInterfacedObject, IStateProbe)
  private
    /// <summary>Was an jedem Stand gleich bleibt.</summary>
    FOptions: TMcpTestStateOptions;
    /// <summary>Womit gebaut und getestet wird.</summary>
    FServices: TMcpTestStateServices;
    /// <summary>Hat die IDE schon einen Stand gebaut?</summary>
    FIdeBuilt: Boolean;
    /// <summary>Grund, aus dem die IDE nach einem Bau nicht mehr baut; '' = sie baut.</summary>
    FIdeGone: string;
    /// <summary>Projektoptionen, mit denen die DCUs der Arbeitskopie entstanden sind; '' = noch keine DCUs,
    /// cMixedOptions = verschiedene.</summary>
    FBuiltWith: string;
    /// <summary>Unitnamen (klein) des vorigen Stands.</summary>
    FUnits: TArray<string>;
    /// <summary>Ziel des Testlaufs in der Arbeitskopie; False mit Grund, wenn das Projekt dort fehlt, sich nicht
    /// auswerten lässt oder außerhalb der Arbeitskopie ausgibt.</summary>
    function FindTarget(const AState: TMcpTestState; out ATarget: TStateTarget; out ADetail: string): Boolean;
    /// <summary>Löscht unter AFolder die DCUs der Units, die es seit dem vorigen Stand nicht mehr gibt.</summary>
    procedure DropGoneUnits(const AFolder: string);
    /// <summary>Übernimmt eine fehlende Ressource neben ATarget aus dem Repository.</summary>
    procedure CopyResource(const ATarget: TMcpTestTarget);
    /// <summary>Passen die DCUs der Arbeitskopie nicht zu den Projektoptionen AOptions? Dann muss alles neu gebaut
    /// werden, bis das einmal gelingt.</summary>
    function NeedsFullBuild(const AOptions: string): Boolean;
    /// <summary>Baut ATarget in der IDE, mit AFull alles neu; False mit Grund, wenn sie es nicht darf oder nach einem
    /// früheren Bau nicht mehr kann.</summary>
    function BuildInIde(const ATarget: TStateTarget; AFull: Boolean; var ABuild: TMcpCommandLineBuild;
      out ADetail: string): Boolean;
    /// <summary>Baut ATarget; ADetail nennt den ersten Fehler.</summary>
    function Build(const ATarget: TStateTarget; out ADetail: string): Boolean;
    /// <summary>Baut AState in seiner Arbeitskopie und lässt seine Tests laufen.</summary>
    function Check(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;
    /// <summary>Lässt ATests von ATarget laufen.</summary>
    function RunTests(const ATarget: TMcpTestTarget; const ATests: TArray<string>; out ADetail: string):
      TMcpTestOutcome;
  public
    /// <summary>Probe mit AOptions über AServices.</summary>
    constructor Create(const AOptions: TMcpTestStateOptions; const AServices: TMcpTestStateServices);
    /// <summary>Siehe IStateProbe.Run.</summary>
    function Run(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;
  end;

constructor TStateProbe.Create(const AOptions: TMcpTestStateOptions; const AServices: TMcpTestStateServices);
begin
  inherited Create;
  FOptions := AOptions;
  FServices := AServices;
end;

/// <summary>APath mit den Trennern des Systems; Git nennt Ordner auch unter Windows mit „/“.</summary>
function Native(const APath: string): string;
begin
  Result := APath.Replace('\', PathDelim).Replace('/', PathDelim);
end;

/// <summary>Liegt APath unter AFolder, oder ist es AFolder selbst?</summary>
function Inside(const AFolder, APath: string): Boolean;
begin
  Result := TProjectPaths.Same(Native(AFolder), Native(APath)) or
    not TProjectPaths.IsAbsolute(TProjectPaths.RelativeTo(Native(AFolder), Native(APath)));
end;

function TStateProbe.FindTarget(const AState: TMcpTestState; out ATarget: TStateTarget; out ADetail: string):
  Boolean;
var
  mRelative, mProject: string;
begin
  ATarget := Default(TStateTarget);
  ATarget.State := AState;
  ADetail := '';
  mRelative := TProjectPaths.RelativeTo(Native(AState.Origin), Native(FOptions.Project));
  mProject := TPath.Combine(AState.Folder, mRelative);
  if TProjectPaths.IsAbsolute(mRelative) or not FileExists(mProject) then
  begin
    ADetail := cTexts[TMcpTestStatesText.ProjectMissing].Fmt([mRelative]);
    Exit(False);
  end;
  try
    ATarget.Target := TMcpTestRuns.TargetOf(mProject, FOptions.Configuration, FOptions.Platform,
      FServices.Encodings, ATarget.Info);
  except
    on E: EMcpToolError do
    begin
      ADetail := E.Message;
      Exit(False);
    end;
  end;
  Result := Inside(AState.Folder, ATarget.Target.Executable);
  if not Result then
  begin
    ADetail := cTexts[TMcpTestStatesText.OutputOutside].Fmt([ATarget.Target.WorkingDir]);
  end;
end;

/// <summary>Namen (klein, ohne Endung) aller Units unter AFolder.</summary>
function UnitNames(const AFolder: string): TArray<string>;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soAllDirectories);
  Result := nil;
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex] := LowerCase(TProjectPaths.BaseName(mFiles[mIndex]));
  end;
end;

procedure TStateProbe.DropGoneUnits(const AFolder: string);
var
  mGone: TStringList;
  mName, mFile: string;
  mUnits: TArray<string>;
  mIndex: Integer;
begin
  mUnits := UnitNames(AFolder);
  mGone := TStringList.Create;
  try
    mGone.Sorted := True;
    mGone.Duplicates := TDuplicates.dupIgnore;
    for mName in FUnits do
    begin
      mGone.Add(mName);
    end;
    for mName in mUnits do
    begin
      if mGone.Find(mName, mIndex) then
      begin
        mGone.Delete(mIndex);
      end;
    end;
    if mGone.Count > 0 then
    begin
      for mFile in TDirectory.GetFiles(AFolder, '*.dcu', TSearchOption.soAllDirectories) do
      begin
        if mGone.Find(LowerCase(TProjectPaths.BaseName(mFile)), mIndex) then
        begin
          TFile.Delete(mFile);
        end;
      end;
    end;
  finally
    mGone.Free;
  end;
  FUnits := mUnits;
end;

procedure TStateProbe.CopyResource(const ATarget: TMcpTestTarget);
var
  mSource, mCopy: string;
begin
  mSource := ChangeFileExt(FOptions.Project, '.res');
  mCopy := ChangeFileExt(ATarget.Project, '.res');
  if FileExists(mSource) and not FileExists(mCopy) then
  begin
    TFile.Copy(mSource, mCopy);
  end;
end;

/// <summary>Erster Fehler aus AMessages als „Datei:Zeile Code Text“; '' ohne.</summary>
function FirstError(const AMessages: TArray<TCompilerMessage>): string;
var
  mMessage: TCompilerMessage;
begin
  for mMessage in AMessages do
  begin
    if mMessage.Severity in [TCompilerSeverity.Error, TCompilerSeverity.Fatal] then
    begin
      Result := Trim(mMessage.Code + ' ' + mMessage.Text);
      if mMessage.FileName <> '' then
      begin
        Result := Format('%s:%d %s', [TPath.GetFileName(mMessage.FileName), mMessage.Line + 1, Result]);
      end;
      Exit;
    end;
  end;
  Result := '';
end;

/// <summary>Warum die IDE ATarget nicht bauen darf: Sie schriebe in Ordner des Benutzers oder nähme seine Units, auch
/// über die Bibliothekspfade ASources. '' = sie darf.</summary>
function IdeObstacle(const ATarget: TStateTarget; const ASources: TArray<string>): string;
const
  /// <summary>Ausgaben neben der EXE, die der Bau eines Programms schreibt.</summary>
  cOutputs: array[0..2] of string = ('DCC_DcuOutput', 'DCC_ObjOutput', 'DCC_HppOutput');
var
  mOutput, mFolder: string;
begin
  Result := '';
  for mOutput in cOutputs do
  begin
    mFolder := TProjectPaths.OutputOf(ATarget.Info, mOutput);
    // Ohne eigenen Ordner landen die Dateien neben dem Quelltext.
    if (mFolder <> '') and not Inside(ATarget.State.Folder, mFolder) then
    begin
      Exit(cTexts[TMcpTestStatesText.OutputOutside].Fmt([mFolder]));
    end;
  end;
  for mFolder in ATarget.Info.SearchPaths do
  begin
    if Inside(ATarget.State.Origin, mFolder) then
    begin
      Exit(cTexts[TMcpTestStatesText.PathIntoRepository].Fmt([mFolder]));
    end;
  end;
  if ASources <> nil then
  begin
    Result := cTexts[TMcpTestStatesText.PathIntoRepository].Fmt([ASources[0]]);
  end;
end;

/// <summary>Was AInfo dem Compiler vorgibt: Konfiguration, Plattform und alle Compiler-Eigenschaften.</summary>
function OptionsOf(const AInfo: TProjectInfo): string;
const
  /// <summary>Anfang der Namen aller Compiler-Eigenschaften einer Projektdatei.</summary>
  cCompilerPrefix = 'DCC_';
var
  mOptions: TStringList;
  mProperty: TPair<string, string>;
begin
  mOptions := TStringList.Create;
  try
    for mProperty in AInfo.Properties do
    begin
      if mProperty.Key.StartsWith(cCompilerPrefix, True) then
      begin
        mOptions.Add(LowerCase(mProperty.Key) + '=' + mProperty.Value);
      end;
    end;
    mOptions.Sort;
    Result := AInfo.Config + '|' + AInfo.Platform + '|' + mOptions.Text;
  finally
    mOptions.Free;
  end;
end;

function TStateProbe.NeedsFullBuild(const AOptions: string): Boolean;
begin
  Result := (FBuiltWith <> '') and (FBuiltWith <> AOptions);
  if FBuiltWith = '' then
  begin
    FBuiltWith := AOptions;
  end
  else if Result then
  begin
    FBuiltWith := cMixedOptions;
  end;
end;

function TStateProbe.BuildInIde(const ATarget: TStateTarget; AFull: Boolean; var ABuild: TMcpCommandLineBuild;
  out ADetail: string): Boolean;
var
  mIdeBuild: TIdeBuild;
begin
  ADetail := FIdeGone;
  if ADetail = '' then
  begin
    ADetail := IdeObstacle(ATarget, ABuild.RepositorySources);
  end;
  if ADetail <> '' then
  begin
    Exit(False);
  end;
  try
    mIdeBuild := FServices.IdeBuild(ATarget.Target, AFull, FIdeBuilt);
  except
    on E: EMcpToolError do
    begin
      if not FIdeBuilt then
      begin
        raise;
      end;
      FIdeGone := E.Message;
      ADetail := FIdeGone;
      Exit(False);
    end;
  end;
  FIdeBuilt := True;
  ABuild.Success := mIdeBuild.Success;
  ABuild.Messages := mIdeBuild.Messages;
  Result := True;
end;

function TStateProbe.Build(const ATarget: TStateTarget; out ADetail: string): Boolean;
var
  mRequest: TMcpCommandLineBuildRequest;
  mBuild: TMcpCommandLineBuild;
  mOptions: string;
begin
  mOptions := OptionsOf(ATarget.Info);
  mRequest.Project := ATarget.Target.Project;
  mRequest.Configuration := ATarget.Target.Configuration;
  mRequest.Platform := ATarget.Target.Platform;
  mRequest.OutputDir := ATarget.Target.WorkingDir;
  mRequest.Folder := ATarget.State.Folder;
  mRequest.Origin := ATarget.State.Origin;
  mRequest.Full := NeedsFullBuild(mOptions);
  mRequest.Cancelled := FOptions.Cancelled;
  mBuild := FServices.CommandLine.Build(mRequest);
  if not mBuild.Usable and not BuildInIde(ATarget, mRequest.Full, mBuild, ADetail) then
  begin
    Exit(False);
  end;
  ADetail := '';
  Result := mBuild.Success;
  if not Result then
  begin
    ADetail := cTexts[TMcpTestStatesText.BuildFailed].Fmt([FirstError(mBuild.Messages)]);
    Exit;
  end;
  FBuiltWith := mOptions;
  if not FileExists(ATarget.Target.Executable) then
  begin
    ADetail := cTexts[TMcpTestStatesText.ExeMissing].Fmt([ATarget.Target.Executable]);
    Result := False;
  end;
end;

/// <summary>Meldung zum ersten der roten Tests AFailures: Fixture.Methode und Text; weitere als Zahl.</summary>
function FailureText(const AFailures: TArray<TTestCaseResult>): string;
var
  mFirst: TTestCaseResult;
begin
  mFirst := AFailures[0];
  Result := Trim(mFirst.Fixture + '.' + mFirst.Method + ': ' + Trim(mFirst.Message));
  if Length(AFailures) > 1 then
  begin
    Result := Format('%s (+%d)', [Result, High(AFailures)]);
  end;
end;

function TStateProbe.RunTests(const ATarget: TMcpTestTarget; const ATests: TArray<string>; out ADetail: string):
  TMcpTestOutcome;
const
  /// <summary>Millisekunden je Sekunde.</summary>
  cMsPerSecond = 1000;
var
  mRequest: TMcpTestRunRequest;
  mRun: TMcpTestRun;
  mFailures: TArray<TTestCaseResult>;
begin
  mRequest.Target := ATarget;
  mRequest.Tests := ATests;
  mRequest.Limits := TRunLimits.Make(FOptions.TimeoutMs, FOptions.Cancelled);
  mRun := TMcpTestRuns.Run(FServices.NewProcess(), mRequest);
  mFailures := mRun.Results.Failures;
  Result := TMcpTestOutcome.Unknown;
  ADetail := '';
  if mRun.EndKind = TLimitedRunEnd.TimedOut then
  begin
    ADetail := cTexts[TMcpTestStatesText.TimedOut].Fmt([FOptions.TimeoutMs div cMsPerSecond]);
  end
  else if mRun.EndKind = TLimitedRunEnd.Cancelled then
  begin
    ADetail := '';
  end
  else if not mRun.Results.Valid then
  begin
    ADetail := cTexts[TMcpTestStatesText.NoReport].Fmt([mRun.Process.ExitCode]);
  end
  else if mFailures <> nil then
  begin
    ADetail := FailureText(mFailures);
    Result := TMcpTestOutcome.Red;
  end
  else if mRun.Results.Count(TTestOutcome.Passed) = 0 then
  begin
    ADetail := cTexts[TMcpTestStatesText.NoTests].Text;
  end
  else
  begin
    Result := TMcpTestOutcome.Green;
  end;
end;

function TStateProbe.Run(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;
var
  mStart: UInt64;
begin
  mStart := FServices.Ticks();
  Result := Check(AState, ADetail);
  // Die Dateien dieses Stands standen schon beim Start da, die des nächsten schreibt der Aufrufer nach der Rückkehr.
  while (FServices.Ticks() - mStart < cStampMs) and not (Assigned(FOptions.Cancelled) and FOptions.Cancelled()) do
  begin
    FServices.Wait(cWaitMs);
  end;
end;

function TStateProbe.Check(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome;
var
  mTarget: TStateTarget;
begin
  Result := TMcpTestOutcome.Unknown;
  DropGoneUnits(AState.Folder);
  if not FindTarget(AState, mTarget, ADetail) then
  begin
    Exit;
  end;
  CopyResource(mTarget.Target);
  try
    if Build(mTarget, ADetail) then
    begin
      Result := RunTests(mTarget.Target, AState.Tests, ADetail);
    end;
  except
    // Compiler oder Test-EXE dieses Stands starten nicht (etwa vom Virenschutz gesperrt): Die anderen zählen weiter.
    on E: EProcessError do
    begin
      ADetail := E.Message;
    end;
  end;
end;

class function TMcpTestStates.Probe(const AOptions: TMcpTestStateOptions; const AServices: TMcpTestStateServices):
  TMcpTestStateProbe;
var
  mProbe: IStateProbe;
begin
  mProbe := TStateProbe.Create(AOptions, AServices);
  Result :=
    function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome
    begin
      Result := mProbe.Run(AState, ADetail);
    end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.TestStates', cTexts);

end.
