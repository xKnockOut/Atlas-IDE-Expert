/// <summary>Knopf „In Frame auslagern“ der Designer-Leiste (#611) in der IDE.</summary>
/// <remarks>
/// Nimmt die Auswahl im aktiven Formular, zeigt den Dialog mit Vorschau je Datei (TAtlasExtractFrame auf dem aktuellen
/// Text von Unit und DFM) und setzt die Änderung als Textänderung mit Neuladen um, nicht über zwei offene Designer:
/// - schließt das Formular ohne Rückfrage (sein Stand steckt in den Texten),
///   schreibt Frame-Unit und -DFM, Formular-Unit und -DFM in der Kodierung der
///   Dateien, trägt die Frame-Unit ins Projekt ein, öffnet den Frame und
///   danach das Formular wieder.
/// - „Letzte Auslagerung rückgängig“ schließt beide, trägt die Frame-Unit aus,
///   schreibt die alten Texte des Formulars zurück, verschiebt die Frame-Dateien
///   in den Papierkorb und öffnet das Formular wieder.
/// Schließen und Öffnen laufen nach dem Klick (TAtlasMainThread.ForceQueue), damit der Designer
/// mit der Leiste nicht unter dem Klick verschwindet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ExtractFrame;

interface

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

type
  TAtlasIdeExtractFrame = class
  private
    FContext: TAtlasDesignerContext;
  public const
    cId = 'extractFrame';
  private type
    TUndoState = record
      FormFile: string;
      FormDfm: string;
      OldUnit: string;
      OldDfm: string;
      FrameFile: string;
      Project: string;
    end;
  private
    FOnMessage: TProc<string>;
    FLast: TUndoState;
    /// <summary>Lässt sich FLast zurücknehmen? Endet, wenn das Rückgängigmachen gelungen ist; nil ohne Auslagern.
    /// </summary>
    FUndoable: IAtlasLifeMark;
    /// <summary>Schreibt das Formular aus ALast zurück und entfernt den Frame; False mit Meldung, wenn das nicht ging.
    /// </summary>
    class function PutBack(AContext: TAtlasDesignerContext; const ALast: TUndoState;
      const AOnMessage: TProc<string>): Boolean; static;
    /// <summary>Macht das letzte Auslagern rückgängig.</summary>
    procedure Undo;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn ausgeschaltet.</summary>
    class function Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton; static;
    /// <summary>Klick: Dialog für die Auswahl im aktiven Designer.</summary>
    procedure Run;
  end;

implementation

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  DesignIntf,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Designer.Forms.Contract.ExtractFrame,
  Atlas.IDE.Designer.Forms.Hosting.ExtractDialog,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service;

type
  /// <summary>Was ein Lauf braucht: Formular, Auswahl und die Texte vor dem Auslagern.</summary>
  TExtractSource = record
    FormFile: string;
    FormDfm: string;
    FormClass: string;
    OldUnit: string;
    OldDfm: string;
    Names: TArray<string>;
    Taken: TArray<string>;
    Project: string;
  end;

function PartsOf(const AText: string; out AArg: string): string;
var
  mBar: Integer;
begin
  mBar := Pos('|', AText);
  if mBar = 0 then
  begin
    AArg := '';
    Exit(AText);
  end;
  Result := Copy(AText, 1, mBar - 1);
  AArg := Copy(AText, mBar + 1, MaxInt);
end;

function ErrorText(const AError: string): string;
var
  mKind, mArg: string;
begin
  mKind := PartsOf(AError, mArg);
  if mKind = TAtlasExtractNote.cErrParents then
  begin
    Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfErrParents);
  end
  else if mKind = TAtlasExtractNote.cErrNotFound then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfErrNotFound, [mArg]);
  end
  else if mKind = TAtlasExtractNote.cErrClass then
  begin
    Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfErrClass);
  end
  else if mKind = TAtlasExtractNote.cErrName then
  begin
    Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfErrName);
  end
  else
  begin
    Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfErrNothing);
  end;
end;

function NoteText(const ANote: string): string;
var
  mKind, mArg: string;
begin
  mKind := PartsOf(ANote, mArg);
  if mKind = TAtlasExtractNote.cKept then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfNoteKept, [mArg]);
  end
  else if mKind = TAtlasExtractNote.cFormField then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfNoteFormField, [mArg]);
  end
  else
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfNoteContainer, [mArg]);
  end;
end;

function OptionsOf(const ASource: TExtractSource; const AInput: TAtlasExtractInput): TAtlasExtractOptions;
begin
  Result := Default(TAtlasExtractOptions);
  Result.Names := ASource.Names;
  Result.FrameClass := AInput.FrameClass;
  Result.FrameUnit := AInput.FrameUnit;
  Result.InstanceName := AInput.InstanceName;
  Result.MoveHandlers := AInput.MoveHandlers;
  Result.ContainerAsFrame := AInput.ContainerAsFrame;
end;

function FrameFileOf(const AInput: TAtlasExtractInput): string;
begin
  Result := IncludeTrailingPathDelimiter(AInput.Folder) + AInput.FrameUnit + '.pas';
end;

/// <summary>Prüfungen, die Dateien und Formular brauchen; '' wenn alles passt.</summary>
function CheckTarget(AContext: TAtlasDesignerContext; const ASource: TExtractSource; const AInput: TAtlasExtractInput;
  const AResult: TAtlasExtractResult): string;
var
  mFile: string;
begin
  Result := '';
  mFile := FrameFileOf(AInput);
  if not DirectoryExists(AInput.Folder) then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfErrFolder, [AInput.Folder]);
  end
  else if FileExists(mFile) or FileExists(ChangeFileExt(mFile, '.dfm')) then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfErrExists, [ExtractFileName(mFile)]);
  end
  else if AContext.Model.DesignerNames.Contains(ASource.Taken, AInput.InstanceName) and
    not AContext.Model.DesignerNames.Contains(AResult.Moved, AInput.InstanceName) and
    not AContext.Model.DesignerNames.Contains(ASource.Names, AInput.InstanceName) then
  begin
    Result := TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfErrTaken, [AInput.InstanceName]);
  end;
end;

function PreviewOf(AContext: TAtlasDesignerContext; const ASource: TExtractSource; const AInput: TAtlasExtractInput;
  out AResult: TAtlasExtractResult): TAtlasExtractPreview;
var
  mNote, mFrame: string;
begin
  Result := Default(TAtlasExtractPreview);
  AResult := AContext.Model.ExtractFrame.Run(ASource.OldDfm, ASource.OldUnit, ASource.FormClass, OptionsOf(ASource,
    AInput));
  if AResult.Error <> '' then
  begin
    Result.Error := ErrorText(AResult.Error);
    Exit;
  end;
  Result.Error := CheckTarget(AContext, ASource, AInput, AResult);
  mFrame := FrameFileOf(AInput);
  Result.Captions := [ExtractFileName(mFrame), ExtractFileName(ChangeFileExt(mFrame, '.dfm')),
    ExtractFileName(ASource.FormFile), ExtractFileName(ASource.FormDfm)];
  Result.Texts := [AResult.FrameUnit, AResult.FrameDfm, AResult.FormUnit, AResult.FormDfm];
  for mNote in AResult.Notes do
  begin
    Result.Notes := Result.Notes + [NoteText(mNote)];
  end;
  if ASource.Project <> '' then
  begin
    Result.Notes := Result.Notes + [TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfNoteProject,
      [AInput.FrameUnit, ExtractFileName(ASource.Project)])];
  end;
end;

function ProjectOf(const AFileName: string): IOTAProject;
begin
  Result := nil;
  if AFileName <> '' then
  begin
    Supports(TAtlasIdeFiles.ProjectModule(AFileName), IOTAProject, Result);
  end;
end;

procedure CloseModule(const AFileName: string);
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mModule := mServices.FindModule(AFileName);
    // Der Stand steckt in den geschriebenen Texten; ohne Rückfrage schließen.
    if mModule <> nil then
    begin
      mModule.CloseModule(True);
    end;
  end;
end;

procedure OpenForm(const AFileName: string);
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if not TAtlasIdeNavigation.OpenInIde(AFileName) then
  begin
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mModule := mServices.FindModule(AFileName);
    if mModule <> nil then
    begin
      mModule.ShowFilename(ChangeFileExt(AFileName, '.dfm'));
    end;
  end;
end;

/// <summary>Schreibt AText in der Kodierung der vorhandenen Datei (neu: UTF-8 mit BOM).</summary>
procedure SaveText(const AFileName, AText: string);
var
  mContent: TAtlasTextFileContent;
begin
  mContent := TAtlasIdeFiles.DiskEncoding(AFileName);
  mContent.Text := AText;
  TAtlasTextFile.Save(AFileName, mContent);
end;

{ TAtlasIdeExtractFrame }

constructor TAtlasIdeExtractFrame.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create;
  FContext := AContext;
  FOnMessage := AOnMessage;
end;

class function TAtlasIdeExtractFrame.PutBack(AContext: TAtlasDesignerContext; const ALast: TUndoState;
  const AOnMessage: TProc<string>): Boolean;
var
  mProject: IOTAProject;
  mError: string;
begin
  mError := '';
  try
    SaveText(ALast.FormFile, ALast.OldUnit);
    SaveText(ALast.FormDfm, ALast.OldDfm);
    mProject := ProjectOf(ALast.Project);
    if mProject <> nil then
    begin
      mProject.RemoveFile(ALast.FrameFile);
    end;
    AContext.Services.Recycle(ChangeFileExt(ALast.FrameFile, '.dfm'));
    AContext.Services.Recycle(ALast.FrameFile);
  except
    on E: EAtlasTextFileError do
      mError := E.Message;
    on E: EInOutError do
      mError := E.Message;
  end;
  Result := mError = '';
  if not Result then
  begin
    AOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfFailed, [mError]));
  end;
end;

procedure TAtlasIdeExtractFrame.Undo;
var
  mContext: TAtlasDesignerContext;
  mLast: TUndoState;
  mUndoable: IAtlasLifeMark;
  mOnMessage: TProc<string>;
begin
  // Eingereiht läuft es womöglich erst nach der Freigabe des Werkzeugs: nichts von Self einfangen. Der Kontext lebt
  // bis zum Abmelden des Moduls, und dabei verwirft TAtlasMainThread, was noch wartet.
  mContext := FContext;
  mLast := FLast;
  mUndoable := FUndoable;
  mOnMessage := FOnMessage;
  TAtlasMainThread.ForceQueue(TAtlasFeature.DesignerBar,
    procedure
    begin
      CloseModule(mLast.FrameFile);
      CloseModule(mLast.FormFile);
      if not PutBack(mContext, mLast, mOnMessage) then
      begin
        // Der Stand bleibt gemerkt: Nach dem Beheben (Datei gesperrt) geht es noch einmal.
        OpenForm(mLast.FormFile);
        Exit;
      end;
      mUndoable.Finish;
      OpenForm(mLast.FormFile);
      mOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfUndone,
        [ExtractFileName(mLast.FormFile)]));
    end);
end;

function SourceOf(AContext: TAtlasDesignerContext; const AEditor: IOTAFormEditor; ARoot: TComponent;
  out ASource: TExtractSource): Boolean;
var
  mComponent: TComponent;
  mIndex: Integer;
begin
  ASource := Default(TExtractSource);
  ASource.FormFile := ChangeFileExt(AEditor.FileName, '.pas');
  ASource.FormDfm := ChangeFileExt(AEditor.FileName, '.dfm');
  // Im Designer trägt das Formular den Namen seiner Klasse (TfrmKunden).
  ASource.FormClass := ARoot.ClassName;
  ASource.OldUnit := AContext.Services.CurrentText(ASource.FormFile);
  ASource.OldDfm := AContext.Services.CurrentText(ASource.FormDfm);
  ASource.Project := TAtlasIdeFiles.ProjectOfFile(ASource.FormFile);
  for mComponent in TAtlasDesignerAccess.Selection(AEditor, ARoot) do
  begin
    ASource.Names := ASource.Names + [mComponent.Name];
  end;
  ASource.Taken := [ARoot.Name];
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    ASource.Taken := ASource.Taken + [ARoot.Components[mIndex].Name];
  end;
  Result := (ASource.OldUnit <> '') and (ASource.OldDfm <> '');
end;

function InputOf(AContext: TAtlasDesignerContext; const AEditor: IOTAFormEditor; ARoot: TComponent;
  const ASource: TExtractSource): TAtlasExtractInput;
var
  mSelection: TArray<TComponent>;
begin
  Result := Default(TAtlasExtractInput);
  Result.Folder := ExtractFilePath(ASource.FormFile);
  Result.MoveHandlers := True;
  mSelection := TAtlasDesignerAccess.Selection(AEditor, ARoot);
  Result.CanContainer := (Length(mSelection) = 1) and (mSelection[0] is TWinControl) and
    (TWinControl(mSelection[0]).ControlCount > 0);
  Result.ContainerAsFrame := Result.CanContainer;
  if Length(ASource.Names) > 0 then
  begin
    AContext.Model.ExtractFrame.Suggest(ASource.Names[0], Result.FrameClass, Result.FrameUnit, Result.InstanceName);
  end;
end;

/// <summary>Dateien schreiben, Module neu laden und die Frame-Unit ins Projekt eintragen; nach dem Dialog,
/// wenn die IDE wieder frei ist.</summary>
procedure WriteLater(const ASource: TExtractSource; const AInput: TAtlasExtractInput;
  const AResult: TAtlasExtractResult; const AOnMessage: TProc<string>);
var
  mSource: TExtractSource;
  mInput: TAtlasExtractInput;
  mResult: TAtlasExtractResult;
begin
  mSource := ASource;
  mInput := AInput;
  mResult := AResult;
  TAtlasMainThread.ForceQueue(TAtlasFeature.DesignerBar,
    procedure
    var
      mProject: IOTAProject;
    begin
      try
        SaveText(FrameFileOf(mInput), mResult.FrameUnit);
        SaveText(ChangeFileExt(FrameFileOf(mInput), '.dfm'), mResult.FrameDfm);
        CloseModule(mSource.FormFile);
        SaveText(mSource.FormFile, mResult.FormUnit);
        SaveText(mSource.FormDfm, mResult.FormDfm);
      except
        on E: EAtlasTextFileError do
        begin
          AOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfFailed, [E.Message]));
          Exit;
        end;
      end;
      mProject := ProjectOf(mSource.Project);
      if mProject <> nil then
      begin
        mProject.AddFile(FrameFileOf(mInput), True);
      end;
      OpenForm(FrameFileOf(mInput));
      OpenForm(mSource.FormFile);
      AOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfDone, [mInput.FrameClass,
        mInput.FrameUnit, Length(mResult.Moved), Length(mResult.MovedHandlers)]));
    end);
end;

class function TAtlasIdeExtractFrame.Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
begin
  if not ASettings.DesignerExtractFrame then
  begin
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.ExtractFrame,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfHint));
end;

procedure TAtlasIdeExtractFrame.Run;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSource: TExtractSource;
  mInput: TAtlasExtractInput;
  mResult: TAtlasExtractResult;
  mPreview: TAtlasExtractPreview;
  mCanUndo: Boolean;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not SourceOf(FContext, mEditor, mRoot, mSource) then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.ToolNoForm));
    Exit;
  end;
  mCanUndo := (FUndoable <> nil) and FUndoable.Alive and TPathKeys.Same(FLast.FormFile, mSource.FormFile);
  if (Length(mSource.Names) = 0) and not mCanUndo then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EfNoSelection));
    Exit;
  end;
  mInput := InputOf(FContext, mEditor, mRoot, mSource);
  case TAtlasExtractDialog.Execute(mRoot.Name, mInput, mCanUndo,
    function(AInput: TAtlasExtractInput): TAtlasExtractPreview
    var
      mIgnored: TAtlasExtractResult;
    begin
      Result := PreviewOf(FContext, mSource, AInput, mIgnored);
    end,
    procedure(AForm: TForm)
    begin
      TAtlasIdeDockWindow.ApplyIdeTheme(AForm);
    end) of
    TAtlasExtractDialogResult.Apply:
      begin
        mPreview := PreviewOf(FContext, mSource, mInput, mResult);
        if mPreview.Error <> '' then
        begin
          FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EfFailed, [mPreview.Error]));
          Exit;
        end;
        FLast := Default(TUndoState);
        FLast.FormFile := mSource.FormFile;
        FLast.FormDfm := mSource.FormDfm;
        FLast.OldUnit := mSource.OldUnit;
        FLast.OldDfm := mSource.OldDfm;
        FLast.FrameFile := FrameFileOf(mInput);
        FLast.Project := mSource.Project;
        FUndoable := TAtlasLifeMark.Create;
        WriteLater(mSource, mInput, mResult, FOnMessage);
      end;
    TAtlasExtractDialogResult.Undo:
      Undo;
  end;
end;

end.
