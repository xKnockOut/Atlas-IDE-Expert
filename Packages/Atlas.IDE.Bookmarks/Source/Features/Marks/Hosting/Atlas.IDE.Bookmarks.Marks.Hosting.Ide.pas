/// <summary>Erfüllt IAtlasMarksIde: Editoransicht, IDE-Lesezeichen, Dialoge, Palette, Seitenfenster und
/// Rundgangsleiste.</summary>
/// <remarks>
/// Erfüllt IAtlasMarksIde (Vertrag des Features Marks) für die Logik der Notizen und Lesezeichen: aktive
/// Editoransicht und IDE-Lesezeichen (Open Tools API), Dialoge für Namen und Notizen, Rückfragen, die Palette
/// „Gehe zu Lesezeichen…“ (TAtlasPaletteWindow über dem Popup-Bereich von Base) und das Seitenfenster „Lesezeichen“
/// (TAtlasFrameDock mit TAtlasBookmarksFrame), das ihm von PrepareWindow bis ReleaseWindow gehört. Einen neuen Inhalt
/// des Seitenfensters verdrahtet es mit IAtlasMarksAccess und meldet ihn dort (WindowReady); dazu die Codevorschau
/// beim Überfahren der Liste (#2560, TAtlasListPreview) sowie Eingaben und Leiste der Code-Rundgänge (#2551,
/// TAtlasIdeTourBar). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Ide;

interface

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.Frame,
  Atlas.IDE.Bookmarks.Marks.Hosting.TourBar;

type
  TAtlasMarksIde = class(TInterfacedObject, IAtlasMarksIde)
  private
    FBase: TAtlasMarksBase;
    FAccess: IAtlasMarksAccess;
    /// <summary>Seitenfenster „Lesezeichen“ von PrepareWindow bis ReleaseWindow, sonst nil.</summary>
    FWindow: TAtlasFrameDock;
    /// <summary>Leiste der Code-Rundgänge; erst beim ersten Rundgang angelegt.</summary>
    FTourBar: TAtlasIdeTourBar;
    /// <summary>Inhalt des Seitenfensters; nil ohne Fenster oder Inhalt.</summary>
    function WindowFrame: TAtlasBookmarksFrame;
  public
    /// <summary>ABase: Popup-Bereich für die Palette; AAccess: Logik für das Seitenfenster.</summary>
    constructor Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
    destructor Destroy; override;
    /// <inheritdoc/>
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function ActiveColumn: Integer;
    /// <inheritdoc/>
    function AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
    /// <inheritdoc/>
    function AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
    /// <inheritdoc/>
    function Confirm(const AQuestion: string): Boolean;
    /// <inheritdoc/>
    procedure ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
    /// <inheritdoc/>
    function IdeMarks: TArray<TAtlasIdeBookmarkPos>;
    /// <inheritdoc/>
    procedure RemoveIdeMarks(const ANumbers: TArray<Integer>);
    /// <inheritdoc/>
    procedure PrepareWindow;
    /// <inheritdoc/>
    procedure ReleaseWindow;
    /// <inheritdoc/>
    function WindowVisible: Boolean;
    /// <inheritdoc/>
    function WindowOpen: Boolean;
    /// <inheritdoc/>
    function ShowWindow: Boolean;
    /// <inheritdoc/>
    procedure HideWindow;
    /// <inheritdoc/>
    procedure DockWindow(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    procedure ThemeWindow;
    /// <inheritdoc/>
    procedure FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
      const APlace, ASelectId: string);
    /// <inheritdoc/>
    procedure FocusWindow;
    /// <inheritdoc/>
    function AskText(const ATitle: string; var AText: string): Boolean;
    /// <inheritdoc/>
    procedure ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    /// <inheritdoc/>
    procedure HideTourBar;
  end;

implementation

uses
  System.Types,
  System.UITypes,
  Vcl.Forms,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Commands.Palette,
  Atlas.Vcl.Commands.Palette,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.IDE.Bookmarks.Marks.Hosting.Settings,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.IDE.Bookmarks.Marks.Hosting.Dialog,
  Atlas.IDE.Bookmarks.Marks.Hosting.NoteDialog,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.GroupView,
  Atlas.IDE.Bookmarks.Marks.Hosting.ListPreview;

/// <summary>Aktive Editoransicht mit Datei; nil ohne.</summary>
function ActiveView: IOTAEditView;
begin
  Result := TAtlasEditorBuffer.ActiveView;
  if (Result <> nil) and ((Result.Buffer = nil) or (Result.Buffer.FileName = '')) then
  begin
    Result := nil;
  end;
end;

/// <summary>Rückrufe der Gruppen (#2557) an die Logik; eigene Routine, damit die anonymen Methoden keinen Rahmen
/// mit WireFrame teilen.</summary>
function GroupHandlers(const AAccess: IAtlasMarksAccess): TAtlasBookmarkGroupHandlers;
begin
  Result := Default(TAtlasBookmarkGroupHandlers);
  Result.OnDone :=
    procedure(AId: string; ADone: Boolean)
    begin
      AAccess.MarkDone(AId, ADone);
    end;
  Result.OnNextOpen :=
    procedure(AGroup: string)
    begin
      AAccess.NextOpen(AGroup);
    end;
  Result.OnRemoveDone :=
    procedure(AGroup: string)
    begin
      AAccess.RemoveDone(AGroup);
    end;
  Result.OnDeleteGroup :=
    procedure(AGroup: string)
    begin
      AAccess.DeleteGroup(AGroup);
    end;
end;

/// <summary>Codevorschau (#2560) zur Zeile AIndex der Liste von AFrame: Name des Lesezeichens, dahinter die umgebende
/// Methode; nur mit bookmarks.hoverPreview.</summary>
function PreviewSource(AFrame: TAtlasBookmarksFrame; const AAccess: IAtlasMarksAccess): TAtlasListPreviewSource;
begin
  Result :=
    function(AIndex: Integer; out ATitle: string; out ACode: TAtlasCodeSnippet): Boolean
    var
      mShown: TArray<TAtlasBookmarkView>;
    begin
      ATitle := '';
      ACode := TAtlasCodeSnippet.None;
      mShown := AFrame.Shown;
      Result := TAtlasMarksViewSettings.Current.BookmarksHoverPreview and (AIndex >= 0) and (AIndex <= High(mShown));
      if not Result then
      begin
        Exit;
      end;
      ACode := AAccess.PreviewOf(mShown[AIndex].Id);
      ATitle := mShown[AIndex].DisplayName;
      if ACode.Title <> '' then
      begin
        ATitle := ATitle + ' · ' + ACode.Title;
      end;
      Result := not ACode.IsEmpty;
    end;
end;

/// <summary>Farben und Editorschrift des IDE-Themas für den Tooltip der Codevorschau.</summary>
function PreviewStyle: TAtlasListPreviewStyle;
begin
  Result :=
    procedure(ATip: TAtlasTitledTip; const AAt: TRect)
    begin
      TAtlasIdeStyle.Apply(ATip, AAt);
    end;
end;

/// <summary>Neuen Inhalt des Seitenfensters mit der Logik verdrahten.</summary>
procedure WireFrame(AFrame: TAtlasBookmarksFrame; const AAccess: IAtlasMarksAccess);
var
  mPreview: TAtlasListPreview;
begin
  if (AFrame = nil) or (AAccess = nil) then
  begin
    Exit;
  end;
  AFrame.OnOpen :=
    procedure(AId: string)
    begin
      AAccess.OpenBookmark(AId);
    end;
  AFrame.OnRename :=
    procedure(AId, AName: string)
    begin
      AAccess.RenameBookmark(AId, AName);
    end;
  AFrame.OnDelete :=
    procedure(AId: string)
    begin
      AAccess.DeleteBookmark(AId);
    end;
  AFrame.OnNumber :=
    procedure(AId: string; ANumber: Integer)
    begin
      AAccess.NumberBookmark(AId, ANumber);
    end;
  AFrame.OnMove :=
    procedure(AId, ABeforeId: string)
    begin
      AAccess.MoveBookmark(AId, ABeforeId);
    end;
  AFrame.OnFilter :=
    function(const AMarks: TArray<TAtlasBookmarkView>; const APattern: string): TArray<Integer>
    begin
      Result := AAccess.Filter(AMarks, APattern);
    end;  // Gruppen (#2557).
  AFrame.OnGroups := GroupHandlers(AAccess);
  // Codevorschau beim Überfahren (#2560); gehört der Liste.
  mPreview := TAtlasListPreview.Create(AFrame.List, PreviewSource(AFrame, AAccess));
  mPreview.Style := PreviewStyle();
end;

/// <summary>Meldung für neue Frames: verdrahten und füllen. Eigene Routine, damit die anonyme Methode nur den
/// Zugang festhält.</summary>
function FrameHandler(const AAccess: IAtlasMarksAccess): TProc<TCustomFrame>;
begin
  Result :=
    procedure(AFrame: TCustomFrame)
    begin
      WireFrame(AFrame as TAtlasBookmarksFrame, AAccess);
      AAccess.WindowReady;
    end;
end;

/// <summary>Titel des Seitenfensters in der aktuellen Sprache.</summary>
function WindowCaption: string;
begin
  Result := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksCaption);
end;

{ TAtlasMarksIde }

constructor TAtlasMarksIde.Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
begin
  inherited Create;
  FBase := ABase;
  FAccess := AAccess;
end;

destructor TAtlasMarksIde.Destroy;
begin
  FreeAndNil(FTourBar);
  ReleaseWindow;
  FAccess := nil;
  inherited Destroy;
end;

function TAtlasMarksIde.ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  // Auch aus Palette und Menü, wenn der Fokus nicht im Editor liegt.
  mView := ActiveView;
  Result := mView <> nil;
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    ALine := mView.CursorPos.Line - 1;
  end;
end;

function TAtlasMarksIde.ActiveColumn: Integer;
var
  mView: IOTAEditView;
begin
  Result := 0;
  mView := ActiveView;
  if mView <> nil then
  begin
    Result := mView.CursorPos.Col - 1;
  end;
end;

function TAtlasMarksIde.AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
begin
  Result := TAtlasBookmarkDialog.Execute(TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.BookmarksDialogTitle,
    [ExtractFileName(AFileName), ALine + 1]), AName);
end;

function TAtlasMarksIde.AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
begin
  Result := TAtlasNoteDialog.Execute(TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesDialogTitle,
    [ExtractFileName(AFileName), ALine + 1]), AAsk);
end;

function TAtlasMarksIde.Confirm(const AQuestion: string): Boolean;
begin
  Result := MessageDlg(AQuestion, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

/// <summary>Einträge der Palette: Name als Beschriftung, Ort als Pfad; die Suche findet beides.</summary>
function PaletteCommands(const APicks: TArray<TAtlasBookmarkPick>): TArray<TAtlasCommand>;
var
  mCommand: TAtlasCommand;
  mPick: TAtlasBookmarkPick;
begin
  Result := nil;
  for mPick in APicks do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := mPick.Id;
    mCommand.Caption := mPick.Caption;
    mCommand.Path := mPick.Path;
    if mPick.Lost then
    begin
      mCommand.ShortCut := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksLost);
    end;
    mCommand.Description := mPick.Description;
    Result := Result + [mCommand];
  end;
end;

procedure TAtlasMarksIde.ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
var
  mWindow: TAtlasPaletteWindow;
  mOpen: TProc<string>;
  mArea: TRect;
begin
  mOpen := AOpen;
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, PaletteCommands(APicks), nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.OnExecute :=
    procedure(ACommand: TAtlasCommand)
    begin
      if Assigned(mOpen) then
      begin
        mOpen(ACommand.Id);
      end;
    end;
  mArea := Screen.WorkAreaRect;
  if Assigned(FBase.PopupArea) then
  begin
    mArea := FBase.PopupArea();
  end;
  mWindow.ShowOver(mArea);
end;

function TAtlasMarksIde.IdeMarks: TArray<TAtlasIdeBookmarkPos>;
var
  mView: IOTAEditView;
  mNumber: Integer;
  mPosition: TOTACharPos;
begin
  Result := nil;
  mView := ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  for mNumber := 1 to cMaxBookmarkNumber do
  begin
    mPosition := mView.BookmarkPos[mNumber];
    if mPosition.Line > 0 then
    begin
      Result := Result + [TAtlasIdeBookmarkPos.Create(mNumber, mPosition.Line - 1)];
    end;
  end;
end;

procedure TAtlasMarksIde.RemoveIdeMarks(const ANumbers: TArray<Integer>);
var
  mView: IOTAEditView;
  mNumber, mTop, mLeft: Integer;
  mPosition: TOTACharPos;
  mSaved, mPlace: TOTAEditPos;
begin
  // Damit kein doppeltes Symbol bleibt: BookmarkToggle wirkt an der Schreibmarke, also kurz an die Zeile des
  // Lesezeichens und zurück, ohne dass die Ansicht springt.
  mView := ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  mSaved := mView.CursorPos;
  mTop := mView.TopRow;
  mLeft := mView.LeftColumn;
  for mNumber in ANumbers do
  begin
    mPosition := mView.BookmarkPos[mNumber];
    if mPosition.Line <= 0 then
    begin
      Continue;
    end;
    mPlace.Line := mPosition.Line;
    mPlace.Col := mPosition.CharIndex + 1;
    mView.CursorPos := mPlace;
    mView.BookmarkToggle(mNumber);
  end;
  mView.CursorPos := mSaved;
  mView.SetTopLeft(mTop, mLeft);
  mView.Paint;
end;

function TAtlasMarksIde.WindowFrame: TAtlasBookmarksFrame;
begin
  Result := nil;
  if FWindow <> nil then
  begin
    Result := FWindow.Frame as TAtlasBookmarksFrame;
  end;
end;

procedure TAtlasMarksIde.PrepareWindow;
begin
  if FWindow = nil then
  begin
    // Die Kennung steht im gespeicherten Desktop der Benutzer.
    FWindow := TAtlasFrameDock.Create('AtlasBookmarks', WindowCaption, TAtlasBookmarksFrame, FrameHandler(FAccess));
  end;
end;

procedure TAtlasMarksIde.ReleaseWindow;
begin
  FreeAndNil(FWindow);
end;

function TAtlasMarksIde.WindowVisible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FWindow);
end;

function TAtlasMarksIde.WindowOpen: Boolean;
begin
  Result := WindowFrame <> nil;
end;

function TAtlasMarksIde.ShowWindow: Boolean;
begin
  PrepareWindow;
  Result := FWindow.Show <> nil;
end;

procedure TAtlasMarksIde.HideWindow;
begin
  TAtlasFrameDock.HideIfAny(FWindow);
end;

procedure TAtlasMarksIde.DockWindow(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FWindow, ASide);
end;

procedure TAtlasMarksIde.ThemeWindow;
begin
  TAtlasFrameDock.ThemeIfAny(FWindow);
end;

procedure TAtlasMarksIde.FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
  const APlace, ASelectId: string);
var
  mFrame: TAtlasBookmarksFrame;
begin
  mFrame := WindowFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if ACurrentFile <> '' then
  begin
    mFrame.SetCurrentFile(ACurrentFile);
  end;
  mFrame.SetBookmarks(AMarks, APlace, ASelectId);
end;

procedure TAtlasMarksIde.FocusWindow;
var
  mFrame: TAtlasBookmarksFrame;
begin
  mFrame := WindowFrame;
  if (mFrame <> nil) and mFrame.Filter.CanFocus then
  begin
    mFrame.Filter.SetFocus;
  end;
end;

function TAtlasMarksIde.AskText(const ATitle: string; var AText: string): Boolean;
var
  mDialog: TAtlasBookmarkDialog;
begin
  mDialog := TAtlasBookmarkDialog.CreateDialog(nil, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.TourDialogTitle),
    AText);
  try
    mDialog.Prompt.Caption := ATitle;
    Result := (mDialog.ShowModal = mrOk) and (mDialog.BookmarkName <> '');
    if Result then
    begin
      AText := mDialog.BookmarkName;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMarksIde.ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
begin
  if FTourBar = nil then
  begin
    FTourBar := TAtlasIdeTourBar.Create;
  end;
  FTourBar.Show(AView, AOnButton);
end;

procedure TAtlasMarksIde.HideTourBar;
begin
  if FTourBar <> nil then
  begin
    FTourBar.Hide;
  end;
end;

end.
