unit Atlas.IDE.Editor.Refactoring.TestSupport;

// Attrappen für die Dienste der Umbauten: Fenster, Projekte, Editor und Zeitgeber ohne VCL und Open Tools API.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Signature,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction;

type
  /// <summary>Fenster, die nichts zeigen: Rückfragen verneinen, ChooseActions wählt nur den ersten Teil.</summary>
  TTestRefactoringDialogs = class(TInterfacedObject, IAtlasRefactoringDialogs)
  public
    function AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
    function Confirm(const AText: string): Boolean;
    procedure Inform(const AText: string);
    function ChooseOnUsages(const AQuestion: TAtlasUsageQuestion): TAtlasUsageChoice;
    function ChangeSignature(const AModel: IAtlasSignatureModel): Boolean;
    function ExtractMembers(const AModel: IAtlasClassExtractionModel; const ATitle: string): Boolean;
    function ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
      out AChosen: TArray<Boolean>): Boolean;
  end;

  /// <summary>Leere Projektgruppe.</summary>
  TTestRefactoringProjects = class(TInterfacedObject, IAtlasRefactoringProjects)
  public
    function ProjectOf(const AFileName: string): string;
    function HasProject(const AProject: string): Boolean;
    function HasConfiguration(const AProject, AConfiguration: string): Boolean;
    function OptionValue(const AProject, AConfiguration, AName: string; AInherited: Boolean): string;
    procedure SetOption(const AProject, AConfiguration, AName, AValue: string);
    function ContainsFile(const AProject, AFileName: string): Boolean;
    procedure AddFile(const AProject, AFileName: string);
  end;

  /// <summary>Editor ohne Ansicht; ALog bekommt je Sprung „Datei:Zeile:Spalte“.</summary>
  TTestRefactoringEditor = class(TInterfacedObject, IAtlasRefactoringEditor)
  private
    FLog: TProc<string>;
  public
    constructor Create(const ALog: TProc<string>);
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

  /// <summary>Übernehmen ohne Puffer: Die Vorschau bestätigt mit AConfirm, Apply meldet zwei Änderungen in einer
  /// Datei; ALog bekommt je Aufruf eine Zeile.</summary>
  TTestCodeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  private
    FConfirm: Boolean;
    FLog: TProc<string>;
  public
    constructor Create(AConfirm: Boolean; const ALog: TProc<string>);
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers;
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

  /// <summary>Zeitgeber, der nur zählt; ALog bekommt '+' je Restart und '-' je Halt.</summary>
  TTestRefactoringTimer = class(TInterfacedObject, IAtlasRefactoringTimer)
  private
    FLog: TProc<string>;
  public
    constructor Create(const ALog: TProc<string>);
    procedure Restart;
    procedure Halt;
  end;

implementation

{ TTestRefactoringDialogs }

function TTestRefactoringDialogs.AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TTestRefactoringDialogs.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TTestRefactoringDialogs.Inform(const AText: string);
begin
  // Kein Fenster im Test.
end;

function TTestRefactoringDialogs.ChooseOnUsages(const AQuestion: TAtlasUsageQuestion): TAtlasUsageChoice;
begin
  Result := TAtlasUsageChoice.Cancel;
end;

function TTestRefactoringDialogs.ChangeSignature(const AModel: IAtlasSignatureModel): Boolean;
begin
  Result := False;
end;

function TTestRefactoringDialogs.ExtractMembers(const AModel: IAtlasClassExtractionModel;
  const ATitle: string): Boolean;
begin
  Result := False;
end;

function TTestRefactoringDialogs.ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
  out AChosen: TArray<Boolean>): Boolean;
begin
  AChosen := nil;
  SetLength(AChosen, Length(ATitles));
  Result := Length(AChosen) > 0;
  if Result then
  begin
    AChosen[0] := True;
  end;
end;

{ TTestRefactoringProjects }

function TTestRefactoringProjects.ProjectOf(const AFileName: string): string;
begin
  Result := '';
end;

function TTestRefactoringProjects.HasProject(const AProject: string): Boolean;
begin
  Result := False;
end;

function TTestRefactoringProjects.HasConfiguration(const AProject, AConfiguration: string): Boolean;
begin
  Result := False;
end;

function TTestRefactoringProjects.OptionValue(const AProject, AConfiguration, AName: string;
  AInherited: Boolean): string;
begin
  Result := '';
end;

procedure TTestRefactoringProjects.SetOption(const AProject, AConfiguration, AName, AValue: string);
begin
  raise EInvalidOpException.Create('Die leere Gruppe hat kein Projekt');
end;

function TTestRefactoringProjects.ContainsFile(const AProject, AFileName: string): Boolean;
begin
  Result := False;
end;

procedure TTestRefactoringProjects.AddFile(const AProject, AFileName: string);
begin
  raise EInvalidOpException.Create('Die leere Gruppe hat kein Projekt');
end;

{ TTestRefactoringEditor }

constructor TTestRefactoringEditor.Create(const ALog: TProc<string>);
begin
  inherited Create;
  FLog := ALog;
end;

function TTestRefactoringEditor.ActiveText(out AFileName, AText: string): Boolean;
begin
  AFileName := '';
  AText := '';
  Result := False;
end;

function TTestRefactoringEditor.Undo: Boolean;
begin
  Result := False;
end;

procedure TTestRefactoringEditor.Redo;
begin
  // Keine Ansicht im Test.
end;

function TTestRefactoringEditor.BufferText: string;
begin
  Result := '';
end;

procedure TTestRefactoringEditor.Replace(const AText: string; AStart, ALength: Integer; const ANewText: string);
begin
  // Keine Ansicht im Test.
end;

function TTestRefactoringEditor.CaretLine: Integer;
begin
  Result := -1;
end;

procedure TTestRefactoringEditor.MoveCaret(ALine: Integer);
begin
  // Keine Ansicht im Test.
end;

procedure TTestRefactoringEditor.Paint;
begin
  // Keine Ansicht im Test.
end;

procedure TTestRefactoringEditor.GoToLocation(const AFileName: string; ALine, ACharacter: Integer);
begin
  FLog(Format('%s:%d:%d', [AFileName, ALine, ACharacter]));
end;

{ TTestCodeEdits }

constructor TTestCodeEdits.Create(AConfirm: Boolean; const ALog: TProc<string>);
begin
  inherited Create;
  FConfirm := AConfirm;
  FLog := ALog;
end;

function TTestCodeEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  FLog('apply ' + AAction);
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Edits := 2;
  Result.Files := 1;
end;

function TTestCodeEdits.CurrentText(const AFileName: string): string;
begin
  Result := '';
end;

procedure TTestCodeEdits.SyncOpenBuffers;
begin
  FLog('sync');
end;

function TTestCodeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  FLog('confirm ' + ATitle);
  Result := FConfirm;
end;

{ TTestRefactoringTimer }

constructor TTestRefactoringTimer.Create(const ALog: TProc<string>);
begin
  inherited Create;
  FLog := ALog;
end;

procedure TTestRefactoringTimer.Restart;
begin
  FLog('+');
end;

procedure TTestRefactoringTimer.Halt;
begin
  FLog('-');
end;

end.
