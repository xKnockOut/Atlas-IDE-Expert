/// <summary>Textänderungen des Servers in die Puffer der IDE übernehmen, nicht auf die Platte, je Datei rückgängig
/// machbar.</summary>
/// <remarks>
/// Textänderungen des Servers in die Puffer der IDE (#397), nicht auf die
/// Platte: Sonst überschreibt die IDE sie beim nächsten Speichern.
///   - Offene Dateien: je Datei ein Schreiber der IDE (CreateUndoableWriter),
///     also ein Rückgängig-Schritt je Datei.
///   - Nicht geöffnete Dateien: nach der Einstellung „Für Änderungen öffnen“
///     im Editor öffnen (Vorgabe) oder direkt auf die Platte schreiben, in
///     ihrer bisherigen Kodierung (TAtlasTextFile, Vorgabe "encoding" aus
///     atlas.json über TAtlasEncodingDefault, #121).
///   - Formulare, die im Designer offen sind (#402): nie auf die Platte, sonst
///     überschreibt der Designer die Änderung beim Speichern. Geänderte
///     Ereignis-Zuordnungen und einzeilige Eigenschaften (#309) setzt
///     TAtlasIdeForms im Designer, und zwar nach den Units, damit die
///     umbenannten Handler dort schon stehen; andere Änderungen an offenen
///     Formularen lehnt Atlas ab. Nicht geöffnete
///     Formulare öffnet Atlas nicht, sondern schreibt die Datei; ein binär
///     gespeichertes Formular lehnt es ab (#121).
///   - Projektdateien (.dproj, .groupproj, etwa von /define): nie als Text
///     öffnen, sondern auf die Platte schreiben und das geladene Projekt neu
///     laden. Hat es ungespeicherte Änderungen, ändert Atlas nichts. Das
///     Neuladen liest auch die .dpr neu ein; der Planer stellt Projektdateien
///     deshalb vor alle anderen, und Puffer holt Atlas danach frisch.
/// Erst werden alle Dateien geprüft (Puffer vorhanden, nicht schreibgeschützt,
/// Positionen gültig, keine Überlappung); schlägt eine Prüfung fehl, ändert
/// Atlas nichts. Vor dem Schreiben muss ein Puffer noch den geprüften Text
/// haben: Trägt die IDE eine neue Datei ins Projekt ein, ändert sie die .dpr.
/// Dateioperationen des Servers (#721: anlegen, umbenennen, löschen) plant
/// Atlas mit: Änderungen an einer neuen Datei gehen in ihren Inhalt, eine neue
/// Unit kommt ins aktive Projekt (wenn sie unter dessen Ordner liegt), eine
/// umbenannte bleibt in ihrem Projekt. Ändert das Edit selbst eine .dproj
/// (neue Testunit, #274), kommt die neue Unit in dieses Projekt: Ist es
/// geladen, trägt die IDE sie ein und Atlas lässt die Änderungen an .dproj und
/// .dpr weg; sonst schreibt Atlas beide auf die Platte. Ein Edit mit Verbatim
/// (Rücknahme aus dem lokalen Verlauf, #4005) ändert Projektdateien immer
/// wörtlich und trägt neue Dateien in kein Projekt ein. Eine .dpr oder .dpk
/// öffnet Atlas nie im Editor, das würde das Projekt öffnen. Ausgeführt wird erst nach allen
/// Prüfungen: neue Dateien anlegen, dann die Textänderungen, zuletzt alte
/// Dateien schließen, austragen und in den Papierkorb verschieben.
/// Jede Änderung mehrerer Dateien landet als ein Satz im Änderungsprotokoll
/// (#721, über Undo aus der Shell) mit dem Inhalt vorher und nachher und der Kodierung
/// der Datei; „Letzte Atlas-Änderung zurücknehmen“ nimmt sie in allen Dateien
/// auf einmal zurück. Die Aktion beschreibt AAction.
/// Zwischen Prüfen und Anwenden meldet Atlas den Umbau über BeforeApply (#4005): Dort sind alle Dateien mit Stand
/// vorher und nachher bekannt, geändert ist noch keine. Ein Fehler dabei hält den Umbau nicht auf.
/// Geplant wird ohne IDE in Atlas.Plugin.Editor.WorkspacePlan (S-03b); hier bleiben Puffer,
/// Designer, Projekte und das Schreiben. Dateihelfer stehen in Atlas.ToolsApi.Files.Service.
/// Nur im Hauptthread aufrufen.</remarks>
unit Atlas.IDE.Base.Platform.WorkspaceEdit;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Sicht des Planers auf Dateien und Projekte der IDE; ATarget liest wie das Änderungsprotokoll.
  /// </summary>
  TAtlasEditEnvironmentFactory = reference to function(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment;

  /// <summary>Nimmt die Dateien einer Aktion mit Stand vorher und nachher entgegen.</summary>
  TAtlasWorkspaceChangesProc = reference to procedure(const AAction: string;
    const AFiles: TArray<TAtlasFileChange>);

  /// <summary>Änderungsprotokoll (#721), reicht die Shell herein: NewTarget liest wie das Protokoll, Add
  /// schreibt einen Satz.</summary>
  TAtlasWorkspaceUndo = record
    NewTarget: TFunc<IAtlasUndoTarget>;
    Add: TAtlasWorkspaceChangesProc;
  end;

  TAtlasIdeWorkspaceEdit = class
  private class var
    FEnvironmentFactory: TAtlasEditEnvironmentFactory;
    FUndo: TAtlasWorkspaceUndo;
    FBeforeApply: TAtlasWorkspaceChangesProc;
  public
    /// <summary>Aktueller Text: offener Puffer, offenes Formular (Stand des Designers), sonst die Datei auf der
    /// Platte; '' wenn sie fehlt (#400).</summary>
    class function CurrentText(const AFileName: string): string; static;
    /// <summary>Wendet AEdit an. APolicy: nicht geöffnete Dateien im Editor öffnen oder auf die Platte
    /// schreiben. AAction: Name der Aktion im Änderungsprotokoll (#721).</summary>
    class function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Dateien und Projekte für den Planer aus Sicht der IDE; setzt die Kompositionswurzel
    /// (Atlas.IDE.Base.Adapters.EditEnvironment).</summary>
    class property EnvironmentFactory: TAtlasEditEnvironmentFactory read FEnvironmentFactory
      write FEnvironmentFactory;
    /// <summary>Änderungsprotokoll; setzt die Kompositionswurzel.</summary>
    class property Undo: TAtlasWorkspaceUndo read FUndo write FUndo;
    /// <summary>Bekommt jeden geprüften Umbau vor der ersten Änderung (#4005); setzt die Kompositionswurzel, nil =
    /// niemand hört zu.</summary>
    class property BeforeApply: TAtlasWorkspaceChangesProc read FBeforeApply write FBeforeApply;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Forms.Changes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TWorkspaceEditText = (OpenInTheDesignerThere, ReadOnly, FileNotFound, ProjectHasUnsavedChangesPlease,
    ChangedWhenTheProjectWasReloaded, ChangedMeanwhile);
{$SCOPEDENUMS OFF}

const
  /// <summary>Programmierfehler beim Zusammenstecken, nie beim Benutzer.</summary>
  cNoEnvironment = 'Atlas: Sicht des Planers auf die IDE nicht eingesetzt.'; // german-ok Programmierfehler
  cTexts: array[TAtlasLanguage, TWorkspaceEditText] of string = (
    ('im Designer offen; dort ändert Atlas nur Ereignis-Zuordnungen und Eigenschaften',
     'schreibgeschützt',
     'Datei nicht gefunden',
     'Projekt hat ungespeicherte Änderungen; bitte erst speichern',
     'beim Neuladen des Projekts verändert',
     'inzwischen im Editor verändert'),
    ('open in the designer; there Atlas only changes event assignments and properties',
     'read-only',
     'file not found',
     'project has unsaved changes; please save first',
     'changed when the project was reloaded',
     'changed in the editor in the meantime'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TWorkspaceEditText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

type
  /// <summary>Vorhandene Datei, fertig zum Schreiben: Puffer, Formular im Designer, Projektdatei oder Platte.</summary>
  TPreparedFile = record
    FileName: string;
    Buffer: IOTAEditBuffer;
    Text: string;
    Disk: TAtlasTextFileContent;
    Ranges: TArray<TLspTextRange>;
    /// <summary>Formular im Designer (#402): Ereignis-Zuordnungen statt Text.</summary>
    IsForm: Boolean;
    FormChanges: TArray<TAtlasFormEventChange>;
    /// <summary>Eigenschaften im Designer (#309).</summary>
    FormProperties: TArray<TAtlasFormPropertyChange>;
    /// <summary>Geladenes Projekt zur Projektdatei; nach dem Schreiben neu laden.</summary>
    Project: IOTAModule;
    /// <summary>Für das Änderungsprotokoll (#721): Inhalt vorher und nachher.</summary>
    Change: TAtlasFileChange;
  end;

function Failure(const AFileName, AReason: string): string;
begin
  Result := Format('%s: %s', [ExtractFileName(AFileName), AReason]);
end;

function Content(const AFileName, AText: string): TAtlasTextFileContent;
begin
  Result := TAtlasIdeFiles.DiskEncoding(AFileName);
  Result.Text := AText;
end;

/// <summary>Formular im Designer (#402): Ereignis-Zuordnungen und einzeilige Eigenschaften (#309); '' oder der
/// Grund der Ablehnung.</summary>
function PrepareForm(const AEntry: TAtlasPlannedEdit; var AFile: TPreparedFile): string;
var
  mSent: string;
begin
  AFile.IsForm := True;
  if AEntry.HasBase then
  begin
    Exit(UiText(TWorkspaceEditText.OpenInTheDesignerThere));
  end;
  Result := TAtlasIdeForms.Check(AEntry.FileName, AEntry.Edits, AFile.FormChanges, AFile.FormProperties);
  if Result <> '' then
  begin
    Exit;
  end;
  // Check hat den Text schon geprüft; vorher ist der Stand, den der Server kennt.
  if TAtlasIdeForms.SentText(AEntry.FileName, mSent) then
  begin
    AFile.Change := TAtlasFileChange.Modified(AEntry.FileName, Content(AEntry.FileName, mSent),
      Content(AEntry.FileName, TLspEdits.Apply(mSent, AEntry.Edits)));
  end;
end;

/// <summary>Nicht offene Datei mit OpenInEditor im Editor öffnen; ein Formular würde Atlas mit dem Designer öffnen,
/// dessen Text passt nicht zu den Positionen. True, wenn sie jetzt offen ist.</summary>
function OpenUnopened(const AEntry: TAtlasPlannedEdit; APolicy: TAtlasUnopenedPolicy): Boolean;
var
  mActions: IOTAActionServices;
begin
  Result := (APolicy = TAtlasUnopenedPolicy.OpenInEditor) and not TAtlasIdeFiles.IsFormFile(AEntry.FileName) and
    not TAtlasIdeFiles.IsProjectSource(AEntry.FileName) and FileExists(AEntry.FileName) and
    Supports(BorlandIDEServices, IOTAActionServices, mActions) and mActions.OpenFile(AEntry.FileName);
end;

/// <summary>Offener Puffer: Bereiche und Änderung rechnen; schreibgeschützt bricht ab.</summary>
procedure PrepareBuffer(const AEntry: TAtlasPlannedEdit; var AFile: TPreparedFile);
var
  mFinalText: string;
begin
  if AFile.Buffer.IsReadOnly then
  begin
    raise ELspEditError.Create(UiText(TWorkspaceEditText.ReadOnly));
  end;
  AFile.Text := TAtlasEditorBuffer.Text(AFile.Buffer);
  if AEntry.HasBase then
  begin
    // Ersetzt: ein Bereich über den ganzen Puffer.
    mFinalText := TLspEdits.Apply(AEntry.Base, AEntry.Edits);
    AFile.Ranges := nil;
    SetLength(AFile.Ranges, 1);
    AFile.Ranges[0].StartOffset := 0;
    AFile.Ranges[0].EndOffset := Length(AFile.Text);
    AFile.Ranges[0].NewText := mFinalText;
  end
  else
  begin
    AFile.Ranges := TLspEdits.Ordered(AFile.Text, AEntry.Edits);
    mFinalText := TLspEdits.Apply(AFile.Text, AEntry.Edits);
  end;
  AFile.Change := TAtlasFileChange.Modified(AEntry.FileName, Content(AEntry.FileName, AFile.Text),
    Content(AEntry.FileName, mFinalText));
end;

/// <summary>Datei auf der Platte: laden und den neuen Stand rechnen; fehlt sie oder ist sie schreibgeschützt, bricht
/// das ab.</summary>
procedure PrepareDisk(const AEntry: TAtlasPlannedEdit; var AFile: TPreparedFile);
var
  mBefore: TAtlasTextFileContent;
begin
  if not FileExists(AEntry.FileName) then
  begin
    raise ELspEditError.Create(UiText(TWorkspaceEditText.FileNotFound));
  end;
  // Erst beim Schreiben bemerkt, wären andere Dateien schon geändert.
  if TAtlasTextFile.IsReadOnly(AEntry.FileName) then
  begin
    raise ELspEditError.Create(UiText(TWorkspaceEditText.ReadOnly));
  end;
  // Vorgabe-Kodierung aus atlas.json wie beim Server (#121); binäre Formulare brechen hier ab.
  mBefore := TAtlasTextFile.Load(AEntry.FileName, TAtlasEncodingDefault.CodePageFor(AEntry.FileName));
  AFile.Disk := AEntry.AppliedTo(mBefore);
  AFile.Change := TAtlasFileChange.Modified(AEntry.FileName, mBefore, AFile.Disk);
end;

/// <summary>Puffer, Projektdatei oder Platte; ELspEditError und Fehler beim Lesen brechen ab.</summary>
procedure PrepareText(const AEntry: TAtlasPlannedEdit; APolicy: TAtlasUnopenedPolicy; var AFile: TPreparedFile);
begin
  if TAtlasIdeFiles.IsProjectFile(AEntry.FileName) then
  begin
    // Projektdatei: nie als Text öffnen; ungespeicherte Projektänderungen nicht verwerfen.
    AFile.Project := TAtlasIdeFiles.ProjectModule(AEntry.FileName);
    if (AFile.Project <> nil) and TAtlasIdeFiles.ProjectModified(AFile.Project) then
    begin
      raise ELspEditError.Create(UiText(TWorkspaceEditText.ProjectHasUnsavedChangesPlease));
    end;
  end
  else if (AFile.Buffer = nil) and OpenUnopened(AEntry, APolicy) then
  begin
    AFile.Buffer := TAtlasIdeFiles.BufferOf(AEntry.FileName);
  end;
  if AFile.Buffer <> nil then
  begin
    PrepareBuffer(AEntry, AFile);
  end
  else
  begin
    PrepareDisk(AEntry, AFile);
  end;
end;

/// <summary>Jede vorhandene Datei prüfen und vorbereiten (Puffer öffnen, Bereiche rechnen); noch nichts
/// ändern. False mit AResult.Error beim ersten Fehler.</summary>
function PrepareFiles(const APlan: TAtlasEditPlan; APolicy: TAtlasUnopenedPolicy; out AFiles: TArray<TPreparedFile>;
  var AResult: TAtlasWorkspaceEditResult): Boolean;
var
  mPrepared: TList<TPreparedFile>;
  mEntry: TAtlasPlannedEdit;
  mItem: TPreparedFile;
  mError: string;
begin
  Result := False;
  AFiles := nil;
  mPrepared := TList<TPreparedFile>.Create;
  try
    for mEntry in APlan.Files do
    begin
      mItem := Default(TPreparedFile);
      mItem.FileName := mEntry.FileName;
      if not TAtlasIdeFiles.IsProjectFile(mEntry.FileName) then
      begin
        mItem.Buffer := TAtlasIdeFiles.BufferOf(mEntry.FileName);
      end;
      if (mItem.Buffer = nil) and TAtlasIdeFiles.IsFormFile(mEntry.FileName) and
        TAtlasIdeForms.IsOpen(mEntry.FileName) then
      begin
        mError := PrepareForm(mEntry, mItem);
        if mError <> '' then
        begin
          AResult.Error := Failure(mEntry.FileName, mError);
          Exit;
        end;
      end
      else
        try
          PrepareText(mEntry, APolicy, mItem);
        except
          on E: Exception do
          begin
            AResult.Error := Failure(mEntry.FileName, E.Message);
            Exit;
          end;
        end;
      mPrepared.Add(mItem);
      Inc(AResult.Edits, Length(mEntry.Edits));
    end;
    AFiles := mPrepared.ToArray;
    Result := True;
  finally
    mPrepared.Free;
  end;
end;

/// <summary>Neue Dateien anlegen; False mit AResult.Error beim ersten Fehler.</summary>
function CreateFiles(const APlan: TAtlasEditPlan; const ATarget: IAtlasUndoTarget;
  ARecorded: TList<TAtlasFileChange>; var AResult: TAtlasWorkspaceEditResult): Boolean;
var
  mPlanned: TAtlasPlannedOperation;
begin
  Result := False;
  for mPlanned in APlan.Creates do
  begin
    try
      ATarget.CreateFile(mPlanned.FileName, mPlanned.Project, mPlanned.Content);
    except
      on E: Exception do
      begin
        AResult.Error := Failure(mPlanned.FileName, E.Message);
        Exit;
      end;
    end;
    ARecorded.Add(TAtlasFileChange.Created(mPlanned.FileName, mPlanned.Project, mPlanned.Content));
    Inc(AResult.Files);
    Inc(AResult.Written);
  end;
  Result := True;
end;

/// <summary>Puffer zum Schreiben. AReloaded: Nach dem Neuladen eines Projekts kann die IDE ihn ersetzt haben (.dpr),
/// also frisch holen. Der Text muss noch der geprüfte sein, denn die Bereiche gelten nur für ihn; sonst bricht das
/// ab.</summary>
function BufferToWrite(const APrepared: TPreparedFile; AReloaded: Boolean): IOTAEditBuffer;
const
  cReasons: array[Boolean] of TWorkspaceEditText = (TWorkspaceEditText.ChangedMeanwhile,
    TWorkspaceEditText.ChangedWhenTheProjectWasReloaded);
begin
  Result := APrepared.Buffer;
  if AReloaded then
  begin
    Result := TAtlasIdeFiles.BufferOf(APrepared.FileName);
  end;
  if (Result = nil) or (TAtlasEditorBuffer.Text(Result) <> APrepared.Text) then
  begin
    raise ELspEditError.Create(UiText(cReasons[AReloaded]));
  end;
end;

/// <summary>Eine Unit oder Datei schreiben: in den Puffer bzw. auf die Platte. AReloaded: ein Projekt wurde in
/// diesem Edit schon neu geladen.</summary>
procedure WriteFile(const APrepared: TPreparedFile; var AReloaded: Boolean; var AResult: TAtlasWorkspaceEditResult);
var
  mActions: IOTAActionServices;
begin
  if APrepared.Buffer <> nil then
  begin
    TAtlasEditorSnapshots.WriteRanges(BufferToWrite(APrepared, AReloaded), APrepared.Text, APrepared.Ranges);
    Exit;
  end;
  TAtlasTextFile.Save(APrepared.FileName, APrepared.Disk);
  Inc(AResult.Written);
  // Geladenes Projekt neu einlesen, sonst schreibt die IDE beim Speichern ihren alten Stand zurück. Das liest auch
  // die .dpr neu ein; deren Änderung im Puffer kommt deshalb danach (Projektdateien plant der Planer zuerst).
  if (APrepared.Project <> nil) and Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    mActions.ReloadFile(APrepared.FileName);
    AReloaded := True;
  end;
end;

/// <summary>Units und Dateien schreiben; False mit AResult.Error beim ersten Fehler.</summary>
function WriteFiles(const AFiles: TArray<TPreparedFile>; ARecorded: TList<TAtlasFileChange>;
  var AResult: TAtlasWorkspaceEditResult): Boolean;
var
  mPrepared: TPreparedFile;
  mReloaded: Boolean;
begin
  Result := False;
  mReloaded := False;
  for mPrepared in AFiles do
  begin
    if mPrepared.IsForm then
    begin
      Continue;
    end;
    try
      WriteFile(mPrepared, mReloaded, AResult);
    except
      on E: Exception do
      begin
        // Was schon geschrieben ist, bleibt (je Datei rückgängig zu machen); der Rest fehlt.
        AResult.Error := Failure(mPrepared.FileName, E.Message);
        Exit;
      end;
    end;
    ARecorded.Add(mPrepared.Change);
    Inc(AResult.Files);
  end;
  Result := True;
end;

/// <summary>Formulare im Designer ändern; False mit AResult.Error beim ersten Fehler.</summary>
function ApplyForms(const AFiles: TArray<TPreparedFile>; ARecorded: TList<TAtlasFileChange>;
  var AResult: TAtlasWorkspaceEditResult): Boolean;
var
  mPrepared: TPreparedFile;
  mError: string;
begin
  Result := True;
  for mPrepared in AFiles do
  begin
    if Result and mPrepared.IsForm then
    begin
      mError := TAtlasIdeForms.Apply(mPrepared.FileName, mPrepared.FormChanges, mPrepared.FormProperties);
      // Die Units sind schon geändert (je Datei rückgängig zu machen); das Formular blieb, wie es war.
      Result := mError = '';
      if not Result then
      begin
        AResult.Error := Failure(mPrepared.FileName, mError);
      end
      else
      begin
        if mPrepared.Change.FileName <> '' then
        begin
          ARecorded.Add(mPrepared.Change);
        end;
        Inc(AResult.Files);
      end;
    end;
  end;
end;

/// <summary>Dateien entfernen (schließen, austragen, Papierkorb; der Inhalt steht im Änderungsprotokoll).</summary>
procedure RemoveFiles(const APlan: TAtlasEditPlan; const ATarget: IAtlasUndoTarget;
  ARecorded: TList<TAtlasFileChange>; var AResult: TAtlasWorkspaceEditResult);
var
  mPlanned: TAtlasPlannedOperation;
begin
  for mPlanned in APlan.Removes do
  begin
    try
      ATarget.RemoveFile(mPlanned.FileName, mPlanned.Project, TAtlasNewFilesMode.RecycleBin);
    except
      on E: Exception do
      begin
        AResult.Error := Failure(mPlanned.FileName, E.Message);
        Exit;
      end;
    end;
    ARecorded.Add(TAtlasFileChange.Deleted(mPlanned.FileName, mPlanned.Project, mPlanned.Content));
    Inc(AResult.Files);
  end;
end;

/// <summary>Meldet den geprüften Umbau, bevor sich etwas ändert; ein Fehler dabei kommt nur ins Protokoll.</summary>
procedure Announce(const APlan: TAtlasEditPlan; const AFiles: TArray<TPreparedFile>; const AAction: string);
var
  mEdited: TArray<TAtlasFileChange>;
  mIndex: Integer;
begin
  if not Assigned(TAtlasIdeWorkspaceEdit.FBeforeApply) then
  begin
    Exit;
  end;
  try
    SetLength(mEdited, Length(AFiles));
    for mIndex := 0 to High(AFiles) do
    begin
      mEdited[mIndex] := AFiles[mIndex].Change;
    end;
    TAtlasIdeWorkspaceEdit.FBeforeApply(AAction, APlan.Changes(mEdited));
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Meldung vor dem Umbau gescheitert: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  end;
end;

/// <summary>Anwenden: neue Dateien, dann Units und Dateien, dann die Formulare im Designer, zuletzt entfernen.
/// Was geschrieben ist, kommt als ein Satz ins Änderungsprotokoll, auch nach einem Fehler.</summary>
procedure Execute(const APlan: TAtlasEditPlan; const AFiles: TArray<TPreparedFile>; const AAction: string;
  const ATarget: IAtlasUndoTarget; var AResult: TAtlasWorkspaceEditResult);
var
  mRecorded: TList<TAtlasFileChange>;
begin
  mRecorded := TList<TAtlasFileChange>.Create;
  try
    try
      if CreateFiles(APlan, ATarget, mRecorded, AResult) and WriteFiles(AFiles, mRecorded, AResult) and
        ApplyForms(AFiles, mRecorded, AResult) then
      begin
        RemoveFiles(APlan, ATarget, mRecorded, AResult);
      end;
    finally
      // Auch nach einem Fehler: Was schon geschrieben ist, lässt sich so gemeinsam zurücknehmen.
      if Assigned(TAtlasIdeWorkspaceEdit.FUndo.Add) then
      begin
        TAtlasIdeWorkspaceEdit.FUndo.Add(AAction, mRecorded.ToArray);
      end;
    end;
  finally
    mRecorded.Free;
  end;
end;

{ TAtlasIdeWorkspaceEdit }

class function TAtlasIdeWorkspaceEdit.CurrentText(const AFileName: string): string;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    Exit(TAtlasEditorBuffer.Text(mBuffer));
  end;
  // Offenes Formular: der Stand des Designers, wie ihn der Server kennt (#402).
  if TAtlasIdeForms.SentText(AFileName, Result) then
  begin
    Exit;
  end;
  try
    if FileExists(AFileName) then
    begin
      Result := TAtlasTextFile.Load(AFileName, TAtlasEncodingDefault.CodePageFor(AFileName)).Text;
    end;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

/// <summary>Sicht des Planers aus der Kompositionswurzel; EInvalidOpException ohne.</summary>
function EditEnvironment(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment;
begin
  if not Assigned(TAtlasIdeWorkspaceEdit.FEnvironmentFactory) then
  begin
    raise EInvalidOpException.Create(cNoEnvironment);
  end;
  Result := TAtlasIdeWorkspaceEdit.FEnvironmentFactory(ATarget);
end;

class function TAtlasIdeWorkspaceEdit.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
var
  mTarget: IAtlasUndoTarget;
  mEnvironment: IAtlasEditEnvironment;
  mPlan: TAtlasEditPlan;
  mFiles: TArray<TPreparedFile>;
begin
  Result := Default(TAtlasWorkspaceEditResult);
  mTarget := nil;
  if Assigned(FUndo.NewTarget) then
  begin
    mTarget := FUndo.NewTarget();
  end;
  mEnvironment := EditEnvironment(mTarget);
  // 1. Prüfen: Dateioperationen und alle Texte planen, noch nichts ändern.
  mPlan := TAtlasEditPlanner.Plan(AEdit, mEnvironment);
  if mPlan.Error <> '' then
  begin
    Result.Error := mPlan.Error;
    Exit;
  end;
  Result.Edits := mPlan.CreatedEdits;
  if not PrepareFiles(mPlan, APolicy, mFiles, Result) then
  begin
    Exit;
  end;
  // 2. Melden, solange noch alles beim Alten ist.
  Announce(mPlan, mFiles, AAction);
  // 3. Anwenden.
  Execute(mPlan, mFiles, AAction, mTarget, Result);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Platform.WorkspaceEdit', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
