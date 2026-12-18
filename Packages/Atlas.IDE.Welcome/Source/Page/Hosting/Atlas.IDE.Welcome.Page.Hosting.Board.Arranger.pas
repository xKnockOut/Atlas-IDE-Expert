/// <summary>„Seite anpassen“ der Tafel: Leisten, Einfügelinie, Griffe und Werkzeuge der Bereiche und das
/// Ziehen.</summary>
/// <remarks>
/// „Seite anpassen“ der Tafel (#767, #3096 aus Board gelöst): Leiste unter dem
/// Kopf (Stift, Layout, Spalten, „Bereich hinzufügen“, „Zurücksetzen“), Leiste
/// „Ausgeblendet“, Einfügelinie, Griffe und Werkzeuge der Bereiche und das
/// Ziehen. Die Ziele rechnet TAtlasWelcomeFlow.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Board.Arranger;

interface

uses
  System.Classes,
  System.Types,
  Vcl.ExtCtrls,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Arrange,
  Atlas.IDE.Welcome.Page.Hosting.Board.Shared,
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>„Seite anpassen“ (#767): Leiste unter dem Kopf, Leiste „Ausgeblendet“, Einfügelinie, Griffe und
  /// Werkzeuge der Bereiche und das Ziehen.</summary>
  TAtlasWelcomeBoardArranger = class(TComponent)
  private type
    TDrag = record
      /// <summary>Spalte der Einfügelinie; -1 = Vorgabe.</summary>
      TargetColumn: Integer;
      TargetBefore: string;
      /// <summary>Gezogener Bereich; '' = keiner.</summary>
      Id: string;
      Hidden: Boolean;
      DropValid: Boolean;
    end;
  private
    FBoard: TAtlasWelcomeBoardBase;
    FBar: TAtlasArrangeStrip;
    FHiddenBar: TAtlasArrangeStrip;
    FInsertLine: TPanel;
    FDrag: TDrag;
    /// <summary>Klick auf die Leiste im Kopf: Stift, Spalten, Layout, Bereich hinzufügen oder Zurücksetzen.</summary>
    procedure BarClick(const APart: TAtlasArrangePart);
    /// <summary>Klick auf einen ausgeblendeten Bereich: an der Einfügelinie zeigen.</summary>
    procedure HiddenClick(const APart: TAtlasArrangePart);
    /// <summary>Beginn des Ziehens von AId; AHidden: aus der Leiste „Ausgeblendet“.</summary>
    procedure DragStart(const AId: string; AHidden: Boolean);
    /// <summary>Ende des Ziehens: bei ADrop und gültigem Ziel den Bereich dorthin setzen.</summary>
    procedure DragEnd(ADrop: Boolean);
    /// <summary>Verschiebt den Bereich AId mit der Tastatur; False am Rand oder außerhalb des
    /// Bearbeitungsmodus.</summary>
    function GripMove(const AId: string; ADirection: TAtlasWelcomeMove): Boolean;
    /// <summary>Klick auf ein Werkzeug des Bereichs AId: Breite umschalten oder ausblenden.</summary>
    procedure ToolClick(const AId: string; ATool: TAtlasWelcomeTool);
    /// <summary>Griff im Titel von AFrame; legt ihn beim ersten Bedarf an.</summary>
    function EnsureGrip(AFrame: TAtlasWelcomeSectionFrame): TAtlasWelcomeGrip;
    /// <summary>Werkzeuge im Titel von AFrame; legt sie beim ersten Bedarf an.</summary>
    function EnsureTools(AFrame: TAtlasWelcomeSectionFrame): TAtlasWelcomeSectionTools;
    /// <summary>Teile der Leiste unter dem Kopf: Stift bzw. „Fertig“, Layout, im Bearbeitungsmodus Spalten,
    /// „Bereich hinzufügen“ und „Zurücksetzen“.</summary>
    function BarParts: TArray<TAtlasArrangePart>;
    /// <summary>Teile der Leiste im Bearbeitungsmodus: Spalten, Bereich hinzufügen, Zurücksetzen.</summary>
    function EditingParts: TArray<TAtlasArrangePart>;
    /// <summary>Ausgeblendet: angemeldete Bereiche, deren Einstellung aus ist.</summary>
    function HiddenParts: TArray<TAtlasArrangePart>;
  public
    /// <summary>Legt Leisten und Einfügelinie auf der Tafel ABoard an.</summary>
    constructor Create(ABoard: TAtlasWelcomeBoardBase); reintroduce;
    /// <summary>Griffe und Werkzeuge der Bereiche nach dem Bearbeitungsmodus, Kontextmenü der Bereiche.</summary>
    procedure ApplyEditing;
    /// <summary>Füllt die Leisten neu und zeigt sie je nach Bearbeitungsmodus.</summary>
    procedure UpdateBars;
    /// <summary>Höhe der sichtbaren Leisten an ihren Inhalt anpassen.</summary>
    procedure FitBars;
    /// <summary>Setzt die Einfügelinie an das aktuelle Ziel; außerhalb des Bearbeitungsmodus verborgen.</summary>
    procedure UpdateInsertLine;
    /// <summary>Klick auf freie Fläche (Koordinaten der Scrollbox) setzt die Einfügelinie.</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Einfügelinie setzen: Spalte und Bereich, vor dem eingefügt wird ('' = ans Ende); -1 = Vorgabe
    /// (Ende der Spalte mit dem meisten Platz).</summary>
    procedure SetTarget(AColumn: Integer; const ABefore: string);
    /// <summary>Ziel der Einfügelinie.</summary>
    procedure Target(out AColumn: Integer; out ABefore: string);
    /// <summary>Beim Ziehen: Zeiger an AScreen; setzt die EinfÃ¼gelinie und scrollt am Rand.</summary>
    procedure DragMove(const AScreen: TPoint);
    /// <summary>Gezogener Bereich; '' = keiner.</summary>
    function DraggedId: string;
    /// <summary>Ziel der EinfÃ¼gelinie zurÃ¼ck auf die Vorgabe, wenn sein Bereich verschwunden ist.</summary>
    procedure ForgetVanishedTarget;
    /// <summary>Leiste unter dem Kopf.</summary>
    property Bar: TAtlasArrangeStrip read FBar;
    /// <summary>Leiste „Ausgeblendet“ am Ende der Seite.</summary>
    property HiddenBar: TAtlasArrangeStrip read FHiddenBar;
    /// <summary>Einfügelinie für das Ziel beim Ziehen und Hinzufügen.</summary>
    property InsertLine: TPanel read FInsertLine;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Themes,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Flow,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Page.Contract.Sources;

const
  // Dicke der Einfügemarke beim Verschieben eines Bereichs und Abstand des Titels zum Griff (logische Pixel).
  cInsertLineHeight = 3;
  cTitleGripGap = 4;

{ TAtlasWelcomeBoardArranger }

constructor TAtlasWelcomeBoardArranger.Create(ABoard: TAtlasWelcomeBoardBase);
begin
  inherited Create(ABoard);
  FBoard := ABoard;
  FDrag.TargetColumn := -1;
  FBar := TAtlasArrangeStrip.Create(Self);
  FBar.Parent := ABoard;
  FBar.Align := alTop;
  FBar.Top := ABoard.Header.Top + ABoard.Header.Height;
  FBar.Visible := False;
  FBar.OnPartClick :=
    procedure(const APart: TAtlasArrangePart)
    begin
      BarClick(APart);
    end;
  FHiddenBar := TAtlasArrangeStrip.Create(Self);
  FHiddenBar.Parent := ABoard;
  FHiddenBar.Align := alBottom;
  FHiddenBar.Visible := False;
  FHiddenBar.OnPartClick :=
    procedure(const APart: TAtlasArrangePart)
    begin
      HiddenClick(APart);
    end;
  FHiddenBar.OnDragStart :=
    procedure(const APart: TAtlasArrangePart)
    begin
      DragStart(APart.Value, True);
    end;
  FHiddenBar.OnDragMove :=
    procedure(APoint: TPoint)
    begin
      DragMove(APoint);
    end;
  FHiddenBar.OnDragEnd :=
    procedure(ADrop: Boolean)
    begin
      DragEnd(ADrop);
    end;
  FInsertLine := TPanel.Create(Self);
  FInsertLine.Parent := ABoard.ScrollBox;
  FInsertLine.BevelOuter := bvNone;
  FInsertLine.ParentBackground := False;
  FInsertLine.StyleElements := [];
  FInsertLine.Height := FInsertLine.ScaleValue(cInsertLineHeight);
  FInsertLine.Visible := False;
end;

procedure TAtlasWelcomeBoardArranger.BarClick(const APart: TAtlasArrangePart);
var
  mWhere: TPoint;
begin
  case APart.Kind of
    TAtlasArrangePartKind.Edit:
      FBoard.SetEditingLater(not FBoard.State.Editing);
    TAtlasArrangePartKind.Column:
      FBoard.Rearranged(TAtlasWelcomeRules.Board.WithColumns(FBoard.Layout, StrToIntDef(APart.Value,
        FBoard.Layout.Columns)));
    TAtlasArrangePartKind.Reset:
      FBoard.Later(
        procedure(ASource: IAtlasWelcomeArrangeSource)
        begin
          ASource.ResetLayout;
        end);
    TAtlasArrangePartKind.Layout, TAtlasArrangePartKind.Add:
      begin
        mWhere := FBar.ClientToScreen(Point(APart.Rect.Left, APart.Rect.Bottom));
        FBoard.PopupBarMenu(APart.Kind = TAtlasArrangePartKind.Layout, mWhere);
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TAtlasWelcomeBoardArranger.HiddenClick(const APart: TAtlasArrangePart);
begin
  if APart.Kind = TAtlasArrangePartKind.Hidden then
  begin
    FBoard.ShowAtTarget(APart.Value);
  end;
end;

procedure TAtlasWelcomeBoardArranger.DragStart(const AId: string; AHidden: Boolean);
begin
  if FBoard.State.Editing then
  begin
    FDrag.Id := AId;
    FDrag.Hidden := AHidden;
    FDrag.DropValid := False;
  end;
end;

procedure TAtlasWelcomeBoardArranger.DragMove(const AScreen: TPoint);
var
  mLocal: TPoint;
  mDrop: TAtlasWelcomeDrop;
begin
  if FDrag.Id = '' then
  begin
    Exit;
  end;
  mLocal := FBoard.ScrollBox.ScreenToClient(AScreen);
  FDrag.DropValid := PtInRect(FBoard.ScrollBox.ClientRect, mLocal);
  FBoard.EdgeScroll(AScreen);
  if not FDrag.DropValid then
  begin
    Exit;
  end;
  mDrop := TAtlasWelcomeFlow.DropTarget(FBoard.Cells, FBoard.Placed,
    TAtlasWelcomeArea.Create(FBoard.ScrollBox.ClientWidth, TAtlasWelcomeBoardBase.cGap,
    TAtlasWelcomeBoardBase.cMinColumnWidth), mLocal.X,
    mLocal.Y + FBoard.ScrollBox.VertScrollBar.Position, FDrag.Id);
  SetTarget(mDrop.Column, mDrop.Before);
end;

procedure TAtlasWelcomeBoardArranger.DragEnd(ADrop: Boolean);
var
  mId, mBefore: string;
  mColumn: Integer;
begin
  mId := FDrag.Id;
  FDrag.Id := '';
  FBoard.StopEdgeScroll;
  if (mId = '') or not ADrop or not FDrag.DropValid then
  begin
    SetTarget(-1, '');
    Exit;
  end;
  if FDrag.Hidden then
  begin
    FBoard.ShowAtTarget(mId);
    Exit;
  end;
  Target(mColumn, mBefore);
  // Danach wieder die Vorgabe: Ende der Spalte mit dem meisten Platz.
  SetTarget(-1, '');
  FBoard.Rearranged(TAtlasWelcomeRules.Board.MovedTo(FBoard.Layout, mId, mColumn, mBefore));
end;

function TAtlasWelcomeBoardArranger.GripMove(const AId: string; ADirection: TAtlasWelcomeMove): Boolean;
var
  mMoved: TAtlasWelcomeLayout;
  mGrip: TAtlasWelcomeGrip;
begin
  Result := FBoard.State.Editing and TAtlasWelcomeRules.Board.MovedBy(FBoard.Layout, AId, ADirection,
    FBoard.ViewSections,
      mMoved);
  if not Result then
  begin
    Exit;
  end;
  FBoard.Rearranged(mMoved);
  // Der Fokus bleibt am Griff des verschobenen Bereichs.
  mGrip := FBoard.GripOf(AId);
  if (mGrip <> nil) and CanTakeFocus(mGrip) then
  begin
    mGrip.SetFocus;
  end;
end;

procedure TAtlasWelcomeBoardArranger.ToolClick(const AId: string; ATool: TAtlasWelcomeTool);
var
  mId: string;
begin
  case ATool of
    TAtlasWelcomeTool.Width:
      FBoard.Rearranged(TAtlasWelcomeRules.Board.WithWidth(FBoard.Layout, AId,
        TAtlasWelcomeLayout.cMinWidth + TAtlasWelcomeLayout.cMaxWidth -
        TAtlasWelcomeRules.Board.WidthOf(FBoard.Layout, AId)));
    TAtlasWelcomeTool.Eye:
      begin
        mId := AId;
        FBoard.Later(
          procedure(ASource: IAtlasWelcomeArrangeSource)
          begin
            ASource.HideSection(mId);
          end);
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function TAtlasWelcomeBoardArranger.EnsureGrip(AFrame: TAtlasWelcomeSectionFrame): TAtlasWelcomeGrip;
begin
  Result := FBoard.GripOf(AFrame.SectionId);
  if Result <> nil then
  begin
    Exit;
  end;
  Result := TAtlasWelcomeGrip.Create(AFrame);
  Result.Parent := AFrame.TitleBar;
  Result.Align := alLeft;
  Result.Width := WelcomeScaled(AFrame, TAtlasWelcomeGrip.cGripWidth);
  Result.SectionId := AFrame.SectionId;
  Result.OnMove := GripMove;
  Result.OnDragStart :=
    procedure(AId: string)
    begin
      DragStart(AId, False);
    end;
  Result.OnDragMove :=
    procedure(APoint: TPoint)
    begin
      DragMove(APoint);
    end;
  Result.OnDragEnd :=
    procedure(ADrop: Boolean)
    begin
      DragEnd(ADrop);
    end;
end;

function TAtlasWelcomeBoardArranger.EnsureTools(AFrame: TAtlasWelcomeSectionFrame): TAtlasWelcomeSectionTools;
begin
  Result := FBoard.ToolsOf(AFrame.SectionId);
  if Result <> nil then
  begin
    Exit;
  end;
  Result := TAtlasWelcomeSectionTools.Create(AFrame);
  Result.Parent := AFrame.TitleBar;
  Result.Align := alRight;
  Result.Width := WelcomeScaled(AFrame, 2 * TAtlasWelcomeSectionTools.cToolWidth);
  Result.SectionId := AFrame.SectionId;
  Result.OnTool :=
    procedure(AId: string; ATool: TAtlasWelcomeTool)
    begin
      ToolClick(AId, ATool);
    end;
end;

function TAtlasWelcomeBoardArranger.BarParts: TArray<TAtlasArrangePart>;
var
  mState: TAtlasWelcomeBoardSourceState;
begin
  Result := nil;
  mState := FBoard.State;
  if not mState.CanCustomize then
  begin
    Exit;
  end;
  if mState.Editing then
  begin
    Result := [TAtlasArrangePart.Create(TAtlasArrangePartKind.Edit, '',
      TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeDone), '', True)];
  end
  else
  begin
    Result := [TAtlasArrangePart.Create(TAtlasArrangePartKind.Edit, '',
      '✎ ' + TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeCustomize),
      TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.CommandWelcomeCustomize), False)];
  end;
  // Umschalter im Kopf: mit mehreren Layouts immer, sonst nur beim Bearbeiten (dort Neu/Umbenennen).
  if mState.Editing or (Length(mState.LayoutNames) > 1) then
  begin
    Result := Result + [TAtlasArrangePart.Create(TAtlasArrangePartKind.Layout, '',
      TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeLayout, [mState.ActiveLayout]) + ' ▾', '', False)];
  end;
  if mState.Editing then
  begin
    Result := Result + EditingParts;
  end;
end;

function TAtlasWelcomeBoardArranger.EditingParts: TArray<TAtlasArrangePart>;
var
  mCount: Integer;
begin
  Result := [TAtlasArrangePart.Create(TAtlasArrangePartKind.Text, '',
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeColumns), '', False)];
  for mCount := TAtlasWelcomeLayout.cMinColumns to TAtlasWelcomeLayout.cMaxColumns do
  begin
    Result := Result + [TAtlasArrangePart.Create(TAtlasArrangePartKind.Column, IntToStr(mCount), IntToStr(mCount),
      '', FBoard.Layout.Columns = mCount)];
  end;
  Result := Result + [TAtlasArrangePart.Create(TAtlasArrangePartKind.Add, '',
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeAdd) + ' ▾', '', False),
    TAtlasArrangePart.Create(TAtlasArrangePartKind.Reset, '',
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeReset),
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeResetHint), False)];
end;

function TAtlasWelcomeBoardArranger.HiddenParts: TArray<TAtlasArrangePart>;
var
  mEntry: TAtlasWelcomeCatalogEntry;
  mAny: Boolean;
begin
  Result := [TAtlasArrangePart.Create(TAtlasArrangePartKind.Text, '',
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeHidden), '', False)];
  mAny := False;
  for mEntry in FBoard.State.Catalog do
  begin
    if not mEntry.Shown then
    begin
      Result := Result + [TAtlasArrangePart.Create(TAtlasArrangePartKind.Hidden, mEntry.Id, mEntry.Title + ' +',
        TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeShowHint), False)];
      mAny := True;
    end;
  end;
  if not mAny then
  begin
    Result := Result + [TAtlasArrangePart.Create(TAtlasArrangePartKind.Text, '',
      TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeHiddenNone), '', False)];
  end;
end;

procedure TAtlasWelcomeBoardArranger.ApplyEditing;
var
  mFrame: TAtlasWelcomeSectionFrame;
  mGrip: TAtlasWelcomeGrip;
  mTools: TAtlasWelcomeSectionTools;
begin
  for mFrame in FBoard.Views do
  begin
    if FBoard.State.Editing then
    begin
      mGrip := EnsureGrip(mFrame);
      mTools := EnsureTools(mFrame);
      mTools.Wide := TAtlasWelcomeRules.Board.WidthOf(FBoard.Layout, mFrame.SectionId) > 1;
      mTools.Invalidate;
      mFrame.TitleLabel.Left := mGrip.Width + WelcomeScaled(mFrame, cTitleGripGap);
    end
    else
    begin
      FBoard.GripOf(mFrame.SectionId).Free;
      FBoard.ToolsOf(mFrame.SectionId).Free;
      mFrame.TitleLabel.Left := mFrame.TitleLabel.ScaleValue(2);
    end;
    // Rechtsklick „Ausblenden“ (#628-Weg) an Titel und Fläche des Bereichs.
    FBoard.AttachSectionMenu(mFrame, FBoard.Source <> nil);
  end;
end;

procedure TAtlasWelcomeBoardArranger.UpdateBars;
var
  mParts: TArray<TAtlasArrangePart>;
begin
  mParts := BarParts;
  FBar.SetParts(mParts);
  FBar.Visible := Length(mParts) > 0;
  FHiddenBar.SetParts(HiddenParts);
  FHiddenBar.Visible := FBoard.State.Editing;
  FInsertLine.Visible := FBoard.State.Editing;
end;

procedure TAtlasWelcomeBoardArranger.FitBars;
begin
  if FBar.Visible then
  begin
    FBar.Height := FBar.PreferredHeight;
  end;
  if FHiddenBar.Visible then
  begin
    FHiddenBar.Height := FHiddenBar.PreferredHeight;
  end;
end;

procedure TAtlasWelcomeBoardArranger.UpdateInsertLine;
var
  mColumn: Integer;
  mBefore: string;
  mLine: TAtlasWelcomeInsertLine;
begin
  if not FBoard.State.Editing then
  begin
    FInsertLine.Visible := False;
    Exit;
  end;
  Target(mColumn, mBefore);
  mLine := TAtlasWelcomeFlow.InsertLine(FBoard.Cells, FBoard.Placed,
    TAtlasWelcomeArea.Create(FBoard.ScrollBox.ClientWidth, TAtlasWelcomeBoardBase.cGap,
    TAtlasWelcomeBoardBase.cMinColumnWidth), mColumn,
    mBefore);
  FInsertLine.SetBounds(mLine.Left, mLine.Top - 1 - FBoard.ScrollBox.VertScrollBar.Position, mLine.Width,
    FInsertLine.ScaleValue(cInsertLineHeight));
  FInsertLine.Color := StyleServices(FBoard).GetSystemColor(clHighlight);
  FInsertLine.Visible := True;
  FInsertLine.BringToFront;
end;

procedure TAtlasWelcomeBoardArranger.ClickAt(AX, AY: Integer);
var
  mDrop: TAtlasWelcomeDrop;
begin
  mDrop := TAtlasWelcomeFlow.DropTarget(FBoard.Cells, FBoard.Placed,
    TAtlasWelcomeArea.Create(FBoard.ScrollBox.ClientWidth, TAtlasWelcomeBoardBase.cGap,
    TAtlasWelcomeBoardBase.cMinColumnWidth), AX,
    AY + FBoard.ScrollBox.VertScrollBar.Position, '');
  SetTarget(mDrop.Column, mDrop.Before);
end;

procedure TAtlasWelcomeBoardArranger.SetTarget(AColumn: Integer; const ABefore: string);
begin
  FDrag.TargetColumn := AColumn;
  FDrag.TargetBefore := ABefore;
  if AColumn < 0 then
  begin
    FDrag.TargetBefore := '';
  end;
  UpdateInsertLine;
end;

function TAtlasWelcomeBoardArranger.DraggedId: string;
begin
  Result := FDrag.Id;
end;

procedure TAtlasWelcomeBoardArranger.ForgetVanishedTarget;
begin
  if (FDrag.TargetBefore <> '') and (FBoard.View(FDrag.TargetBefore) = nil) then
  begin
    FDrag.TargetColumn := -1;
  end;
end;

procedure TAtlasWelcomeBoardArranger.Target(out AColumn: Integer; out ABefore: string);
begin
  AColumn := FDrag.TargetColumn;
  ABefore := FDrag.TargetBefore;
  if (AColumn < 0) or (AColumn > High(FBoard.Cells)) then
  begin
    // Vorgabe: Ende der Spalte mit dem meisten Platz.
    AColumn := TAtlasWelcomeFlow.ShortestColumn(FBoard.Cells, FBoard.Placed,
      TAtlasWelcomeBoardBase.cGap);
    ABefore := '';
  end;
end;

end.
