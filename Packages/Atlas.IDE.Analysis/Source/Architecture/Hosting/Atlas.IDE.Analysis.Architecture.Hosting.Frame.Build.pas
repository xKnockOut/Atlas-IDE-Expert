unit Atlas.IDE.Analysis.Architecture.Hosting.Frame.Build;

// Aufbau des Frames „Atlas-Architektur“ (#1118, #3096) im Code: obere
// Leiste, Regler „Feinheit“ (#1366), Filter und Statuszeile, die Reiter
// (Übersicht mit Karte und Zuordnung, Zentrale Units, Teilsysteme, Zyklen,
// Querverbindungen, Vergleich) und „Leiste anpassen“ (#3546). Die Ereignisse
// kommen aus TAtlasArchFrameData.Events (TAtlasArchFrameEvents.Bind).

interface

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Data;

type
  TAtlasArchFrameBuild = class abstract
  public
    /// <summary>Alle Steuerelemente anlegen und die Leisten anpassbar machen.</summary>
    class procedure Build(AFrame: TAtlasArchFrameData); static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.Types,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.PaintSurface,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Hosting.Map,
  Atlas.IDE.Analysis.Architecture.Hosting.Slider,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.IDE.Analysis.Architecture.Hosting.MapState,
  Atlas.IDE.Analysis.Architecture.Hosting.Assignment,
  Atlas.IDE.Analysis.Architecture.Hosting.Captions,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.IDE.Analysis.Architecture.Hosting.FileDialogs,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Fill;

const
  /// <summary>Abstand oben der Beschriftungen in der Leiste bei 96 dpi, mittig zu den Feldern.</summary>
  cBarLabelTop = 7;
  /// <summary>Feste Breite des Filterfelds bei 96 dpi; in der fließenden Leiste bricht es um.</summary>
  cFilterWidth = 200;
  /// <summary>Spaltenbreiten der Tabellen bei 96 dpi.</summary>
  cUnitWidth = 220;
  cSubsystemWidth = 120;
  cDirectWidth = 100;
  cTotalWidth = 100;
  cUsesWidth = 80;
  cRoleWidth = 100;
  cFromWidth = 200;
  cToWidth = 200;
  cCrossSubsystemWidth = 180;
  cReasonWidth = 160;
  cLocationWidth = 200;
  /// <summary>Breiten der Knöpfe und Felder in den Leisten bei 96 dpi.</summary>
  cRefreshWidth = 110;
  cSaveReportWidth = 130;
  cSaveStateWidth = 120;
  cCompareWidth = 130;
  cScopeWidth = 130;
  cLibraryUnitsWidth = 120;
  cSliderWidth = 140;
  cFitWidth = 90;
  cNamesWidth = 120;
  cImplementationWidth = 140;
  cMarkCyclesWidth = 130;
  cShowChangesWidth = 150;
  cSubsystemsButtonWidth = 110;
  cExplainButtonWidth = 28;
  cClearComparisonWidth = 140;

type
  TArchFrame = TAtlasArchFrameData;

function NewSheet(AFrame: TArchFrame; AText: TAtlasArchitectureTextId): TTabSheet;
begin
  // Ohne Reiter einhängen; CreateWnd zeigt ihn.
  Result := TAtlasControls.NewHiddenSheet(AFrame.Frame, AFrame.Parts^.Pages, TAtlasArchitectureStrings.Text(AText));
  AFrame.Parts^.Sheets := AFrame.Parts^.Sheets + [Result];
end;

function NewList(AFrame: TArchFrame; AParent: TWinControl): TListView;
begin
  Result := TAtlasListView.Create(AFrame.Frame);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.ViewStyle := vsReport;
  Result.RowSelect := True;
  Result.ReadOnly := True;
  Result.HideSelection := False;
  Result.ColumnClick := False;
  Result.OnKeyDown := AFrame.Events.ListKeyDown;
end;

function NewTree(AFrame: TArchFrame; AParent: TWinControl): TTreeView;
begin
  Result := TTreeView.Create(AFrame.Frame);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.ReadOnly := True;
  Result.HideSelection := False;
  Result.OnDblClick := AFrame.Events.TreeDblClick;
  Result.OnKeyDown := AFrame.Events.TreeKeyDown;
end;

procedure AddColumn(AList: TListView; AText: TAtlasArchitectureTextId; AWidth96: Integer);
begin
  TAtlasListView.AddColumnTo(AList, TAtlasArchitectureStrings.Text(AText), AWidth96);
end;

/// <summary>Links ausgerichtet hinter AAfter (nil: ganz links).</summary>
procedure PlaceLeft(AControl: TControl; AParent: TWinControl; AAfter: TControl);
begin
  AControl.Parent := AParent;
  AControl.AlignWithMargins := True;
  // In einer fließenden Leiste ordnet TFlowPanel nach Erzeugungsreihenfolge an; Align störte dort.
  if AParent is TFlowPanel then
  begin
    Exit;
  end;
  AControl.Align := alLeft;
  if AAfter <> nil then
  begin
    AControl.Left := AAfter.Left + AAfter.Width + 1;
  end;
end;

/// <summary>Knopf links neben AAfter; AWidth in logischen Pixeln (96 dpi).</summary>
function NewButton(AFrame: TArchFrame; AParent: TWinControl; AAfter: TControl; AText: TAtlasArchitectureTextId;
  AWidth: Integer; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame.Frame);
  PlaceLeft(Result, AParent, AAfter);
  Result.Caption := TAtlasArchitectureStrings.Text(AText);
  Result.Width := Result.ScaleValue(AWidth);
  Result.OnClick := AClick;
end;

/// <summary>Schalter der Karte: Tag = Ord(AFlag), Haken nach dem Zustand der Karte.</summary>
function NewFlagCheck(AFrame: TArchFrame; AAfter: TControl; AText: TAtlasArchitectureTextId; AWidth: Integer;
  AFlag: TAtlasArchMapFlag): TCheckBox;
begin
  Result := TCheckBox.Create(AFrame.Frame);
  PlaceLeft(Result, AFrame.Parts^.MapBar, AAfter);
  Result.Caption := TAtlasArchitectureStrings.Text(AText);
  Result.Width := Result.ScaleValue(AWidth);
  Result.Tag := Ord(AFlag);
  Result.Checked := AFlag <> TAtlasArchMapFlag.MarkCycles;
  Result.OnClick := AFrame.Events.FlagClick;
end;

function NewLabel(AFrame: TArchFrame; AParent: TWinControl; AAlign: TAlign): TLabel;
begin
  Result := TLabel.Create(AFrame.Frame);
  Result.Parent := AParent;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
end;

function NewBar(AFrame: TArchFrame; AParent: TWinControl): TPanel;
begin
  Result := TPanel.Create(AFrame.Frame);
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoSize := True;
end;

/// <summary>Obere Leiste, die bei schmalem Fenster in weitere Zeilen umbricht.</summary>
function NewFlowBar(AFrame: TArchFrame; AParent: TWinControl): TFlowPanel;
begin
  Result := TFlowPanel.Create(AFrame.Frame);
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
end;

/// <summary>Beschriftung einer fließenden Leiste, etwa mittig zu den Knöpfen.</summary>
function NewFlowLabel(AFrame: TArchFrame; AParent: TFlowPanel): TLabel;
begin
  Result := NewLabel(AFrame, AParent, alNone);
  Result.AutoSize := True;
  Result.Margins.Top := AFrame.Frame.ScaleValue(cBarLabelTop);
end;

function ResolutionTracking(AFrame: TArchFrame): TProc<Double>;
begin
  Result :=
    procedure(AValue: Double)
    begin
      TAtlasArchFrameFill.ResolutionInfo(AFrame, AValue);
    end;
end;

function ResolutionChange(AFrame: TArchFrame): TProc<Double>;
begin
  Result :=
    procedure(AValue: Double)
    begin
      TAtlasArchFrameFill.ResolutionInfo(AFrame, AValue);
      if Assigned(AFrame.Handlers^.OnResolutionChanged) then
      begin
        AFrame.Handlers^.OnResolutionChanged(AValue);
      end;
    end;
end;

procedure BuildTop(AFrame: TArchFrame);
var
  mEvents: TAtlasArchEventHandlers;
begin
  mEvents := AFrame.State^.Events;
  AFrame.Parts^.Top := NewFlowBar(AFrame, AFrame);
  TAtlasControlScaling.SetPadding(AFrame.Parts^.Top, 2, 2, 2, 2);
  AFrame.Parts^.Refresh := NewButton(AFrame, AFrame.Parts^.Top, nil, TAtlasArchitectureTextId.ArchitectureRefresh,
    cRefreshWidth, mEvents.RefreshClick);
  AFrame.Parts^.Save := NewButton(AFrame, AFrame.Parts^.Top, AFrame.Parts^.Refresh,
    TAtlasArchitectureTextId.ArchitectureSaveReport, cSaveReportWidth, mEvents.SaveClick);
  AFrame.Parts^.SaveState := NewButton(AFrame, AFrame.Parts^.Top, AFrame.Parts^.Save,
    TAtlasArchitectureTextId.ArchitectureSaveState, cSaveStateWidth, mEvents.SaveStateClick);
  AFrame.Parts^.Compare := NewButton(AFrame, AFrame.Parts^.Top, AFrame.Parts^.SaveState,
    TAtlasArchitectureTextId.ArchitectureCompare, cCompareWidth, mEvents.CompareClick);
  AFrame.Parts^.Scope := TComboBox.Create(AFrame.Frame);
  PlaceLeft(AFrame.Parts^.Scope, AFrame.Parts^.Top, AFrame.Parts^.Compare);
  AFrame.Parts^.Scope.Style := csDropDownList;
  AFrame.Parts^.Scope.Width := AFrame.Parts^.Scope.ScaleValue(cScopeWidth);
  AFrame.Parts^.Scope.OnChange := mEvents.ScopeChange;
  AFrame.Parts^.LibraryUnits := TCheckBox.Create(AFrame.Frame);
  PlaceLeft(AFrame.Parts^.LibraryUnits, AFrame.Parts^.Top, AFrame.Parts^.Scope);
  AFrame.Parts^.LibraryUnits.Caption := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureLibrary);
  AFrame.Parts^.LibraryUnits.Width := AFrame.Parts^.LibraryUnits.ScaleValue(cLibraryUnitsWidth);
  AFrame.Parts^.LibraryUnits.OnClick := mEvents.LibraryClick;
end;

procedure BuildResolution(AFrame: TArchFrame);
var
  mCaption, mInfo: TLabel;
  mSlider: TAtlasResolutionSlider;
begin
  mCaption := NewFlowLabel(AFrame, AFrame.Parts^.Top);
  mCaption.Caption := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureResolutionCaption);
  mSlider := TAtlasResolutionSlider.Create(AFrame.Frame);
  PlaceLeft(mSlider, AFrame.Parts^.Top, mCaption);
  mSlider.Width := mSlider.ScaleValue(cSliderWidth);
  mSlider.Hint := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureResolutionHint);
  mSlider.ShowHint := True;
  mSlider.OnTracking := ResolutionTracking(AFrame);
  mSlider.OnChange := ResolutionChange(AFrame);
  mInfo := NewFlowLabel(AFrame, AFrame.Parts^.Top);
  AFrame.Parts^.ResolutionCaption := mCaption;
  AFrame.Parts^.Resolution := mSlider;
  AFrame.Parts^.ResolutionInfo := mInfo;
  TAtlasArchFrameFill.ResolutionInfo(AFrame, mSlider.Value);
end;

procedure BuildFilterAndStatus(AFrame: TArchFrame);
var
  mFilterBar: TAtlasFilterBar;
begin
  mFilterBar := TAtlasFilterBar.Create(AFrame.Frame);
  mFilterBar.Parent := AFrame.Parts^.Top;
  mFilterBar.FitToEdit;
  // Feste Breite statt alClient: in der fließenden Leiste bricht das Feld bei Bedarf um.
  mFilterBar.Width := AFrame.Frame.ScaleValue(cFilterWidth);
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := AFrame.Events.FilterChange;
  AFrame.Parts^.Filter := mFilterBar.Edit;
  AFrame.Parts^.Filter.TextHint := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureFilterHint);
  AFrame.Parts^.Status := NewLabel(AFrame, AFrame, alBottom);
  AFrame.Parts^.Status.EllipsisPosition := epEndEllipsis;
  AFrame.Parts^.Status.Caption := '';
  AFrame.Parts^.Pages := TPageControl.Create(AFrame.Frame);
  AFrame.Parts^.Pages.Parent := AFrame.Frame;
  AFrame.Parts^.Pages.Align := alClient;
  AFrame.Parts^.Pages.AlignWithMargins := True;
end;

procedure BuildAssignment(AFrame: TArchFrame; ASheet: TTabSheet);
var
  mSplit: TSplitter;
begin
  // Erklärung der Zuordnung links neben dem Diagramm (scrollbar, Breite über die Ziehleiste); unten verdrängte sie
  // bei vielen Teilsystemen das Diagramm.
  AFrame.Parts^.AssignmentBox := TScrollBox.Create(AFrame.Frame);
  AFrame.Parts^.AssignmentBox.Parent := ASheet;
  AFrame.Parts^.AssignmentBox.Align := alLeft;
  AFrame.Parts^.AssignmentBox.BorderStyle := bsNone;
  AFrame.Parts^.AssignmentBox.VertScrollBar.Tracking := True;
  AFrame.Parts^.AssignmentBox.Visible := False;
  mSplit := TSplitter.Create(AFrame.Frame);
  mSplit.Parent := ASheet;
  mSplit.Align := alLeft;
  mSplit.Left := AFrame.Parts^.AssignmentBox.Left + AFrame.Parts^.AssignmentBox.Width + 1;
  mSplit.Visible := False;
  AFrame.Parts^.AssignmentSplit := mSplit;
  AFrame.Parts^.Assignment := TAtlasPaintSurface.Create(AFrame.Frame);
  AFrame.Parts^.Assignment.Parent := AFrame.Parts^.AssignmentBox;
  TAtlasControlScaling.Place(AFrame.Parts^.Assignment, 0, 0, 10, 10);
  AFrame.Parts^.Assignment.OnPaint := AFrame.Events.AssignmentPaint;
end;

procedure BuildMapBar(AFrame: TArchFrame; ASheet: TTabSheet);
var
  mEvents: TAtlasArchEventHandlers;
  mBar: TPanel;
begin
  mEvents := AFrame.State^.Events;
  mBar := NewBar(AFrame, ASheet);
  AFrame.Parts^.MapBar := mBar;
  AFrame.Parts^.Fit := NewButton(AFrame, mBar, nil, TAtlasArchitectureTextId.ArchitectureFit, cFitWidth,
    mEvents.FitClick);
  AFrame.Parts^.Names := NewFlagCheck(AFrame, AFrame.Parts^.Fit, TAtlasArchitectureTextId.ArchitectureNames,
    cNamesWidth, TAtlasArchMapFlag.ShowNames);
  AFrame.Parts^.ImplementationUses := NewFlagCheck(AFrame, AFrame.Parts^.Names,
    TAtlasArchitectureTextId.ArchitectureImplementation, cImplementationWidth, TAtlasArchMapFlag.ShowImplementation);
  AFrame.Parts^.MarkCycles := NewFlagCheck(AFrame, AFrame.Parts^.ImplementationUses,
    TAtlasArchitectureTextId.ArchitectureMarkCycles, cMarkCyclesWidth, TAtlasArchMapFlag.MarkCycles);
  AFrame.Parts^.Changes := NewFlagCheck(AFrame, AFrame.Parts^.MarkCycles,
    TAtlasArchitectureTextId.ArchitectureShowChanges,
    cShowChangesWidth, TAtlasArchMapFlag.ShowChanges);
  AFrame.Parts^.Changes.Enabled := False;
  AFrame.Parts^.SubsystemsButton := NewButton(AFrame, mBar, AFrame.Parts^.Changes,
    TAtlasArchitectureTextId.ArchitectureSubsystemsButton, cSubsystemsButtonWidth, mEvents.SubsystemsClick);
  AFrame.Parts^.SubsystemsMenu := TPopupMenu.Create(AFrame.Frame);
end;

function MapSelectHandler(AFrame: TArchFrame): TProc<Integer>;
begin
  Result :=
    procedure(AUnit: Integer)
    begin
      TAtlasArchFrameFill.Info(AFrame);
    end;
end;

function MapOpenHandler(AFrame: TArchFrame): TProc<Integer>;
begin
  Result :=
    procedure(AUnit: Integer)
    begin
      AFrame.Events.OpenUnit(AUnit);
    end;
end;

function PathChangedHandler(AFrame: TArchFrame): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasArchFrameFill.Info(AFrame);
    end;
end;

procedure BuildOverview(AFrame: TArchFrame);
var
  mSheet: TTabSheet;
begin
  mSheet := NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabOverview);
  AFrame.Parts^.Info := NewLabel(AFrame, mSheet, alBottom);
  AFrame.Parts^.Info.EllipsisPosition := epEndEllipsis;
  TAtlasUiTheme.UseFontColor(AFrame.Parts^.Info, clGrayText);
  AFrame.Parts^.Info.Caption := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureMapHint);
  BuildAssignment(AFrame, mSheet);
  BuildMapBar(AFrame, mSheet);
  AFrame.Parts^.Map := TAtlasArchitectureMap.Create(AFrame.Frame);
  AFrame.Parts^.Map.Parent := mSheet;
  AFrame.Parts^.Map.Align := alClient;
  AFrame.Parts^.Map.OnSelect := MapSelectHandler(AFrame);
  AFrame.Parts^.Map.OnOpen := MapOpenHandler(AFrame);
  AFrame.Parts^.Map.State.OnPathChanged := PathChangedHandler(AFrame);
end;

procedure BuildCentral(AFrame: TArchFrame);
var
  mList: TListView;
begin
  mList := NewList(AFrame, NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabCentral));
  AFrame.Parts^.Central := mList;
  mList.ColumnClick := True;
  mList.OnColumnClick := AFrame.Events.CentralColumnClick;
  mList.OnDblClick := AFrame.Events.CentralDblClick;
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColUnit, cUnitWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColSubsystem, cSubsystemWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColDirect, cDirectWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColTotal, cTotalWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColUses, cUsesWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColRole, cRoleWidth);
end;

procedure BuildSubsystems(AFrame: TArchFrame);
var
  mSheet: TTabSheet;
  mButton: TButton;
begin
  mSheet := NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabSubsystems);
  // Fragezeichen mit der Erklärung, wie die Teilsysteme entstehen (#1368); nur mit Zuordnung vom Server.
  AFrame.Parts^.SubsystemsBar := NewBar(AFrame, mSheet);
  AFrame.Parts^.SubsystemsBar.Visible := False;
  mButton := NewButton(AFrame, AFrame.Parts^.SubsystemsBar, nil, TAtlasArchitectureTextId.ArchitectureExplainButton,
    cExplainButtonWidth, AFrame.Events.ExplainClick);
  mButton.Hint := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureExplainHint);
  mButton.ShowHint := True;
  AFrame.Parts^.ExplainButton := mButton;
  AFrame.Parts^.Explanation := NewLabel(AFrame, AFrame.Parts^.SubsystemsBar, alClient);
  AFrame.Parts^.Explanation.WordWrap := True; // window-ok: alClient, die Höhe kommt aus der Ausrichtung
  TAtlasUiTheme.UseFontColor(AFrame.Parts^.Explanation, clGrayText);
  AFrame.Parts^.Explanation.Caption := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureExplainHint);
  AFrame.Parts^.Subsystems := NewTree(AFrame, mSheet);
end;

procedure BuildCyclesAndCrossLinks(AFrame: TArchFrame);
var
  mList: TListView;
begin
  AFrame.Parts^.Cycles := NewTree(AFrame, NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabCycles));
  mList := NewList(AFrame, NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabCrossLinks));
  AFrame.Parts^.CrossLinks := mList;
  mList.OnDblClick := AFrame.Events.CrossDblClick;
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColFrom, cFromWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColTo, cToWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColSubsystem, cCrossSubsystemWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColReason, cReasonWidth);
  AddColumn(mList, TAtlasArchitectureTextId.ArchitectureColLocation, cLocationWidth);
end;

procedure BuildComparison(AFrame: TArchFrame);
var
  mSheet: TTabSheet;
  mButton: TButton;
begin
  mSheet := NewSheet(AFrame, TAtlasArchitectureTextId.ArchitectureTabComparison);
  AFrame.Parts^.CompareBar := NewBar(AFrame, mSheet);
  mButton := NewButton(AFrame, AFrame.Parts^.CompareBar, nil, TAtlasArchitectureTextId.ArchitectureClearComparison,
    cClearComparisonWidth, AFrame.Events.ClearCompareClick);
  mButton.Align := alRight;
  mButton.Enabled := False;
  AFrame.Parts^.ClearCompare := mButton;
  AFrame.Parts^.CompareInfo := NewLabel(AFrame, AFrame.Parts^.CompareBar, alClient);
  AFrame.Parts^.CompareInfo.Layout := tlCenter;
  AFrame.Parts^.CompareInfo.EllipsisPosition := epEndEllipsis;
  AFrame.Parts^.CompareInfo.Caption := TAtlasArchitectureStrings.Text(
    TAtlasArchitectureTextId.ArchitectureNoComparison);
  AFrame.Parts^.Comparison := NewTree(AFrame, mSheet);
end;

{ Leiste anpassen }

procedure ArchitectureClearFilter(AFrame: TArchFrame; const AId: string);
begin
  AFrame.State^.Bars.SetOnHide(AId,
    procedure
    begin
      AFrame.Parts^.Filter.Text := '';
    end);
end;

/// <summary>Leiste anpassen (#3546): obere Leiste, Leiste der Übersicht und Statuszeile.</summary>
procedure CustomizeBar(AFrame: TArchFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame.Frame, 'analysis.architecture');
  AFrame.State^.Bars := mBars;
  mBars.AddControl('refresh', AFrame.Parts^.Refresh);
  mBars.AddControl('saveReport', AFrame.Parts^.Save);
  mBars.AddControl('saveState', AFrame.Parts^.SaveState);
  mBars.AddControl('compare', AFrame.Parts^.Compare);
  mBars.EndGroup;
  mBars.Add('scope', TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeCaption),
    [AFrame.Parts^.Scope]);
  mBars.AddControl('libraryUnits', AFrame.Parts^.LibraryUnits);
  mBars.Add('resolution', AFrame.Parts^.ResolutionCaption.Caption,
    [AFrame.Parts^.ResolutionCaption, AFrame.Parts^.Resolution, AFrame.Parts^.ResolutionInfo]);
  mBars.SetAvailable('resolution',
    function: Boolean
    begin
      Result := AFrame.State^.ShowResolution;
    end);
  mBars.Add('filter', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AFrame.Parts^.Filter.Parent]);
  ArchitectureClearFilter(AFrame, 'filter');
  mBars.EndGroup;
  mBars.AddControl('fit', AFrame.Parts^.Fit);
  mBars.AddControl('names', AFrame.Parts^.Names);
  mBars.AddControl('implementationUses', AFrame.Parts^.ImplementationUses);
  mBars.AddControl('markCycles', AFrame.Parts^.MarkCycles);
  mBars.AddControl('changes', AFrame.Parts^.Changes);
  mBars.AddControl('subsystems', AFrame.Parts^.SubsystemsButton);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.Parts^.Status]);
  mBars.AddBars([AFrame.Parts^.Top, AFrame.Parts^.MapBar]);
  mBars.AttachMenu(AFrame.Parts^.Status);
  mBars.AttachMenu(AFrame.Parts^.Pages);
  mBars.Load;
end;

{ TAtlasArchFrameBuild }

class procedure TAtlasArchFrameBuild.Build(AFrame: TAtlasArchFrameData);
begin
  BuildTop(AFrame);
  BuildResolution(AFrame);
  BuildFilterAndStatus(AFrame);
  BuildOverview(AFrame);
  BuildCentral(AFrame);
  BuildSubsystems(AFrame);
  BuildCyclesAndCrossLinks(AFrame);
  BuildComparison(AFrame);
  CustomizeBar(AFrame);
end;

end.
