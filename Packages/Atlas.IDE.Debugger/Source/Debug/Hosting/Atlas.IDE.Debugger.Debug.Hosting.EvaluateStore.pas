/// <summary>Verlauf und festgeheftete Ausdrücke des Fensters „Auswerten“ je Projekt.</summary>
/// <remarks>
/// Verlauf und festgeheftete Ausdrücke des Fensters „Auswerten“ (#784):
///   - Verlauf: die letzten HistoryLimit Ausdrücke je Projekt in
///     %LOCALAPPDATA%\Atlas\debug-evaluate-history.json.
///   - Festgeheftet: PinnedLimit Ausdrücke je Projekt in
///     %LOCALAPPDATA%\Atlas\debug-evaluate-pinned.json.
///   - Projekt: beim Debuggen das gestartete, sonst das aktive.
///   - Beide Dateien werden beim ersten Zugriff gelesen. Ist eine gesperrt,
///     beginnt Atlas leer und überschreibt sie nicht (TAtlasDataFile).
///   - LoadText und SaveText nutzt auch die Überwachungsliste des Fensters
///     „Variablen“ (#853, mit Bindung an Klasse oder Unit #2550).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore;

interface

uses
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  TAtlasIdeEvaluateStore = class
  public const
    cHistoryLimit = 50;
    cPinnedLimit = 100;
    cHistoryFileName = 'debug-evaluate-history.json';
    cPinnedFileName = 'debug-evaluate-pinned.json';
  private
    FHistory: IAtlasExpressionHistory;
    FPinned: IAtlasExpressionHistory;
    FLoaded: Boolean;
    FHistoryKept: Boolean;
    FPinnedKept: Boolean;
    FProject: string;
    /// <summary>Lädt Verlauf und Festgeheftete beim ersten Bedarf.</summary>
    procedure Load;
    /// <summary>Schreibt die Festgehefteten.</summary>
    procedure SavePinned;
  public
    /// <summary>Legt Verlauf und Festgeheftete leer an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beim Debuggen das gestartete Projekt, sonst das aktive; '' ohne.</summary>
    class function CurrentProject: string; static;
    /// <summary>AStore aus %LOCALAPPDATA%\Atlas\AFileName lesen (AWhat für das Protokoll); False: Datei gesperrt,
    /// nicht überschreiben.</summary>
    class function LoadFile(const AStore: IAtlasExpressionHistory; const AFileName, AWhat: string): Boolean; static;
    /// <summary>AStore nach AFileName schreiben, außer die Datei war beim Lesen gesperrt (AWritable = False).
    /// </summary>
    class procedure SaveFile(const AStore: IAtlasExpressionHistory; const AFileName, AWhat: string;
      AWritable: Boolean); static;
    /// <summary>Wie LoadFile für eine Ablage eigener Form: ALoad liest den Text der Datei (False: falsche Form).
    /// </summary>
    class function LoadText(const AFileName, AWhat: string; const ALoad: TAtlasDataParse): Boolean; static;
    /// <summary>Wie SaveFile mit dem fertigen Text ATextOfStore.</summary>
    class procedure SaveText(const AFileName, AWhat, ATextOfStore: string; AWritable: Boolean); static;
    /// <summary>Verlauf des aktuellen Projekts, jüngster zuerst.</summary>
    function HistoryItems: TArray<string>;
    /// <summary>Festgeheftete Ausdrücke von AProject, jüngster zuerst.</summary>
    function PinnedItems(const AProject: string): TArray<string>;
    /// <summary>Ist das aktuelle Projekt ein anderes als beim letzten Aufruf? AProject: das aktuelle.</summary>
    function SwitchProject(out AProject: string): Boolean;
    /// <summary>AExpression in den Verlauf des aktuellen Projekts.</summary>
    procedure Remember(const AExpression: string);
    /// <summary>Heftet AExpression im aktuellen Projekt fest und speichert.</summary>
    procedure Pin(const AExpression: string);
    /// <summary>Löst AExpression im aktuellen Projekt und speichert.</summary>
    procedure Unpin(const AExpression: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.Text.AppData;

const
  cHistoryWhat = 'Verlauf des Fensters „Auswerten“';
  cPinnedWhat = 'Festgeheftete Ausdrücke';

function StoreFile(const AName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), AName);
end;

{ TAtlasIdeEvaluateStore }

constructor TAtlasIdeEvaluateStore.Create;
begin
  inherited Create;
  FHistory := TAtlasDebugDialogsSlot.Get.NewHistory(cHistoryLimit);
  FPinned := TAtlasDebugDialogsSlot.Get.NewHistory(cPinnedLimit);
end;

destructor TAtlasIdeEvaluateStore.Destroy;
begin
  FPinned := nil;
  FHistory := nil;
  FProject := '';
  inherited Destroy;
end;

procedure TAtlasIdeEvaluateStore.Load;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  FHistoryKept := not LoadFile(FHistory, cHistoryFileName, cHistoryWhat);
  FPinnedKept := not LoadFile(FPinned, cPinnedFileName, cPinnedWhat);
end;

procedure TAtlasIdeEvaluateStore.SavePinned;
begin
  SaveFile(FPinned, cPinnedFileName, cPinnedWhat, not FPinnedKept);
end;

class function TAtlasIdeEvaluateStore.CurrentProject: string;
var
  mProject: IOTAProject;
begin
  Result := TAtlasIdeDebugSession.LaunchProject;
  if Result <> '' then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    Result := mProject.FileName;
  end;
end;

class function TAtlasIdeEvaluateStore.LoadFile(const AStore: IAtlasExpressionHistory; const AFileName,
  AWhat: string): Boolean;
begin
  Result := LoadText(AFileName, AWhat,
    function(const AText: string): Boolean
    begin
      Result := AStore.LoadFromText(AText);
    end);
end;

class procedure TAtlasIdeEvaluateStore.SaveFile(const AStore: IAtlasExpressionHistory; const AFileName, AWhat: string;
  AWritable: Boolean);
begin
  if AWritable then
  begin
    SaveText(AFileName, AWhat, AStore.ToText, AWritable);
  end;
end;

class function TAtlasIdeEvaluateStore.LoadText(const AFileName, AWhat: string;
  const ALoad: TAtlasDataParse): Boolean;
begin
  // Gesperrt: leer beginnen und die Datei nicht überschreiben; TAtlasDataFile protokolliert ohne Pfad.
  Result := TAtlasDataFile.Writable(TAtlasDataFile.Load(StoreFile(AFileName), AWhat, ALoad));
end;

class procedure TAtlasIdeEvaluateStore.SaveText(const AFileName, AWhat, ATextOfStore: string; AWritable: Boolean);
begin
  if not AWritable then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(StoreFile(AFileName), ATextOfStore);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(AWhat, E);
  end;
end;

function TAtlasIdeEvaluateStore.HistoryItems: TArray<string>;
begin
  Load;
  Result := FHistory.Items(CurrentProject);
end;

function TAtlasIdeEvaluateStore.PinnedItems(const AProject: string): TArray<string>;
begin
  Load;
  Result := FPinned.Items(AProject);
end;

function TAtlasIdeEvaluateStore.SwitchProject(out AProject: string): Boolean;
begin
  Load;
  AProject := CurrentProject;
  Result := not SameText(AProject, FProject) or (FProject = '');
  FProject := AProject;
end;

procedure TAtlasIdeEvaluateStore.Remember(const AExpression: string);
begin
  Load;
  if FHistory.Add(CurrentProject, AExpression) then
  begin
    SaveFile(FHistory, cHistoryFileName, cHistoryWhat, not FHistoryKept);
  end;
end;

procedure TAtlasIdeEvaluateStore.Pin(const AExpression: string);
begin
  Load;
  if FPinned.Add(CurrentProject, AExpression) then
  begin
    SavePinned;
  end;
end;

procedure TAtlasIdeEvaluateStore.Unpin(const AExpression: string);
begin
  Load;
  if FPinned.Remove(CurrentProject, AExpression) then
  begin
    SavePinned;
  end;
end;

end.
