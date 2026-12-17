/// <summary>Code Insight-Manager für Delphi in RAD Studio, der Atlas über eine eigene LSP-Sitzung fragt.</summary>
/// <remarks>
/// Code Insight-Manager für Delphi in RAD Studio. Die IDE ruft ihn direkt auf; er fragt Atlas über eine
/// eigene LSP-Sitzung. Umgesetzt: Symbolhinweis (Hover, GetHintText), Browse (Strg+Klick, GotoDefinition), Help
/// Insight (leer, solange der Atlas-Tooltip an ist) und Vervollständigung im eigenen Popup (#410): Strg+Leer und "."
/// lösen sie aus, InvokeCodeCompletion öffnet das Popup und meldet der IDE False, damit sie keine eigene Liste zeigt
/// (#407). Parameterhilfe ebenso im eigenen Hint (#436): "(", "," und Strg+Umschalt+Leer, InvokeParameterCodeInsight
/// meldet False.
/// Oberste Stufe der Klassenkette State (Zustand, Protokoll) → Session (Start, Stopp, Projekte) → Commands (Befehle
/// im Hintergrund) → Crashes (Abstürze, #1355) → Manager (Open Tools API). Serverprozess,
/// Ordnerbeobachter und die Anmeldung der Editor-Features setzt die Kompositionswurzel ein
/// (TAtlasCodeInsightAdapters). Den mitlaufenden Kopf erreicht er über IAtlasStickyHeader und bietet ihm den Sprung zur
/// Definition als IAtlasDefinitionJump an (#2935).</remarks>
unit Atlas.IDE.Base.Shell.Session.Manager;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Shell.Session.State,
  Atlas.IDE.Base.Shell.Session.Editors,
  Atlas.IDE.Base.Shell.Session.Crashes;

type
  TAtlasCodeInsightManager = class(TAtlasCodeInsightCrashes, IOTACodeInsightManager, IOTACodeInsightManager90,
    IOTACodeInsightSelection)
  private
    FDefinitionJump: IAtlasRegistration;
    /// <summary>Haken der Editor-Anbindungen an diesen Manager.</summary>
    function EditorHooks: TAtlasCodeInsightEditorHooks;
    /// <summary>Zeigt Atlas den Tooltip selbst (Hauptschalter und Tooltip an)?</summary>
    class function OwnTooltip: Boolean; static;
    /// <summary>Strg+Klick auf den mitlaufenden Kopf: zur Definition des Bezeichners an ALine, ACharacter
    /// (0-basiert) in AFileName springen.</summary>
    procedure JumpToDefinition(const AFileName: string; ALine, ACharacter: Integer);
  public
    /// <summary>Editor-Anbindungen anlegen und den Sprung zur Definition aus dem mitlaufenden Kopf anmelden
    /// (#2935).</summary>
    constructor Create(const AAdapters: TAtlasCodeInsightAdapters);
    destructor Destroy; override;
    /// <summary>Alles abbauen, was im Code des Plugins weiterliefe: Editor-Anbindungen, Sitzung, Server und
    /// Hintergrund-Threads (#886). Mehrfach aufrufbar, nur im Hauptthread. Danach meldet der Manager sich als
    /// ausgeschaltet. Die Kompositionswurzel ruft es beim Abmelden, weil die IDE den Manager nach
    /// RemoveCodeInsightManager noch halten kann (etwa mitten im Gruppen-Build); Destroy liefe dann
    /// erst später.</summary>
    procedure Shutdown;
    /// <summary>Ist die Liste der Vervollständigung offen (#671)?</summary>
    class function CompletionVisible: Boolean; static;
    /// <summary>Läuft der Platzhalter-Modus einer Vorlage (#589: dann keine Mehrfachmarken)?</summary>
    class function PlaceholdersActive: Boolean; static;
    /// <summary>Vervollständigung bzw. Parameter-Hint über eine eigene Taste von Atlas öffnen (#494).</summary>
    procedure OpenCompletion;
    /// <summary>Parameter-Hint über die eigene Taste öffnen (#494); nichts ohne Quelle, ausgeschaltet oder ohne
    /// Server.</summary>
    procedure OpenSignature;
    /// <summary>Bietet IOTACodeInsightManager90 (Help Insight) nur an, solange der Atlas-Tooltip an ist.</summary>
    function QueryInterface(const AIID: TGUID; out AObj): HResult; stdcall;
    { IOTACodeInsightManager100 }
    /// <summary>IOTACodeInsightManager100: Name des Managers („Atlas IDE Expert“).</summary>
    function GetName: string;
    /// <summary>IOTACodeInsightManager100: Kennung des Managers („Atlas.CodeInsight“).</summary>
    function GetIDString: string;
    /// <summary>IOTACodeInsightManager100: Ist der Manager eingeschaltet?</summary>
    function GetEnabled: Boolean;
    /// <summary>IOTACodeInsightManager100: Manager ein- oder ausschalten; beim Ausschalten endet die Sitzung.</summary>
    procedure SetEnabled(Value: Boolean);
    /// <summary>IOTACodeInsightManager100: Zeichen, die zu einem Bezeichner gehören.</summary>
    function EditorTokenValidChars(PreValidating: Boolean): TSysCharSet;
    /// <summary>IOTACodeInsightManager100: Löst die Taste Key Code Insight aus? Etwa Strg+Leer, ".", Strg+Klick, "(",
    /// "&lt;" in ///, "[".</summary>
    procedure AllowCodeInsight(var Allow: Boolean; const Key: Char);
    /// <summary>IOTACodeInsightManager100: Vorprüfung; Atlas lässt immer zu.</summary>
    function PreValidateCodeInsight(const Str: string): Boolean;
    /// <summary>IOTACodeInsightManager100: Atlas zeigt keine Liste der IDE; daher nie durchsuchbar.</summary>
    function IsViewerBrowsable(Index: Integer): Boolean;
    /// <summary>IOTACodeInsightManager100: keine Mehrfachauswahl.</summary>
    function GetMultiSelect: Boolean;
    /// <summary>IOTACodeInsightManager100: keine Symbolliste für die IDE; Atlas zeigt ein eigenes Popup.</summary>
    procedure GetSymbolList(out SymbolList: IOTACodeInsightSymbolList);
    /// <summary>IOTACodeInsightManager100: Tasten in der Liste der IDE schließen sie und übernehmen nichts.</summary>
    procedure OnEditorKey(Key: Char; var CloseViewer: Boolean; var Accept: Boolean);
    /// <summary>IOTACodeInsightManager100: Bedient Atlas die Datei AFileName? Schreibt eine Diagnosezeile.</summary>
    function HandlesFile(const AFileName: string): Boolean;
    /// <summary>IOTACodeInsightManager100: längster Eintrag für die Breite der Liste der IDE („constructor“).</summary>
    function GetLongestItem: string;
    /// <summary>IOTACodeInsightManager100: keine Parameterliste für die IDE; Atlas zeigt einen eigenen
    /// Parameter-Hint.</summary>
    procedure GetParameterList(out ParameterList: IOTACodeInsightParameterList);
    /// <summary>IOTACodeInsightManager100: Welche Code Insight löst AChar an AElement aus, und wie wurde sie
    /// aufgerufen?</summary>
    procedure GetCodeInsightType(AChar: Char; AElement: Integer; out CodeInsightType: TOTACodeInsightType;
      out InvokeType: TOTAInvokeType);
    /// <summary>IOTACodeInsightManager100: Eigenes Popup der Vervollständigung öffnen; False, damit die IDE keine
    /// eigene Liste zeigt. True ohne angemeldete Vervollständigung.</summary>
    function InvokeCodeCompletion(HowInvoked: TOTAInvokeType; var Str: string): Boolean;
    /// <summary>IOTACodeInsightManager100: Eigenen Parameter-Hint öffnen; False, damit die IDE keine eigene
    /// Parameterhilfe zeigt. True ohne angemeldeten Parameter-Hint.</summary>
    function InvokeParameterCodeInsight(HowInvoked: TOTAInvokeType; var SelectedIndex: Integer): Boolean;
    /// <summary>IOTACodeInsightManager100: ohne Wirkung; Atlas zeigt einen eigenen Parameter-Hint.</summary>
    procedure ParameterCodeInsightAnchorPos(var EdPos: TOTAEditPos);
    /// <summary>IOTACodeInsightManager100: kein Parameterindex für die IDE (-1).</summary>
    function ParameterCodeInsightParamIndex(EdPos: TOTAEditPos): Integer;
    /// <summary>IOTACodeInsightManager100: Symbolhinweis an HintLine, HintCol vom Server; leer, solange der eigene
    /// Tooltip (#442) ihn zeigt.</summary>
    function GetHintText(HintLine, HintCol: Integer): string;
    /// <summary>IOTACodeInsightManager100: Ziel von Strg+Klick vom Server in AFileName und ALineNum; immer True, leerer
    /// Name bricht still ab.</summary>
    function GotoDefinition(out AFileName: string; out ALineNum: Integer; Index: Integer): Boolean; overload;
    /// <summary>IOTACodeInsightManager100: wie die Überladung mit Index, ohne Index (-1).</summary>
    function GotoDefinition(out AFileName: string; out ALineNum: Integer): Boolean; overload;
    /// <summary>IOTACodeInsightManager100: Ende der Code Insight; die IDE zeigt danach keine Parameter.</summary>
    procedure Done(Accepted: Boolean; out DisplayParams: Boolean);
    { IOTACodeInsightManager }
    /// <summary>IOTACodeInsightManager: dieselben Editoreinstellungen wie der eingebaute Delphi-Manager.</summary>
    function GetOptionSetName: string;
    { IOTACodeInsightManager90 }
    /// <summary>IOTACodeInsightManager90: leer; der Atlas-Tooltip zeigt alles und die IDE öffnet keinen
    /// zweiten.</summary>
    function GetHelpInsightHtml: WideString;
    { IOTACodeInsightSelection }
    /// <summary>IOTACodeInsightSelection: Anzeigename des Managers („Atlas IDE Expert“).</summary>
    function GetDisplayName: string;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Session.Plan,
  Winapi.Windows,
  System.JSON,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.EditorLines.Tracker,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Shell.Session.Queries,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TManagerText = (Completion, GoToDefinitionFailed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TManagerText] of string = (
    ('Vervollständigung: ',
     'Gehe zu Definition: %s'),
    ('Completion: ',
     'Go to definition: %s'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TManagerText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

const
  // Unterscheidet sich vom gleichnamigen benutzerdefinierten LSP-Eintrag.
  cManagerName = 'Atlas IDE Expert';
  cManagerId = 'Atlas.CodeInsight';
  // Namen der Tätigkeiten für die Hängererkennung (Protokoll).
  cActivityCompletion = 'Vervollständigung öffnen';
  cActivityDefinition = 'Gehe zu Definition';

/// <summary>Fehler eines Einstiegspunkts an die Sicherung (#493); ein beendeter Server oder sein
/// Zeitlimit (ELspClientError) ist erwartbar und zählt nicht.</summary>
procedure ReportFailure(AFeature: TAtlasFeature; AE: Exception);
begin
  if not (AE is ELspClientError) then
  begin
    TAtlasGuard.Report(AFeature, AE);
  end;
end;

/// <summary>Der mitlaufende Kopf, wenn er angemeldet ist.</summary>
function StickyHeader(out AHeader: IAtlasStickyHeader): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasStickyHeader, AHeader);
end;

{ TAtlasCodeInsightManager }

constructor TAtlasCodeInsightManager.Create(const AAdapters: TAtlasCodeInsightAdapters);
begin
  inherited Create(AAdapters);
  // Gemeinsamer Pufferstand für Probleme und Inlay-Hints.
  TAtlasEditorSnapshots.Install;
  FEditors := TAtlasCodeInsightEditors.Create(EditorHooks, FAdapters.Editors);
  // Strg+Klick im mitlaufenden Kopf springt über den Manager (#2935).
  if Assigned(FAdapters.ProvideDefinitionJump) then
  begin
    FDefinitionJump := FAdapters.ProvideDefinitionJump(
      procedure(const AFileName: string; ALine, ACharacter: Integer)
      begin
        JumpToDefinition(AFileName, ALine, ACharacter);
      end);
  end;
end;

destructor TAtlasCodeInsightManager.Destroy;
begin
  Shutdown;
  FreeAndNil(FEditors);
  inherited;
end;

function TAtlasCodeInsightManager.EditorHooks: TAtlasCodeInsightEditorHooks;
begin
  Result := Default(TAtlasCodeInsightEditorHooks);
  Result.EnsureSession :=
    function: Boolean
    begin
      Result := EnsureSession;
    end;
  Result.RunningSession :=
    function: TLspSession
    begin
      Result := RunningSession;
    end;
  Result.ReadySession :=
    function: TLspSession
    begin
      Result := ReadySession;
    end;
  Result.RunCommandAsync :=
    procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<TJSONValue>)
    begin
      RunServerCommandAsync(ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
  Result.Diagnose :=
    procedure(AMessage: string)
    begin
      Diagnose(AMessage);
    end;
  Result.Handles :=
    function(AFileName: string): Boolean
    begin
      Result := Handles(AFileName);
    end;
  Result.EditView :=
    function: IOTAEditView
    begin
      Result := TAtlasCodeInsightQueries.CurrentEditView;
    end;
end;

class function TAtlasCodeInsightManager.OwnTooltip: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasSettings.Current.HoverTooltip;
end;

procedure TAtlasCodeInsightManager.JumpToDefinition(const AFileName: string; ALine, ACharacter: Integer);
var
  mView: IOTAEditView;
  mLocation: TLspLocation;
begin
  if FShutDown or TAtlasGuard.Disabled(TAtlasFeature.GoToDefinition) then
  begin
    Exit;
  end;
  try
    // Nur in der Ansicht, deren Kopf geklickt wurde, und nur, wo Atlas die Code Insight übernimmt.
    mView := TAtlasCodeInsightQueries.CurrentEditView;
    if (mView = nil) or (mView.Buffer = nil) or not SameText(mView.Buffer.FileName, AFileName) or
      not Handles(AFileName) or not EnsureSession then
    begin
      Exit;
    end;
    if TAtlasCodeInsightQueries.DefinitionOf(FSession, mView, ALine, ACharacter, mLocation) then
    begin
      TAtlasIdeNavigation.GoToLocation(mLocation.FileName, mLocation.Line, mLocation.Character);
    end;
  except
    on E: Exception do
    begin
      ReportError(E.Message);
      ReportFailure(TAtlasFeature.GoToDefinition, E);
    end;
  end;
end;

procedure TAtlasCodeInsightManager.Shutdown;
begin
  if FShutDown then
  begin
    Exit;
  end;
  FShutDown := True;
  FEnabled := False;
  // Erst abmelden: Danach erreicht der Kopf den Manager nicht mehr.
  if FDefinitionJump <> nil then
  begin
    FDefinitionJump.Revoke;
    FDefinitionJump := nil;
  end;
  RetireManager(Self);
  // Hält die Beobachter-Threads an; erst danach darf der Sammler weg.
  FFolderWatcher := nil;
  FreeAndNil(FFileChanges);
  // Vor der Sitzung: wartet auf laufende Anfragen und meldet Tasten und Beobachter ab.
  if FEditors <> nil then
  begin
    FEditors.ReleaseViews;
  end;
  FOnServerChanged := nil;
  StopSession;
  // Nach StopSession: Die Threads sind dort schon angehalten.
  if FEditors <> nil then
  begin
    FEditors.ReleaseProblems;
  end;
  // Nach beiden Verbrauchern.
  TAtlasEditorSnapshots.Uninstall;
  // Nach den Befunden, die Zeilen verfolgen (#1818).
  TAtlasIdeLineTracker.Uninstall;
  // Die Threads geben sich nicht selbst frei: Erst wenn sie beendet sind, läuft nichts mehr im Code des Plugins,
  // auch nicht das Freigeben ihrer anonymen Methode (#886). Sie nutzen bis zuletzt die Ereignisse aus Destroy.
  if not FThreads.StopAll(TAtlasShutdown.cStopMs) then
  begin
    Diagnose('Manager abgebaut, während ein Hintergrund-Thread noch lief');
  end;
end;

class function TAtlasCodeInsightManager.CompletionVisible: Boolean;
begin
  Result := TAtlasCodeInsightSources.CompletionVisible;
end;

class function TAtlasCodeInsightManager.PlaceholdersActive: Boolean;
begin
  Result := TAtlasCodeInsightSources.PlaceholdersActive;
end;

procedure TAtlasCodeInsightManager.OpenCompletion;
var
  mSource: IAtlasEditorCompletion;
begin
  mSource := TAtlasCodeInsightSources.Completion;
  if (mSource = nil) or not FEnabled or TAtlasGuard.Disabled(TAtlasFeature.Completion) or not ServerAvailable then
  begin
    Exit;
  end;
  Diagnose('Vervollständigung über eigene Taste');
  try
    // Start nur hier im Hauptthread.
    EnsureSession;
    mSource.Open(False);
  except
    on E: Exception do
    begin
      ReportError(UiText(TManagerText.Completion) + E.Message);
      ReportFailure(TAtlasFeature.Completion, E);
    end;
  end;
end;

procedure TAtlasCodeInsightManager.OpenSignature;
var
  mSource: IAtlasEditorSignature;
begin
  mSource := TAtlasCodeInsightSources.Signature;
  if (mSource = nil) or not FEnabled or TAtlasGuard.Disabled(TAtlasFeature.Signature) or not ServerAvailable then
  begin
    Exit;
  end;
  Diagnose('Parameterhilfe über eigene Taste');
  try
    // Start nur hier im Hauptthread.
    EnsureSession;
    mSource.Open;
  except
    on E: Exception do
    begin
      ReportError('Parameterhilfe: ' + E.Message);
      ReportFailure(TAtlasFeature.Signature, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.QueryInterface(const AIID: TGUID; out AObj): HResult;
begin
  // Ohne IOTACodeInsightManager90 holt sich die IDE Help Insight anderswo (DelphiLSP) und zeigt es neben dem
  // Atlas-Tooltip. Mit dem Atlas-Tooltip aus bleibt es beim Verhalten der IDE.
  if IsEqualGUID(AIID, IOTACodeInsightManager90) and not OwnTooltip then
  begin
    Pointer(AObj) := nil;
    Exit(E_NOINTERFACE);
  end;
  Result := inherited QueryInterface(AIID, AObj);
end;

function TAtlasCodeInsightManager.GetName: string;
begin
  Result := cManagerName;
end;

function TAtlasCodeInsightManager.GetIDString: string;
begin
  Result := cManagerId;
end;

function TAtlasCodeInsightManager.GetEnabled: Boolean;
begin
  Result := FEnabled;
end;

procedure TAtlasCodeInsightManager.SetEnabled(Value: Boolean);
begin
  FEnabled := Value;
  Diagnose('SetEnabled(' + BoolToStr(Value, True) + ')');
  if not Value then
  begin
    StopSession;
  end;
end;

function TAtlasCodeInsightManager.EditorTokenValidChars(PreValidating: Boolean): TSysCharSet;
begin
  Result := TAtlasCodeInsightPlan.TokenChars(PreValidating);
end;

procedure TAtlasCodeInsightManager.AllowCodeInsight(var Allow: Boolean; const Key: Char);
begin
  Allow := False;
  try
    // #0 Vervollständigung (Strg+Leer), "." Vervollständigung nach Punkt, #2 Browse
    // (Strg+Klick), #3 Symbolhinweis; #1 Parameterhilfe (Strg+Umschalt+Leer), "(" und ",".
    // "<" nur für XMLDoc-Tags in ///-Kommentaren (#435), siehe GetCodeInsightType. "[" für Mengen (#448): Der
    // Server liefert nur in einem Mengenkonstruktor etwas, sonst bleibt das Popup zu.
    Allow := TAtlasCodeInsightPlan.AllowsKey(Key);
    Diagnose(Format('AllowCodeInsight(#%d) = %s', [Ord(Key), BoolToStr(Allow, True)]));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.PreValidateCodeInsight(const Str: string): Boolean;
begin
  Result := True;
end;

function TAtlasCodeInsightManager.IsViewerBrowsable(Index: Integer): Boolean;
begin
  Result := False;
end;

function TAtlasCodeInsightManager.GetMultiSelect: Boolean;
begin
  Result := False;
end;

procedure TAtlasCodeInsightManager.GetSymbolList(out SymbolList: IOTACodeInsightSymbolList);
begin
  SymbolList := nil;
end;

procedure TAtlasCodeInsightManager.OnEditorKey(Key: Char; var CloseViewer: Boolean; var Accept: Boolean);
begin
  try
    CloseViewer := True;
    Accept := False;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.HandlesFile(const AFileName: string): Boolean;
begin
  Result := False;
  try
    Result := Handles(AFileName);
    Diagnose(Format('HandlesFile(%s) = %s', [ExtractFileExt(AFileName), BoolToStr(Result, True)]));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.GetLongestItem: string;
begin
  Result := 'constructor';
end;

procedure TAtlasCodeInsightManager.GetParameterList(out ParameterList: IOTACodeInsightParameterList);
begin
  ParameterList := nil;
end;

procedure TAtlasCodeInsightManager.GetCodeInsightType(AChar: Char; AElement: Integer;
  out CodeInsightType: TOTACodeInsightType; out InvokeType: TOTAInvokeType);
var
  mSource: IAtlasEditorCompletion;
begin
  CodeInsightType := citNone;
  InvokeType := itManual;
  try
    CodeInsightType := TAtlasCodeInsightQueries.InsightType(AChar, AElement,
      function: Boolean
      begin
        // Nach dem ";" hinter einem übernommenen Konstruktor „Mit try…finally absichern“ (#489).
        mSource := TAtlasCodeInsightSources.Completion;
        Result := (mSource <> nil) and mSource.GuardPending;
      end, InvokeType);
    Diagnose(Format('GetCodeInsightType(#%d, Element %d) = %d', [Ord(AChar), AElement, Ord(CodeInsightType)]));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.InvokeCodeCompletion(HowInvoked: TOTAInvokeType; var Str: string): Boolean;
var
  mActivity: IInterface;
  mSource: IAtlasEditorCompletion;
begin
  // Ohne angemeldete Vervollständigung zeigt die IDE ihre eigene Liste.
  mSource := TAtlasCodeInsightSources.Completion;
  Result := mSource = nil;
  if Result then
  begin
    Exit;
  end;
  mActivity := TAtlasActivity.Scope(cActivityCompletion);
  // False: Die IDE zeigt keine eigene Liste; unser Popup übernimmt (#407, #410).
  Diagnose(Format('InvokeCodeCompletion(%d, %d Zeichen)', [Ord(HowInvoked), Length(Str)]));
  try
    // Start nur hier im Hauptthread; die Quellen bekommen danach die laufende Sitzung.
    // Ohne Server liefern die übrigen Quellen trotzdem.
    EnsureSession;
    mSource.Open(HowInvoked <> itManual);
  except
    on E: Exception do
    begin
      ReportError(UiText(TManagerText.Completion) + E.Message);
      ReportFailure(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.InvokeParameterCodeInsight(HowInvoked: TOTAInvokeType;
  var SelectedIndex: Integer): Boolean;
var
  mActivity: IInterface;
  mSource: IAtlasEditorSignature;
begin
  // Ohne angemeldeten Parameter-Hint zeigt die IDE ihre eigene Parameterhilfe.
  mSource := TAtlasCodeInsightSources.Signature;
  Result := mSource = nil;
  // Durch die Sicherung abgeschaltet (#493). Sonst False: Die IDE zeigt keine eigene Parameterhilfe; unser Hint
  // übernimmt (#436).
  if Result or TAtlasGuard.Disabled(TAtlasFeature.Signature) then
  begin
    Exit;
  end;
  mActivity := TAtlasActivity.Scope('Parameterhilfe');
  Diagnose(Format('InvokeParameterCodeInsight(%d)', [Ord(HowInvoked)]));
  try
    // Start nur hier im Hauptthread.
    EnsureSession;
    mSource.Open;
  except
    on E: Exception do
    begin
      ReportError('Parameterhilfe: ' + E.Message);
      ReportFailure(TAtlasFeature.Signature, E);
    end;
  end;
end;

procedure TAtlasCodeInsightManager.ParameterCodeInsightAnchorPos(var EdPos: TOTAEditPos);
begin
end;

function TAtlasCodeInsightManager.ParameterCodeInsightParamIndex(EdPos: TOTAEditPos): Integer;
begin
  Result := -1;
end;

function TAtlasCodeInsightManager.GetHintText(HintLine, HintCol: Integer): string;
var
  mView: IOTAEditView;
  mActivity: IInterface;
  mLine, mIndex: Integer;
  mHeader: IAtlasStickyHeader;
  mHit: TAtlasStickyHit;
begin
  mActivity := TAtlasActivity.Scope('Symbolhinweis');
  Result := '';
  // Durch die Sicherung abgeschaltet (#493); eigener Tooltip (#442): die IDE zeigt keinen
  // zweiten.
  if TAtlasGuard.Disabled(TAtlasFeature.Hover) then
  begin
    Exit;
  end;
  Diagnose(Format('GetHintText(%d, %d) aufgerufen', [HintLine, HintCol]));
  if TAtlasSettings.Current.HoverTooltip then
  begin
    Exit;
  end;
  try
    mView := TAtlasCodeInsightQueries.CurrentEditView;
    // Mitlaufender Kopf unter der Maus: Der Hinweis gilt dem Bezeichner im Kopf (gleiche Spalte), nie der verdeckten
    // Zeile; wo der Kopf keinen Quelltext zeigt, gibt es keinen.
    mHit := TAtlasStickyHit.None;
    if StickyHeader(mHeader) then
    begin
      mHit := mHeader.MouseSourceAt(HintCol, mLine, mIndex);
    end;
    if mHit = TAtlasStickyHit.Covered then
    begin
      Exit;
    end;
    if mHit = TAtlasStickyHit.Source then
    begin
      HintLine := mLine;
    end;
    if (mView <> nil) and (mView.Buffer <> nil) and EnsureSession then
    begin
      Result := TAtlasCodeInsightQueries.HintAt(FSession, mView, HintLine, HintCol,
        procedure(AMessage: string)
        begin
          Diagnose(AMessage);
        end);
    end;
  except
    on E: Exception do
    begin
      ReportError('Hover: ' + E.Message);
      ReportFailure(TAtlasFeature.Hover, E);
      Result := '';
    end;
  end;
end;

function TAtlasCodeInsightManager.GotoDefinition(out AFileName: string; out ALineNum: Integer;
  Index: Integer): Boolean;
var
  mView: IOTAEditView;
  mActivity: IInterface;
  mHeader: IAtlasStickyHeader;
begin
  mActivity := TAtlasActivity.Scope(cActivityDefinition);
  // Laut ToolsAPI: AFileName = '' und ALineNum = 0 bricht ohne Meldung ab. Mit False meldet die IDE „Datei ""
  // nicht gefunden“; deshalb True.
  AFileName := '';
  ALineNum := 0;
  Result := True;
  // Durch die Sicherung abgeschaltet (#493); AFileName = '' bricht still ab.
  if TAtlasGuard.Disabled(TAtlasFeature.GoToDefinition) then
  begin
    Exit;
  end;
  Diagnose(Format('GotoDefinition(Index %d) aufgerufen', [Index]));
  try
    mView := TAtlasCodeInsightQueries.CurrentEditView;
    if (mView = nil) or (mView.Buffer = nil) then
    begin
      Diagnose('Gehe zu Definition: keine Editoransicht');
    end
    else if StickyHeader(mHeader) and mHeader.TakeCtrlClick(mView.Buffer.FileName) then
    begin
      // Strg+Klick auf den mitlaufenden Kopf: Der Cursor steht in der verdeckten Zeile, den Sprung macht der Kopf;
      // AFileName = '' bricht still ab.
      Exit;
    end
    else if EnsureSession then
    begin
      TAtlasCodeInsightQueries.DefinitionAt(FSession, mView, Index,
        procedure(AMessage: string)
        begin
          Diagnose(AMessage);
        end, AFileName, ALineNum);
    end;
  except
    on E: Exception do
    begin
      ReportError(Format(UiText(TManagerText.GoToDefinitionFailed), [E.Message]));
      ReportFailure(TAtlasFeature.GoToDefinition, E);
      AFileName := '';
      ALineNum := 0;
    end;
  end;
end;

function TAtlasCodeInsightManager.GotoDefinition(out AFileName: string; out ALineNum: Integer): Boolean;
begin
  Result := GotoDefinition(AFileName, ALineNum, -1);
end;

procedure TAtlasCodeInsightManager.Done(Accepted: Boolean; out DisplayParams: Boolean);
begin
  DisplayParams := False;
  try
    DisplayParams := False;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasCodeInsightManager.GetOptionSetName: string;
begin
  // Dieselben Editoreinstellungen wie der eingebaute Delphi-Manager.
  Result := 'Borland.EditOptions.Pascal';
end;

function TAtlasCodeInsightManager.GetHelpInsightHtml: WideString;
begin
  // Der Atlas-Tooltip zeigt alles; die IDE soll keinen zweiten Tooltip öffnen.
  Result := '';
  Diagnose('GetHelpInsightHtml aufgerufen');
end;

function TAtlasCodeInsightManager.GetDisplayName: string;
begin
  Result := cManagerName;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Shell.Session.Manager', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
