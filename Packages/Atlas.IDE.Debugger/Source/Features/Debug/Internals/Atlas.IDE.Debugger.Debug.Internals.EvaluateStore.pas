/// <summary>Verlauf und festgeheftete Ausdrücke des Fensters „Auswerten“ je Projekt.</summary>
/// <remarks>
/// Verlauf und festgeheftete Ausdrücke des Fensters „Auswerten“ (#784):
///   - Verlauf: die letzten cHistoryLimit Ausdrücke je Projekt in
///     %LOCALAPPDATA%\Atlas\debug-evaluate-history.json.
///   - Festgeheftet: cPinnedLimit Ausdrücke je Projekt in
///     %LOCALAPPDATA%\Atlas\debug-evaluate-pinned.json.
///   - Beide Dateien werden beim ersten Zugriff gelesen. Ist eine gesperrt,
///     beginnt Atlas leer und überschreibt sie nicht.
/// Das Projekt nennt der Aufrufer. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.EvaluateStore;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

type
  /// <summary>Setzt IAtlasEvaluateStore um.</summary>
  TAtlasEvaluateStore = class(TInterfacedObject, IAtlasEvaluateStore)
  public const
    cHistoryLimit = 50;
    cPinnedLimit = 100;
    cHistoryFileName = 'debug-evaluate-history.json';
    cPinnedFileName = 'debug-evaluate-pinned.json';
  private
    FHistory: IAtlasExpressionStore;
    FPinned: IAtlasExpressionStore;
    FProject: string;
    /// <summary>Lädt Verlauf und Festgeheftete beim ersten Bedarf.</summary>
    procedure Load;
  public
    /// <summary>Beide Dateien im Ordner AFolder; liest noch nichts.</summary>
    constructor Create(const AFolder: string);
    /// <inheritdoc/>
    function HistoryItems(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    function PinnedItems(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    function SwitchProject(const AProject: string): Boolean;
    /// <inheritdoc/>
    procedure Remember(const AProject, AExpression: string);
    /// <inheritdoc/>
    procedure Pin(const AProject, AExpression: string);
    /// <inheritdoc/>
    procedure Unpin(const AProject, AExpression: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.ExpressionStore,
  Atlas.IDE.Debugger.Debug.Internals.UserFile;

const
  /// <summary>Namen der Dateien im Protokoll.</summary>
  cHistoryWhat = 'Verlauf des Fensters „Auswerten“';
  cPinnedWhat = 'Festgeheftete Ausdrücke';

{ TAtlasEvaluateStore }

constructor TAtlasEvaluateStore.Create(const AFolder: string);
var
  mFile: IAtlasDebugUserFile;
begin
  inherited Create;
  mFile := TAtlasDebugUserFile.Create(AFolder, cHistoryFileName);
  FHistory := TAtlasExpressionStore.Create(mFile, cHistoryWhat, cHistoryLimit);
  mFile := TAtlasDebugUserFile.Create(AFolder, cPinnedFileName);
  FPinned := TAtlasExpressionStore.Create(mFile, cPinnedWhat, cPinnedLimit);
end;

procedure TAtlasEvaluateStore.Load;
begin
  FHistory.Load;
  FPinned.Load;
end;

function TAtlasEvaluateStore.HistoryItems(const AProject: string): TArray<string>;
begin
  Load;
  Result := FHistory.Items(AProject);
end;

function TAtlasEvaluateStore.PinnedItems(const AProject: string): TArray<string>;
begin
  Load;
  Result := FPinned.Items(AProject);
end;

function TAtlasEvaluateStore.SwitchProject(const AProject: string): Boolean;
begin
  Load;
  Result := not SameText(AProject, FProject) or (FProject = '');
  FProject := AProject;
end;

procedure TAtlasEvaluateStore.Remember(const AProject, AExpression: string);
begin
  Load;
  FHistory.Add(AProject, AExpression);
end;

procedure TAtlasEvaluateStore.Pin(const AProject, AExpression: string);
begin
  Load;
  FPinned.Add(AProject, AExpression);
end;

procedure TAtlasEvaluateStore.Unpin(const AProject, AExpression: string);
begin
  Load;
  FPinned.Remove(AProject, AExpression);
end;

end.
