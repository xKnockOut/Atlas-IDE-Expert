/// <summary>Daten der Unit-Suche aus Index und Arbeitsbereichen.</summary>
/// <remarks>
/// Host-Rolle Adapters: setzt IUnitSearchSource aus Lsp.Contract.UnitSearch um (#777). Units des Index, Projekte der
/// Arbeitsbereiche, Vorfahren, Text, Änderungszeit, „git status“ und uses-Umfeld einer Datei.</remarks>
unit Adapters.Lsp.UnitSearch;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Semantics.Contract,
  Core.Workspace.Visits,
  Lsp.Contract.UnitSearch;

type
  TUnitSearchProcessFunc = reference to function: ICompilerProcess;

  /// <summary>Was die Quelle vom Server braucht.</summary>
  TUnitSearchSourceServices = record
    Logger: ILogger;
    Index: ISymbolIndex;
    VisitWorkspaces: TCoreVisitWorkspacesProc;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TDocumentReadText;
    UsesContextFor: TUsesContextProvider;
    /// <summary>Startet git für den Zustand einer Datei.</summary>
    Process: TUnitSearchProcessFunc;
  end;

  /// <summary>Quelle der Unit-Suche über Index und Arbeitsbereiche.</summary>
  TUnitSearchSourceAdapter = class(TInterfacedObject, IUnitSearchSource)
  private
    FServices: TUnitSearchSourceServices;
    /// <summary>Projekte der Arbeitsbereiche.</summary>
    function Projects: TArray<TUnitSearchProject>;
    /// <summary>Vorfahren des Typs AType.</summary>
    function AncestorsOf(AType: string): TArray<string>;
    /// <summary>Text von AFileName; '' ohne.</summary>
    function SourceText(AFileName: string): string;
    /// <summary>Zeilen aus „git status“ zu AFileName; False ohne Datei, Git oder Repository.</summary>
    function GitStatus(const AFileName: string; out ALines: TArray<string>): Boolean;
    /// <summary>uses-Kontext der Datei AUri; leer ohne.</summary>
    function UsesFor(AUri: string): TUsesContext;
    /// <summary>Datei der Unit AUnitName, wie dcc sie wählt; '' ohne.</summary>
    function UnitFileOf(AUnitName: string): string;
    /// <summary>True, wenn AFileName zu keinem Arbeitsbereich gehört.</summary>
    function Foreign(AFileName: string): Boolean;
  public
    /// <summary>Quelle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TUnitSearchSourceServices);
    /// <inheritdoc/>
    function Read(out AContext: TUnitSearchContext): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Reads,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Pascal.UsesClauses,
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

{ TUnitSearchSourceAdapter }

constructor TUnitSearchSourceAdapter.Create(const AServices: TUnitSearchSourceServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TUnitSearchSourceAdapter.Read(out AContext: TUnitSearchContext): Boolean;
begin
  AContext := Default(TUnitSearchContext);
  AContext.Units := FServices.Index.Units;
  AContext.Projects := Projects;
  AContext.AncestorsOf := AncestorsOf;
  AContext.Exists := FileOnDisk;
  AContext.ReadText := SourceText;
  AContext.Modified := FileModified;
  AContext.GitStatus := GitStatus;
  AContext.UsesFor := UsesFor;
  AContext.UnitFileOf := UnitFileOf;
  AContext.Foreign := Foreign;
  Result := True;
end;

function TUnitSearchSourceAdapter.Projects: TArray<TUnitSearchProject>;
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
            TPascalUses.IsTestProgram(mText);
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

function TUnitSearchSourceAdapter.AncestorsOf(AType: string): TArray<string>;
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

function TUnitSearchSourceAdapter.SourceText(AFileName: string): string;
begin
  Result := TDocumentReads.TextOrEmpty(FServices.ReadText, AFileName);
end;

function TUnitSearchSourceAdapter.GitStatus(const AFileName: string; out ALines: TArray<string>): Boolean;
var
  mRequest: TCompilerRequest;
  mOutput: TArray<string>;
  mCode: Integer;
begin
  Result := False;
  ALines := nil;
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
  ALines := mOutput;
  Result := mCode = 0;
end;

function TUnitSearchSourceAdapter.UsesFor(AUri: string): TUsesContext;
begin
  if not FServices.UsesContextFor(AUri, Result) then
  begin
    Result := Default(TUsesContext);
  end;
end;

function TUnitSearchSourceAdapter.UnitFileOf(AUnitName: string): string;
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

function TUnitSearchSourceAdapter.Foreign(AFileName: string): Boolean;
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

end.
