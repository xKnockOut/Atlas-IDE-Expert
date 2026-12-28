/// <summary>Planung eines WorkspaceEdits ohne IDE: Dateioperationen und Änderungen je Datei festlegen.</summary>
/// <remarks>
/// Planung eines WorkspaceEdits (#397, #721, #274) ohne IDE: Dateioperationen (anlegen, umbenennen, löschen)
/// zusammenführen, Änderungen an neuen Dateien in deren Inhalt rechnen und festlegen, welche vorhandenen
/// Dateien welche Änderungen bekommen. Was offen ist, ob es ein Formular im Designer ist und wie geschrieben
/// wird, entscheidet danach TAtlasIdeWorkspaceEdit (S-03b). Fehler stehen in Error; dann ist der Plan zu
/// verwerfen, geändert ist noch nichts.
///   - Eine neue Datei, die im selben Edit wieder gelöscht oder umbenannt wird, entfällt.
///   - Eine entfernte Datei, die im selben Edit neu angelegt wird, bleibt und bekommt den neuen Inhalt
///     (Base); ebenso ein vorhandenes Ziel, das eine Operation überschreibt.
///   - Ändert das Edit eine .dproj (neue Testunit, #274) und ist dieses Projekt geladen, kommen neue Units
///     in dieses Projekt und die Änderungen am Projekt entfallen (die IDE trägt sie selbst ein).
///   - Ein Edit mit Verbatim (Rücknahme aus dem lokalen Verlauf, #4005) gilt wörtlich: Projektdateien bekommen ihre
///     Änderungen, und neue Dateien trägt niemand in ein Projekt ein. Sonst änderte die IDE dabei die .dpr, deren
///     alter Text gleich danach kommt.
///   - Projektdateien (.dproj, .groupproj) stehen in Files vor allen anderen: Nach dem Schreiben lädt die IDE das
///     Projekt neu und liest dabei auch die .dpr ein; eine Änderung an deren Puffer davor ginge verloren.
/// </remarks>
unit Atlas.Plugin.Editor.WorkspacePlan;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Nicht geöffnete Dateien (Atlas.Plugin.Editor.Contract).</summary>
  TAtlasUnopenedPolicy = Atlas.Plugin.Editor.Contract.TAtlasUnopenedPolicy;

  TAtlasUnopenedPolicies = class
  public
    /// <summary>Aus der Einstellung „Für Änderungen öffnen“ (OpenForEdits).</summary>
    class function FromSetting(AOpenForEdits: Boolean): TAtlasUnopenedPolicy; static;
  end;

  /// <summary>Datei, die angelegt (Created) oder entfernt (Deleted) wird.</summary>
  TAtlasPlannedOperation = record
    Kind: TAtlasFileChangeKind;
    FileName: string;
    Project: string;
    /// <summary>Created: Inhalt nach allen Änderungen; Deleted: Inhalt vorher.</summary>
    Content: TAtlasTextFileContent;
  end;

  /// <summary>Textänderungen an einer vorhandenen Datei.</summary>
  TAtlasPlannedEdit = record
    FileName: string;
    Edits: TArray<TLspTextEdit>;
    /// <summary>Durch eine Operation ersetzt: Edits gelten für Base statt für den aktuellen Inhalt.</summary>
    HasBase: Boolean;
    Base: string;
    /// <summary>Auf der Platte in Encoding schreiben statt in der Kodierung der Datei (#4005).</summary>
    HasEncoding: Boolean;
    /// <summary>Kodierung und Codepage; der Text zählt nicht.</summary>
    Encoding: TAtlasTextFileContent;
    /// <summary>Inhalt der Datei auf der Platte nach den Änderungen; ACurrent ist der jetzige. ELspEditError, wenn die
    /// Änderungen nicht passen.</summary>
    function AppliedTo(const ACurrent: TAtlasTextFileContent): TAtlasTextFileContent;
  end;

  TAtlasEditPlan = record
    /// <summary>Ohne entfallene (angelegt und im selben Edit wieder entfernt).</summary>
    Creates: TArray<TAtlasPlannedOperation>;
    Removes: TArray<TAtlasPlannedOperation>;
    Files: TArray<TAtlasPlannedEdit>;
    /// <summary>Edit ohne die Änderungen am geladenen Projekt (#274).</summary>
    Edit: TLspWorkspaceEdit;
    /// <summary>Zahl der Textänderungen, die in neue Dateien gingen.</summary>
    CreatedEdits: Integer;
    /// <summary>"Datei.pas: Grund" oder ''.</summary>
    Error: string;
    /// <summary>Alle Änderungen des Plans in der Reihenfolge des Schreibens: neue Dateien, AEdited (vorhandene
    /// Dateien vorher und nachher), entfernte. Einträge ohne Dateinamen fehlen.</summary>
    function Changes(const AEdited: TArray<TAtlasFileChange>): TArray<TAtlasFileChange>;
  end;

  TAtlasEditPlanner = class
  public
    /// <summary>Plant AEdit gegen die Dateien und Projekte aus AEnvironment; Fehler stehen im Ergebnis.</summary>
    class function Plan(const AEdit: TLspWorkspaceEdit; const AEnvironment: IAtlasEditEnvironment):
      TAtlasEditPlan; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TWorkspacePlanText = (FileNotFound, AlreadyExists, AtlasDoesNotDeleteFolders, IsBeingDeleted);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TWorkspacePlanText] of string = (
    ('Datei nicht gefunden',
     '%s existiert bereits',
     'Ordner löscht Atlas nicht',
     'wird gelöscht'),
    ('File not found',
     '%s already exists',
     'Atlas does not delete folders',
     'is being deleted'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TWorkspacePlanText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

type
  /// <summary>Vorhandene Datei, die eine Operation ersetzt: Änderungen gelten für Base.</summary>
  TReplacedFile = record
    FileName: string;
    Base: string;
  end;

  /// <summary>Arbeitsstand einer Planung; lebt nur während TAtlasEditPlanner.Plan.</summary>
  TPlanBuilder = class
  private
    FEnvironment: IAtlasEditEnvironment;
    FCreates: TList<TAtlasPlannedOperation>;
    FRemoves: TList<TAtlasPlannedOperation>;
    /// <summary>Neue Dateien: Schlüssel -> Index in FCreates.</summary>
    FPending: TDictionary<string, Integer>;
    /// <summary>Entfernte Dateien: Schlüssel -> Index in FRemoves.</summary>
    FGone: TDictionary<string, Integer>;
    FReplaced: TDictionary<string, TReplacedFile>;
    /// <summary>Der ganze Edit.</summary>
    FEdit: TLspWorkspaceEdit;
    FOwner: string;
    FOwnerLoaded: Boolean;
    function Content(const AFileName, AText: string): TAtlasTextFileContent;
    function Exists(const AFileName: string): Boolean;
    function ReadCurrent(const AFileName: string): TAtlasTextFileContent;
    procedure Replace(const AFileName, ABase: string);
    procedure AddCreate(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
    procedure AddRemove(const AFileName: string);
    procedure DropCreate(const AFileName: string);
    procedure PlanCreate(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
    /// <summary>Ziel existiert schon: True = ersetzen, False = Operation auslassen.</summary>
    class function MayReplace(const AFileName: string; const AOperation: TLspFileOperation): Boolean; static;
    procedure SetTarget(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
    /// <summary>Projekt für eine neue Datei: das des Edits (#274) oder das aktive; '' mit Verbatim.</summary>
    function NewFileProject(const AFileName: string): string;
    procedure PlanCreateFile(const AOperation: TLspFileOperation);
    /// <summary>Umbenennen: Inhalt, Kodierung und Projekt wandern zum neuen Namen.</summary>
    procedure PlanMove(const AOperation: TLspFileOperation);
    procedure PlanRename(const AOperation: TLspFileOperation);
    procedure PlanDelete(const AOperation: TLspFileOperation);
    procedure PlanOperation(const AOperation: TLspFileOperation);
    /// <summary>Änderungen an einer neuen Datei in deren Inhalt; False mit APlan.Error, wenn sie scheitern.
    /// </summary>
    function EditCreated(const AFileEdits: TLspFileEdits; var APlan: TAtlasEditPlan): Boolean;
    /// <summary>Textänderungen je Datei nach AFiles; False mit APlan.Error.</summary>
    function CollectEdits(const AFiles: TArray<TLspFileEdits>; AList: TList<TAtlasPlannedEdit>;
      var APlan: TAtlasEditPlan): Boolean;
    /// <summary>Ersetzte Dateien ohne eigene Textänderungen bekommen einen Eintrag.</summary>
    procedure AddReplaced(AList: TList<TAtlasPlannedEdit>);
    /// <summary>Ersetzte Dateien: neuer Inhalt als Basis der Änderungen.</summary>
    procedure SetBases(AList: TList<TAtlasPlannedEdit>);
    /// <summary>Projektdateien vor alle anderen, sonst in der Reihenfolge des Edits.</summary>
    class function ProjectFilesFirst(AList: TList<TAtlasPlannedEdit>): TArray<TAtlasPlannedEdit>; static;
    /// <summary>Änderungen an neuen Dateien in deren Inhalt, die übrigen in APlan.Files; ersetzte Dateien ohne
    /// eigene Änderungen bekommen einen Eintrag. False mit APlan.Error, wenn eine Datei gelöscht wird.</summary>
    function PlanTexts(const AFiles: TArray<TLspFileEdits>; var APlan: TAtlasEditPlan): Boolean;
    class function Operations(AList: TList<TAtlasPlannedOperation>): TArray<TAtlasPlannedOperation>; static;
  public
    constructor Create(const AEnvironment: IAtlasEditEnvironment);
    destructor Destroy; override;
    function Build(const AEdit: TLspWorkspaceEdit): TAtlasEditPlan;
  end;

function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

/// <summary>.dproj oder .groupproj: Die IDE lädt das Projekt nach dem Schreiben neu.</summary>
function IsProjectFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dproj') or SameText(ExtractFileExt(AFileName), '.groupproj');
end;

function Failure(const AFileName, AReason: string): string;
begin
  Result := Format('%s: %s', [ExtractFileName(AFileName), AReason]);
end;

{ TAtlasPlannedEdit }

function TAtlasPlannedEdit.AppliedTo(const ACurrent: TAtlasTextFileContent): TAtlasTextFileContent;
var
  mBase: string;
begin
  mBase := ACurrent.Text;
  if HasBase then
  begin
    mBase := Base;
  end;
  Result := ACurrent;
  if HasEncoding then
  begin
    Result := Encoding;
  end;
  Result.Text := TLspEdits.Apply(mBase, Edits);
end;

{ TAtlasEditPlan }

function TAtlasEditPlan.Changes(const AEdited: TArray<TAtlasFileChange>): TArray<TAtlasFileChange>;
var
  mPlanned: TAtlasPlannedOperation;
  mChange: TAtlasFileChange;
begin
  Result := nil;
  for mPlanned in Creates do
  begin
    Result := Result + [TAtlasFileChange.Created(mPlanned.FileName, mPlanned.Project, mPlanned.Content)];
  end;
  for mChange in AEdited do
  begin
    if mChange.FileName <> '' then
    begin
      Result := Result + [mChange];
    end;
  end;
  for mPlanned in Removes do
  begin
    Result := Result + [TAtlasFileChange.Deleted(mPlanned.FileName, mPlanned.Project, mPlanned.Content)];
  end;
end;

{ TAtlasUnopenedPolicies }

class function TAtlasUnopenedPolicies.FromSetting(AOpenForEdits: Boolean): TAtlasUnopenedPolicy;
begin
  if AOpenForEdits then
  begin
    Result := TAtlasUnopenedPolicy.OpenInEditor;
  end
  else
  begin
    Result := TAtlasUnopenedPolicy.WriteToDisk;
  end;
end;

{ TPlanBuilder }

constructor TPlanBuilder.Create(const AEnvironment: IAtlasEditEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FCreates := TList<TAtlasPlannedOperation>.Create;
  FRemoves := TList<TAtlasPlannedOperation>.Create;
  FPending := TDictionary<string, Integer>.Create;
  FGone := TDictionary<string, Integer>.Create;
  FReplaced := TDictionary<string, TReplacedFile>.Create;
end;

destructor TPlanBuilder.Destroy;
begin
  FReplaced.Free;
  FGone.Free;
  FPending.Free;
  FRemoves.Free;
  FCreates.Free;
  inherited;
end;

function TPlanBuilder.Content(const AFileName, AText: string): TAtlasTextFileContent;
begin
  Result := FEnvironment.DiskEncoding(AFileName);
  Result.Text := AText;
end;

function TPlanBuilder.Exists(const AFileName: string): Boolean;
begin
  Result := FPending.ContainsKey(KeyOf(AFileName)) or
    (FEnvironment.Exists(AFileName) and not FGone.ContainsKey(KeyOf(AFileName)));
end;

function TPlanBuilder.ReadCurrent(const AFileName: string): TAtlasTextFileContent;
var
  mItem: TReplacedFile;
begin
  if FPending.ContainsKey(KeyOf(AFileName)) then
  begin
    Exit(FCreates[FPending[KeyOf(AFileName)]].Content);
  end;
  if not FEnvironment.Read(AFileName, Result) then
  begin
    raise ELspEditError.Create(UiText(TWorkspacePlanText.FileNotFound));
  end;
  if FReplaced.TryGetValue(KeyOf(AFileName), mItem) then
  begin
    Result.Text := mItem.Base;
  end;
end;

procedure TPlanBuilder.Replace(const AFileName, ABase: string);
var
  mItem: TReplacedFile;
begin
  mItem.FileName := AFileName;
  mItem.Base := ABase;
  FReplaced.AddOrSetValue(KeyOf(AFileName), mItem);
end;

procedure TPlanBuilder.AddCreate(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
var
  mCreated: TAtlasPlannedOperation;
begin
  mCreated := Default(TAtlasPlannedOperation);
  mCreated.Kind := TAtlasFileChangeKind.Created;
  mCreated.FileName := AFileName;
  mCreated.Project := AProject;
  mCreated.Content := AContent;
  FPending.AddOrSetValue(KeyOf(AFileName), FCreates.Add(mCreated));
end;

procedure TPlanBuilder.AddRemove(const AFileName: string);
var
  mRemoved: TAtlasPlannedOperation;
begin
  mRemoved := Default(TAtlasPlannedOperation);
  mRemoved.Kind := TAtlasFileChangeKind.Deleted;
  mRemoved.FileName := AFileName;
  mRemoved.Project := FEnvironment.ProjectOfFile(AFileName);
  mRemoved.Content := ReadCurrent(AFileName);
  FGone.AddOrSetValue(KeyOf(AFileName), FRemoves.Add(mRemoved));
  FReplaced.Remove(KeyOf(AFileName));
end;

procedure TPlanBuilder.DropCreate(const AFileName: string);
var
  mDropped: TAtlasPlannedOperation;
begin
  // Angelegt und im selben Edit wieder gelöscht bzw. umbenannt: die Anlage entfällt.
  mDropped := FCreates[FPending[KeyOf(AFileName)]];
  mDropped.FileName := '';
  FCreates[FPending[KeyOf(AFileName)]] := mDropped;
  FPending.Remove(KeyOf(AFileName));
end;

procedure TPlanBuilder.PlanCreate(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
var
  mRevived: TAtlasPlannedOperation;
begin
  if FGone.ContainsKey(KeyOf(AFileName)) then
  begin
    // Vorher im selben Edit entfernt: Die Datei bleibt und bekommt den neuen Inhalt.
    mRevived := FRemoves[FGone[KeyOf(AFileName)]];
    mRevived.FileName := '';
    FRemoves[FGone[KeyOf(AFileName)]] := mRevived;
    FGone.Remove(KeyOf(AFileName));
    Replace(AFileName, AContent.Text);
  end
  else
  begin
    AddCreate(AFileName, AProject, AContent);
  end;
end;

class function TPlanBuilder.MayReplace(const AFileName: string; const AOperation: TLspFileOperation): Boolean;
begin
  if AOperation.Overwrite then
  begin
    Exit(True);
  end;
  if AOperation.IgnoreIfExists then
  begin
    Exit(False);
  end;
  raise ELspEditError.CreateFmt(UiText(TWorkspacePlanText.AlreadyExists), [ExtractFileName(AFileName)]);
end;

procedure TPlanBuilder.SetTarget(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
var
  mChanged: TAtlasPlannedOperation;
begin
  // Neuer Inhalt für ein Ziel, das existiert (Überschreiben) oder neu ist.
  if FPending.ContainsKey(KeyOf(AFileName)) then
  begin
    mChanged := FCreates[FPending[KeyOf(AFileName)]];
    mChanged.Content.Text := AContent.Text;
    FCreates[FPending[KeyOf(AFileName)]] := mChanged;
  end
  else if Exists(AFileName) then
  begin
    Replace(AFileName, AContent.Text);
  end
  else
  begin
    PlanCreate(AFileName, AProject, AContent);
  end;
end;

function TPlanBuilder.NewFileProject(const AFileName: string): string;
begin
  if FEdit.Verbatim then
  begin
    Result := '';
  end
  else if FOwner = '' then
  begin
    Result := FEnvironment.ProjectForNewFile(AFileName);
  end
  else if FOwnerLoaded and SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Result := FOwner;
  end
  else
  begin
    Result := '';
  end;
end;

procedure TPlanBuilder.PlanCreateFile(const AOperation: TLspFileOperation);
var
  mContent: TAtlasTextFileContent;
begin
  if not Exists(AOperation.FileName) or MayReplace(AOperation.FileName, AOperation) then
  begin
    if AOperation.HasEncoding then
    begin
      // Wiederherstellung einer gelöschten Datei (#4005): ihre alte Kodierung statt der Vorgabe.
      mContent := AOperation.Encoding;
      mContent.Text := '';
    end
    else
    begin
      mContent := Content(AOperation.FileName, '');
    end;
    SetTarget(AOperation.FileName, NewFileProject(AOperation.FileName), mContent);
  end;
end;

procedure TPlanBuilder.PlanMove(const AOperation: TLspFileOperation);
var
  mSource: TAtlasTextFileContent;
  mProject: string;
begin
  mSource := ReadCurrent(AOperation.FileName);
  if FPending.ContainsKey(KeyOf(AOperation.FileName)) then
  begin
    mProject := FCreates[FPending[KeyOf(AOperation.FileName)]].Project;
    DropCreate(AOperation.FileName);
  end
  else
  begin
    mProject := FEnvironment.ProjectOfFile(AOperation.FileName);
    AddRemove(AOperation.FileName);
  end;
  // Kodierung und Zeilenenden wandern mit (#121); das Projekt bleibt.
  SetTarget(AOperation.NewFileName, mProject, mSource);
end;

procedure TPlanBuilder.PlanRename(const AOperation: TLspFileOperation);
begin
  if not Exists(AOperation.FileName) then
  begin
    raise ELspEditError.Create(UiText(TWorkspacePlanText.FileNotFound));
  end;
  if not TPathKeys.Same(AOperation.FileName, AOperation.NewFileName) and
    (not Exists(AOperation.NewFileName) or MayReplace(AOperation.NewFileName, AOperation)) then
  begin
    PlanMove(AOperation);
  end;
end;

procedure TPlanBuilder.PlanDelete(const AOperation: TLspFileOperation);
begin
  if FPending.ContainsKey(KeyOf(AOperation.FileName)) then
  begin
    DropCreate(AOperation.FileName);
  end
  else if FEnvironment.IsDirectory(AOperation.FileName) then
  begin
    raise ELspEditError.Create(UiText(TWorkspacePlanText.AtlasDoesNotDeleteFolders));
  end
  else if Exists(AOperation.FileName) then
  begin
    AddRemove(AOperation.FileName);
  end
  else if not AOperation.IgnoreIfNotExists then
  begin
    raise ELspEditError.Create(UiText(TWorkspacePlanText.FileNotFound));
  end;
end;

procedure TPlanBuilder.PlanOperation(const AOperation: TLspFileOperation);
begin
  case AOperation.Kind of
    TLspFileOperationKind.Create:
      PlanCreateFile(AOperation);
    TLspFileOperationKind.Rename:
      PlanRename(AOperation);
    TLspFileOperationKind.Delete:
      PlanDelete(AOperation);
  end;
end;

function TPlanBuilder.EditCreated(const AFileEdits: TLspFileEdits; var APlan: TAtlasEditPlan): Boolean;
var
  mIndex: Integer;
  mPlanned: TAtlasPlannedOperation;
begin
  mIndex := FPending[KeyOf(AFileEdits.FileName)];
  mPlanned := FCreates[mIndex];
  Result := True;
  try
    mPlanned.Content.Text := TLspEdits.Apply(mPlanned.Content.Text, AFileEdits.Edits);
  except
    on E: Exception do
    begin
      APlan.Error := Failure(AFileEdits.FileName, E.Message);
      Result := False;
    end;
  end;
  if Result then
  begin
    FCreates[mIndex] := mPlanned;
    Inc(APlan.CreatedEdits, Length(AFileEdits.Edits));
  end;
end;

function TPlanBuilder.CollectEdits(const AFiles: TArray<TLspFileEdits>; AList: TList<TAtlasPlannedEdit>;
  var APlan: TAtlasEditPlan): Boolean;
var
  mIndex: Integer;
  mEntry: TAtlasPlannedEdit;
begin
  Result := True;
  mIndex := 0;
  while Result and (mIndex <= High(AFiles)) do
  begin
    if FGone.ContainsKey(KeyOf(AFiles[mIndex].FileName)) then
    begin
      APlan.Error := Failure(AFiles[mIndex].FileName, UiText(TWorkspacePlanText.IsBeingDeleted));
      Result := False;
    end
    else if FPending.ContainsKey(KeyOf(AFiles[mIndex].FileName)) then
    begin
      // Neue Datei: Die Änderungen gehen in ihren Inhalt.
      Result := EditCreated(AFiles[mIndex], APlan);
    end
    else
    begin
      mEntry := Default(TAtlasPlannedEdit);
      mEntry.FileName := AFiles[mIndex].FileName;
      mEntry.Edits := AFiles[mIndex].Edits;
      mEntry.HasEncoding := TLspEdits.TryEncodingOf(FEdit, mEntry.FileName, mEntry.Encoding);
      AList.Add(mEntry);
    end;
    Inc(mIndex);
  end;
end;

procedure TPlanBuilder.AddReplaced(AList: TList<TAtlasPlannedEdit>);
var
  mExisting: TReplacedFile;
  mEntry: TAtlasPlannedEdit;
  mListed: Boolean;
begin
  for mExisting in FReplaced.Values do
  begin
    mListed := False;
    for mEntry in AList do
    begin
      mListed := mListed or TPathKeys.Same(mEntry.FileName, mExisting.FileName);
    end;
    if not mListed then
    begin
      mEntry := Default(TAtlasPlannedEdit);
      mEntry.FileName := mExisting.FileName;
      AList.Add(mEntry);
    end;
  end;
end;

procedure TPlanBuilder.SetBases(AList: TList<TAtlasPlannedEdit>);
var
  mIndex: Integer;
  mEntry: TAtlasPlannedEdit;
  mReplacement: TReplacedFile;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mEntry := AList[mIndex];
    mEntry.HasBase := FReplaced.TryGetValue(KeyOf(mEntry.FileName), mReplacement);
    if mEntry.HasBase then
    begin
      mEntry.Base := mReplacement.Base;
    end;
    AList[mIndex] := mEntry;
  end;
end;

class function TPlanBuilder.ProjectFilesFirst(AList: TList<TAtlasPlannedEdit>): TArray<TAtlasPlannedEdit>;
var
  mOrdered: TList<TAtlasPlannedEdit>;
  mEntry: TAtlasPlannedEdit;
begin
  mOrdered := TList<TAtlasPlannedEdit>.Create;
  try
    for mEntry in AList do
    begin
      if IsProjectFile(mEntry.FileName) then
      begin
        mOrdered.Add(mEntry);
      end;
    end;
    for mEntry in AList do
    begin
      if not IsProjectFile(mEntry.FileName) then
      begin
        mOrdered.Add(mEntry);
      end;
    end;
    Result := mOrdered.ToArray;
  finally
    mOrdered.Free;
  end;
end;

function TPlanBuilder.PlanTexts(const AFiles: TArray<TLspFileEdits>; var APlan: TAtlasEditPlan): Boolean;
var
  mFiles: TList<TAtlasPlannedEdit>;
begin
  mFiles := TList<TAtlasPlannedEdit>.Create;
  try
    Result := CollectEdits(AFiles, mFiles, APlan);
    if Result then
    begin
      AddReplaced(mFiles);
      SetBases(mFiles);
      APlan.Files := ProjectFilesFirst(mFiles);
    end;
  finally
    mFiles.Free;
  end;
end;

class function TPlanBuilder.Operations(AList: TList<TAtlasPlannedOperation>): TArray<TAtlasPlannedOperation>;
var
  mKept: TList<TAtlasPlannedOperation>;
  mItem: TAtlasPlannedOperation;
begin
  Result := nil;
  mKept := TList<TAtlasPlannedOperation>.Create;
  try
    for mItem in AList do
    begin
      if mItem.FileName <> '' then
      begin
        mKept.Add(mItem);
      end;
    end;
    Result := mKept.ToArray;
  finally
    mKept.Free;
  end;
end;

function TPlanBuilder.Build(const AEdit: TLspWorkspaceEdit): TAtlasEditPlan;
var
  mOperation: TLspFileOperation;
begin
  Result := Default(TAtlasEditPlan);
  Result.Edit := AEdit;
  FEdit := AEdit;
  FOwner := AEdit.ProjectFile;
  FOwnerLoaded := not AEdit.Verbatim and (FOwner <> '') and (Length(AEdit.Operations) > 0) and
    FEnvironment.ProjectLoaded(FOwner);
  if FOwnerLoaded then
  begin
    Result.Edit := TLspEdits.WithoutProject(AEdit, FOwner);
  end;
  for mOperation in Result.Edit.Operations do
    try
      PlanOperation(mOperation);
    except
      on E: Exception do
      begin
        Result.Error := Failure(mOperation.FileName, E.Message);
        Exit;
      end;
    end;
  if not PlanTexts(Result.Edit.Files, Result) then
  begin
    Exit;
  end;
  Result.Creates := Operations(FCreates);
  Result.Removes := Operations(FRemoves);
end;

{ TAtlasEditPlanner }

class function TAtlasEditPlanner.Plan(const AEdit: TLspWorkspaceEdit;
  const AEnvironment: IAtlasEditEnvironment): TAtlasEditPlan;
var
  mBuilder: TPlanBuilder;
begin
  mBuilder := TPlanBuilder.Create(AEnvironment);
  try
    Result := mBuilder.Build(AEdit);
  finally
    mBuilder.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Editor.WorkspacePlan', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
