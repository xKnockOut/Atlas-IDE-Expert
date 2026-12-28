/// <summary>Befehl atlas.server.sbomComponents (#3618): Stückliste des aktiven Projekts für das Fenster „Atlas
/// Components“ der IDE, ohne Datei zu schreiben.</summary>
/// <remarks>
/// Befehl atlas.server.sbomComponents (#3618): Die Stückliste des aktiven Projekts für das Fenster „Atlas Components“
/// der IDE, ohne Datei zu schreiben. Argument:
///   [{ "project": Pfad oder URI der .dproj, "config": "Release", "platform": "Win32" }]
/// Antwort:
///   { project, config, platform, root: Name des Programms, units: Zahl der Units der Hülle,
///     mapState: notUsed | reconciled | stale | notFound | unreadable, mapFile: Pfad der Map-Datei, mapStamp: ISO 8601
///     (UTC),
///     components: [{ id, origin, name, version, license, supplier, purl, versionSource, licenseSource, missing,
///       folder, units, usedBy, file, reason, sha256 }] }
/// origin: installation, library, projectGroup, runtimeFile (die Gruppen der Liste). license ist die Kennung bzw. der
/// Name der Lizenz, '' = unbekannt; missing nennt, was fehlt (version, license). versionSource: gitTag, gitCommit,
/// settings oder ''; licenseSource: Name der Lizenzdatei, settings oder ''. usedBy nennt die Units des Projekts, die
/// eine Unit der Komponente einbinden (Atlas.Common.Sbom.Usage). Die Stückliste bildet Core.Sbom über den Runner.
///
/// Gerechnet wird im Hintergrund (TLspSbomJobs, Muster wie Lsp.Hotspots): Die uses-Hülle liest und zerlegt
/// jede erreichte Unit samt Installation (bei Atlas selbst über 1400 Dateien), dazu Git je Bibliothek und Prüfsummen
/// der Laufzeitdateien; das dauert in einer großen Projektgruppe neben dem Index länger als das Zeitlimit einer Anfrage
/// (requestTimeoutMs, 10 s). Solange kein Ergebnis zum Auftrag (Projekt, Konfiguration, Plattform) da ist, antwortet
/// der Befehl sofort mit { project, config, platform, pending: true }; der Client fragt später wieder. Ein fertiges
/// Ergebnis bzw. ein Fehler gilt für die nächste Anfrage zum selben Auftrag, höchstens 60 s lang; danach wird neu
/// gerechnet. Dasselbe gilt für atlas.server.sbom mit "background": true („Stückliste speichern“ des Fensters).
/// </remarks>
unit Lsp.SbomComponents;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.TestSeam,
  Atlas.Common.Sbom.Contract,
  Lsp.Contract.Sbom,
  Lsp.ProjectOptions;

type
  TLspSbomComponents = class
  public const
    cCommand = 'atlas.server.sbomComponents';
  public
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlendem Projekt oder wenn ARunner scheitert.
    /// AReadText liest das Programm (.dpr, sonst .dpk) und die Units des Projekts. Der Aufrufer übernimmt das Objekt.
    /// </summary>
    class function Run(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TJSONObject; static;
    /// <summary>Gruppe der Liste im JSON für die Art der Komponente; '' für das Projekt selbst.</summary>
    class function OriginName(AKind: TSbomComponentKind): string; static;
    /// <summary>Name des Stands der Map-Datei im JSON.</summary>
    class function MapStateName(AState: TSbomMapState): string; static;
    /// <summary>Woher die Version kommt: gitTag, gitCommit, settings oder ''.</summary>
    class function VersionSource(const AComponent: TSbomComponent): string; static;
    /// <summary>Woher die Lizenz kommt: Name der Lizenzdatei, settings oder ''.</summary>
    class function LicenseSource(const AComponent: TSbomComponent): string; static;
  end;

  /// <summary>Bildet die Antwort eines Laufs (im Hintergrundthread); der Lauf übernimmt das Objekt.</summary>
  TLspSbomJobProduce = reference to function: TJSONObject;

  /// <summary>Fertiges Ergebnis eines Laufs: Antwort oder Fehler und wann es fertig wurde.</summary>
  TLspSbomJobDone = record
    Answer: TJSONObject;
    Error: string;
    Tick: UInt64;
  end;

  /// <summary>Hintergrundrechnung der Stückliste für das Fenster „Atlas Components“ (atlas.server.sbomComponents und
  /// atlas.server.sbom mit "background": true): höchstens ein Lauf zugleich; ein fertiges Ergebnis gilt je Schlüssel
  /// für die nächste Anfrage mit demselben Schlüssel, solange es nicht älter als cFreshMs ist (Fenster und Speichern
  /// nehmen sich ihre Ergebnisse so nicht gegenseitig weg).</summary>
  TLspSbomJobs = class
  public const
    /// <summary>Älter darf ein fertiges Ergebnis nicht sein; sonst wird neu gerechnet.</summary>
    cFreshMs = 60000;
  private
    /// <summary>Schützt Lauf und fertiges Ergebnis.</summary>
    FLock: TObject;
    FClock: TFunc<UInt64>;
    FWorker: TThread;
    FRunning: Boolean;
    /// <summary>Fertige Ergebnisse je Schlüssel; die Antworten gehören der Tabelle.</summary>
    FDone: TDictionary<string, TLspSbomJobDone>;
    FJobs: Integer;
    /// <summary>Arbeit des Hintergrundthreads: ruft AProduce für eine Kopie des Schlüssels und legt Antwort oder
    /// Fehlertext unter der Sperre ab.</summary>
    function JobProc(const AKey: string; const AProduce: TLspSbomJobProduce): TProc;
    /// <summary>Startet einen neuen Hintergrundthread für AKey; der Aufrufer hält die Sperre, der vorige Thread ist
    /// fertig und wird freigegeben.</summary>
    procedure StartJob(const AKey: string; const AProduce: TLspSbomJobProduce);
  public
    /// <summary>AClock liefert Millisekunden (nil = TThread.GetTickCount64).</summary>
    constructor Create(const AClock: TFunc<UInt64>);
    /// <summary>Wartet auf einen laufenden Lauf.</summary>
    destructor Destroy; override;
    /// <summary>Fertiges, frisches Ergebnis zu AKey, sonst APending (und ein Lauf mit AProduce, wenn keiner läuft).
    /// APending geht in jedem Fall an den Aufruf über; EJsonRpcError, wenn der Lauf scheiterte. Der Aufrufer
    /// übernimmt das Ergebnis.</summary>
    function Run(const AKey: string; const AProduce: TLspSbomJobProduce; APending: TJSONObject): TJSONObject;
    /// <summary>atlas.server.sbomComponents im Hintergrund: Antwort wie TLspSbomComponents.Run, solange gerechnet
    /// wird { project, config, platform, pending: true }; ohne Projekt sofort EJsonRpcError.</summary>
    function Components(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TJSONObject;
    /// <summary>atlas.server.sbom: mit "background": true wie Components (Antwort von TLspProjectSbom.Run bzw.
    /// pending), sonst sofort TLspProjectSbom.Run (Build-Pipeline).</summary>
    function Sbom(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TJSONObject;
    /// <summary>Wie oft ein Lauf gestartet wurde (Tests).</summary>
    [TestSeam]
    function Jobs: Integer;
    /// <summary>Wartet, bis kein Lauf mehr läuft (Tests).</summary>
    [TestSeam]
    procedure WaitIdle;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Usage,
  Atlas.Text.Locked,
  Lsp.ProjectSbom;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspSbomComponentsText = (NoProject);

const
  cTexts: array[TLspSbomComponentsText] of TAtlasText = (
    (De: 'Es wurde kein Projekt angegeben.'; En: 'No project was given.'));
  cMapStateNames: array[TSbomMapState] of string = ('notUsed', 'reconciled', 'stale', 'notFound', 'unreadable');
  cProgramExtensions: array[0..1] of string = ('.dpr', '.dpk');

{$SCOPEDENUMS OFF}

function HasNote(const AComponent: TSbomComponent; const ANote: string): Boolean;
var
  mNote: string;
begin
  Result := False;
  for mNote in AComponent.Notes do
  begin
    Result := Result or (mNote = ANote);
  end;
end;

function LicenseOf(const AComponent: TSbomComponent): string;
begin
  Result := AComponent.LicenseId;
  if Result = '' then
  begin
    Result := AComponent.LicenseName;
  end;
end;

/// <summary>Was an der Komponente fehlt: version, license.</summary>
function MissingOf(const AComponent: TSbomComponent): TArray<string>;
begin
  Result := nil;
  if AComponent.Version = '' then
  begin
    Result := Result + ['version'];
  end;
  if LicenseOf(AComponent) = '' then
  begin
    Result := Result + ['license'];
  end;
end;

function UsersOf(const AUses: TArray<TSbomComponentUse>; const ARef: string): TArray<string>;
var
  mUse: TSbomComponentUse;
begin
  Result := nil;
  for mUse in AUses do
  begin
    if mUse.Ref = ARef then
    begin
      Exit(mUse.Units);
    end;
  end;
end;

function ComponentJson(const AComponent: TSbomComponent; const AUsers: TArray<string>): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AComponent.Ref);
  Result.AddPair('origin', TLspSbomComponents.OriginName(AComponent.Kind));
  Result.AddPair('name', AComponent.Name);
  Result.AddPair('version', AComponent.Version);
  Result.AddPair('license', LicenseOf(AComponent));
  Result.AddPair('supplier', AComponent.Supplier);
  Result.AddPair('purl', AComponent.Purl);
  Result.AddPair('versionSource', TLspSbomComponents.VersionSource(AComponent));
  Result.AddPair('licenseSource', TLspSbomComponents.LicenseSource(AComponent));
  Result.AddPair('missing', TJsonBuild.Strings(MissingOf(AComponent)));
  Result.AddPair('folder', AComponent.Folder);
  Result.AddPair('units', TJSONNumber.Create(AComponent.UnitCount));
  Result.AddPair('usedBy', TJsonBuild.Strings(AUsers));
  Result.AddPair('file', AComponent.FileName);
  Result.AddPair('reason', AComponent.Reason);
  Result.AddPair('sha256', AComponent.Sha256);
end;

/// <summary>Das Programm neben der .dproj: Pfad und Text von .dpr, sonst .dpk; '' ohne.</summary>
function ProgramOf(const AProject: string; const AReadText: TLspProjectTextReader): string;
var
  mExtension, mFileName, mText: string;
begin
  Result := '';
  for mExtension in cProgramExtensions do
  begin
    mFileName := ChangeFileExt(AProject, mExtension);
    if AReadText(mFileName, mText) then
    begin
      Exit(mFileName);
    end;
  end;
end;

function RequestOf(const AOptions: TJSONObject): TLspSbomRequest;
begin
  Result := Default(TLspSbomRequest);
  Result.Project := TDocumentUris.PathOrSelf(TJsonRead.Text(AOptions, 'project'));
  if Result.Project = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspSbomComponentsText.NoProject].Text);
  end;
  Result.Config := TJsonRead.Text(AOptions, 'config');
  Result.Platform := TJsonRead.Text(AOptions, 'platform');
end;

function ComponentsJson(const ADocument: TSbomDocument; const AUses: TArray<TSbomComponentUse>): TJSONArray;
var
  mComponent: TSbomComponent;
begin
  Result := TJSONArray.Create;
  for mComponent in ADocument.Components do
  begin
    Result.AddElement(ComponentJson(mComponent, UsersOf(AUses, mComponent.Ref)));
  end;
end;

{ TLspSbomComponents }

class function TLspSbomComponents.OriginName(AKind: TSbomComponentKind): string;
begin
  Result := '';
  if AKind = TSbomComponentKind.Installation then
  begin
    Result := 'installation';
  end
  else if AKind = TSbomComponentKind.Library_ then
  begin
    Result := 'library';
  end
  else if AKind = TSbomComponentKind.GroupPackage then
  begin
    Result := 'projectGroup';
  end
  else if (AKind = TSbomComponentKind.RuntimePackage) or (AKind = TSbomComponentKind.RuntimeLibrary) then
  begin
    Result := 'runtimeFile';
  end;
end;

class function TLspSbomComponents.MapStateName(AState: TSbomMapState): string;
begin
  Result := cMapStateNames[AState];
end;

class function TLspSbomComponents.VersionSource(const AComponent: TSbomComponent): string;
begin
  Result := '';
  if AComponent.Version = '' then
  begin
    Exit;
  end;
  // Ein Git-Hinweis heißt: Die Version kam aus Git; die Einstellungen gehen vor und lassen Git ungefragt.
  if HasNote(AComponent, TSbomNotes.cVersionFromTag) then
  begin
    Result := 'gitTag';
  end
  else if HasNote(AComponent, TSbomNotes.cVersionFromCommit) then
  begin
    Result := 'gitCommit';
  end
  else if HasNote(AComponent, TSbomNotes.cFromSettings) then
  begin
    Result := 'settings';
  end;
end;

class function TLspSbomComponents.LicenseSource(const AComponent: TSbomComponent): string;
begin
  Result := '';
  if LicenseOf(AComponent) = '' then
  begin
    Exit;
  end;
  Result := TSbomNotes.LicenseFileOf(AComponent.Notes);
  if (Result = '') and HasNote(AComponent, TSbomNotes.cFromSettings) then
  begin
    Result := 'settings';
  end;
end;

/// <summary>Auftrag aus den Argumenten des Befehls; EJsonRpcError ohne Projekt.</summary>
function RequestOfArguments(const AArguments: TJSONArray): TLspSbomRequest;
var
  mOptions: TJSONObject;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result := RequestOf(mOptions);
end;

/// <summary>Antwort zum Auftrag ARequest (eigene Routine, damit der Hintergrundlauf nur den Record einfängt).
/// </summary>
function AnswerOf(const ARequest: TLspSbomRequest; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mRequest: TLspSbomRequest;
  mResult: TLspSbomResult;
  mError, mProgramFile: string;
  mReader: TSbomTextReader;
begin
  mRequest := ARequest;
  if not ARunner(mRequest, mResult, mError) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  mProgramFile := ProgramOf(mRequest.Project, AReadText);
  mReader :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AReadText(AFileName, AText);
    end;
  Result := TJSONObject.Create;
  Result.AddPair('project', mRequest.Project);
  Result.AddPair('config', mResult.Document.Config);
  Result.AddPair('platform', mResult.Document.Platform);
  Result.AddPair('root', mResult.Document.Root.Name);
  Result.AddPair('units', TJSONNumber.Create(Length(mResult.Document.Units)));
  Result.AddPair('mapState', TLspSbomComponents.MapStateName(mResult.Document.MapState));
  Result.AddPair('mapFile', mResult.Document.MapFile);
  Result.AddPair('mapStamp', TJsonBuild.IsoTime(mResult.Document.MapStamp));
  Result.AddPair('components', ComponentsJson(mResult.Document,
    TSbomUsage.Find(mResult.Document, mProgramFile, mReader)));
end;

class function TLspSbomComponents.Run(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
begin
  Result := AnswerOf(RequestOfArguments(AArguments), ARunner, AReadText);
end;

/// <summary>Schlüssel des Auftrags: Projekt, Konfiguration und Plattform ohne Groß-/Kleinschreibung.</summary>
function KeyOf(const ARequest: TLspSbomRequest): string;
begin
  Result := LowerCase('components|' + ARequest.Project + '|' + ARequest.Config + '|' + ARequest.Platform);
end;

function PendingAnswer(const AProject, AConfig, APlatform: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AProject);
  Result.AddPair('config', AConfig);
  Result.AddPair('platform', APlatform);
  Result.AddPair('pending', TJSONBool.Create(True));
end;

/// <summary>Lauf für sbomComponents; eigene Routine, damit die anonyme Methode nur diese Kopien einfängt.</summary>
function ComponentsProduce(const ARequest: TLspSbomRequest; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TLspSbomJobProduce;
var
  mRequest: TLspSbomRequest;
  mRunner: TLspSbomRunner;
  mReadText: TLspProjectTextReader;
begin
  mRequest := ARequest;
  mRunner := ARunner;
  mReadText := AReadText;
  Result :=
    function: TJSONObject
    begin
      Result := AnswerOf(mRequest, mRunner, mReadText);
    end;
end;

/// <summary>Lauf für atlas.server.sbom; die Argumente gehen als Text in den Thread.</summary>
function SbomProduce(const AArgumentsJson: string; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TLspSbomJobProduce;
var
  mJson: string;
  mRunner: TLspSbomRunner;
  mReadText: TLspProjectTextReader;
begin
  mJson := AArgumentsJson;
  mRunner := ARunner;
  mReadText := AReadText;
  Result :=
    function: TJSONObject
    var
      mArguments: TJSONArray;
    begin
      mArguments := TJsonRead.ParseArray(mJson);
      try
        Result := TLspProjectSbom.Run(mArguments, mRunner, mReadText);
      finally
        mArguments.Free;
      end;
    end;
end;

{ TLspSbomJobs }

constructor TLspSbomJobs.Create(const AClock: TFunc<UInt64>);
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FDone := TDictionary<string, TLspSbomJobDone>.Create(4);
  FClock := AClock;
  if not Assigned(FClock) then
  begin
    FClock :=
      function: UInt64
      begin
        Result := TThread.GetTickCount64;
      end;
  end;
end;

destructor TLspSbomJobs.Destroy;
var
  mDone: TLspSbomJobDone;
begin
  WaitIdle;
  FWorker.Free;
  for mDone in FDone.Values do
  begin
    mDone.Answer.Free;
  end;
  FDone.Free;
  FLock.Free;
  inherited Destroy;
end;

function TLspSbomJobs.JobProc(const AKey: string; const AProduce: TLspSbomJobProduce): TProc;
var
  mKey: string;
  mProduce: TLspSbomJobProduce;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein.
  mKey := AKey;
  mProduce := AProduce;
  Result :=
    procedure
    var
      mAnswer: TJSONObject;
      mError: string;
      mDone, mOld: TLspSbomJobDone;
    begin
      mAnswer := nil;
      mError := '';
      try
        mAnswer := mProduce();
      except
        on E: Exception do
        begin
          mError := E.Message;
        end;
      end;
      System.TMonitor.Enter(FLock);
      try
        if FDone.TryGetValue(mKey, mOld) then
        begin
          mOld.Answer.Free;
        end;
        mDone.Answer := mAnswer;
        mDone.Error := mError;
        mDone.Tick := FClock();
        FDone.AddOrSetValue(mKey, mDone);
        FRunning := False;
      finally
        System.TMonitor.Exit(FLock);
      end;
    end;
end;

procedure TLspSbomJobs.StartJob(const AKey: string; const AProduce: TLspSbomJobProduce);
begin
  // Aufrufer hält FLock; der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FRunning := True;
  Inc(FJobs);
  FWorker := TThread.CreateAnonymousThread(JobProc(AKey, AProduce));
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TLspSbomJobs.Run(const AKey: string; const AProduce: TLspSbomJobProduce;
  APending: TJSONObject): TJSONObject;
var
  mError: string;
  mDone: TLspSbomJobDone;
  mFound: Boolean;
begin
  Result := nil;
  mError := '';
  System.TMonitor.Enter(FLock);
  try
    mFound := FDone.TryGetValue(AKey, mDone);
    if mFound then
    begin
      // Das Ergebnis gilt für diese Anfrage; die nächste rechnet neu.
      FDone.Remove(AKey);
      if FClock() - mDone.Tick > cFreshMs then
      begin
        // Zu alt: Quelltexte und Angaben können sich geändert haben.
        mDone.Answer.Free;
        mFound := False;
      end
      else
      begin
        Result := mDone.Answer;
        mError := mDone.Error;
      end;
    end;
    if not mFound and not FRunning then
    begin
      StartJob(AKey, AProduce);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if (mError <> '') or (Result = nil) then
  begin
    Result.Free;
    Result := APending;
  end
  else
  begin
    APending.Free;
  end;
  if mError <> '' then
  begin
    Result.Free;
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
end;

function TLspSbomJobs.Components(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mRequest: TLspSbomRequest;
begin
  mRequest := RequestOfArguments(AArguments);
  Result := Run(KeyOf(mRequest), ComponentsProduce(mRequest, ARunner, AReadText),
    PendingAnswer(mRequest.Project, mRequest.Config, mRequest.Platform));
end;

function TLspSbomJobs.Sbom(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mProject, mConfig, mPlatform, mKey: string;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProject := TDocumentUris.PathOrSelf(TJsonRead.Text(mOptions, 'project'));
  if (mProject = '') or not TJsonRead.Flag(mOptions, 'background') then
  begin
    // Ohne Hintergrund (Build-Pipeline) bzw. für den Fehler ohne Projekt wie bisher.
    Result := TLspProjectSbom.Run(AArguments, ARunner, AReadText);
    Exit;
  end;
  mConfig := TJsonRead.Text(mOptions, 'config');
  mPlatform := TJsonRead.Text(mOptions, 'platform');
  mKey := LowerCase('sbom|' + mProject + '|' + mConfig + '|' + mPlatform + '|' + TJsonRead.Text(mOptions, 'format') +
    '|' + BoolToStr(TJsonRead.Flag(mOptions, 'write'), True));
  Result := Run(mKey, SbomProduce(AArguments.ToJSON, ARunner, AReadText), PendingAnswer(mProject, mConfig, mPlatform));
end;

function TLspSbomJobs.Jobs: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FJobs;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TLspSbomJobs.WaitIdle;
var
  mWorker: TThread;
begin
  // Nur Run startet und gibt Arbeiter frei (unter FLock); warten ohne Sperre.
  mWorker := TTextLocked.ReadMonitored<TThread>(FLock, FWorker);
  if mWorker <> nil then
  begin
    mWorker.WaitFor;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.SbomComponents', cTexts);

end.
