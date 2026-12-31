/// <summary>Aktive Ansicht des Editors und Zeitgeber für die Refactorings (#3093) über Open Tools API und
/// VCL.</summary>
/// <remarks>Text lesen, zurücknehmen, ersetzen, Schreibmarke setzen, zu einer Stelle springen. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.Editor;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract;

type
  TAtlasRefactoringEditorHost = record
  public
    /// <summary>Neuer Zugang zur aktiven Ansicht.</summary>
    class function New: IAtlasRefactoringEditor; static;
    /// <summary>Erzeuger der Zeitgeber (TTimer).</summary>
    class function Timers: TAtlasRefactoringTimerFactory; static;
    /// <summary>Meldungsansicht zeigen (Knopf „Meldungen öffnen“ der Benachrichtigungen, #3433).</summary>
    class procedure ShowMessages; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Windows.Messages;

type
  TRefactoringEditor = class(TInterfacedObject, IAtlasRefactoringEditor)
  private
    /// <summary>Aktive Ansicht einer Pascal-Datei; nil ohne.</summary>
    class function PascalView: IOTAEditView; static;
  public
    function ActiveText(out AFileName, AText: string): Boolean;
    function Undo: Boolean;
    procedure Redo;
    function BufferText: string;
    procedure Replace(const AText: string; AStart, ALength: Integer; const ANewText: string);
    function CaretLine: Integer;
    procedure MoveCaret(ALine: Integer);
    procedure Paint;
    procedure GoToLocation(const AFileName: string; ALine, ACharacter: Integer);
  end;

  /// <summary>Legt den TTimer erst beim ersten Restart an; bis dahin braucht er kein Fenster.</summary>
  TRefactoringTimer = class(TInterfacedObject, IAtlasRefactoringTimer)
  private
    FInterval: Integer;
    FTimer: TTimer;
    FTick: TProc;
    procedure TimerTick(Sender: TObject);
  public
    constructor Create(AIntervalMs: Integer; const ATick: TProc);
    destructor Destroy; override;
    procedure Restart;
    procedure Halt;
  end;

{ TRefactoringEditor }

class function TRefactoringEditor.PascalView: IOTAEditView;
begin
  Result := TAtlasEditorBuffer.ActiveView;
  if (Result <> nil) and ((Result.Buffer = nil) or not TAtlasSourceFiles.IsPascal(Result.Buffer.FileName)) then
  begin
    Result := nil;
  end;
end;

function TRefactoringEditor.ActiveText(out AFileName, AText: string): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  AText := '';
  mView := PascalView;
  Result := mView <> nil;
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    AText := TAtlasEditorBuffer.Text(mView.Buffer);
  end;
end;

function TRefactoringEditor.Undo: Boolean;
var
  mView: IOTAEditView;
begin
  mView := PascalView;
  Result := (mView <> nil) and mView.Buffer.Undo;
end;

procedure TRefactoringEditor.Redo;
var
  mView: IOTAEditView;
begin
  mView := PascalView;
  if mView <> nil then
  begin
    mView.Buffer.Redo;
  end;
end;

function TRefactoringEditor.BufferText: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := PascalView;
  if mView <> nil then
  begin
    Result := TAtlasEditorBuffer.Text(mView.Buffer);
  end;
end;

procedure TRefactoringEditor.Replace(const AText: string; AStart, ALength: Integer; const ANewText: string);
var
  mView: IOTAEditView;
begin
  mView := PascalView;
  if mView <> nil then
  begin
    TAtlasEditorSnapshots.ReplaceText(mView.Buffer, AText, AStart, ALength, ANewText);
  end;
end;

function TRefactoringEditor.CaretLine: Integer;
var
  mView: IOTAEditView;
begin
  Result := -1;
  mView := PascalView;
  if mView <> nil then
  begin
    Result := mView.CursorPos.Line - 1;
  end;
end;

procedure TRefactoringEditor.MoveCaret(ALine: Integer);
var
  mView: IOTAEditView;
  mCaret: TOTAEditPos;
begin
  mView := PascalView;
  if mView = nil then
  begin
    Exit;
  end;
  mCaret := mView.CursorPos;
  mCaret.Line := ALine + 1;
  mView.CursorPos := mCaret;
  mView.MoveViewToCursor;
  mView.Paint;
end;

procedure TRefactoringEditor.Paint;
var
  mView: IOTAEditView;
begin
  mView := PascalView;
  if mView <> nil then
  begin
    mView.Paint;
  end;
end;

procedure TRefactoringEditor.GoToLocation(const AFileName: string; ALine, ACharacter: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
end;

{ TRefactoringTimer }

constructor TRefactoringTimer.Create(AIntervalMs: Integer; const ATick: TProc);
begin
  inherited Create;
  FInterval := AIntervalMs;
  FTick := ATick;
end;

destructor TRefactoringTimer.Destroy;
begin
  FreeAndNil(FTimer);
  FTick := nil;
  inherited;
end;

procedure TRefactoringTimer.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  if Assigned(FTick) then
  begin
    FTick();
  end;
end;

procedure TRefactoringTimer.Restart;
begin
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Interval := FInterval;
    FTimer.OnTimer := TimerTick;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TRefactoringTimer.Halt;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
end;

{ TAtlasRefactoringEditorHost }

class function TAtlasRefactoringEditorHost.New: IAtlasRefactoringEditor;
begin
  Result := TRefactoringEditor.Create;
end;

/// <summary>Zeitgeber mit TTimer.</summary>
function NewTimer(AIntervalMs: Integer; const ATick: TProc): IAtlasRefactoringTimer;
begin
  Result := TRefactoringTimer.Create(AIntervalMs, ATick);
end;

class function TAtlasRefactoringEditorHost.Timers: TAtlasRefactoringTimerFactory;
begin
  Result := NewTimer;
end;

class procedure TAtlasRefactoringEditorHost.ShowMessages;
begin
  TAtlasIdeMessages.Show;
end;

end.
