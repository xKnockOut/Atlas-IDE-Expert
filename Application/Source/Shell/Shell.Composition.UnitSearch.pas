/// <summary>Daten des Fensters „Units suchen“ im Plugin.</summary>
/// <remarks>
/// Internals-Rolle Shell: Daten des Fensters „Units suchen“ im Plugin (#777). Units des Index, Projekte der
/// Arbeitsbereiche, Vorfahren, Text, Änderungszeit, Git-Zustand und uses-Umfeld einer Datei. Die Komposition
/// reicht Index, Arbeitsbereiche (unter ihrer Sperre), Quelltext, uses-Umfeld und Prozessstarter als Dienste
/// herein.</remarks>
unit Shell.Composition.UnitSearch;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Compiler.Contract,
  Lsp.Adapters.Commands,
  Lsp.SyntaxDiagnostics,
  Lsp.UnitSearch,
  Shell.Composition.Contract,
  Atlas.Common.Semantics.Contract;

type
  TShellUnitSearchReadText = TDocumentReadText;
  TShellUnitSearchProcessFunc = reference to function: ICompilerProcess;

  /// <summary>Was die Unit-Suche von der Komposition braucht.</summary>
  TShellUnitSearchServices = record
    Logger: ILogger;
    Index: ISymbolIndex;
    VisitWorkspaces: TShellVisitWorkspacesProc;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TShellUnitSearchReadText;
    UsesContextFor: TUsesContextProvider;
    /// <summary>Startet git für den Zustand einer Datei.</summary>
    Process: TShellUnitSearchProcessFunc;
  end;

  /// <summary>Unit-Suche des Plugins mit ihren Befehlen.</summary>
  TShellUnitSearch = class
  private
    FServices: TShellUnitSearchServices;
    FUnitSearch: TUnitSearch;
    /// <summary>Daten für die Suche in AContext.</summary>
    function Context(out AContext: TUnitSearchContext): Boolean;
    /// <summary>Projekte der Arbeitsbereiche.</summary>
    function Projects: TArray<TUnitSearchProject>;
    /// <summary>Vorfahren des Typs AType.</summary>
    function AncestorsOf(AType: string): TArray<string>;
    /// <summary>Text von AFileName; '' ohne.</summary>
    function SourceText(AFileName: string): string;
    /// <summary>Zustand von AFileName in Git; '' ohne Datei oder Git.</summary>
    function GitState(AFileName: string): string;
    /// <summary>uses-Kontext der Datei AUri; leer ohne.</summary>
    function UsesFor(AUri: string): TUsesContext;
    /// <summary>Datei der Unit AUnitName, wie dcc sie wählt; '' ohne.</summary>
    function UnitFileOf(AUnitName: string): string;
    /// <summary>True, wenn AFileName zu keinem Arbeitsbereich gehört.</summary>
    function Foreign(AFileName: string): Boolean;
  public
    /// <summary>Unit-Suche mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellUnitSearchServices);
    destructor Destroy; override;
    /// <summary>Units suchen, Vorschau und uses ergänzen.</summary>
    procedure RegisterCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Projects.Contract,
  Editing.TestUnits,
  Core.Workspace,
  Core.VersionControlChanges;

/// <summary>Gibt es die Datei auf der Platte?</summary>
function FileOnDisk(AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

/// <summary>Letzte Änderung der Datei; 0, wenn sie fehlt.</summary>
function FileModified(AFileName: string): TDateTime;
begin
  Result := 0;
  if FileExists(AFileName) then
  begin
    Result := TFile.GetLastWriteTime(AFileName);
  end;
end;

{ TShellUnitSearch }

constructor TShellUnitSearch.Create(const AServices: TShellUnitSearchServices);
begin
  inherited Create;
  FServices := AServices;
  FUnitSearch := TUnitSearch.Create(Context);
end;

destructor TShellUnitSearch.Destroy;
begin
  FreeAndNil(FUnitSearch);
  inherited Destroy;
end;

function TShellUnitSearch.Context(out AContext: TUnitSearchContext): Boolean;
begin
  AContext := Default(TUnitSearchContext);
  AContext.Units := FServices.Index.Units;
  AContext.Projects := Projects;
  AContext.AncestorsOf := AncestorsOf;
  AContext.Exists := FileOnDisk;
  AContext.ReadText := SourceText;
  AContext.Modified := FileModified;
  AContext.GitState := GitState;
  AContext.UsesFor := UsesFor;
  AContext.UnitFileOf := UnitFileOf;
  AContext.Foreign := Foreign;
  Result := True;
end;

function TShellUnitSearch.Projects: TArray<TUnitSearchProject>;
var
  mResult: TArray<TUnitSearchProject>;
begin
  mResult := nil;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mInfo: TProjectInfo;
      mProject: TUnitSearchProject;
      mText: string;
    begin
      for mWorkspace in AWorkspaces do
      begin
        // Aus einer offenen Datei abgeleitet (zweiter Checkout): kein Projekt der IDE.
        if mWorkspace.Setup.Derived then
        begin
          Continue;
        end;
        mProject := Default(TUnitSearchProject);
        mProject.Files := mWorkspace.State.ProjectFiles;
        if mWorkspace.State.Project(mInfo) then
        begin
          mProject.FileName := mInfo.FileName;
          mProject.Name := ChangeFileExt(ExtractFileName(mInfo.FileName), '');
          mProject.IsTest := (mInfo.MainSource <> '') and FServices.ReadText(mInfo.MainSource, mText) and
            TTestUnits.IsTestProgram(mText);
        end
        else
        begin
          mProject.Name := mWorkspace.Name;
        end;
        mResult := mResult + [mProject];
      end;
    end);
  Result := mResult;
end;

function TShellUnitSearch.AncestorsOf(AType: string): TArray<string>;
var
  mLocation: TSymbolLocation;
begin
  Result := nil;
  for mLocation in FServices.Index.FindSymbols(AType) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (mLocation.Symbol.Container = '') then
    begin
      Result := mLocation.Symbol.Ancestors;
      Exit;
    end;
  end;
end;

function TShellUnitSearch.SourceText(AFileName: string): string;
begin
  Result := TDocumentReads.TextOrEmpty(FServices.ReadText, AFileName);
end;

function TShellUnitSearch.GitState(AFileName: string): string;
var
  mRequest: TCompilerRequest;
  mOutput: TArray<string>;
  mCode: Integer;
begin
  Result := '';
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := TVcsChanges.FindProgram('git.exe');
  mRequest.Arguments := ['status', '--porcelain', '--', ExtractFileName(AFileName)];
  mRequest.WorkingDir := ExtractFileDir(AFileName);
  mOutput := nil;
  try
    mCode := FServices.Process().Run(mRequest,
      procedure(const ALine: string)
      begin
        mOutput := mOutput + [ALine];
      end);
  except
    // Ohne Git: kein Zustand.
    on E: Exception do
    begin
      FServices.Logger.Debug('Git-Zustand nicht ermittelt: ' + E.ClassName);
      Exit;
    end;
  end;
  // Exit-Code 128: kein Repository.
  Result := TUnitSearch.GitState(mOutput, mCode = 0);
end;

function TShellUnitSearch.UsesFor(AUri: string): TUsesContext;
begin
  if not FServices.UsesContextFor(AUri, Result) then
  begin
    Result := Default(TUsesContext);
  end;
end;

function TShellUnitSearch.UnitFileOf(AUnitName: string): string;
var
  mUnit: TUnitIndex;
begin
  // Der Index ordnet gleichnamige Units wie dcc zu (Projekt vor Suchpfad vor Bibliothek).
  Result := '';
  if FServices.Index.FindUnit(AUnitName, mUnit) then
  begin
    Result := mUnit.FileName;
  end;
end;

function TShellUnitSearch.Foreign(AFileName: string): Boolean;
var
  mForeign: Boolean;
begin
  mForeign := False;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mDerived, mOwn: Boolean;
    begin
      mDerived := False;
      mOwn := False;
      for mWorkspace in AWorkspaces do
      begin
        if mWorkspace.State.ContainsFile(AFileName) then
        begin
          mDerived := mDerived or mWorkspace.Setup.Derived;
          mOwn := mOwn or not mWorkspace.Setup.Derived;
        end;
      end;
      mForeign := mDerived and not mOwn;
    end);
  Result := mForeign;
end;

procedure TShellUnitSearch.RegisterCommands(ACommands: TLspCommands);
begin
  // Closures: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  // Liste und Vorschau lesen nur (Arbeitsbereiche unter ihrer Sperre): nebenläufig.
  ACommands.RegisterConcurrent(TUnitSearch.cUnitsCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitSearch.ExecuteUnits(AArguments);
    end);
  ACommands.RegisterConcurrent(TUnitSearch.cPreviewCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitSearch.ExecutePreview(AArguments);
    end);
  ACommands.Register(TUnitSearch.cAddUsesCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitSearch.ExecuteAddUses(AArguments);
    end);
end;

end.
