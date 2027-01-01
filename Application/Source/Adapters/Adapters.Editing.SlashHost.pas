/// <summary>Adapter für Editing: Projekt- und Editorzugriff für Schnellbefehle wie /define, /config und /dfm
/// (ISlashHost).</summary>
/// <remarks>
/// Host-Adapter für Editing: implementiert ISlashHost (Projekt- und Editorzugriff für Schnellbefehle wie
/// /define, /config und /dfm, #301) aus dem Vertrag von Editing. Erzeugt nur in Shell.Composition.Slash.
///
/// Projekt- und Editorzugriff für Schnellbefehle wie
/// /define, /config und /dfm (#301). Schreibt die .dproj in ihrer Kodierung
/// zurück, lädt den Ordner neu und schickt window/showDocument an den Editor.
/// Kann der Client workspace/applyEdit (das Plugin, #397), geht die Änderung
/// an ihn statt auf die Platte, damit die IDE sie nicht beim Speichern des
/// Projekts überschreibt; neu geladen wird nach seiner Antwort. Lehnt er ab,
/// bleibt die Datei unverändert und der Editor zeigt den Grund.
///
/// Schnellbefehle laufen in einem Worker-Thread (onTypeFormatting). Neu geladen
/// wird nur im Thread der Nachrichtenschleife: WriteProject
/// und SelectBuild stellen das über RunInLoop dorthin.
///
/// WriteFiles (/unit, #297) legt mehrere Dateien in einem WorkspaceEdit an
/// bzw. ersetzt sie und öffnet danach die neue Unit; ohne Editor auf der Platte
/// (neue Dateien in der Kodierung der Datei des Befehls, sonst UTF-8 mit BOM,
/// Zeilenende wie im Text, #299/#121; vorhandene in ihrer Kodierung).
///
/// Vorhandene Dateien mit ungelösten Merge-Konflikten ändert der Host nicht; der Editor zeigt den Grund.</remarks>
unit Adapters.Editing.SlashHost;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Editing.Contract,
  Core.Workspace,
  Atlas.Common.Semantics.Contract,
  Adapters.Editing.SlashHost.Internals.Findings;

type
  /// <summary>Ordner zur Datei AUri; nil ohne.</summary>
  TWorkspaceOfFunc = reference to function(const AUri: string): TCoreWorkspace;
  /// <summary>Kopie des Projekts zur Datei AUri; False ohne. Wird aus Anfrage-Threads gerufen.</summary>
  TSlashProjectFunc = reference to function(const AUri: string; out AProject: TProjectInfo): Boolean;
  TReadTextFunc = TDocumentReadText;
  THeaderTemplateFunc = reference to function(const AUri: string): string;
  /// <summary>Wert der Einstellung slashCommands.AName zur Datei AUri.</summary>
  TSlashSettingFunc = reference to function(const AUri, AName: string): string;

  /// <summary>Dienste von Rules für die Schnellbefehle.</summary>
  TSlashHostRules = Adapters.Editing.SlashHost.Internals.Findings.TSlashHostRules;

  /// <summary>Woher der Host Ordner, Dateien und Einstellungen bekommt. WorkspaceOf, ProjectOf, ReadText und
  /// HeaderTemplate sind Pflicht; die übrigen dürfen fehlen (siehe Eigenschaften des Hosts).</summary>
  TSlashHostSources = record
    /// <summary>Nur in der Nachrichtenschleife: Sonst kann sie den Ordner entfernen, während der Befehl ihn liest.
    /// </summary>
    WorkspaceOf: TWorkspaceOfFunc;
    ProjectOf: TSlashProjectFunc;
    ReadText: TReadTextFunc;
    HeaderTemplate: THeaderTemplateFunc;
    SettingOf: TSlashSettingFunc;
    TestUnitOf: TSlashTestUnitFunc;
    UsesContextOf: TSlashUsesContextFunc;
    /// <summary>Codepages je Ordner für Dateien ohne BOM; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    /// <summary>Quellen mit den drei Pflichtfunktionen, die übrigen leer.</summary>
    class function New(const AWorkspaceOf: TWorkspaceOfFunc; const AProjectOf: TSlashProjectFunc;
      const AReadText: TReadTextFunc; const AHeaderTemplate: THeaderTemplateFunc): TSlashHostSources; static;
  end;

  TSlashHostAdapter = class(TInterfacedObject, ISlashHost)
  private
    FSources: TSlashHostSources;
    FTransport: IJsonRpcTransport;
    FLogger: ILogger;
    FRequestId: Integer;
    FDispatcher: TJsonRpcDispatcher;
    FClientAppliesEdits: TFunc<Boolean>;
    FRunInLoop: TJsonRpcScheduler;
    FRules: TSlashHostRules;
    /// <summary>True, wenn das Plugin die Änderungen selbst anwendet (in der IDE über den Client).</summary>
    function ClientWrites: Boolean;
    /// <summary>Schickt AEdit (wird übernommen) an den Client; nach Erfolg Reload und AAfter.</summary>
    procedure SendEdit(const AUri, ADescription: string; AEdit: TJSONObject; const AAfter: TProc); overload;
    /// <summary>Wie oben; AReload: Ordner nach Erfolg neu laden (Projektdateien), sonst nur protokollieren.</summary>
    procedure SendEdit(const AUri, ADescription: string; AEdit: TJSONObject; const AAfter: TProc;
      AReload: Boolean); overload;
    /// <summary>Schreibt AText über den Client in die Datei AFileName (URI AUri); False, wenn der Client nicht
    /// schreibt.</summary>
    function WriteThroughClient(const AUri, AFileName, AText: string): Boolean;
    /// <summary>Führt AWork im Thread der Nachrichtenschleife aus (über RunInLoop), sonst sofort.</summary>
    procedure InLoop(const AWork: TProc);
    /// <summary>Enthält eine der Dateien AFileNames noch Merge-Konflikte? Meldet dann, dass ADescription nicht geändert
    /// wurde.</summary>
    function RefusedByConflict(const AFileNames: TArray<string>; const ADescription: string): Boolean;
  public
    /// <summary>ADispatcher und AClientAppliesEdits dürfen nil sein; dann schreibt der Host selbst.</summary>
    constructor Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
      const ALogger: ILogger; ADispatcher: TJsonRpcDispatcher; const AClientAppliesEdits: TFunc<Boolean>); overload;
    /// <summary>Wie oben mit AClientAppliesEdits = nil.</summary>
    constructor Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
      const ALogger: ILogger; ADispatcher: TJsonRpcDispatcher); overload;
    /// <summary>Wie oben mit ADispatcher = nil und AClientAppliesEdits = nil.</summary>
    constructor Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
      const ALogger: ILogger); overload;
    /// <inheritdoc/>
    function Project(const AUri: string; out AProject: TProjectInfo): Boolean;
    /// <inheritdoc/>
    function ReadFile(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function DirectoryExists(const APath: string): Boolean;
    /// <inheritdoc/>
    procedure WriteProject(const AUri, AText: string);
    /// <inheritdoc/>
    procedure SelectBuild(const AUri, AConfig, APlatform: string);
    /// <inheritdoc/>
    procedure ShowDocument(const AFileName: string; const ASelection: TTextRange);
    /// <inheritdoc/>
    function HeaderTemplate(const AUri: string): string;
    /// <inheritdoc/>
    procedure WriteFiles(const AUri: string; const AFiles: TArray<TSlashFile>; const AShow: string);
    /// <inheritdoc/>
    function Setting(const AUri, AName: string): string;
    /// <inheritdoc/>
    function TestUnit(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean;
    /// <inheritdoc/>
    procedure Notify(const AUri, AMessage: string);
    /// <inheritdoc/>
    procedure MoveCursor(const AUri: string; const APosition: TTextPosition);
    /// <inheritdoc/>
    function RuleIdsAt(const AUri, AText: string; ALine: Integer; out AIds: TArray<string>): Boolean;
    /// <inheritdoc/>
    function UsesContext(const AUri: string; out AContext: TUsesContext): Boolean;
    /// <inheritdoc/>
    function FindingsAt(const AUri, AText: string; ALine: Integer; out AFindings: TArray<TSlashFinding>): Boolean;
    /// <summary>Eine Änderung an einer Quelldatei (resourcestring in eine andere Unit, #473): im Editor über
    /// workspace/applyEdit in deren Puffer, ohne neu zu laden; ohne Editor ANewText auf die Platte in der
    /// Kodierung der Datei.</summary>
    procedure EditFile(const AUri, AFileName, ANewText: string; const AEdit: TTextEdit);
    /// <summary>Dienste von Rules für /ignore, /fix und /explain (#297, #300); ohne Aufruf gilt für /ignore jede Regel,
    /// und es gibt keine Regeltreffer.</summary>
    procedure UseRules(const ARules: TSlashHostRules);
    /// <summary>Einstellungen slashCommands.* zur Datei (#299, #304); ohne Zuweisung ''.</summary>
    property SettingOf: TSlashSettingFunc read FSources.SettingOf write FSources.SettingOf;
    /// <summary>Testunit zur Unit (/test, #295); ohne Zuweisung keine.</summary>
    property TestUnitOf: TSlashTestUnitFunc read FSources.TestUnitOf write FSources.TestUnitOf;
    /// <summary>Index und usesKeep (/sortuses, #297); ohne Zuweisung wird nur sortiert.</summary>
    property UsesContextOf: TSlashUsesContextFunc read FSources.UsesContextOf write FSources.UsesContextOf;
    /// <summary>Stellt Arbeit in die Nachrichtenschleife (TJsonRpcConnection.Queue). Reload und SelectBuild
    /// laufen nur dort; ohne Zuweisung (in Tests) sofort.</summary>
    property RunInLoop: TJsonRpcScheduler read FRunInLoop write FRunInLoop;
  end;

implementation

uses
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.JsonRpc.ApplyEdit,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TSlashHostText = (NotChanged, ResourceUnit, NoTestUnits);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TSlashHostText] of TAtlasText = (
    (De: 'Atlas: %s wurde nicht geändert (%s).'; En: 'Atlas: %s was not changed (%s).'),
    (De: 'Die Unit für resourcestrings'; En: 'The unit for resourcestrings'),
    (De: 'Testunits sind hier nicht verfügbar'; En: 'Test units are not available here'));

{ TSlashHostSources }

class function TSlashHostSources.New(const AWorkspaceOf: TWorkspaceOfFunc; const AProjectOf: TSlashProjectFunc;
  const AReadText: TReadTextFunc; const AHeaderTemplate: THeaderTemplateFunc): TSlashHostSources;
begin
  Result := Default(TSlashHostSources);
  Result.WorkspaceOf := AWorkspaceOf;
  Result.ProjectOf := AProjectOf;
  Result.ReadText := AReadText;
  Result.HeaderTemplate := AHeaderTemplate;
end;

{ TSlashHostAdapter }

constructor TSlashHostAdapter.Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
  const ALogger: ILogger; ADispatcher: TJsonRpcDispatcher; const AClientAppliesEdits: TFunc<Boolean>);
begin
  inherited Create;
  FSources := ASources;
  FTransport := ATransport;
  FLogger := ALogger;
  FDispatcher := ADispatcher;
  FClientAppliesEdits := AClientAppliesEdits;
end;

constructor TSlashHostAdapter.Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
  const ALogger: ILogger; ADispatcher: TJsonRpcDispatcher);
begin
  Create(ASources, ATransport, ALogger, ADispatcher, nil);
end;

constructor TSlashHostAdapter.Create(const ASources: TSlashHostSources; const ATransport: IJsonRpcTransport;
  const ALogger: ILogger);
begin
  Create(ASources, ATransport, ALogger, nil, nil);
end;

function TSlashHostAdapter.ClientWrites: Boolean;
begin
  Result := (FDispatcher <> nil) and Assigned(FClientAppliesEdits) and FClientAppliesEdits();
end;

procedure TSlashHostAdapter.SendEdit(const AUri, ADescription: string; AEdit: TJSONObject; const AAfter: TProc);
begin
  SendEdit(AUri, ADescription, AEdit, AAfter, True);
end;

function TSlashHostAdapter.WriteThroughClient(const AUri, AFileName, AText: string): Boolean;
var
  mOldText: string;
  mFileFormat: TFileFormat;
begin
  Result := ClientWrites;
  if not Result then
  begin
    Exit;
  end;
  mOldText := TFileEncoding.LoadFromFile(AFileName, FSources.Encodings, mFileFormat);
  SendEdit(AUri, ExtractFileName(AFileName), TApplyEdit.ReplaceAll(AFileName, mOldText, AText), nil);
end;

var
  ShowRequests: Integer;

/// <summary>window/showDocument an den Editor; ohne Self, damit es auch nach der Antwort des Clients läuft.</summary>
procedure SendShowDocument(const ATransport: IJsonRpcTransport; const AFileName: string;
  const ASelection: TTextRange);
var
  mRequest, mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  mParams.AddPair('uri', TDocumentUris.FromPath(AFileName));
  mParams.AddPair('takeFocus', TJSONBool.Create(True));
  mParams.AddPair('selection', TLspPositions.RangeToJson(ASelection));
  mRequest := TJSONObject.Create;
  try
    mRequest.AddPair('jsonrpc', '2.0');
    mRequest.AddPair('id', Format('atlas/showDocument/%d', [AtomicIncrement(ShowRequests)]));
    mRequest.AddPair('method', 'window/showDocument');
    mRequest.AddPair('params', mParams);
    ATransport.WriteMessage(mRequest);
  finally
    mRequest.Free;
  end;
end;

procedure TSlashHostAdapter.InLoop(const AWork: TProc);
begin
  if Assigned(FRunInLoop) then
  begin
    FRunInLoop(AWork);
  end
  else
  begin
    AWork();
  end;
end;

function TSlashHostAdapter.Project(const AUri: string; out AProject: TProjectInfo): Boolean;
begin
  Result := FSources.ProjectOf(AUri, AProject);
end;

type
  /// <summary>Was die Antwort auf workspace/applyEdit eines Schnellbefehls braucht; die Antwort kommt später in der
  /// Nachrichtenschleife (ExpectResponse), deshalb als Kopie statt über Self.</summary>
  TSlashEditAnswer = record
    Logger: ILogger;
    Transport: IJsonRpcTransport;
    WorkspaceOf: TWorkspaceOfFunc;
    Uri: string;
    Description: string;
    After: TProc;
    Reload: Boolean;
    procedure Handle(const AResponse: TJSONObject);
  end;

/// <summary>Meldet dem Benutzer und im Protokoll, dass ADescription wegen AReason nicht geändert wurde.</summary>
procedure ShowNotChanged(const ALogger: ILogger; const ATransport: IJsonRpcTransport;
  const ADescription, AReason: string);
var
  mMessage: TJSONObject;
begin
  ALogger.Warning(Format('%s nicht geändert: %s', [TLogMarks.Text(ADescription), TLogMarks.Text(AReason)]));
  mMessage := TJSONObject.Create;
  try
    mMessage.AddPair('jsonrpc', '2.0');
    mMessage.AddPair('method', 'window/showMessage');
    mMessage.AddPair('params', TJSONObject.Create.AddPair('type', TJSONNumber.Create(2))
      .AddPair('message', cTexts[TSlashHostText.NotChanged].Fmt([ADescription, AReason])));
    ATransport.WriteMessage(mMessage);
  finally
    mMessage.Free;
  end;
end;

{ TSlashEditAnswer }

procedure TSlashEditAnswer.Handle(const AResponse: TJSONObject);
var
  mReason: string;
  mTarget: TCoreWorkspace;
begin
  if not TApplyEdit.ReadResult(AResponse, mReason) then
  begin
    ShowNotChanged(Logger, Transport, Description, mReason);
    Exit;
  end;
  Logger.Info(Format('%s geändert (Schnellbefehl, über den Editor)', [TLogMarks.Text(Description)]));
  if Reload and Assigned(WorkspaceOf) then
  begin
    mTarget := WorkspaceOf(Uri);
    if mTarget <> nil then
    begin
      mTarget.Reload;
    end;
  end;
  if Assigned(After) then
  begin
    After();
  end;
end;

function AnswerHandler(const AAnswer: TSlashEditAnswer): TJsonRpcResponseHandler;
var
  mAnswer: TSlashEditAnswer;
begin
  mAnswer := AAnswer;
  Result :=
    procedure(const AResponse: TJSONObject)
    begin
      mAnswer.Handle(AResponse);
    end;
end;

procedure TSlashHostAdapter.SendEdit(const AUri, ADescription: string; AEdit: TJSONObject; const AAfter: TProc;
  AReload: Boolean);
var
  mId: string;
  mAnswer: TSlashEditAnswer;
  mRequest: TJSONObject;
begin
  mId := Format('atlas/applyEdit/%d', [AtomicIncrement(FRequestId)]);
  mAnswer.Logger := FLogger;
  mAnswer.Transport := FTransport;
  mAnswer.WorkspaceOf := FSources.WorkspaceOf;
  mAnswer.Uri := AUri;
  mAnswer.Description := ADescription;
  mAnswer.After := AAfter;
  mAnswer.Reload := AReload;
  FDispatcher.ExpectResponse(mId, AnswerHandler(mAnswer));
  mRequest := TApplyEdit.Request(mId, 'Atlas: Schnellbefehl', AEdit);
  try
    try
      FTransport.WriteMessage(mRequest);
    except
      FDispatcher.ForgetResponse(mId);
      raise;
    end;
  finally
    mRequest.Free;
  end;
end;

function TSlashHostAdapter.RefusedByConflict(const AFileNames: TArray<string>; const ADescription: string): Boolean;
var
  mReason: string;
begin
  Result := TConflictGuard.BlocksAny(AFileNames,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := ReadFile(AFileName, AText);
    end, mReason);
  if Result then
  begin
    ShowNotChanged(FLogger, FTransport, ADescription, mReason);
  end;
end;

function TSlashHostAdapter.ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  Result := FSources.ReadText(AFileName, AText);
end;

function TSlashHostAdapter.DirectoryExists(const APath: string): Boolean;
begin
  Result := System.SysUtils.DirectoryExists(APath);
end;

procedure TSlashHostAdapter.WriteProject(const AUri, AText: string);
var
  mInfo: TProjectInfo;
  mFileFormat: TFileFormat;
  mWorkspaceOf: TWorkspaceOfFunc;
  mUri: string;
begin
  if not FSources.ProjectOf(AUri, mInfo) or
    RefusedByConflict([mInfo.FileName], ExtractFileName(mInfo.FileName)) then
  begin
    Exit;
  end;
  try
    // In der IDE über das Plugin, nicht auf die Platte (#397).
    if WriteThroughClient(AUri, mInfo.FileName, AText) then
    begin
      Exit;
    end;
    // Kodierung und Zeilenumbrüche der vorhandenen Datei beibehalten.
    TFileEncoding.LoadFromFile(mInfo.FileName, FSources.Encodings, mFileFormat);
    TFileEncoding.SaveToFile(mInfo.FileName, AText, mFileFormat);
    FLogger.Info(Format('%s geändert (Schnellbefehl)', [TLogMarks.Path(mInfo.FileName)]));
  except
    on E: Exception do
    begin
      FLogger.Error(Format('%s ließ sich nicht schreiben: %s', [TLogMarks.Path(mInfo.FileName),
        TLogMarks.Text(E.Message)]));
      Exit;
    end;
  end;
  // const-Parameter lassen sich nicht einfangen.
  mWorkspaceOf := FSources.WorkspaceOf;
  mUri := AUri;
  InLoop(
    procedure
    var
      Target: TCoreWorkspace;
    begin
      // In der Schleife neu suchen: Bis dahin kann der Ordner geschlossen worden sein.
      Target := mWorkspaceOf(mUri);
      if Target <> nil then
      begin
        Target.Reload;
      end;
    end);
end;

procedure TSlashHostAdapter.SelectBuild(const AUri, AConfig, APlatform: string);
var
  mWorkspaceOf: TWorkspaceOfFunc;
  mLogger: ILogger;
  mUri, mConfig, mPlatformName: string;
begin
  // const-Parameter lassen sich nicht einfangen; Self auch nicht (der Host kann vorher frei werden).
  mWorkspaceOf := FSources.WorkspaceOf;
  mLogger := FLogger;
  mUri := AUri;
  mConfig := AConfig;
  mPlatformName := APlatform;
  InLoop(
    procedure
    var
      Workspace: TCoreWorkspace;
      Error: string;
    begin
      // Wählt Konfiguration und Plattform und lädt neu: nur in der Schleife.
      Workspace := mWorkspaceOf(mUri);
      if (Workspace <> nil) and not Workspace.SelectBuild(mConfig, mPlatformName, nil, False, Error) then
      begin
        mLogger.Warning(Error);
      end;
    end);
end;

procedure TSlashHostAdapter.ShowDocument(const AFileName: string; const ASelection: TTextRange);
begin
  SendShowDocument(FTransport, AFileName, ASelection);
end;

function TSlashHostAdapter.HeaderTemplate(const AUri: string): string;
begin
  Result := FSources.HeaderTemplate(AUri);
end;

function TSlashHostAdapter.Setting(const AUri, AName: string): string;
begin
  Result := '';
  if Assigned(FSources.SettingOf) then
  begin
    Result := FSources.SettingOf(AUri, AName);
  end;
end;

function TSlashHostAdapter.TestUnit(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean;
begin
  ATarget := Default(TSlashTestUnit);
  if not Assigned(FSources.TestUnitOf) then
  begin
    ATarget.Reason := cTexts[TSlashHostText.NoTestUnits].Text;
    Exit(False);
  end;
  Result := FSources.TestUnitOf(AUri, AText, ATarget);
end;

procedure TSlashHostAdapter.Notify(const AUri, AMessage: string);
var
  mTransport: IJsonRpcTransport;
  mText: string;
begin
  // Erst nach der Antwort mit den Änderungen (Nachrichtenschleife), damit der Hinweis zu ihnen passt.
  mTransport := FTransport;
  mText := 'Atlas: ' + AMessage;
  InLoop(
    procedure
    var
      Message: TJSONObject;
    begin
      Message := TJSONObject.Create;
      try
        Message.AddPair('jsonrpc', '2.0');
        Message.AddPair('method', 'window/showMessage');
        Message.AddPair('params', TJSONObject.Create.AddPair('type', TJSONNumber.Create(3)).AddPair('message', mText));
        mTransport.WriteMessage(Message);
      finally
        Message.Free;
      end;
    end);
end;

procedure TSlashHostAdapter.MoveCursor(const AUri: string; const APosition: TTextPosition);
var
  mTransport: IJsonRpcTransport;
  mFileName: string;
  mTarget: TTextRange;
begin
  // Wie Notify erst nach der Antwort: Die Position gilt im Text mit den Änderungen.
  mTransport := FTransport;
  mFileName := TDocumentUris.ToPath(AUri);
  mTarget := TTextRange.Create(APosition, APosition);
  InLoop(
    procedure
    begin
      SendShowDocument(mTransport, mFileName, mTarget);
    end);
end;

procedure TSlashHostAdapter.UseRules(const ARules: TSlashHostRules);
begin
  FRules := ARules;
end;

function TSlashHostAdapter.RuleIdsAt(const AUri, AText: string; ALine: Integer; out AIds: TArray<string>): Boolean;
begin
  AIds := nil;
  Result := Assigned(FRules.ContextFor) and TSlashRuleFindings.IdsAt(FRules, AUri, AText, ALine, AIds);
end;

function TSlashHostAdapter.UsesContext(const AUri: string; out AContext: TUsesContext): Boolean;
begin
  AContext := Default(TUsesContext);
  Result := Assigned(FSources.UsesContextOf) and FSources.UsesContextOf(AUri, AContext);
end;

function TSlashHostAdapter.FindingsAt(const AUri, AText: string; ALine: Integer;
  out AFindings: TArray<TSlashFinding>): Boolean;
begin
  AFindings := nil;
  Result := Assigned(FRules.ContextFor) and TSlashRuleFindings.At(FRules, AUri, AText, ALine, AFindings);
end;

procedure TSlashHostAdapter.EditFile(const AUri, AFileName, ANewText: string; const AEdit: TTextEdit);
var
  mFileFormat: TFileFormat;
begin
  if RefusedByConflict([AFileName], ExtractFileName(AFileName)) then
  begin
    Exit;
  end;
  if ClientWrites then
  begin
    SendEdit(AUri, cTexts[TSlashHostText.ResourceUnit].Text, TApplyEdit.TextEdits(AFileName, [AEdit]), nil, False);
    Exit;
  end;
  TFileEncoding.LoadFromFile(AFileName, FSources.Encodings, mFileFormat);
  TFileEncoding.SaveToFile(AFileName, ANewText, mFileFormat);
  FLogger.Info('resourcestring eingetragen');
end;

/// <summary>Format einer neuen Datei (#299, #121): Kodierung der Datei AUri, sonst UTF-8 mit BOM; Zeilenende
/// wie in AText.</summary>
function NewFileFormat(const AUri, AText: string; const AEncodings: IFileEncodings): TFileFormat;
var
  mSibling: string;
begin
  Result := TFileFormat.Create(TFileEncodingKind.Utf8Bom, TLineBreakStyle.CRLF);
  mSibling := '';
  if AUri <> '' then
  begin
    mSibling := TDocumentUris.ToPath(AUri);
  end;
  if (mSibling <> '') and FileExists(mSibling) then
    try
      TFileEncoding.LoadFromFile(mSibling, AEncodings, Result);
    except
      on EFileEncodingError do
        Result := TFileFormat.Create(TFileEncodingKind.Utf8Bom, TLineBreakStyle.CRLF);
    end;
  Result.MixedLineBreaks := False;
  if Pos(#13#10, AText) > 0 then
  begin
    Result.LineBreak := TLineBreakStyle.CRLF;
  end
  else if Pos(#10, AText) > 0 then
  begin
    Result.LineBreak := TLineBreakStyle.LF;
  end;
end;

// Dateinamen ohne Pfad, durch Komma getrennt.
function FileNames(const AFiles: TArray<TSlashFile>): string;
var
  mItem: TSlashFile;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mItem in AFiles do
  begin
    mNames := mNames + [ExtractFileName(mItem.FileName)];
  end;
  Result := string.Join(', ', mNames);
end;

// Pfade der Dateien, die es schon gibt.
function ExistingNames(const AFiles: TArray<TSlashFile>): TArray<string>;
var
  mItem: TSlashFile;
begin
  Result := nil;
  for mItem in AFiles do
  begin
    if not mItem.New then
    begin
      Result := Result + [mItem.FileName];
    end;
  end;
end;

// Änderungen für workspace/applyEdit: neue Dateien und Ersetzen des bisherigen Inhalts.
function FileChanges(const AFiles: TArray<TSlashFile>; const AEncodings: IFileEncodings): TArray<TApplyEditChange>;
var
  mItem: TSlashFile;
  mFormat: TFileFormat;
  mOldText: string;
begin
  Result := nil;
  for mItem in AFiles do
  begin
    mOldText := '';
    if not mItem.New then
    begin
      mOldText := TFileEncoding.LoadFromFile(mItem.FileName, AEncodings, mFormat);
    end;
    Result := Result + [TApplyEditChange.Create(mItem.FileName, mOldText, mItem.Text, mItem.New)];
  end;
end;

// Schreibt AFiles auf die Platte: neue Dateien im Format der Umgebung, bestehende in ihrem bisherigen.
procedure WriteToDisk(const AUri: string; const AFiles: TArray<TSlashFile>; const AEncodings: IFileEncodings);
var
  mItem: TSlashFile;
  mFormat: TFileFormat;
begin
  for mItem in AFiles do
  begin
    if mItem.New then
    begin
      ForceDirectories(ExtractFileDir(mItem.FileName));
      mFormat := NewFileFormat(AUri, mItem.Text, AEncodings);
    end
    else
    begin
      TFileEncoding.LoadFromFile(mItem.FileName, AEncodings, mFormat);
    end;
    TFileEncoding.SaveToFile(mItem.FileName, mItem.Text, mFormat);
  end;
end;

// Zeigt AShow im Editor ('' = nichts).
function ShowAfter(const ATransport: IJsonRpcTransport; const AShow: string): TProc;
var
  mTransport: IJsonRpcTransport;
  mShow: string;
begin
  mTransport := ATransport;
  mShow := AShow;
  Result :=
    procedure
    begin
      if mShow <> '' then
      begin
        SendShowDocument(mTransport, mShow, TTextRange.Create(0, 0, 0, 0));
      end;
    end;
end;

// Lädt den Ordner zu AUri neu und zeigt danach AShow.
function ReloadAndShow(const AWorkspaceOf: TWorkspaceOfFunc; const AUri: string; const AShowAfter: TProc): TProc;
var
  mWorkspaceOf: TWorkspaceOfFunc;
  mUri: string;
  mShowAfter: TProc;
begin
  mWorkspaceOf := AWorkspaceOf;
  mUri := AUri;
  mShowAfter := AShowAfter;
  Result :=
    procedure
    var
      mTarget: TCoreWorkspace;
    begin
      // In der Schleife neu suchen: Bis dahin kann der Ordner geschlossen worden sein.
      mTarget := mWorkspaceOf(mUri);
      if mTarget <> nil then
      begin
        mTarget.Reload;
      end;
      mShowAfter();
    end;
end;

procedure TSlashHostAdapter.WriteFiles(const AUri: string; const AFiles: TArray<TSlashFile>; const AShow: string);
var
  mDescription: string;
begin
  mDescription := FileNames(AFiles);
  if RefusedByConflict(ExistingNames(AFiles), mDescription) then
  begin
    Exit;
  end;
  try
    // In der IDE über das Plugin, damit neue und geänderte Dateien in ihren Puffern landen (#397).
    if ClientWrites then
    begin
      SendEdit(AUri, mDescription, TApplyEdit.Files(FileChanges(AFiles, FSources.Encodings)), ShowAfter(FTransport,
        AShow));
      Exit;
    end;
    WriteToDisk(AUri, AFiles, FSources.Encodings);
    FLogger.Info(Format('%s geschrieben (Schnellbefehl)', [TLogMarks.Text(mDescription)]));
  except
    on E: Exception do
    begin
      FLogger.Error(Format('%s ließ sich nicht schreiben: %s', [TLogMarks.Text(mDescription),
        TLogMarks.Text(E.Message)]));
      Exit;
    end;
  end;
  InLoop(ReloadAndShow(FSources.WorkspaceOf, AUri, ShowAfter(FTransport, AShow)));
end;

initialization
  TAtlasTextTables.Add('Adapters.Editing.SlashHost', cTexts);

end.
