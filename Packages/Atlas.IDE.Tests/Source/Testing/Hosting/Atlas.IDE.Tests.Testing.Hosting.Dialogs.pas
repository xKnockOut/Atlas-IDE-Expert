/// <summary>Fenster hinter IAtlasTestsDialogs: reicht jeden Dialog an sein Fenster weiter.</summary>
/// <remarks>
/// Fenster hinter IAtlasTestsDialogs (#3093): reicht jeden Dialog an sein Fenster weiter. Die Fall-Tabelle lebt als
/// IAtlasTestCaseTableView, solange der Ablauf sie hält; das Fenster gehört der Ansicht. Die Shell erzeugt die
/// Fenster und gibt sie über TAtlasTestsHost an die Abläufe. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.Dialogs;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable,
  Atlas.IDE.Tests.Testing.Contract.Compare,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Contract.Dialogs;

type
  TAtlasTestsDialogWindows = class(TInterfacedObject, IAtlasTestsDialogs)
  private
    /// <summary>Zuletzt gezeigtes Kontextmenü; lebt bis zum nächsten, die VCL meldet den Klick nach Popup.</summary>
    FMenu: TPopupMenu;
    FMenuChosen: TProc<Integer>;
    /// <summary>Klick auf einen Eintrag des Kontextmenüs: dessen Index an FMenuChosen melden.</summary>
    procedure MenuClicked(Sender: TObject);
  public
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Compare(const ATest, AActual: string; const AResult: TAtlasCompareResult);
    /// <inheritdoc/>
    function CompareApproval(const ATest, AReceived: string;
      const AResult: TAtlasCompareResult): TAtlasTestsCompareChoice;
    /// <inheritdoc/>
    function FromDebugStop(var ADescription: TAtlasStopDescription; var AChoice: TAtlasStopChoice;
      const ALocation: string): Boolean;
    /// <inheritdoc/>
    function LeakSetup(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
      out AFileReport: Boolean): Boolean;
    /// <inheritdoc/>
    function Slowest(const AList: TAtlasTestSlowList): Integer;
    /// <inheritdoc/>
    procedure Benchmark(const AView: TAtlasBenchmarkView);
    /// <inheritdoc/>
    function Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer;
    /// <inheritdoc/>
    function Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
    /// <inheritdoc/>
    function BoundaryCases(const ASuggestion: TAtlasBoundarySuggestion; ATodayLocked: Boolean;
      out ACases: TArray<TAtlasBoundaryCase>): TAtlasBoundaryAnswer;
    /// <inheritdoc/>
    function CaseTable(const ATable: TAtlasTestCaseTable;
      const AHooks: TAtlasTestCaseTableHooks): IAtlasTestCaseTableView;
    /// <inheritdoc/>
    function EditList(var AList: TAtlasTestList; ANew: Boolean; const ATaken, ACategories: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AskRepeatCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
    /// <inheritdoc/>
    function ChooseTestUnit(const ANames: TArray<string>; var AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function PickTests(var APick: TAtlasTestPickList): Boolean;
    /// <inheritdoc/>
    function ChooseCoverageReport(const ALoaded: string; out APath: string): Boolean;
    /// <inheritdoc/>
    procedure PopupMenu(const APoint: TPoint; const ACaptions: TArray<string>; const AEnabled: TArray<Boolean>;
      const AChosen: TProc<Integer>);
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Vcl.Forms.Choice,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ViewDialogs,
  Atlas.IDE.Tests.Testing.Hosting.BoundaryCasesDialog,
  Atlas.IDE.Tests.Testing.Hosting.CaseTableDialog,
  Atlas.IDE.Tests.Testing.Hosting.CompareDialog,
  Atlas.IDE.Tests.Testing.Hosting.FromDebugStopDialog,
  Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog,
  Atlas.IDE.Tests.Testing.Hosting.ListDialog,
  Atlas.IDE.Tests.Testing.Hosting.ListText,
  Atlas.IDE.Tests.Testing.Hosting.SeriesMenu;

type
  /// <summary>Fenster der Fall-Tabelle; gibt es frei, wenn der Ablauf die Ansicht loslässt.</summary>
  TAtlasTestCaseTableWindow = class(TInterfacedObject, IAtlasTestCaseTableView)
  private
    FDialog: TAtlasTestsCaseTableDialog;
  public
    constructor Create(const ATable: TAtlasTestCaseTable; const AHooks: TAtlasTestCaseTableHooks);
    destructor Destroy; override;
    procedure ShowModal(out ADebugRow: Integer);
    procedure ShowProblems(AGeneration: Integer; const AProposal: TAtlasTestCaseProposal);
    procedure ShowRefused(const AReason: string);
    procedure Applied;
  end;

{ TAtlasTestCaseTableWindow }

constructor TAtlasTestCaseTableWindow.Create(const ATable: TAtlasTestCaseTable;
  const AHooks: TAtlasTestCaseTableHooks);
begin
  inherited Create;
  FDialog := TAtlasTestsCaseTableDialog.CreateDialog(nil, ATable, AHooks);
end;

destructor TAtlasTestCaseTableWindow.Destroy;
begin
  FreeAndNil(FDialog);
  inherited;
end;

procedure TAtlasTestCaseTableWindow.ShowModal(out ADebugRow: Integer);
begin
  ADebugRow := -1;
  if FDialog.ShowModal = mrRetry then
  begin
    ADebugRow := FDialog.DebugRow;
  end;
end;

procedure TAtlasTestCaseTableWindow.ShowProblems(AGeneration: Integer; const AProposal: TAtlasTestCaseProposal);
begin
  FDialog.ShowProblems(AGeneration, AProposal);
end;

procedure TAtlasTestCaseTableWindow.ShowRefused(const AReason: string);
begin
  FDialog.ShowRefused(AReason);
end;

procedure TAtlasTestCaseTableWindow.Applied;
begin
  FDialog.Applied;
end;

{ TAtlasTestsDialogWindows }

procedure TAtlasTestsDialogWindows.Compare(const ATest, AActual: string; const AResult: TAtlasCompareResult);
begin
  TAtlasTestsCompareDialog.Execute(ATest, AActual, AResult);
end;

function TAtlasTestsDialogWindows.CompareApproval(const ATest, AReceived: string;
  const AResult: TAtlasCompareResult): TAtlasTestsCompareChoice;
begin
  Result := TAtlasTestsCompareDialog.ExecuteApproval(ATest, AReceived, AResult);
end;

function TAtlasTestsDialogWindows.FromDebugStop(var ADescription: TAtlasStopDescription;
  var AChoice: TAtlasStopChoice; const ALocation: string): Boolean;
begin
  Result := TAtlasTestFromDebugDialog.Execute(ADescription, AChoice, ALocation);
end;

function TAtlasTestsDialogWindows.LeakSetup(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
  out AFileReport: Boolean): Boolean;
begin
  Result := TAtlasLeakSetupDialog.Execute(AInfo, AChoice, AFileReport);
end;

function TAtlasTestsDialogWindows.Slowest(const AList: TAtlasTestSlowList): Integer;
begin
  Result := TAtlasTestsViewDialogs.Slowest(AList);
end;

procedure TAtlasTestsDialogWindows.Benchmark(const AView: TAtlasBenchmarkView);
begin
  TAtlasTestsViewDialogs.Benchmark(AView);
end;

function TAtlasTestsDialogWindows.Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer;
begin
  Result := TAtlasTestsViewDialogs.Traces(AView, ARemove);
end;

function TAtlasTestsDialogWindows.Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
begin
  Result := TAtlasTestsViewDialogs.Bisect(AInfo, ACulprit);
end;

function TAtlasTestsDialogWindows.BoundaryCases(const ASuggestion: TAtlasBoundarySuggestion;
  ATodayLocked: Boolean; out ACases: TArray<TAtlasBoundaryCase>): TAtlasBoundaryAnswer;
var
  mDialog: TAtlasTestsBoundaryDialog;
  mLock: string;
  mResult: Integer;
begin
  mLock := '';
  if ATodayLocked then
  begin
    mLock := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryNoTestProject);
  end;
  mDialog := TAtlasTestsBoundaryDialog.CreateDialog(nil, ASuggestion, mLock);
  try
    mResult := mDialog.ShowModal;
    ACases := mDialog.Cases;
  finally
    mDialog.Free;
  end;
  case mResult of
    mrOk:
      Result := TAtlasBoundaryAnswer.Apply;
    mrYes:
      Result := TAtlasBoundaryAnswer.ApplyToday;
  else
    Result := TAtlasBoundaryAnswer.Cancel;
  end;
end;

function TAtlasTestsDialogWindows.CaseTable(const ATable: TAtlasTestCaseTable;
  const AHooks: TAtlasTestCaseTableHooks): IAtlasTestCaseTableView;
begin
  Result := TAtlasTestCaseTableWindow.Create(ATable, AHooks);
end;

function TAtlasTestsDialogWindows.EditList(var AList: TAtlasTestList; ANew: Boolean;
  const ATaken, ACategories: TArray<string>): Boolean;
begin
  Result := TAtlasTestsListDialog.Execute(AList, ANew, ATaken, ACategories, TAtlasTestListText.Texts);
end;

function TAtlasTestsDialogWindows.AskRepeatCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
begin
  Result := TAtlasTestsSeriesMenu.AskCount(ADefault, AMin, AMax, AText);
end;

function TAtlasTestsDialogWindows.ChooseTestUnit(const ANames: TArray<string>; var AIndex: Integer): Boolean;
begin
  Result := TAtlasChoiceDialog.Execute(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsGalleryTestUnit),
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsGalleryChooseUnit), ANames, AIndex);
end;

/// <summary>Ordner des aktiven Projekts; '' ohne.</summary>
function ProjectFolder: string;
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mProject := mServices.GetActiveProject;
    if mProject <> nil then
    begin
      Result := ExtractFilePath(mProject.FileName);
    end;
  end;
end;

function TAtlasTestsDialogWindows.PickTests(var APick: TAtlasTestPickList): Boolean;
begin
  Result := TAtlasTestsViewDialogs.PickTests(APick);
end;

function TAtlasTestsDialogWindows.ChooseCoverageReport(const ALoaded: string; out APath: string): Boolean;
var
  mDialog: TOpenDialog;
begin
  APath := '';
  mDialog := TOpenDialog.Create(nil);
  try
    mDialog.Title := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.CoverageLoadCommand);
    mDialog.Filter := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.CoverageFilter);
    mDialog.Options := mDialog.Options + [ofFileMustExist];
    if ALoaded <> '' then
    begin
      mDialog.InitialDir := ExtractFilePath(ALoaded);
      mDialog.FileName := ExtractFileName(ALoaded);
    end
    else
    begin
      mDialog.InitialDir := ProjectFolder;
      mDialog.FileName := 'CodeCoverage_Summary.xml';
    end;
    Result := mDialog.Execute;
    if Result then
    begin
      APath := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

destructor TAtlasTestsDialogWindows.Destroy;
begin
  FreeAndNil(FMenu);
  FMenuChosen := nil;
  inherited;
end;

procedure TAtlasTestsDialogWindows.PopupMenu(const APoint: TPoint; const ACaptions: TArray<string>;
  const AEnabled: TArray<Boolean>; const AChosen: TProc<Integer>);
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  FreeAndNil(FMenu);
  FMenuChosen := AChosen;
  FMenu := TPopupMenu.Create(nil);
  for mIndex := 0 to High(ACaptions) do
  begin
    mItem := TMenuItem.Create(FMenu);
    // Ohne Kurzwahl über &: Namen von Methoden und Tests erscheinen wörtlich.
    mItem.Caption := ACaptions[mIndex];
    if mItem.Caption <> '-' then
    begin
      mItem.Caption := StringReplace(ACaptions[mIndex], '&', '&&', [rfReplaceAll]);
    end;
    mItem.Tag := mIndex;
    mItem.Enabled := (mIndex > High(AEnabled)) or AEnabled[mIndex];
    mItem.OnClick := MenuClicked;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasTestsDialogWindows.MenuClicked(Sender: TObject);
begin
  if Assigned(FMenuChosen) then
  begin
    FMenuChosen((Sender as TMenuItem).Tag);
  end;
end;

end.
