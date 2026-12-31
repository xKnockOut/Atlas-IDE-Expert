/// <summary>Verlauf der Ausdrücke in den Debugger-Dialogen je Projekt, auch im Hintergrund lesbar.</summary>
/// <remarks>
/// Verlauf der Ausdrücke in den Debugger-Dialogen (#538): %LOCALAPPDATA%\Atlas\debug-expressions.json,
/// je Projekt; Items auch im Hintergrund (unter der Sperre). Gesperrte Datei: leer beginnen, nicht überschreiben.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DialogHistory;

interface

uses
  System.SyncObjs,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Verlauf der Ausdrücke je Projekt; Items auch im Hintergrund (unter der Sperre).</summary>
  TAtlasIdeDebugDialogHistory = class
  public const
    cFileName = 'debug-expressions.json';
  private
    FHistory: IAtlasExpressionHistory;
    FLock: TCriticalSection;
    FLoaded: Boolean;
    FKept: Boolean;
    FProject: string;
  public
    /// <summary>Legt den leeren Verlauf an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Einmal aus HistoryFile lesen.</summary>
    procedure Load;
    /// <summary>Projekt, dessen Ausdrücke Items liefert.</summary>
    procedure UseProject(const AProject: string);
    /// <summary>Ausdrücke des aktuellen Projekts, unter der Sperre.</summary>
    function Items: TArray<string>;
    /// <summary>AExpression zum aktuellen Projekt aufnehmen und speichern.</summary>
    procedure Add(const AExpression: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.Text.AppData;

const
  /// <summary>Name der Ablage im Protokoll (TAtlasDataFile).</summary>
  cHistoryKind = 'Verlauf der Debug-Ausdrücke';

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeDebugDialogHistory.cFileName);
end;

{ TAtlasIdeDebugDialogHistory }

constructor TAtlasIdeDebugDialogHistory.Create;
begin
  inherited Create;
  FHistory := TAtlasDebugDialogsSlot.Get.NewHistory(cAtlasExpressionHistoryLimit);
  FLock := TCriticalSection.Create;
end;

destructor TAtlasIdeDebugDialogHistory.Destroy;
begin
  FLock.Free;
  FHistory := nil;
  inherited;
end;

procedure TAtlasIdeDebugDialogHistory.Load;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  // Gesperrt: leer beginnen und die Datei nicht überschreiben; TAtlasDataFile protokolliert ohne Pfad.
  FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, cHistoryKind,
    function(const AText: string): Boolean
    begin
      FLock.Acquire;
      try
        Result := FHistory.LoadFromText(AText);
      finally
        FLock.Release;
      end;
    end));
end;

procedure TAtlasIdeDebugDialogHistory.UseProject(const AProject: string);
begin
  FLock.Acquire;
  try
    FProject := AProject;
  finally
    FLock.Release;
  end;
end;

function TAtlasIdeDebugDialogHistory.Items: TArray<string>;
begin
  FLock.Acquire;
  try
    Result := FHistory.Items(FProject);
  finally
    FLock.Release;
  end;
end;

procedure TAtlasIdeDebugDialogHistory.Add(const AExpression: string);
var
  mChanged: Boolean;
  mText: string;
begin
  Load;
  FLock.Acquire;
  try
    mChanged := FHistory.Add(TAtlasIdeEvaluateStore.CurrentProject, AExpression);
    mText := FHistory.ToText;
  finally
    FLock.Release;
  end;
  if not mChanged or FKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(HistoryFile, mText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cHistoryKind, E);
  end;
end;

end.
