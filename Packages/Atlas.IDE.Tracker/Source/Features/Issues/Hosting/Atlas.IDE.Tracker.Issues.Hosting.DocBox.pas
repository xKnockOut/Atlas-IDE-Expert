/// <summary>Gesetzte Doku in voller Höhe: Links, Auswahl mit Strg+C und Kästchen von Checklisten.</summary>
/// <remarks>
/// Gesetzte Doku in voller Höhe (Beschreibung, Kommentar, Vorschau des
/// Kommentar-Editors, #1264): Links, Auswahl mit Strg+C und Kästchen von
/// Checklisten (#1273, Hints/TasksLocked) mit den Marken ihrer Tests und
/// Rechtsklick auf einen Punkt (#2644, Hints/OnTaskMenu). Eigene Unit, damit Issue-Ansicht
/// und Kommentar-Editor sie nutzen, ohne sich gegenseitig einzubinden (#1450).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.DocBox;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Vcl.Documentation.View,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Kontextmenü des Checklisten-Punkts ATask an der Bildschirmposition APoint verlangt; False ohne eigenes
  /// Menü. Gezeigt wird es erst nach dem Aufruf: Solange es offen ist, kann die Fläche ersetzt werden.</summary>
  TAtlasIssueTaskMenu = reference to function(ATask: Integer; const APoint: TPoint): Boolean;

  /// <summary>Tooltips der Checkliste.</summary>
  TAtlasIssueTaskHints = record
    /// <summary>Über einem Kästchen.</summary>
    Task: string;
    /// <summary>Über der Marke eines Tests (#2644), mit %s für seinen vollen Namen.</summary>
    Test: string;
    /// <summary>Über der Marke „kein Test“.</summary>
    NoTest: string;
  end;

  /// <summary>Eine gesetzte Doku in voller Höhe (Beschreibung bzw. Kommentar).</summary>
  TAtlasIssueDocBox = class(TCustomControl)
  private
    FView: TAtlasDocView;
    FDoc: TAtlasDoc;
    FColors: TAtlasColors;
    FMono: TFont;
    FBuiltWidth: Integer;
    FOnLink: TProc<string>;
    FRules: IAtlasIssueViewRules;
    FHints: TAtlasIssueTaskHints;
    FTasksLocked: Boolean;
    FOnTaskMenu: TAtlasIssueTaskMenu;
    /// <summary>Index AIndex des Kästchens zum Ziel ATarget; False ohne.</summary>
    function TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
    /// <summary>Doku für eine geänderte Breite neu setzen.</summary>
    procedure Rebuild;
    /// <summary>Liegt an AX, AY ein Kästchen?</summary>
    function TaskAt(AX, AY: Integer): Boolean;
    /// <summary>Nummer des Checklisten-Punkts, zu dem die Stelle AY gehört, auch neben dem Kästchen; -1 ohne.
    /// </summary>
    function TaskOfLine(AY: Integer): Integer;
    /// <summary>Tooltip zum Link ALink (Kästchen bzw. Marke eines Tests); '' ohne.</summary>
    function HintOf(ALink: Integer): string;
    /// <summary>Tooltip auf AText umstellen, wenn er sich ändert.</summary>
    procedure ChangeHint(const AText: string);
    /// <summary>Pfeiltasten selbst behandeln.</summary>
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure CreateWnd; override;
    /// <summary>Andere DPI (zweiter Monitor): neu setzen, auch wenn die Breite gleich bleibt.</summary>
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <summary>Rechtsklick auf einen Checklisten-Punkt zeigt sein Menü (#2644), sonst das des Fensters.</summary>
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Doku ADoc mit Farben AColors und Schrift AMono für Code setzen.</summary>
    procedure SetDoc(const ADoc: TAtlasDoc; const AColors: TAtlasColors; AMono: TFont);
    /// <summary>Markierter Text.</summary>
    function SelectedText: string;
    /// <summary>Enthält ein anklickbares Kästchen einer Checkliste (#1273).</summary>
    function HasTasks: Boolean;
    /// <summary>Gesetzte Doku.</summary>
    property View: TAtlasDocView read FView;
    /// <summary>Klick auf einen Link.</summary>
    property OnLink: TProc<string> read FOnLink write FOnLink;
    /// <summary>Erkennt die Kästchen der Checkliste und nennt die Adressen der Links „issue:312“ (#1123); ohne gibt es
    /// keine. Vor SetDoc setzen.</summary>
    property Rules: IAtlasIssueViewRules read FRules write FRules;
    /// <summary>Tooltips über Kästchen und Marken.</summary>
    property Hints: TAtlasIssueTaskHints read FHints write FHints;
    /// <summary>Kästchen nur lesend (Pfeil statt Hand, kein Klick)?</summary>
    property TasksLocked: Boolean read FTasksLocked write FTasksLocked;
    /// <summary>Kontextmenü eines Checklisten-Punkts; nil ohne.</summary>
    property OnTaskMenu: TAtlasIssueTaskMenu read FOnTaskMenu write FOnTaskMenu;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Vcl.Clipbrd,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Hosting.DocTasks;

const
  /// <summary>Höhe vor dem ersten Inhalt (96 dpi); danach richtet sie sich nach dem Text.</summary>
  cInitialHeight = 16;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>Adressen der Links „issue:312“ aus ARules; nil ohne. Eigene Routine, damit die Methodenreferenz nur die
/// Regeln hält.</summary>
function IssueUrlOf(const ARules: IAtlasIssueViewRules): TAtlasDocIssueUrl;
var
  mRules: IAtlasIssueViewRules;
begin
  Result := nil;
  if ARules = nil then
  begin
    Exit;
  end;
  mRules := ARules;
  Result :=
    function(const AKey: string): string
    begin
      Result := mRules.IssueUrl(AKey);
    end;
end;

{ TAtlasIssueDocBox }

constructor TAtlasIssueDocBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView := TAtlasDocView.Create;
  FMono := TFont.Create;
  FColors := TAtlasColors.Light;
  TabStop := True;
  DoubleBuffered := True;
  Height := ScaleValue(cInitialHeight);
end;

destructor TAtlasIssueDocBox.Destroy;
begin
  FView.Free;
  FMono.Free;
  inherited;
end;

procedure TAtlasIssueDocBox.Paint;
begin
  Canvas.Brush.Color := ToColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  FView.Paint(Canvas, FColors, 0, 0);
end;

procedure TAtlasIssueDocBox.Resize;
begin
  inherited;
  Rebuild;
end;

procedure TAtlasIssueDocBox.CreateWnd;
begin
  inherited;
  // Messen braucht ein Fenster.
  FBuiltWidth := -1;
  Rebuild;
end;

procedure TAtlasIssueDocBox.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  FBuiltWidth := -1;
  Rebuild;
end;

procedure TAtlasIssueDocBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mLink: Integer;
  mUrl: string;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  if CanFocus then
  begin
    SetFocus;
  end;
  mLink := FView.LinkAt(X, Y);
  if mLink >= 0 then
  begin
    // Kästchen nur lesend (#1273): kein Klick.
    if FTasksLocked and TaskAt(X, Y) then
    begin
      Exit;
    end;
    if FView.Link(mLink).Kind = TAtlasDocLinkKind.Url then
    begin
      mUrl := FView.Link(mLink).Url;
      if Assigned(FOnLink) then
      begin
        FOnLink(mUrl);
      end;
    end;
    Exit;
  end;
  FView.StartSelection(Canvas, X, Y);
  Invalidate;
end;

procedure TAtlasIssueDocBox.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mLink: Integer;
begin
  inherited;
  if FView.Selecting then
  begin
    FView.ExtendSelection(Canvas, X, Y);
    Invalidate;
    Exit;
  end;
  mLink := FView.LinkAt(X, Y);
  ChangeHint(HintOf(mLink));
  if mLink < 0 then
  begin
    Cursor := crIBeam;
  end
  else if FTasksLocked and TaskAt(X, Y) then
  begin
    // Kästchen nur lesend (#1273): Pfeil statt Hand.
    Cursor := crArrow;
    mLink := -1;
  end
  else
  begin
    Cursor := crHandPoint;
  end;
  if mLink <> FView.HotLink then
  begin
    FView.HotLink := mLink;
    Invalidate;
  end;
end;

function TAtlasIssueDocBox.HintOf(ALink: Integer): string;
var
  mIndex: Integer;
  mMark: TAtlasChecklistTestMark;
  mUrl: string;
begin
  Result := '';
  if (ALink < 0) or (FRules = nil) or (FView.Link(ALink).Kind <> TAtlasDocLinkKind.Url) then
  begin
    Exit;
  end;
  mUrl := FView.Link(ALink).Url;
  if TaskIndexOf(mUrl, mIndex) then
  begin
    Result := FHints.Task;
  end
  else if FRules.TestMarkOf(mUrl, mMark) then
  begin
    Result := FHints.NoTest;
    if mMark.Test <> '' then
    begin
      Result := Format(FHints.Test, [mMark.Test]);
    end;
  end;
end;

procedure TAtlasIssueDocBox.ChangeHint(const AText: string);
begin
  if Hint <> AText then
  begin
    Hint := AText;
    Application.CancelHint;
  end;
  ShowHint := AText <> '';
end;

function TAtlasIssueDocBox.TaskOfLine(AY: Integer): Integer;
var
  mLink: Integer;
begin
  Result := -1;
  mLink := TAtlasDocTaskLines.TaskLinkOf(FView.Layout, FView.Layout.LineAt(AY + FView.Scroll),
    function(ATarget: string): Boolean
    var
      mIndex: Integer;
    begin
      Result := TaskIndexOf(ATarget, mIndex);
    end);
  if (mLink >= 0) and not TaskIndexOf(FView.Link(mLink).Url, Result) then
  begin
    Result := -1;
  end;
end;

procedure TAtlasIssueDocBox.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
var
  mTask: Integer;
begin
  inherited DoContextPopup(MousePos, Handled);
  // Von der Tastatur kommt (-1, -1): dann das Menü des Fensters.
  if Handled or not Assigned(FOnTaskMenu) or (MousePos.Y < 0) then
  begin
    Exit;
  end;
  mTask := TaskOfLine(MousePos.Y);
  if mTask >= 0 then
  begin
    Handled := FOnTaskMenu(mTask, ClientToScreen(MousePos));
  end;
end;

procedure TAtlasIssueDocBox.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FView.Selecting then
  begin
    FView.EndSelection;
    Invalidate;
  end;
end;

procedure TAtlasIssueDocBox.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if (ssCtrl in Shift) and ((Key = Ord('C')) or (Key = VK_INSERT)) and FView.HasSelection then
  begin
    Clipboard.AsText := FView.SelectedText;
    Key := 0;
  end;
end;

procedure TAtlasIssueDocBox.Rebuild;
var
  mHeight: Integer;
  mContent: TAtlasDocContent;
begin
  if not HandleAllocated or (ClientWidth <= 0) or (ClientWidth = FBuiltWidth) then
  begin
    Exit;
  end;
  FBuiltWidth := ClientWidth;
  Canvas.Font := Font;
  mContent := TAtlasDocContent.Create(FDoc, Default(TAtlasDocSignature), True);
  mContent.IssueUrl := IssueUrlOf(FRules);
  FView.Build(Canvas, mContent, ClientWidth,
    TAtlasDocFonts.Create(FMono, Font, CurrentPPI), TAtlasDocLabels.German);
  mHeight := Max(FView.Height, 1);
  if Height <> mHeight then
  begin
    Height := mHeight;
  end;
  Invalidate;
end;

function TAtlasIssueDocBox.TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
begin
  AIndex := -1;
  Result := (FRules <> nil) and FRules.TaskIndexOf(ATarget, AIndex);
end;

function TAtlasIssueDocBox.TaskAt(AX, AY: Integer): Boolean;
var
  mLink, mIndex: Integer;
begin
  mLink := FView.LinkAt(AX, AY);
  Result := (mLink >= 0) and (FView.Link(mLink).Kind = TAtlasDocLinkKind.Url) and
    TaskIndexOf(FView.Link(mLink).Url, mIndex);
end;

procedure TAtlasIssueDocBox.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

procedure TAtlasIssueDocBox.SetDoc(const ADoc: TAtlasDoc; const AColors: TAtlasColors; AMono: TFont);
begin
  FDoc := ADoc;
  FColors := AColors;
  if AMono <> nil then
  begin
    FMono.Assign(AMono);
  end;
  FBuiltWidth := -1;
  Rebuild;
end;

function TAtlasIssueDocBox.SelectedText: string;
begin
  Result := FView.SelectedText;
end;

function TAtlasIssueDocBox.HasTasks: Boolean;
var
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mIndex: Integer;
begin
  Result := False;
  for mSection in FDoc.Sections do
  begin
    for mRun in mSection.Runs do
    begin
      if (mRun.Kind = TAtlasDocRunKind.Bullet) and TaskIndexOf(mRun.Target, mIndex) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

end.
