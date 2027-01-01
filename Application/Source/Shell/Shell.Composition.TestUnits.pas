/// <summary>Testunits des Servers: Arbeitsbereiche für Editing und Anmeldung der Befehle.</summary>
/// <remarks>
/// Host-Rolle Shell: Testunit anlegen und wechseln (#274, #189). Die Logik liegt in Editing
/// (Editing.Contract.TestUnits); hier stehen der Arbeitsbereich zur Datei und die Befehle aus Editing und Lsp. Die
/// Komposition reicht Dokumente, Index, Quelltext und die Arbeitsbereiche (unter ihrer Sperre) als Dienste herein.
/// </remarks>
unit Shell.Composition.TestUnits;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Editing.Contract.TestUnits,
  Core.Workspace,
  Core.Workspace.Visits;

type
  TShellTestUnitReadText = TDocumentReadText;
  /// <summary>Arbeitsbereich zur Datei; nur unter der Sperre der Arbeitsbereiche aufzurufen.</summary>
  TShellTestUnitPickFunc = reference to function(const AFileName: string): TCoreWorkspace;

  /// <summary>Was die Testunits von der Komposition brauchen.</summary>
  TShellTestUnitServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TShellTestUnitReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    VisitWorkspaces: TCoreVisitWorkspacesProc;
    PickWorkspace: TShellTestUnitPickFunc;
  end;

  /// <summary>Testunits des Servers: Editing mit den Arbeitsbereichen und die Befehle.</summary>
  TShellTestUnits = class
  private
    FServices: TShellTestUnitServices;
    FTestUnits: IEditingTestUnits;
    FCommands: IServerCommandFeature;
    /// <summary>Befehle zu Testfällen, Zweigen und Mutanten.</summary>
    FCaseFeatures: TArray<IServerCommandFeature>;
    /// <summary>Arbeitsbereich von AFileName samt den Hauptdateien aller Projekte; False ohne.</summary>
    function WorkspaceOf(const AFileName: string; out AWorkspace: TEditingTestWorkspace): Boolean;
  public
    /// <summary>Testunits mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellTestUnitServices);
    /// <summary>Befehle atlas.server.testUnit, atlas.server.testFromDebugStop und atlas.server.boundaryTests
    /// (#2173).</summary>
    procedure RegisterCommand(ACommands: TLspCommands);
    /// <summary>Befehle atlas.server.testCases (#1879), atlas.server.boundaryCases (#2173),
    /// atlas.server.propertyCase (#2629), atlas.server.mutants (#1460) und atlas.server.mutantCases (#2406); sie
    /// lesen über ReadText, geöffnete Dokumente vor der Platte.</summary>
    procedure RegisterCaseCommands(ACommands: TLspCommands);
    /// <summary>Testunits aus Editing.</summary>
    property TestUnits: IEditingTestUnits read FTestUnits;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Editing.Adapters.TestUnitCommands,
  Editing.Composition,
  Lsp.Adapters.TestCases,
  Lsp.Adapters.Mutants,
  Lsp.Adapters.Branches;

/// <summary>AReadText über die URI statt des Pfads.</summary>
function UriReader(const AReadText: TShellTestUnitReadText): TDocumentReadText;
var
  mReadText: TShellTestUnitReadText;
begin
  mReadText := AReadText;
  // Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  Result :=
    function(const AUri: string; out AText: string): Boolean
    begin
      Result := mReadText(TDocumentUris.ToPath(AUri), AText);
    end;
end;

{ TShellTestUnits }

constructor TShellTestUnits.Create(const AServices: TShellTestUnitServices);
var
  mReadUri: TDocumentReadText;
  mServices: TEditingTestUnitServices;
begin
  inherited Create;
  FServices := AServices;
  mServices := Default(TEditingTestUnitServices);
  mServices.Logger := FServices.Logger;
  mServices.Documents := FServices.Documents;
  mServices.Index := FServices.Index;
  mServices.ReadText := FServices.ReadText;
  mServices.SourceOf := FServices.SourceOf;
  mServices.WorkspaceOf := WorkspaceOf;
  FTestUnits := TEditingComposition.TestUnits(mServices);
  FCommands := TEditingTestUnitCommands.Create(FTestUnits);
  mReadUri := UriReader(FServices.ReadText);
  FCaseFeatures := TArray<IServerCommandFeature>.Create(TLspTestCases.Create(mReadUri, AServices.SourceOf),
    TLspMutants.Create(mReadUri, AServices.SourceOf),
    TLspBranches.Create(mReadUri, AServices.SourceOf), TEditingTestCaseCommands.Create(mReadUri, AServices.SourceOf));
end;

function TShellTestUnits.WorkspaceOf(const AFileName: string; out AWorkspace: TEditingTestWorkspace): Boolean;
var
  mFound: Boolean;
  mResult: TEditingTestWorkspace;
begin
  mFound := False;
  mResult := Default(TEditingTestWorkspace);
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace, mOther: TCoreWorkspace;
      mInfo: TProjectInfo;
    begin
      mWorkspace := FServices.PickWorkspace(AFileName);
      mFound := mWorkspace <> nil;
      if not mFound then
      begin
        Exit;
      end;
      mResult.Settings := mWorkspace.Configuration.Settings;
      mResult.Root := mWorkspace.Root;
      for mOther in AWorkspaces do
      begin
        if mOther.State.Project(mInfo) and (mInfo.MainSource <> '') then
        begin
          mResult.MainSources := mResult.MainSources + [mInfo.MainSource];
        end;
      end;
    end);
  AWorkspace := mResult;
  Result := mFound;
end;

procedure TShellTestUnits.RegisterCommand(ACommands: TLspCommands);
begin
  FCommands.RegisterCommands(ACommands);
end;

procedure TShellTestUnits.RegisterCaseCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  for mFeature in FCaseFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

end.
