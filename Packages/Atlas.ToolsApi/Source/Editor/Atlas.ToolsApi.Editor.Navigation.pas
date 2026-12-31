/// <summary>Springt zu einer Stelle: Datei öffnen, Editor zeigen, Cursor setzen (#400, #588).</summary>
/// <remarks>
/// Gemeinsamer Weg für Ergebnisfenster, Umbenennen, Vervollständigung, Befehle und Unit-Suche. Nur im Hauptthread.
/// Ersatz-Units des Servers (atlas-ide:…, nur aus der RTTI der Packages) gibt es nicht als Datei: kein Sprung
/// dorthin, die IDE legte sonst einen leeren Reiter unter diesem Namen an.
/// Klick auf eigene Elemente im Editor (Marken, Inlay-Hinweise, Kopf des Sticky Scroll, Symbole der Gutter-Spalte)
/// über AfterClick bzw. JumpAfterClick: Der Editor behandelt denselben Klick selbst (im Text beginnt er eine
/// Markierung, in der Gutter-Leiste markiert er die Zeile). Gehandelt wird erst nach dem Loslassen der Maustaste,
/// davor wird seine Markierung verworfen.
/// Formulardateien (.dfm/.fmx): Die IDE führt eine Formular-Unit unter ihrer .pas, FindModule mit dem Namen der
/// Formulardatei bleibt nil, der Sprung tat dann nichts (Treffer der Suche in den Meldungen). Gesucht wird der Editor,
/// dessen Datei die Formulardatei ist: als Text an der Zeile, sonst ihr Designer; nie der Quelltext der Unit.</remarks>
unit Atlas.ToolsApi.Editor.Navigation;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.TextChanges;

type
  TAtlasIdeNavigation = class
  public
    /// <summary>Zeigt AFileName (öffnet sie nur, wenn sie noch nicht offen ist) und setzt den Cursor auf
    /// ALine/ACharacter (0-basiert).</summary>
    class procedure GoToLocation(const AFileName: string; ALine, ACharacter: Integer); static;
    /// <summary>Wie GoToLocation, aber mit einer Stelle, die aus der Schreibmarke des Editors stammt: ALine und
    /// AColumn 1-basiert wie IOTAEditView.CursorPos, Tabs zählen mit ihrer Breite.</summary>
    class procedure GoToEditorPlace(const AFileName: string; ALine, AColumn: Integer); static;
    /// <summary>Zeigt die Formulardatei AFileName als Text und setzt den Cursor an den Anfang von ALine (0-basiert).
    /// Anders als GoToLocation bittet es die IDE auch dann darum, wenn nur ihre Unit offen ist. False, wenn die IDE
    /// keinen Texteditor für sie öffnet.</summary>
    class function ShowFormText(const AFileName: string; ALine: Integer): Boolean; static;
    /// <summary>GoToLocation nach einem Klick in den Text des Editors: erst, wenn die linke Maustaste wieder oben
    /// ist, danach eine Markierung verwerfen. Solange sie gedrückt ist, zieht der Editor ab der Klickstelle eine
    /// Markierung bis zur Sprungstelle auf. AThen läuft nach dem Sprung, geschützt über AFeature; nur aus Base
    /// übergeben, ein Modul kann bis dahin entladen sein. Ein neuer Klick ersetzt einen noch wartenden Sprung.
    /// </summary>
    class procedure JumpAfterClick(AFeature: TAtlasFeature; const AFileName: string; ALine, ACharacter: Integer;
      const AThen: TProc); static;
    /// <summary>AAction nach einem Klick auf ein eigenes Element im Editor: erst, wenn die linke Maustaste wieder
    /// oben ist, und nachdem die Markierung verworfen ist, die der Editor für denselben Klick angelegt hat
    /// (Text bis zur Maus, in der Gutter-Leiste die ganze Zeile). Geschützt über AFeature. AOwner: Wer AAction
    /// übergibt, ruft vor seiner Freigabe CancelAfterClick(Self); nur aus Base, ein Modul kann bis dahin entladen
    /// sein. Ein neuer Klick ersetzt einen noch wartenden.</summary>
    class procedure AfterClick(AFeature: TAtlasFeature; AOwner: TObject; const AAction: TProc); static;
    /// <summary>Verwirft einen noch wartenden Klick von AOwner.</summary>
    class procedure CancelAfterClick(AOwner: TObject); static;
    /// <summary>Zeigt AFileName ohne Sprung; öffnet sie nur, wenn sie noch nicht offen ist. False, wenn die IDE sie
    /// nicht öffnen kann.</summary>
    class function ShowFile(const AFileName: string): Boolean; static;
    /// <summary>Lässt die IDE AFileName öffnen, auch wenn sie schon offen ist; False, wenn sie es nicht kann. Nur
    /// hierüber, nie über IOTAActionServices.OpenFile: Lesen und Formular-Designer sind Arbeit der IDE, nicht des
    /// Aufrufers. Im Diagnose-Fenster zählte sie sonst als Zeit der Funktion, die öffnet, und die Hänger-Sicherung
    /// schaltete diese nach drei langsamen Dateien ab.</summary>
    class function OpenInIde(const AFileName: string): Boolean; static;
    /// <summary>Setzt den Cursor im oberen Editor auf ALine/ACharacter (0-basiert), z. B. für den Sprung
    /// einer Code-Aktion zur Freigabe (#915).</summary>
    class procedure GoToPosition(ALine, ACharacter: Integer); static;
    /// <summary>Öffnet AFileName, markiert die ganze Zeile ALine (0-basiert) und setzt den Cursor an ihren Anfang,
    /// z. B. für den Sprung in eigenen Code nach einer Exception (#578).</summary>
    class procedure MarkLine(const AFileName: string; ALine: Integer); static;
    /// <summary>Editorposition (1-basiert, Tabs als ATabWidth Spalten) zu APosition in ALines; außerhalb der Zeilen
    /// mit leerem Zeilentext.</summary>
    class function EditPosOf(const ALines: TArray<string>; const APosition: TLspTextPosition;
      ATabWidth: Integer): TOTAEditPos; static;
  end;

implementation

uses
  System.Math,
  Winapi.Windows,
  Vcl.ExtCtrls,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.IdeMembers,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer;

type
  /// <summary>Ein wartender Klick; der Takt prüft, ob die Maustaste oben ist.</summary>
  TPendingClick = class
  private
    FTimer: TTimer;
    FFeature: TAtlasFeature;
    FOwner: TObject;
    FAction: TProc;
    procedure Tick(Sender: TObject);
  public
    destructor Destroy; override;
    procedure Start(AFeature: TAtlasFeature; AOwner: TObject; const AAction: TProc);
    procedure Cancel(AOwner: TObject);
  end;

const
  // Takt, in dem geprüft wird, ob die Maustaste oben ist (ms).
  cClickInterval = 20;

var
  GPendingClick: TPendingClick;

/// <summary>Markierung der oberen Ansicht verwerfen.</summary>
procedure ResetTopBlock;
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
begin
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mView := mEditors.TopView;
    if (mView <> nil) and (mView.Block <> nil) then
    begin
      mView.Block.Reset;
    end;
  end;
end;

{ TPendingClick }

destructor TPendingClick.Destroy;
begin
  FTimer.Free;
  FAction := nil;
  inherited Destroy;
end;

procedure TPendingClick.Start(AFeature: TAtlasFeature; AOwner: TObject; const AAction: TProc);
begin
  FFeature := AFeature;
  FOwner := AOwner;
  FAction := AAction;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Interval := cClickInterval;
    FTimer.OnTimer := Tick;
  end;
  FTimer.Enabled := True;
end;

procedure TPendingClick.Cancel(AOwner: TObject);
begin
  // Assigned statt <> nil: Delphi würde die Methodenreferenz aufrufen und das Ergebnis vergleichen (E2008/E2015).
  if Assigned(FAction) and (FOwner = AOwner) then
  begin
    FTimer.Enabled := False;
    FAction := nil;
    FOwner := nil;
  end;
end;

procedure TPendingClick.Tick(Sender: TObject);
var
  mAction: TProc;
begin
  if GetAsyncKeyState(VK_LBUTTON) < 0 then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  mAction := FAction;
  FAction := nil;
  FOwner := nil;
  TAtlasGuard.Run(FFeature,
    procedure
    begin
      // Was der Editor für denselben Klick markiert hat, verwerfen.
      ResetTopBlock;
      if Assigned(mAction) then
      begin
        mAction();
      end;
    end);
end;

/// <summary>Formulardatei (.dfm/.fmx)?</summary>
function IsFormFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dfm') or SameText(ExtractFileExt(AFileName), '.fmx');
end;

/// <summary>Modul, das die Formulardatei AFileName führt: das der Unit daneben (.pas), nil ohne.</summary>
function FormOwnerModule(const AModules: IOTAModuleServices; const AFileName: string): IOTAModule;
begin
  Result := AModules.FindModule(ChangeFileExt(AFileName, '.pas'));
end;

/// <summary>Modul von AFileName; öffnet die Datei nur, wenn sie noch nicht offen ist. OpenFile öffnete sie sonst
/// jedes Mal neu (Doppelklick in „Atlas-Prüfung“), bei Formular-Units samt Designer. nil, wenn das scheitert.
/// </summary>
function OpenModule(const AFileName: string): IOTAModule;
var
  mModules: IOTAModuleServices;
begin
  Result := nil;
  if TAtlasIdeMembers.IsIdePath(AFileName) or not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  Result := mModules.FindModule(AFileName);
  if (Result = nil) and IsFormFile(AFileName) then
  begin
    // Offene Formular-Unit: Die IDE öffnete die Formulardatei nicht noch einmal.
    Result := FormOwnerModule(mModules, AFileName);
  end;
  if (Result = nil) and TAtlasIdeNavigation.OpenInIde(AFileName) then
  begin
    Result := mModules.FindModule(AFileName);
    if (Result = nil) and IsFormFile(AFileName) then
    begin
      Result := FormOwnerModule(mModules, AFileName);
    end;
  end;
end;

/// <summary>Editor des Moduls für die Datei AFileName; nil ohne.</summary>
function FileEditorOf(const AModule: IOTAModule; const AFileName: string): IOTAEditor;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if TPathKeys.Same(AModule.ModuleFileEditors[mIndex].FileName, AFileName) then
    begin
      Result := AModule.ModuleFileEditors[mIndex];
      Exit;
    end;
  end;
end;

/// <summary>Quelltexteditor des Moduls für AFileName; ohne einen solchen der erste des Moduls, außer bei einer
/// Formulardatei (deren Zeile steht nicht in der Unit). nil ohne.</summary>
function SourceEditorOf(const AModule: IOTAModule; const AFileName: string): IOTASourceEditor;
var
  mIndex: Integer;
begin
  Result := nil;
  if Supports(FileEditorOf(AModule, AFileName), IOTASourceEditor, Result) or IsFormFile(AFileName) then
  begin
    Exit;
  end;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if Supports(AModule.ModuleFileEditors[mIndex], IOTASourceEditor, Result) then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

/// <summary>Formulardatei AFileName ohne Text-Editor: ihren Designer zeigen, wenn ihre Unit offen ist. False ohne.
/// </summary>
function ShowFormDesigner(const AModule: IOTAModule; const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mEditor: IOTAEditor;
begin
  Result := False;
  mModule := AModule;
  if (mModule = nil) and Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mModule := FormOwnerModule(mModules, AFileName);
  end;
  if mModule <> nil then
  begin
    mEditor := FileEditorOf(mModule, AFileName);
    if mEditor <> nil then
    begin
      mEditor.Show;
      Result := True;
    end;
  end;
end;

/// <summary>Texteditor der Formulardatei AFileName, wenn die IDE sie schon als Text zeigt; nil sonst.</summary>
function FormTextEditor(const AFileName: string): IOTASourceEditor;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AFileName);
  if mModule = nil then
  begin
    mModule := FormOwnerModule(mModules, AFileName);
  end;
  if mModule <> nil then
  begin
    Result := SourceEditorOf(mModule, AFileName);
  end;
end;

/// <summary>Editorposition zu ALine/ACharacter (0-basiert) in AView: Die Schreibmarke zählt Spalten, ein Tab belegt
/// mehrere davon.</summary>
function CursorAt(const AView: IOTAEditView; ALine, ACharacter: Integer): TOTAEditPos;
begin
  Result.Line := ALine + 1;
  Result.Col := TLspSession.IndexToColumn(TAtlasEditorBuffer.LineText(AView, ALine + 1), ACharacter,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
end;

/// <summary>Setzt die Schreibmarke von AView auf APosition und zeigt die Stelle.</summary>
procedure PlaceCursor(const AView: IOTAEditView; const APosition: TOTAEditPos);
begin
  AView.CursorPos := APosition;
  AView.MoveViewToCursor;
  AView.Paint;
end;

/// <summary>AEditor nach vorn holen und den Cursor auf ALine/ACharacter (0-basiert) setzen.</summary>
procedure ShowAt(const AEditor: IOTASourceEditor; ALine, ACharacter: Integer);
var
  mView: IOTAEditView;
begin
  AEditor.Show;
  if AEditor.EditViewCount = 0 then
  begin
    Exit;
  end;
  mView := AEditor.EditViews[0];
  PlaceCursor(mView, CursorAt(mView, ALine, ACharacter));
end;

{ TAtlasIdeNavigation }

class procedure TAtlasIdeNavigation.GoToLocation(const AFileName: string; ALine, ACharacter: Integer);
var
  mModule: IOTAModule;
  mEditor: IOTASourceEditor;
begin
  // Schon offen: nur den Reiter zeigen und springen.
  mModule := OpenModule(AFileName);
  if mModule = nil then
  begin
    Exit;
  end;
  mEditor := SourceEditorOf(mModule, AFileName);
  if mEditor = nil then
  begin
    ShowFormDesigner(mModule, AFileName);
    Exit;
  end;
  ShowAt(mEditor, ALine, ACharacter);
end;

class procedure TAtlasIdeNavigation.GoToEditorPlace(const AFileName: string; ALine, AColumn: Integer);
var
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
begin
  mCursor.Line := Max(1, ALine);
  mCursor.Col := Max(1, AColumn);
  GoToLocation(AFileName, mCursor.Line - 1, 0);
  mView := TAtlasEditorBuffer.ActiveView;
  if TAtlasEditorBuffer.Shows(mView, AFileName) then
  begin
    PlaceCursor(mView, mCursor);
  end;
end;

class function TAtlasIdeNavigation.ShowFormText(const AFileName: string; ALine: Integer): Boolean;
var
  mEditor: IOTASourceEditor;
begin
  mEditor := FormTextEditor(AFileName);
  if (mEditor = nil) and TAtlasIdeNavigation.OpenInIde(AFileName) then
  begin
    mEditor := FormTextEditor(AFileName);
  end;
  Result := mEditor <> nil;
  if Result then
  begin
    ShowAt(mEditor, ALine, 0);
  end;
end;

class procedure TAtlasIdeNavigation.JumpAfterClick(AFeature: TAtlasFeature; const AFileName: string; ALine,
  ACharacter: Integer; const AThen: TProc);
var
  mFileName: string;
  mLine, mCharacter: Integer;
  mThen: TProc;
begin
  mFileName := AFileName;
  mLine := ALine;
  mCharacter := ACharacter;
  mThen := AThen;
  AfterClick(AFeature, nil,
    procedure
    begin
      GoToLocation(mFileName, mLine, mCharacter);
      if Assigned(mThen) then
      begin
        mThen();
      end;
    end);
end;

class procedure TAtlasIdeNavigation.AfterClick(AFeature: TAtlasFeature; AOwner: TObject; const AAction: TProc);
begin
  if GPendingClick = nil then
  begin
    GPendingClick := TPendingClick.Create;
  end;
  GPendingClick.Start(AFeature, AOwner, AAction);
end;

class procedure TAtlasIdeNavigation.CancelAfterClick(AOwner: TObject);
begin
  if GPendingClick <> nil then
  begin
    GPendingClick.Cancel(AOwner);
  end;
end;

class function TAtlasIdeNavigation.ShowFile(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mEditor: IOTASourceEditor;
begin
  Result := False;
  if TAtlasIdeMembers.IsIdePath(AFileName) or not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  // Wie GoToLocation: OpenFile öffnete eine offene Datei erneut, bei Formular-Units samt Designer.
  mModule := mModules.FindModule(AFileName);
  if mModule <> nil then
  begin
    mEditor := SourceEditorOf(mModule, AFileName);
    if mEditor <> nil then
    begin
      mEditor.Show;
      Exit(True);
    end;
  end;
  if IsFormFile(AFileName) and ShowFormDesigner(mModule, AFileName) then
  begin
    Exit(True);
  end;
  Result := OpenInIde(AFileName);
end;

class function TAtlasIdeNavigation.OpenInIde(const AFileName: string): Boolean;
var
  mActions: IOTAActionServices;
  mOpened: Boolean;
begin
  mOpened := False;
  if Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    TAtlasGuard.RunIde(
      procedure
      begin
        mOpened := mActions.OpenFile(AFileName);
      end);
  end;
  Result := mOpened;
end;

class procedure TAtlasIdeNavigation.GoToPosition(ALine, ACharacter: Integer);
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    Exit;
  end;
  mView := mEditors.TopView;
  if mView = nil then
  begin
    Exit;
  end;
  PlaceCursor(mView, CursorAt(mView, ALine, ACharacter));
end;

class procedure TAtlasIdeNavigation.MarkLine(const AFileName: string; ALine: Integer);
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
begin
  GoToLocation(AFileName, ALine, 0);
  if not Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    Exit;
  end;
  mView := mEditors.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  // Zeilenanfang markieren, Cursor an den Anfang der nächsten Zeile, Ende markieren, Cursor zurück.
  mView.Block.Style := btNonInclusive;
  mCursor.Line := ALine + 1;
  mCursor.Col := 1;
  mView.CursorPos := mCursor;
  mView.Block.BeginBlock;
  mCursor.Line := ALine + 2;
  mView.CursorPos := mCursor;
  mView.Block.EndBlock;
  mCursor.Line := ALine + 1;
  mView.CursorPos := mCursor;
  mView.MoveViewToCursor;
  mView.Paint;
end;

class function TAtlasIdeNavigation.EditPosOf(const ALines: TArray<string>; const APosition: TLspTextPosition;
  ATabWidth: Integer): TOTAEditPos;
var
  mLineText: string;
begin
  mLineText := '';
  if (APosition.Line >= 0) and (APosition.Line < Length(ALines)) then
  begin
    mLineText := ALines[APosition.Line];
  end;
  Result.Line := APosition.Line + 1;
  Result.Col := TLspSession.IndexToColumn(mLineText, APosition.Character, ATabWidth);
end;

initialization

finalization
  FreeAndNil(GPendingClick);

end.
