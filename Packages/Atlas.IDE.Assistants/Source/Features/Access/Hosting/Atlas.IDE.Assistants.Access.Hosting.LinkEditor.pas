/// <summary>Assistenten-Kopplung, Editor der IDE über die Open Tools API: was die Werkzeuge des Assistenten über die
/// IDE wissen und in ihr tun.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377), Editor der IDE über die Open Tools API (IAtlasLinkEditor): was die Werkzeuge des
/// verbundenen Assistenten über die IDE wissen und in ihr tun. Arbeitsordner (Ordner der Projekte der Gruppe), offene
/// Reiter in ihrer Reihenfolge, Auswahl bzw. Schreibmarke im Editor (Spalten des Editors in Zeichen umgerechnet, Tabs
/// beachtet), Datei zeigen und einen Bereich markieren, Zustand und Speichern einer Datei, Befunde der Atlas-Prüfung
/// und Compilermeldungen aus dem Problemspeicher (#909) und der aktuelle Text einer Datei (Puffer, sonst Platte) für
/// den Vergleich. Was dafür von Base kommt (offene und geänderte Dateien, Problemspeicher, Text), reicht die Shell
/// als TAtlasLinkEditorServices herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LinkEditor;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Assistants.Access.Contract.Link;

type
  /// <summary>Dienste von Base für den Editor der Kopplung; die Shell füllt sie.</summary>
  TAtlasLinkEditorServices = record
    Files: IAtlasEditorFiles;
    /// <summary>Offene bzw. ungespeichert geänderte Dateien.</summary>
    OpenFiles: TFunc<TArray<string>>;
    ModifiedFiles: TFunc<TArray<string>>;
    /// <summary>Problemspeicher; nil ohne.</summary>
    Problems: TFunc<TAtlasProblemStore>;
    /// <summary>Text wie die Änderung ihn sieht: Puffer, offenes Formular, sonst die Platte.</summary>
    CurrentText: TFunc<string, string>;
  end;

  TAtlasIdeLinkEditor = class(TInterfacedObject, IAtlasLinkEditor)
  public const
    /// <summary>Längster Auswahltext, der an den Assistenten geht.</summary>
    cMaxSelectionChars = 200000;
  private
    FServices: TAtlasLinkEditorServices;
  public
    /// <summary>Editor mit den Diensten AServices der IDE.</summary>
    constructor Create(const AServices: TAtlasLinkEditorServices);
    /// <inheritdoc/>
    function Folders: TArray<string>;
    /// <inheritdoc/>
    function Tabs: TArray<TAtlasLinkTab>;
    /// <inheritdoc/>
    function Selection(var ACacheKey, ACacheText: string): TAtlasLinkSelection;
    /// <inheritdoc/>
    function ShowFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure SelectRange(const AFileName, AText: string; const ARange: TAtlasLinkRange);
    /// <inheritdoc/>
    function Document(const AFileName: string): TAtlasLinkDocument;
    /// <inheritdoc/>
    function Save(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
    /// <inheritdoc/>
    function CurrentText(const AFileName: string): string;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Problems.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.ToolsApi.Editor.Navigation;

const
  cSeverityNames: array[TAtlasProblemSeverity] of string = ('Error', 'Warning', 'Information', 'Hint');

/// <summary>Aufnahme von AFolder in AList ohne Doppelte.</summary>
procedure AddFolder(var AList: TArray<string>; const AFolder: string);
var
  mFolder: string;
begin
  if AFolder = '' then
  begin
    Exit;
  end;
  for mFolder in AList do
  begin
    if TPathKeys.Same(mFolder, AFolder) then
    begin
      Exit;
    end;
  end;
  AList := AList + [AFolder];
end;

{ TAtlasIdeLinkEditor }

constructor TAtlasIdeLinkEditor.Create(const AServices: TAtlasLinkEditorServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasIdeLinkEditor.Folders: TArray<string>;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mGroup := mModules.MainProjectGroup;
    if mGroup <> nil then
    begin
      for mIndex := 0 to mGroup.ProjectCount - 1 do
      begin
        AddFolder(Result, ExtractFileDir(mGroup.Projects[mIndex].FileName));
      end;
    end;
    mProject := mModules.GetActiveProject;
    if mProject <> nil then
    begin
      AddFolder(Result, ExtractFileDir(mProject.FileName));
    end;
  end;
  if Result = nil then
  begin
    AddFolder(Result, ExtractFileDir(TAtlasEditorBuffer.TopFileName));
  end;
end;

function TAtlasIdeLinkEditor.Tabs: TArray<TAtlasLinkTab>;
var
  mFiles: TArray<string>;
  mModified: TArray<string>;
  mActive: string;
  mIndex: Integer;
begin
  mFiles := TAtlasEditorTabs.Ordered(FServices.OpenFiles());
  mModified := FServices.ModifiedFiles();
  mActive := TAtlasEditorBuffer.TopFileName;
  Result := nil;
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex].FileName := mFiles[mIndex];
    Result[mIndex].Active := TPathKeys.Same(mFiles[mIndex], mActive);
    Result[mIndex].Dirty := IndexText(mFiles[mIndex], mModified) >= 0;
  end;
end;

/// <summary>Position im Editor (1-basiert, Spalten mit Tabs) als Zeile und Zeichen (0-basiert).</summary>
function PositionOf(const AView: IOTAEditView; ARow, AColumn: Integer): TAtlasLinkPosition;
begin
  Result := TAtlasLinkPosition.At(ARow - 1, TLspSessionJson.ColumnToIndex(TAtlasEditorBuffer.LineText(AView, ARow),
    AColumn, TAtlasEditorBuffer.TabWidth(AView.Buffer)));
end;

function TAtlasIdeLinkEditor.Selection(var ACacheKey, ACacheText: string): TAtlasLinkSelection;
var
  mView: IOTAEditView;
  mBlock: IOTAEditBlock;
  mKey: string;
begin
  Result := Default(TAtlasLinkSelection);
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) or (mView.Buffer.FileName = '') then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.FileName := mView.Buffer.FileName;
  mBlock := mView.Block;
  if (mBlock = nil) or not mBlock.IsValid or (mBlock.Size = 0) then
  begin
    Result.Start := PositionOf(mView, mView.CursorPos.Line, mView.CursorPos.Col);
    Result.Stop := Result.Start;
    Exit;
  end;
  Result.Start := PositionOf(mView, mBlock.StartingRow, mBlock.StartingColumn);
  Result.Stop := PositionOf(mView, mBlock.EndingRow, mBlock.EndingColumn);
  mKey := Format('%s|%d:%d-%d:%d|%d', [Result.FileName, Result.Start.Line, Result.Start.Character, Result.Stop.Line,
    Result.Stop.Character, mBlock.Size]);
  if mKey <> ACacheKey then
  begin
    ACacheKey := mKey;
    ACacheText := Copy(mBlock.Text, 1, cMaxSelectionChars);
  end;
  Result.Text := ACacheText;
end;

function TAtlasIdeLinkEditor.ShowFile(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeNavigation.ShowFile(AFileName);
end;

procedure TAtlasIdeLinkEditor.SelectRange(const AFileName, AText: string; const ARange: TAtlasLinkRange);
var
  mView: IOTAEditView;
  mLines: TArray<string>;
  mTabWidth: Integer;
  mPosition: TLspTextPosition;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  mLines := AText.Split([#13#10, #10, #13]);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  mView.Block.Style := btNonInclusive;
  mPosition.Line := ARange.Start.Line;
  mPosition.Character := ARange.Start.Character;
  mView.CursorPos := TAtlasIdeNavigation.EditPosOf(mLines, mPosition, mTabWidth);
  mView.Block.BeginBlock;
  mPosition.Line := ARange.Stop.Line;
  mPosition.Character := ARange.Stop.Character;
  mView.CursorPos := TAtlasIdeNavigation.EditPosOf(mLines, mPosition, mTabWidth);
  mView.Block.EndBlock;
  mView.MoveViewToCursor;
  mView.Paint;
end;

function TAtlasIdeLinkEditor.Document(const AFileName: string): TAtlasLinkDocument;
var
  mBuffer: TAtlasEditorFile;
begin
  Result := Default(TAtlasLinkDocument);
  if AFileName = '' then
  begin
    Exit;
  end;
  mBuffer := FServices.Files.Buffer(AFileName);
  Result.Open := mBuffer.Open;
  Result.Dirty := mBuffer.Modified;
end;

function TAtlasIdeLinkEditor.Save(const AFileName: string): Boolean;
begin
  Result := FServices.Files.Save(AFileName);
end;

function TAtlasIdeLinkEditor.Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
var
  mStore: TAtlasProblemStore;
  mFiles: TArray<string>;
  mFile: string;
  mProblem: TAtlasProblem;
  mItem: TAtlasLinkDiagnostic;
begin
  Result := nil;
  mStore := FServices.Problems();
  if mStore = nil then
  begin
    Exit;
  end;
  if AFileName <> '' then
  begin
    mFiles := [AFileName];
  end
  else
  begin
    mFiles := FServices.OpenFiles();
  end;
  for mFile in mFiles do
  begin
    for mProblem in mStore.ForFile(mFile) do
    begin
      // Inaktive {$IFDEF}-Zweige sind keine Befunde.
      if mProblem.Unnecessary then
      begin
        Continue;
      end;
      mItem := Default(TAtlasLinkDiagnostic);
      mItem.FileName := mFile;
      mItem.Message := mProblem.Message;
      mItem.Severity := cSeverityNames[mProblem.Severity];
      mItem.Source := mProblem.Source;
      mItem.Code := mProblem.Code;
      mItem.Start := TAtlasLinkPosition.At(mProblem.StartLine, mProblem.StartCharacter);
      mItem.Stop := TAtlasLinkPosition.At(mProblem.EndLine, mProblem.EndCharacter);
      Result := Result + [mItem];
    end;
  end;
end;

function TAtlasIdeLinkEditor.CurrentText(const AFileName: string): string;
begin
  // Wie die Änderung sie sieht: Puffer, offenes Formular, sonst die Platte mit erkannter Kodierung.
  Result := FServices.CurrentText(AFileName);
end;

end.
