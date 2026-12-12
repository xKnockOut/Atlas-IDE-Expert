unit Lsp.SbomComponents;

// Befehl atlas.server.sbomComponents (#3618): Die Stückliste des aktiven Projekts für das Fenster „Atlas Components“
// der IDE, ohne Datei zu schreiben. Argument:
//   [{ "project": Pfad oder URI der .dproj, "config": "Release", "platform": "Win32" }]
// Antwort:
//   { project, config, platform, root: Name des Programms, units: Zahl der Units der Hülle,
//     mapState: notUsed | reconciled | stale | notFound | unreadable, mapFile: Pfad der Map-Datei, mapStamp: ISO 8601 (UTC),
//     components: [{ id, origin, name, version, license, supplier, purl, versionSource, licenseSource, missing,
//       folder, units, usedBy, file, reason, sha256 }] }
// origin: installation, library, projectGroup, runtimeFile (die Gruppen der Liste). license ist die Kennung bzw. der
// Name der Lizenz, '' = unbekannt; missing nennt, was fehlt (version, license). versionSource: gitTag, gitCommit,
// settings oder ''; licenseSource: Name der Lizenzdatei, settings oder ''. usedBy nennt die Units des Projekts, die
// eine Unit der Komponente einbinden (Atlas.Common.Sbom.Usage). Die Stückliste bildet Core.Sbom über den Runner.
//
// Gerechnet wird im Hintergrund (TLspSbomComponentsJobs, Muster wie Lsp.Hotspots): Die uses-Hülle liest und zerlegt
// jede erreichte Unit samt Installation (bei Atlas selbst über 1400 Dateien), dazu Git je Bibliothek und Prüfsummen
// der Laufzeitdateien; das dauert in einer großen Projektgruppe neben dem Index länger als das Zeitlimit einer Anfrage
// (requestTimeoutMs, 10 s). Solange kein Ergebnis zum Auftrag (Projekt, Konfiguration, Plattform) da ist, antwortet
// der Befehl sofort mit { project, config, platform, pending: true }; der Client fragt später wieder. Ein fertiges
// Ergebnis bzw. ein Fehler gilt für die nächste Anfrage zum selben Auftrag, danach wird neu gerechnet.

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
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

  /// <summary>Hintergrundrechnung für atlas.server.sbomComponents: höchstens ein Lauf zugleich; ein fertiges Ergebnis
  /// gilt für die nächste Anfrage zum selben Auftrag.</summary>
  TLspSbomComponentsJobs = class
  private
    /// <summary>Schützt Lauf und fertiges Ergebnis.</summary>
    FLock: TObject;
    FWorker: TThread;
    FRunning: Boolean;
    /// <summary>Auftrag (Projekt, Konfiguration, Plattform) des fertigen Ergebnisses; '' = keins.</summary>
    FDoneKey: string;
    FDone: TJSONObject;
    FDoneError: string;
    FJobs: Integer;
    function JobProc(const AKey: string; const ARequest: TLspSbomRequest; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TProc;
    procedure StartJob(const AKey: string; const ARequest: TLspSbomRequest; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader);
  public
    constructor Create;
    /// <summary>Wartet auf einen laufenden Lauf.</summary>
    destructor Destroy; override;
    /// <summary>Antwort wie TLspSbomComponents.Run, solange gerechnet wird { project, config, platform,
    /// pending: true }. EJsonRpcError ohne Projekt (sofort) und wenn der Lauf scheiterte (bei der Abfrage danach).
    /// Der Aufrufer übernimmt das Objekt.</summary>
    function Execute(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TJSONObject;
    /// <summary>Wie oft ein Lauf gestartet wurde (Tests).</summary>
    function Jobs: Integer;
    /// <summary>Wartet, bis kein Lauf mehr läuft (Tests).</summary>
    procedure WaitIdle;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Usage,
  Atlas.Text.Locked;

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
  Result := LowerCase(ARequest.Project + '|' + ARequest.Config + '|' + ARequest.Platform);
end;

function PendingAnswer(const ARequest: TLspSbomRequest): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', ARequest.Project);
  Result.AddPair('config', ARequest.Config);
  Result.AddPair('platform', ARequest.Platform);
  Result.AddPair('pending', TJSONBool.Create(True));
end;

{ TLspSbomComponentsJobs }

constructor TLspSbomComponentsJobs.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
end;

destructor TLspSbomComponentsJobs.Destroy;
begin
  WaitIdle;
  FWorker.Free;
  FDone.Free;
  FLock.Free;
  inherited Destroy;
end;

function TLspSbomComponentsJobs.JobProc(const AKey: string; const ARequest: TLspSbomRequest;
  const ARunner: TLspSbomRunner; const AReadText: TLspProjectTextReader): TProc;
var
  mKey: string;
  mRequest: TLspSbomRequest;
  mRunner: TLspSbomRunner;
  mReadText: TLspProjectTextReader;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein.
  mKey := AKey;
  mRequest := ARequest;
  mRunner := ARunner;
  mReadText := AReadText;
  Result :=
    procedure
    var
      mAnswer: TJSONObject;
      mError: string;
    begin
      mAnswer := nil;
      mError := '';
      try
        mAnswer := AnswerOf(mRequest, mRunner, mReadText);
      except
        on E: Exception do
        begin
          mError := E.Message;
        end;
      end;
      System.TMonitor.Enter(FLock);
      try
        FreeAndNil(FDone);
        FDoneKey := mKey;
        FDone := mAnswer;
        FDoneError := mError;
        FRunning := False;
      finally
        System.TMonitor.Exit(FLock);
      end;
    end;
end;

procedure TLspSbomComponentsJobs.StartJob(const AKey: string; const ARequest: TLspSbomRequest;
  const ARunner: TLspSbomRunner; const AReadText: TLspProjectTextReader);
begin
  // Aufrufer hält FLock; der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FRunning := True;
  Inc(FJobs);
  FWorker := TThread.CreateAnonymousThread(JobProc(AKey, ARequest, ARunner, AReadText));
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TLspSbomComponentsJobs.Execute(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mRequest: TLspSbomRequest;
  mKey, mError: string;
begin
  mRequest := RequestOfArguments(AArguments);
  mKey := KeyOf(mRequest);
  Result := nil;
  mError := '';
  System.TMonitor.Enter(FLock);
  try
    if not FRunning and (FDoneKey = mKey) then
    begin
      // Das Ergebnis gilt für diese Anfrage; die nächste rechnet neu (Quelltexte und Angaben ändern sich).
      Result := FDone;
      FDone := nil;
      mError := FDoneError;
      FDoneKey := '';
      FDoneError := '';
    end
    else if not FRunning then
    begin
      StartJob(mKey, mRequest, ARunner, AReadText);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if mError <> '' then
  begin
    Result.Free;
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  if Result = nil then
  begin
    Result := PendingAnswer(mRequest);
  end;
end;

function TLspSbomComponentsJobs.Jobs: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FJobs;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TLspSbomComponentsJobs.WaitIdle;
var
  mWorker: TThread;
begin
  System.TMonitor.Enter(FLock);
  try
    mWorker := FWorker;
  finally
    System.TMonitor.Exit(FLock);
  end;
  // Nur Execute startet und gibt Arbeiter frei (unter FLock); warten ohne Sperre.
  if mWorker <> nil then
  begin
    mWorker.WaitFor;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.SbomComponents', cTexts);

end.
