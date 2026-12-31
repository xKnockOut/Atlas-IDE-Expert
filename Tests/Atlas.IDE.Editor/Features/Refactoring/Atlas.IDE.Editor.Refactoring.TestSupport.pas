unit Atlas.IDE.Editor.Refactoring.TestSupport;

// Attrappen für die Dienste der Umbauten: Fenster, Projekte, Editor und Zeitgeber ohne VCL und Open Tools API.

interface

uses
  System.SysUtils,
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
