/// <summary>Suchfeld im Kopf der Willkommensseite mit einer Liste der Treffer in Gruppen.</summary>
/// <remarks>
/// Suchfeld im Kopf der Willkommensseite (#760): ein Eingabefeld, darunter
/// beim Tippen eine Liste in Gruppen (Projekte, Dateien, Symbole, Befehle)
/// im Stil der Atlas-Popups. Die Liste nimmt nie den Fokus (WS_EX_NOACTIVATE),
/// der bleibt im Eingabefeld: Pfeiltasten wählen, Enter öffnet, Esc leert das
/// Feld, Klick öffnet direkt. OnQuery liefert die Gruppen 150 ms nach der
/// letzten Eingabe (Muster wie die Palette, #502), OnOpen öffnet den Treffer.
/// Reicht der Platz unter bzw. über dem Feld nicht für alle Zeilen, rollt die
/// Liste mit der Auswahl.
/// Die Liste hängt am Fenster des Felds und verschwindet, sobald das Feld den
/// Fokus verliert.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.SearchBox;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  TAtlasWelcomeSearchQuery = reference to function(const APattern: string): TArray<TAtlasWelcomeSearchResult>;
  TAtlasWelcomeSearchOpen = reference to procedure(const AHit: TAtlasWelcomeHit);

  TAtlasWelcomeSearchBox = class;

  /// <summary>Eingabefeld, das Enter, Esc und Pfeiltasten selbst behandelt (nicht der Dialog der IDE).</summary>
  TAtlasWelcomeSearchEdit = class(TEdit)
  private
    /// <summary>Will alle Tasten und Pfeiltasten selbst bekommen.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
  end;

  /// <summary>Ergebnisliste unter dem Feld; aktiviert sich nie.</summary>
  TAtlasWelcomeSearchList = class(TCustomControl)
  private
    FBox: TAtlasWelcomeSearchBox;
    FOwnerWindow: HWND;
    /// <summary>Oberste gezeigte Zeile und Zahl der Zeilen, die Platz haben.</summary>
    FFirstRow: Integer;
    FVisibleRows: Integer;
    /// <summary>Die Liste wird beim Klick nicht aktiv; der Fokus bleibt im Eingabefeld.</summary>
    procedure WMMouseActivate(var Message: TWMMouseActivate); message WM_MOUSEACTIVATE;
    /// <summary>Zeichnet die Zeile ARow: Gruppenkopf oder Treffer.</summary>
    procedure DrawRow(ARow: Integer; const ARect: TRect);
    /// <summary>Zeichnet den Treffer AIndex; der gewählte ist hinterlegt.</summary>
    procedure DrawHit(AIndex: Integer; const ARect: TRect; APart: TRect);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    /// <summary>Höhe einer Zeile.</summary>
    function RowHeight: Integer;
    /// <summary>Rollt so weit, dass die Zeile ARow sichtbar ist.</summary>
    procedure ShowRow(ARow: Integer);
    /// <summary>Zeile unter der Lage AY; -1 außerhalb.</summary>
    function RowAt(AY: Integer): Integer;
  end;

  TAtlasWelcomeSearchBox = class(TCustomPanel)
  private
    FRules: IAtlasWelcomeSearchRules;
    FEdit: TAtlasWelcomeSearchEdit;
    FList: TAtlasWelcomeSearchList;
    FTimer: TTimer;
    FColors: TAtlasColors;
    FResults: TArray<TAtlasWelcomeSearchResult>;
    FHits: TArray<TAtlasWelcomeHit>;
    FRows: TArray<TAtlasWelcomeSearchRow>;
    FSelected: Integer;
    FOnQuery: TAtlasWelcomeSearchQuery;
    FOnOpen: TAtlasWelcomeSearchOpen;
    /// <summary>Eingabe geändert: nach einer Tipppause neu fragen; leeres Feld leert die Liste.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>Feld verliert den Fokus: Liste verbergen.</summary>
    procedure EditExit(Sender: TObject);
    /// <summary>Pfeiltasten wählen, Enter öffnet, Esc leert das Feld.</summary>
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Unterdrückt den Signalton bei Enter und Esc.</summary>
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Tipppause vorbei: Treffer abfragen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Zeigt die Liste unter dem Feld; legt sie beim ersten Mal an.</summary>
    procedure ShowList;
    /// <summary>Verbirgt die Liste und gibt sie frei.</summary>
    procedure HideList;
    /// <summary>Zeile des gewählten Treffers in Rows; -1 ohne.</summary>
    function SelectedRow: Integer;
    /// <summary>Setzt die Farben und zeichnet die Liste neu.</summary>
    procedure SetColors(const AValue: TAtlasColors);
  public
    /// <summary>Leeres Feld; Treffer und Zeilen der Liste nach ARules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeSearchRules); reintroduce;
    destructor Destroy; override;
    /// <summary>Gruppen zum aktuellen Text sofort holen (ohne Tipppause).</summary>
    procedure Query;
    /// <summary>Feld leeren und Liste schließen (Esc).</summary>
    procedure Clear;
    /// <summary>Fokus ins Feld, Text markiert (Strg+E).</summary>
    procedure FocusSearch;
    /// <summary>Treffer AIndex (in Hits) wählen; außerhalb wird begrenzt.</summary>
    procedure Select(AIndex: Integer);
    /// <summary>Gewählten Treffer öffnen; das Feld wird danach geleert.</summary>
    procedure OpenSelected;
    /// <summary>Überschrift einer Gruppe in der Sprache der IDE.</summary>
    class function GroupCaption(AGroup: TAtlasWelcomeSearchGroup): string; static;
    /// <summary>Eingabefeld.</summary>
    property Edit: TAtlasWelcomeSearchEdit read FEdit;
    /// <summary>Gruppen der letzten Abfrage.</summary>
    property Results: TArray<TAtlasWelcomeSearchResult> read FResults;
    /// <summary>Alle Treffer in Anzeigereihenfolge.</summary>
    property Hits: TArray<TAtlasWelcomeHit> read FHits;
    /// <summary>Zeilen der Liste.</summary>
    property Rows: TArray<TAtlasWelcomeSearchRow> read FRows;
    /// <summary>Index in Hits; -1 ohne Treffer.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Farben der Liste.</summary>
    property Colors: TAtlasColors read FColors write SetColors;
    /// <summary>Liefert die Gruppen zum Suchtext.</summary>
    property OnQuery: TAtlasWelcomeSearchQuery read FOnQuery write FOnQuery;
    /// <summary>Öffnet einen Treffer.</summary>
    property OnOpen: TAtlasWelcomeSearchOpen read FOnOpen write FOnOpen;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Welcome.Page.Hosting.Texts;

const
  cListWidth = 460;
  /// <summary>Rahmen oben und unten (WS_BORDER) in Bildpunkten.</summary>
  cListBorder = 2;
  // Maße der Liste in logischen Pixeln bei 96 dpi. Die Liste hängt nur über ParentWindow an der IDE und kennt
  // deren dpi nicht, daher skaliert sie mit Screen.PixelsPerInch.
  /// <summary>Einzug der Treffer unter ihrer Gruppe und Zugabe zur Breite des Titels.</summary>
  cHitIndent = 12;
  cCaptionSlack = 4;
  /// <summary>Zeilenhöhe über der Texthöhe.</summary>
  cRowSpacing = 8;
  /// <summary>Wartezeit nach der letzten Eingabe, bis die Suche läuft (ms).</summary>
  cSearchDelay = 150;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasWelcomeSearchEdit }

procedure TAtlasWelcomeSearchEdit.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTALLKEYS or DLGC_WANTARROWS;
end;

{ TAtlasWelcomeSearchList }

procedure TAtlasWelcomeSearchList.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP or WS_BORDER;
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW;
  // Am Fenster des Felds: bleibt darüber, verschwindet mit ihm, liegt nicht über anderen Programmen.
  Params.WndParent := FOwnerWindow;
end;

procedure TAtlasWelcomeSearchList.Paint;
var
  mRow, mHeight_: Integer;
begin
  Canvas.Font := Font;
  Canvas.Brush.Color := ToColor(FBox.FColors.Surface);
  Canvas.FillRect(ClientRect);
  mHeight_ := RowHeight;
  for mRow := 0 to Min(Length(FBox.FRows) - FFirstRow, FVisibleRows) - 1 do
  begin
    DrawRow(FFirstRow + mRow, Rect(0, mRow * mHeight_, ClientWidth, (mRow + 1) * mHeight_));
  end;
end;

procedure TAtlasWelcomeSearchList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mRow: Integer;
begin
  inherited;
  mRow := RowAt(Y);
  if (mRow < 0) or (FBox.FRows[mRow].Kind <> TAtlasWelcomeRowKind.Hit) then
  begin
    Exit;
  end;
  FBox.Select(FBox.FRows[mRow].Index);
  FBox.OpenSelected;
end;

procedure TAtlasWelcomeSearchList.WMMouseActivate(var Message: TWMMouseActivate);
begin
  Message.Result := MA_NOACTIVATE;
end;

procedure TAtlasWelcomeSearchList.DrawRow(ARow: Integer; const ARect: TRect);
var
  mRow: TAtlasWelcomeSearchRow;
  mText: string;
  mPart: TRect;
begin
  mRow := FBox.FRows[ARow];
  mPart := ARect;
  InflateRect(mPart, -MulDiv(10, Screen.PixelsPerInch, 96), 0);
  Canvas.Brush.Style := bsClear;
  case mRow.Kind of
    TAtlasWelcomeRowKind.Group:
      begin
        Canvas.Font.Style := [fsBold];
        Canvas.Font.Color := ToColor(FBox.FColors.Muted);
        mText := TAtlasWelcomeSearchBox.GroupCaption(mRow.Group);
        DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
        Canvas.Font.Style := [];
      end;
    TAtlasWelcomeRowKind.Hint, TAtlasWelcomeRowKind.More:
      begin
        Canvas.Font.Style := [fsItalic];
        Canvas.Font.Color := ToColor(FBox.FColors.Muted);
        if mRow.Kind = TAtlasWelcomeRowKind.Hint then
        begin
          mText := mRow.Text;
        end
        else
        begin
          mText := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeSearchMore, [mRow.Index]);
        end;
        Inc(mPart.Left, MulDiv(cHitIndent, Screen.PixelsPerInch, 96));
        DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
        Canvas.Font.Style := [];
      end;
  else
    DrawHit(mRow.Index, ARect, mPart);
  end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasWelcomeSearchList.DrawHit(AIndex: Integer; const ARect: TRect; APart: TRect);
var
  mHit: TAtlasWelcomeHit;
  mCell: TRect;
  mWidth: Integer;
begin
  mHit := FBox.FHits[AIndex];
  if AIndex = FBox.FSelected then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(FBox.FColors.Selection);
    Canvas.FillRect(ARect);
    Canvas.Brush.Style := bsClear;
  end;
  Inc(APart.Left, MulDiv(cHitIndent, Screen.PixelsPerInch, 96));
  Canvas.Font.Color := ToColor(FBox.FColors.Text);
  mWidth := Min(Canvas.TextWidth(mHit.Caption) + MulDiv(cCaptionSlack, Screen.PixelsPerInch, 96),
    APart.Width);
  mCell := Rect(APart.Left, APart.Top, APart.Left + mWidth, APart.Bottom);
  DrawText(Canvas.Handle, PChar(mHit.Caption), -1, mCell, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  if mHit.Detail <> '' then
  begin
    Canvas.Font.Color := ToColor(FBox.FColors.Muted);
    mCell := Rect(APart.Left + mWidth + MulDiv(10, Screen.PixelsPerInch, 96), APart.Top, APart.Right, APart.Bottom);
    DrawText(Canvas.Handle, PChar(mHit.Detail), -1, mCell,
      DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_PATH_ELLIPSIS);
  end;
end;

function TAtlasWelcomeSearchList.RowHeight: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextHeight('Wg') + MulDiv(cRowSpacing, Screen.PixelsPerInch, 96);
end;

procedure TAtlasWelcomeSearchList.ShowRow(ARow: Integer);
begin
  FFirstRow := FBox.FRules.FirstRow(FBox.FRows, ARow, FFirstRow, FVisibleRows);
  Invalidate;
end;

function TAtlasWelcomeSearchList.RowAt(AY: Integer): Integer;
begin
  Result := FFirstRow + AY div RowHeight;
  if (Result < 0) or (Result > High(FBox.FRows)) then
  begin
    Result := -1;
  end;
end;

{ TAtlasWelcomeSearchBox }

constructor TAtlasWelcomeSearchBox.Create(AOwner: TComponent; const ARules: IAtlasWelcomeSearchRules);
begin
  inherited Create(AOwner);
  FRules := ARules;
  BevelOuter := bvNone;
  ParentBackground := True;
  ShowCaption := False;
  FColors := TAtlasColors.Light;
  FEdit := TAtlasWelcomeSearchEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.Align := alClient;
  FEdit.TextHint := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSearchHint);
  FEdit.OnChange := EditChange;
  FEdit.OnExit := EditExit;
  FEdit.OnKeyDown := EditKeyDown;
  FEdit.OnKeyPress := EditKeyPress;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cSearchDelay;
  FTimer.OnTimer := TimerTick;
  FSelected := -1;
end;

destructor TAtlasWelcomeSearchBox.Destroy;
begin
  HideList;
  inherited;
end;

procedure TAtlasWelcomeSearchBox.SetColors(const AValue: TAtlasColors);
begin
  FColors := AValue;
  if FList <> nil then
  begin
    FList.Invalidate;
  end;
end;

procedure TAtlasWelcomeSearchBox.EditChange(Sender: TObject);
begin
  // Neu starten: erst nach einer Tipppause fragen.
  FTimer.Enabled := False;
  if Trim(FEdit.Text) = '' then
  begin
    FResults := nil;
    FHits := nil;
    FRows := nil;
    FSelected := -1;
    HideList;
    Exit;
  end;
  FTimer.Enabled := True;
end;

procedure TAtlasWelcomeSearchBox.EditExit(Sender: TObject);
begin
  HideList;
end;

procedure TAtlasWelcomeSearchBox.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_DOWN:
      Select(FSelected + 1);
    VK_UP:
      Select(FSelected - 1);
    VK_RETURN:
      begin
        // Noch in der Tipppause: erst die Treffer zum aktuellen Text holen.
        if FTimer.Enabled then
        begin
          Query;
        end;
        OpenSelected;
      end;
    VK_ESCAPE:
      Clear;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TAtlasWelcomeSearchBox.EditKeyPress(Sender: TObject; var Key: Char);
begin
  TAtlasControls.SuppressBeep(Key);
end;

procedure TAtlasWelcomeSearchBox.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  Query;
end;

procedure TAtlasWelcomeSearchBox.ShowList;
var
  mOrigin: TPoint;
  mArea: TRect;
  mWidth_, mHeight_, mSpace: Integer;
begin
  if not FEdit.HandleAllocated then
  begin
    Exit;
  end;
  if FList = nil then
  begin
    FList := TAtlasWelcomeSearchList.Create(nil);
    FList.FBox := Self;
    FList.FOwnerWindow := GetAncestor(FEdit.Handle, GA_ROOT);
    FList.Font.Assign(Font);
    FList.Font.Name := 'Segoe UI';
    // Unsichtbar anlegen; gezeigt wird ohne Aktivieren über SetWindowPos.
    FList.Visible := False;
    FList.ParentWindow := FList.FOwnerWindow;
    FList.DoubleBuffered := True;
  end;
  mOrigin := FEdit.ClientToScreen(Point(0, FEdit.Height));
  mWidth_ := Max(FEdit.Width, MulDiv(cListWidth, Screen.PixelsPerInch, 96));
  mArea := Screen.MonitorFromPoint(mOrigin).WorkareaRect;
  // Platz unter oder über dem Feld, was größer ist: Die Liste verdeckt das Feld nie.
  mSpace := Max(mArea.Bottom - mOrigin.Y, mOrigin.Y - FEdit.Height - mArea.Top);
  FList.FVisibleRows := EnsureRange((mSpace - cListBorder) div FList.RowHeight, 1, Length(FRows));
  mHeight_ := FList.FVisibleRows * FList.RowHeight + cListBorder;
  // Rechts bündig unter dem Feld (es steht rechts im Kopf), nie über den Bildschirm hinaus.
  mOrigin.X := Max(mArea.Left, Min(mOrigin.X + FEdit.Width - mWidth_, mArea.Right - mWidth_));
  if mOrigin.Y + mHeight_ > mArea.Bottom then
  begin
    mOrigin.Y := Max(mArea.Top, mOrigin.Y - FEdit.Height - mHeight_);
  end;
  FList.SetBounds(mOrigin.X, mOrigin.Y, mWidth_, mHeight_);
  // SWP_NOOWNERZORDER: nicht die ganze Owner-Gruppe umsortieren (Hänger wie in TAtlasPopupWindow.ShowAt).
  SetWindowPos(FList.Handle, HWND_TOP, mOrigin.X, mOrigin.Y, mWidth_, mHeight_,
    SWP_SHOWWINDOW or SWP_NOACTIVATE or SWP_NOOWNERZORDER);
  FList.FFirstRow := 0;
  FList.ShowRow(SelectedRow);
end;

procedure TAtlasWelcomeSearchBox.HideList;
begin
  FreeAndNil(FList);
end;

procedure TAtlasWelcomeSearchBox.Query;
begin
  FTimer.Enabled := False;
  FResults := nil;
  if Assigned(FOnQuery) and (Trim(FEdit.Text) <> '') then
  begin
    FResults := FOnQuery(FEdit.Text);
  end;
  FHits := FRules.Flatten(FResults);
  FRows := FRules.Rows(FResults);
  FSelected := -1;
  if Length(FHits) > 0 then
  begin
    FSelected := 0;
  end;
  if (Length(FRows) > 0) and FEdit.Focused then
  begin
    ShowList;
  end
  else
  begin
    HideList;
  end;
end;

procedure TAtlasWelcomeSearchBox.Clear;
begin
  FTimer.Enabled := False;
  FEdit.Text := '';
  FResults := nil;
  FHits := nil;
  FRows := nil;
  FSelected := -1;
  HideList;
end;

procedure TAtlasWelcomeSearchBox.FocusSearch;
begin
  if not FEdit.CanFocus then
  begin
    Exit;
  end;
  FEdit.SetFocus;
  FEdit.SelectAll;
end;

procedure TAtlasWelcomeSearchBox.Select(AIndex: Integer);
begin
  if Length(FHits) = 0 then
  begin
    Exit;
  end;
  FSelected := EnsureRange(AIndex, 0, High(FHits));
  if FList <> nil then
  begin
    FList.ShowRow(SelectedRow);
  end;
end;

function TAtlasWelcomeSearchBox.SelectedRow: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FRows) do
  begin
    if (FRows[mIndex].Kind = TAtlasWelcomeRowKind.Hit) and (FRows[mIndex].Index = FSelected) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasWelcomeSearchBox.OpenSelected;
var
  mHit: TAtlasWelcomeHit;
  mHandler: TAtlasWelcomeSearchOpen;
  mOpen: TThreadProcedure;
begin
  if (FSelected < 0) or (FSelected > High(FHits)) then
  begin
    Exit;
  end;
  mHit := FHits[FSelected];
  mHandler := FOnOpen;
  Clear;
  // Erst nach dem Schließen öffnen: Projekt laden kann dauern und Dialoge zeigen.
  if Assigned(mHandler) then
  begin
    mOpen :=
      procedure
      begin
        mHandler(mHit);
      end;
    TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage, mOpen);
  end;
end;

class function TAtlasWelcomeSearchBox.GroupCaption(AGroup: TAtlasWelcomeSearchGroup): string;
begin
  case AGroup of
    TAtlasWelcomeSearchGroup.Projects:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSearchProjects);
    TAtlasWelcomeSearchGroup.Files:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSearchFiles);
    TAtlasWelcomeSearchGroup.Symbols:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSearchSymbols);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSearchCommands);
  end;
end;

end.
