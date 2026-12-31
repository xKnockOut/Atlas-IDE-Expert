/// <summary>Die laufende IDE für den Ablauf der Szenarien (IAtlasScenarioHost über Open Tools API und Dienste von
/// Base).</summary>
/// <remarks>
/// Die laufende IDE für den Ablauf der Szenarien (#3638): erfüllt IAtlasScenarioHost über die Open Tools API und die
/// Dienste von Base. Datei und Projekt öffnet die IDE (TAtlasIdeStartOptions, TAtlasIdeNavigation), die Schreibmarke
/// setzt der oberste Editor, Atlas-Befehle löst die Palette von Base aus, Tasten gehen über Windows an den Editor,
/// Prüfpunkte lesen die Module (Registry), das Protokoll atlas.log liest Atlas.IDE.SelfTest.Core.LogTail. Module und
/// Störungen (#3926, #4013) übernimmt Atlas.IDE.SelfTest.Adapters.Disruption. Jede Methode kehrt sofort zurück und
/// meldet Fehler als Rückgabe False mit Text, nie als Ausnahme. Nur im Hauptthread.</remarks>
unit Atlas.IDE.SelfTest.Adapters.IdeHost;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Core.Probes;

type
  TAtlasIdeScenarioHost = class(TInterfacedObject, IAtlasScenarioHost)
  private
    FProbes: TAtlasSelfTestProbeLookup;
    FDisruption: IAtlasScenarioDisruption;
    /// <summary>Zeigt AFilePath im Editor und liefert seinen Text; False mit Grund in AError, wenn die Datei nicht
    /// offen ist.</summary>
    function ShowInEditor(const AFilePath: string; out AText, AError: string): Boolean;
  public
    /// <summary>ASources nennt die Quellen der Prüfpunkte, die gerade angemeldet sind (Registry); ADisruption stört
    /// die IDE und stellt sie zurück.</summary>
    constructor Create(const ASources: TAtlasSelfTestSources; const ADisruption: IAtlasScenarioDisruption);
    destructor Destroy; override;
    /// <inheritdoc/>
    function NowMs: Int64;
    /// <inheritdoc/>
    function IsReady(out AReason: string): Boolean;
    /// <inheritdoc/>
    function OpenFile(const AProjectPath, AFilePath: string; out AText, AError: string): Boolean;
    /// <inheritdoc/>
    function MoveCaret(ALine, ACharacter: Integer; out AError: string): Boolean;
    /// <inheritdoc/>
    function RunCommand(const AId: string; out AError: string): Boolean;
    /// <inheritdoc/>
    function PressKey(const AKey: TAtlasScenarioKey; out AError: string): Boolean;
    /// <inheritdoc/>
    function HasProbe(const AId: string): Boolean;
    /// <inheritdoc/>
    function ReadProbe(const AId, AArgument: string): TAtlasSelfTestValue;
    /// <inheritdoc/>
    function LogMark: Int64;
    /// <inheritdoc/>
    function LogLinesSince(AMark: Int64): TArray<string>;
    /// <inheritdoc/>
    function Disruption: IAtlasScenarioDisruption;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.IDE.SelfTest.Core.Texts,
  Atlas.IDE.SelfTest.Core.Readiness,
  Atlas.IDE.SelfTest.Core.KeyInput,
  Atlas.IDE.SelfTest.Core.LogTail;

type
  TId = TAtlasSelfTestCoreTextId;

/// <summary>Das Protokoll atlas.log der laufenden IDE.</summary>
function LogFileName: string;
begin
  Result := TPath.Combine(TAtlasRotatingLog.DefaultFolder, 'atlas.log');
end;

{ TAtlasIdeScenarioHost }

constructor TAtlasIdeScenarioHost.Create(const ASources: TAtlasSelfTestSources;
  const ADisruption: IAtlasScenarioDisruption);
begin
  inherited Create;
  FDisruption := ADisruption;
  FProbes := TAtlasSelfTestProbeLookup.Create(ASources);
end;

destructor TAtlasIdeScenarioHost.Destroy;
begin
  FreeAndNil(FProbes);
  inherited Destroy;
end;

function TAtlasIdeScenarioHost.NowMs: Int64;
begin
  Result := Int64(TThread.GetTickCount64);
end;

function TAtlasIdeScenarioHost.IsReady(out AReason: string): Boolean;
var
  mInfo: TAtlasServerInfo;
  mState: TAtlasSelfTestServerState;
begin
  mInfo := TAtlasIdeHost.ServerInfo;
  mState := Default(TAtlasSelfTestServerState);
  mState.Phase := mInfo.Phase;
  mState.Error := mInfo.Error;
  mState.Indexing := TAtlasIdeHost.ServerIndexing(mState.Percent);
  Result := TAtlasSelfTestReadiness.Check(mState, AReason);
end;

function TAtlasIdeScenarioHost.ShowInEditor(const AFilePath: string; out AText, AError: string): Boolean;
var
  mFiles: IAtlasEditorFiles;
  mBuffer: TAtlasEditorFile;
begin
  Result := False;
  AText := '';
  AError := TAtlasSelfTestCoreTexts.Fmt(TId.FileNotOpened, [AFilePath]);
  mFiles := TAtlasIdeHost.EditorFiles;
  if (mFiles = nil) or not TAtlasIdeNavigation.ShowFile(AFilePath) then
  begin
    Exit;
  end;
  mBuffer := mFiles.Buffer(AFilePath);
  if mBuffer.Open then
  begin
    AText := mBuffer.Text;
    AError := '';
    Result := True;
  end;
end;

function TAtlasIdeScenarioHost.OpenFile(const AProjectPath, AFilePath: string; out AText, AError: string): Boolean;
var
  mProject: string;
begin
  AText := '';
  AError := '';
  // Ohne „..“: Die IDE findet offene Module nur unter ihrem vollen Pfad.
  mProject := '';
  if AProjectPath <> '' then
  begin
    mProject := ExpandFileName(AProjectPath);
  end;
  if (mProject <> '') and not TAtlasIdeStartOptions.OpenProjectFile(mProject) then
  begin
    AError := TAtlasSelfTestCoreTexts.Fmt(TId.ProjectNotOpened, [AProjectPath]);
    Exit(False);
  end;
  Result := ShowInEditor(ExpandFileName(AFilePath), AText, AError);
end;

function TAtlasIdeScenarioHost.MoveCaret(ALine, ACharacter: Integer; out AError: string): Boolean;
var
  mEditor: IAtlasActiveEditor;
  mCaret: TAtlasActiveEditorPos;
begin
  AError := '';
  mEditor := TAtlasIdeHost.ActiveEditor;
  mCaret := TAtlasActiveEditorPos.None;
  if mEditor <> nil then
  begin
    mCaret := mEditor.Caret;
  end;
  if not mCaret.Present then
  begin
    AError := TAtlasSelfTestCoreTexts.Text(TId.NoEditor);
    Exit(False);
  end;
  TAtlasIdeNavigation.GoToPosition(ALine, ACharacter);
  mCaret := mEditor.Caret;
  Result := mCaret.Present and (mCaret.Line = ALine) and (mCaret.Character = ACharacter);
  if not Result then
  begin
    AError := TAtlasSelfTestCoreTexts.Fmt(TId.CaretNotMoved, [ALine + 1, ACharacter + 1]);
  end;
end;

function TAtlasIdeScenarioHost.RunCommand(const AId: string; out AError: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  Result := False;
  AError := '';
  for mCommand in TAtlasIdeHost.PaletteCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      TAtlasIdeHost.ExecuteCommand(mCommand.Id);
      Exit(True);
    end;
  end;
  AError := TAtlasSelfTestCoreTexts.Fmt(TId.CommandUnknown, [AId]);
end;

/// <summary>Die Umschalttasten von AKey.</summary>
function ModifiersOf(const AKey: TAtlasScenarioKey): TShiftState;
begin
  Result := [];
  if AKey.Ctrl then
  begin
    Include(Result, ssCtrl);
  end;
  if AKey.Shift then
  begin
    Include(Result, ssShift);
  end;
  if AKey.Alt then
  begin
    Include(Result, ssAlt);
  end;
end;

function TAtlasIdeScenarioHost.PressKey(const AKey: TAtlasScenarioKey; out AError: string): Boolean;
begin
  Result := TAtlasSelfTestKeyInput.Press(AKey.Code, ModifiersOf(AKey), AError);
end;

function TAtlasIdeScenarioHost.HasProbe(const AId: string): Boolean;
begin
  Result := FProbes.Has(AId);
end;

function TAtlasIdeScenarioHost.ReadProbe(const AId, AArgument: string): TAtlasSelfTestValue;
begin
  Result := FProbes.Read(AId, AArgument);
end;

function TAtlasIdeScenarioHost.LogMark: Int64;
begin
  Result := TAtlasSelfTestLogTail.Mark(LogFileName);
end;

function TAtlasIdeScenarioHost.LogLinesSince(AMark: Int64): TArray<string>;
begin
  Result := TAtlasSelfTestLogTail.LinesSince(LogFileName, AMark);
end;

function TAtlasIdeScenarioHost.Disruption: IAtlasScenarioDisruption;
begin
  Result := FDisruption;
end;

end.
