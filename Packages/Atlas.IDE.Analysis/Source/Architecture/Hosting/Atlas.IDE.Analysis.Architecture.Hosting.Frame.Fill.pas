unit Atlas.IDE.Analysis.Architecture.Hosting.Frame.Fill;

// Füllen des Frames „Atlas-Architektur“ (#1118, #3096): Umfang, Tabellen,
// Bäume (Teilsysteme, Zyklen, Querverbindungen, Vergleich) nach Filter und
// Sortierung, Statuszeile, Angaben zur gewählten Unit, Zuordnung (#1368) und
// die Angabe neben dem Regler „Feinheit“. Listen und Bäume brauchen ein
// Fenster; ohne bleibt es beim nächsten Füllen.

interface

uses
  Vcl.ComCtrls,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Data;

type
  /// <summary>Füllt die Steuerelemente des Frames aus seinem Stand.</summary>
  TAtlasArchFrameFill = class abstract
  public
    /// <summary>Auswahl des Umfangs nach State.ScopeValue.</summary>
    class procedure Scope(AFrame: TAtlasArchFrameData); static;
    /// <summary>Karte, Listen, Statuszeile und Menü „Teilsysteme ▾“.</summary>
    class procedure All(AFrame: TAtlasArchFrameData); static;
    /// <summary>Tabelle „Zentrale Units“ nach Filter und Sortierung.</summary>
    class procedure Central(AFrame: TAtlasArchFrameData); static;
    /// <summary>Alle Listen und Bäume nach dem Filter.</summary>
    class procedure Lists(AFrame: TAtlasArchFrameData); static;
    class procedure Status(AFrame: TAtlasArchFrameData); static;
    /// <summary>Angaben und Zuordnung der gewählten Unit.</summary>
    class procedure Info(AFrame: TAtlasArchFrameData); static;
    /// <summary>Angabe neben dem Regler „Feinheit“ für AValue.</summary>
    class procedure ResolutionInfo(AFrame: TAtlasArchFrameData; AValue: Double); static;
    /// <summary>Knoten eines Baums, eingerückt nach Ebene.</summary>
    class function TreeText(ATree: TTreeView): TArray<string>; static;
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
  Atlas.Vcl.Controls.BarCustomizer;

const
  /// <summary>Teilsysteme bzw. Abschnitte des Vergleichs bis zu so vielen Einträgen aufgeklappt, größere zu.</summary>
  cExpandedMembers = 12;
  cExpandedChanges = 20;
  /// <summary>Feld der Zuordnung: Rand neben der Bildlaufleiste und Mindestbreite bei 96 dpi, höchstens dieser
  /// Anteil der Seite in Prozent.</summary>
  cAssignmentMargin = 8;
  cAssignmentMinWidth = 120;
  cAssignmentMaxPercent = 40;
  /// <summary>Unterer Teil der Index-Generation: Zahl der Änderungen; der obere kennzeichnet nur den Index.
  /// </summary>
  cChangeCountMask = $7FFFFFFF;

type
  TArchFrame = TAtlasArchFrameData;
  TArchTexts = TAtlasArchitectureTexts;

procedure UpdateResolutionInfo(AFrame: TArchFrame; AValue: Double);
var
  mText: string;
begin
  mText := TAtlasArchResolution.Text(AValue, FormatSettings);
  if AFrame.State^.HasModel and TAtlasArchResolution.Same(AFrame.State^.Model.Resolution, AValue) then
  begin
    AFrame.Parts^.ResolutionInfo.Caption := TAtlasArchitectureStrings.Fmt(
      TAtlasArchitectureTextId.ArchitectureResolutionInfo,
      [mText, AFrame.State^.Model.SubsystemCount]);
  end
  else
  begin
    AFrame.Parts^.ResolutionInfo.Caption := TAtlasArchitectureStrings.Fmt(
      TAtlasArchitectureTextId.ArchitectureResolutionValue, [mText]);
  end;
end;

function CanFill(AControl: TWinControl): Boolean;
begin
  Result := AControl.HandleAllocated or (GetParentForm(AControl) <> nil);
end;

procedure FillScope(AFrame: TArchFrame);
var
  mScope: TComboBox;
begin
  mScope := AFrame.Parts^.Scope;
  if not CanFill(mScope) then
  begin
    Exit;
  end;
  AFrame.State^.Updating := True;
  try
    mScope.Items.BeginUpdate;
    try
      mScope.Items.Clear;
      mScope.Items.Add(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeGroup));
      mScope.Items.Add(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeProject));
    finally
      mScope.Items.EndUpdate;
    end;
    mScope.ItemIndex := Ord(AFrame.State^.ScopeValue = cScopeValues[1]);
  finally
    AFrame.State^.Updating := False;
  end;
end;

function AddLink(AFrame: TArchFrame; const ALink: TAtlasArchLink): Integer;
begin
  AFrame.State^.Links := AFrame.State^.Links + [ALink];
  Result := Length(AFrame.State^.Links);
end;

function Matches(AFrame: TArchFrame; AUnit: Integer): Boolean;
begin
  Result := AFrame.State^.Model.Matches(AUnit, AFrame.Parts^.Filter.Text);
end;

procedure FillCentral(AFrame: TArchFrame);
var
  mShown: TArray<Integer>;
  mMember, mColumn: Integer;
  mItem: TListItem;
  mData: TAtlasArchUnit;
begin
  if not CanFill(AFrame.Parts^.Central) then
  begin
    Exit;
  end;
  mShown := nil;
  for mMember in AFrame.State^.Model.Central do
  begin
    if Matches(AFrame, mMember) then
    begin
      mShown := mShown + [mMember];
    end;
  end;
  AFrame.State^.CentralRows := AFrame.State^.Model.Sorted(mShown, AFrame.State^.Sort.Column,
    AFrame.State^.Sort.Descending);
  AFrame.Parts^.Central.Items.BeginUpdate;
  try
    AFrame.Parts^.Central.Items.Clear;
    for mMember in AFrame.State^.CentralRows do
    begin
      mData := AFrame.State^.Model.Units[mMember];
      mItem := AFrame.Parts^.Central.Items.Add;
      mItem.Caption := mData.Name;
      mItem.SubItems.Add(AFrame.State^.Model.SubsystemName(mData.Subsystem));
      mItem.SubItems.Add(IntToStr(mData.Direct));
      mItem.SubItems.Add(IntToStr(mData.Total));
      mItem.SubItems.Add(IntToStr(mData.Uses_));
      mItem.SubItems.Add(TArchTexts.RoleCaption(mData.Role));
    end;
  finally
    AFrame.Parts^.Central.Items.EndUpdate;
  end;
  // Pfeil im Kopf wie bei den übrigen Listen (#3878); sortiert wird im Modell.
  for mColumn := 0 to High(cCentralColumns) do
  begin
    if cCentralColumns[mColumn] = AFrame.State^.Sort.Column then
    begin
      (AFrame.Parts^.Central as TAtlasListView).MarkSorted(mColumn, AFrame.State^.Sort.Descending);
    end;
  end;
end;

/// <summary>Units des Teilsystems, die der Filter durchlässt.</summary>
function FilteredMembers(AFrame: TArchFrame; ASubsystem: Integer): TArray<Integer>;
var
  mMember: Integer;
begin
  Result := nil;
  for mMember in AFrame.State^.Model.Subsystems[ASubsystem].Units do
  begin
    if Matches(AFrame, mMember) then
    begin
      Result := Result + [mMember];
    end;
  end;
end;

procedure AddSubsystemGroup(AFrame: TArchFrame; ASubsystem: Integer; const AMembers: TArray<Integer>);
var
  mItems: TTreeNodes;
  mGroup: TTreeNode;
  mLine: string;
  mMember: Integer;
  mSubsystem: TAtlasArchSubsystem;
begin
  mItems := AFrame.Parts^.Subsystems.Items;
  mSubsystem := AFrame.State^.Model.Subsystems[ASubsystem];
  mLine := TArchTexts.SubsystemCaption(AFrame.State^.Model, ASubsystem);
  if mSubsystem.Parent <> '' then
  begin
    mLine := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureSubsystemPart,
      [mLine, mSubsystem.Parent]);
  end;
  mGroup := mItems.Add(nil, mLine);
  mGroup.Data := nil;
  // Regel des Fundaments (#1365) als erste Zeile.
  if mSubsystem.Foundation then
  begin
    mItems.AddChild(mGroup,
      TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureFoundationRule)).Data := nil;
  end;
  for mMember in AFrame.State^.Model.Sorted(AMembers, TAtlasArchColumn.Total, True) do
  begin
    // Unit: negative Zahl (−1 − Nummer), uses-Eintrag: positive (Nummer in Links + 1).
    mItems.AddChild(mGroup, TArchTexts.MemberLine(AFrame.State^.Model, mMember)).Data :=
      Pointer(NativeInt(-1 - mMember));
  end;
  // Kleine Teilsysteme aufgeklappt, große zu.
  mGroup.Expanded := Length(AMembers) <= cExpandedMembers;
end;

procedure FillSubsystems(AFrame: TArchFrame);
var
  mIndex: Integer;
  mMembers: TArray<Integer>;
begin
  if not CanFill(AFrame.Parts^.Subsystems) then
  begin
    Exit;
  end;
  AFrame.Parts^.Subsystems.Items.BeginUpdate;
  try
    AFrame.Parts^.Subsystems.Items.Clear;
    // Teile eines nachgeteilten Teilsystems (#1364) beieinander.
    for mIndex in AFrame.State^.Model.LegendOrder do
    begin
      mMembers := FilteredMembers(AFrame, mIndex);
      if Length(mMembers) > 0 then
      begin
        AddSubsystemGroup(AFrame, mIndex, mMembers);
      end;
    end;
  finally
    AFrame.Parts^.Subsystems.Items.EndUpdate;
  end;
end;

function CycleShown(AFrame: TArchFrame; const ACycle: TAtlasArchCycle): Boolean;
var
  mMember: Integer;
begin
  Result := False;
  for mMember in ACycle.Units do
  begin
    Result := Result or Matches(AFrame, mMember);
  end;
end;

procedure AddCycle(AFrame: TArchFrame; const ACycle: TAtlasArchCycle);
var
  mItems: TTreeNodes;
  mGroup: TTreeNode;
  mLink: TAtlasArchLink;
begin
  mItems := AFrame.Parts^.Cycles.Items;
  mGroup := mItems.Add(nil, TArchTexts.CycleTitle(ACycle) + ': ' + AFrame.State^.Model.CyclePath(ACycle));
  mGroup.Data := nil;
  for mLink in ACycle.Edges do
  begin
    mItems.AddChild(mGroup, TArchTexts.LinkCaption(AFrame.State^.Model, mLink)).Data :=
      Pointer(NativeInt(AddLink(AFrame, mLink)));
  end;
  mGroup.Expanded := True;
end;

procedure FillCycles(AFrame: TArchFrame);
var
  mCycle: TAtlasArchCycle;
begin
  if not CanFill(AFrame.Parts^.Cycles) then
  begin
    Exit;
  end;
  AFrame.Parts^.Cycles.Items.BeginUpdate;
  try
    AFrame.Parts^.Cycles.Items.Clear;
    for mCycle in AFrame.State^.Model.Cycles do
    begin
      if CycleShown(AFrame, mCycle) then
      begin
        AddCycle(AFrame, mCycle);
      end;
    end;
  finally
    AFrame.Parts^.Cycles.Items.EndUpdate;
  end;
end;

procedure AddCrossItem(AFrame: TArchFrame; const ALink: TAtlasArchLink);
var
  mItem: TListItem;
  mReason: string;
  mModel: TAtlasArchitectureModel;
begin
  mModel := AFrame.State^.Model;
  if ALink.Reason = 'rare' then
  begin
    mReason := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureReasonRare);
  end
  else
  begin
    mReason := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureReasonAgainst);
  end;
  mItem := AFrame.Parts^.CrossLinks.Items.Add;
  mItem.Caption := TArchTexts.UnitCaption(mModel, ALink.Source);
  mItem.SubItems.Add(TArchTexts.UnitCaption(mModel, ALink.Target));
  mItem.SubItems.Add(mModel.SubsystemName(ALink.FromSubsystem) + ' → ' + mModel.SubsystemName(ALink.ToSubsystem));
  mItem.SubItems.Add(Format('%s (%d:%d)', [mReason, ALink.Forward, ALink.Backward]));
  mItem.SubItems.Add(TArchTexts.LocationCaption(ALink));
end;

procedure FillCrossLinks(AFrame: TArchFrame);
var
  mIndex: Integer;
  mLink: TAtlasArchLink;
begin
  if not CanFill(AFrame.Parts^.CrossLinks) then
  begin
    Exit;
  end;
  AFrame.State^.CrossRows := nil;
  AFrame.Parts^.CrossLinks.Items.BeginUpdate;
  try
    AFrame.Parts^.CrossLinks.Items.Clear;
    for mIndex := 0 to High(AFrame.State^.Model.CrossLinks) do
    begin
      mLink := AFrame.State^.Model.CrossLinks[mIndex];
      if Matches(AFrame, mLink.Source) or Matches(AFrame, mLink.Target) then
      begin
        AFrame.State^.CrossRows := AFrame.State^.CrossRows + [mIndex];
        AddCrossItem(AFrame, mLink);
      end;
    end;
  finally
    AFrame.Parts^.CrossLinks.Items.EndUpdate;
  end;
end;

/// <summary>Der Filter wirkt wie in den anderen Listen auf die Namen; entfernte Units zählen mit ihrem Namen.
/// </summary>
function ChangeShown(AFrame: TArchFrame; const AChange: TAtlasArchChange): Boolean;
var
  mFilter: string;
begin
  mFilter := LowerCase(Trim(AFrame.Parts^.Filter.Text));
  Result := (mFilter = '') or (Pos(mFilter, LowerCase(AChange.Text)) > 0) or Matches(AFrame, AChange.Unit_);
end;

procedure AddChangeSection(AFrame: TArchFrame; const ASection: TAtlasArchChangeSection);
const
  cTitles: array[TAtlasArchChangeKind] of TAtlasArchitectureTextId = (
    TAtlasArchitectureTextId.ArchitectureChangeNewCycles,
    TAtlasArchitectureTextId.ArchitectureChangeRemovedCycles, TAtlasArchitectureTextId.ArchitectureChangeNewCrossLinks,
    TAtlasArchitectureTextId.ArchitectureChangeRemovedCrossLinks, TAtlasArchitectureTextId.ArchitectureChangeNewEdges,
    TAtlasArchitectureTextId.ArchitectureChangeRemovedEdges, TAtlasArchitectureTextId.ArchitectureChangeMoves,
    TAtlasArchitectureTextId.ArchitectureChangeGrowth, TAtlasArchitectureTextId.ArchitectureChangeNewUnits,
    TAtlasArchitectureTextId.ArchitectureChangeRemovedUnits);
var
  mShown: TArray<TAtlasArchChange>;
  mChange: TAtlasArchChange;
  mGroup: TTreeNode;
  mItems: TTreeNodes;
begin
  mShown := nil;
  for mChange in ASection.Items do
  begin
    if ChangeShown(AFrame, mChange) then
    begin
      mShown := mShown + [mChange];
    end;
  end;
  if Length(mShown) = 0 then
  begin
    Exit;
  end;
  mItems := AFrame.Parts^.Comparison.Items;
  mGroup := mItems.Add(nil, TAtlasArchitectureStrings.Fmt(cTitles[ASection.Kind], [Length(mShown)]));
  mGroup.Data := nil;
  for mChange in mShown do
  begin
    // Wie im Baum der Teilsysteme: Unit als −1 − Nummer; entfernte Units haben keine (Data = nil).
    mItems.AddChild(mGroup, TArchTexts.ChangeCaption(ASection.Kind, mChange)).Data :=
      Pointer(NativeInt(-1 - Max(-1, mChange.Unit_)));
  end;
  mGroup.Expanded := Length(mShown) <= cExpandedChanges;
end;

procedure FillComparisonTree(AFrame: TArchFrame);
var
  mComparison: TAtlasArchComparison;
  mSection: TAtlasArchChangeSection;
  mItems: TTreeNodes;
begin
  mComparison := AFrame.State^.Model.Comparison;
  mItems := AFrame.Parts^.Comparison.Items;
  mItems.BeginUpdate;
  try
    mItems.Clear;
    if mComparison.Present and (mComparison.Count = 0) then
    begin
      mItems.Add(nil, TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoChanges)).Data := nil;
    end
    else if mComparison.Present then
    begin
      for mSection in mComparison.Sections do
      begin
        AddChangeSection(AFrame, mSection);
      end;
    end;
  finally
    mItems.EndUpdate;
  end;
end;

procedure FillComparison(AFrame: TArchFrame);
var
  mComparison: TAtlasArchComparison;
begin
  mComparison := AFrame.State^.Model.Comparison;
  AFrame.Parts^.Changes.Enabled := mComparison.Present;
  AFrame.Parts^.Map.State.SetFlag(TAtlasArchMapFlag.ShowChanges, AFrame.Parts^.Changes.Checked);
  AFrame.Parts^.ClearCompare.Enabled := AFrame.State^.HasModel and
    ((mComparison.Baseline <> '') or (mComparison.Error <> ''));
  AFrame.Parts^.CompareInfo.Caption := TArchTexts.ComparisonInfo(mComparison);
  AFrame.Parts^.CompareInfo.Hint := mComparison.Baseline;
  AFrame.Parts^.CompareInfo.ShowHint := mComparison.Baseline <> '';
  if CanFill(AFrame.Parts^.Comparison) then
  begin
    FillComparisonTree(AFrame);
  end;
end;

function StatusText(AFrame: TArchFrame): string;
var
  mModel: TAtlasArchitectureModel;
begin
  mModel := AFrame.State^.Model;
  if AFrame.State^.MessageText <> '' then
  begin
    Exit(AFrame.State^.MessageText);
  end;
  if not AFrame.State^.HasModel then
  begin
    Exit('');
  end;
  if Length(mModel.Units) = 0 then
  begin
    Exit(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureEmpty));
  end;
  // Index-Stand: Zahl der Änderungen; der obere Teil der Generation kennzeichnet nur den Index.
  Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureStatus, [Length(mModel.Units),
    Length(mModel.Subsystems), Length(mModel.Cycles), Length(mModel.CrossLinks),
    Integer(mModel.Generation and cChangeCountMask), mModel.DurationMs]) + TArchTexts.StatusNotes(mModel);
end;

procedure UpdateStatus(AFrame: TArchFrame);
begin
  AFrame.Parts^.Status.Caption := StatusText(AFrame);
  AFrame.Parts^.Save.Enabled := AFrame.State^.HasModel and (Length(AFrame.State^.Model.Units) > 0);
  AFrame.Parts^.SaveState.Enabled := AFrame.Parts^.Save.Enabled;
end;

procedure UpdateAssignment(AFrame: TArchFrame);
var
  mBitmap: Vcl.Graphics.TBitmap;
  mSize: TSize;
  mControls: TAtlasArchParts;
  mState: TAtlasArchitectureMapState;
begin
  mControls := AFrame.Parts^;
  mState := mControls.Map.State;
  // Steckbrief (#1368): nur mit gewählter Unit, ohne Weg und mit Zuordnung vom Server.
  if (mState.Path.From >= 0) or (Length(mState.Path.Route) > 0) or
    not TAtlasArchitectureAssignment.Available(AFrame.State^.Model, mState.Selected) then
  begin
    mControls.AssignmentSplit.Visible := False;
    mControls.AssignmentBox.Visible := False;
    Exit;
  end;
  // Messen ohne Fenster: auf einer Bitmap mit derselben Schrift.
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.Canvas.Font.Assign(AFrame.Frame.Font);
    mSize := TAtlasArchitectureAssignment.Measure(mBitmap.Canvas, AFrame.State^.Model, mState.Selected,
      AFrame.Frame.CurrentPPI);
  finally
    mBitmap.Free;
  end;
  mControls.Assignment.SetBounds(0, 0, mSize.cx + 1, mSize.cy + 1);
  if not mControls.AssignmentBox.Visible then
  begin
    // Breite nach dem Inhalt (Platz für die Bildlaufleiste), höchstens cAssignmentMaxPercent der Seite; danach gilt
    // die Ziehleiste.
    mControls.AssignmentBox.Width := Min(
      mSize.cx + GetSystemMetrics(SM_CXVSCROLL) + AFrame.Frame.ScaleValue(cAssignmentMargin),
      Max(AFrame.Frame.ScaleValue(cAssignmentMinWidth),
        mControls.AssignmentBox.Parent.Width * cAssignmentMaxPercent div 100));
    mControls.AssignmentBox.Visible := True;
    mControls.AssignmentSplit.Left := mControls.AssignmentBox.Left + mControls.AssignmentBox.Width + 1;
    mControls.AssignmentSplit.Visible := True;
  end;
  mControls.AssignmentBox.VertScrollBar.Position := 0;
  mControls.Assignment.Invalidate;
end;

/// <summary>Zeile unter der Karte: fester Weg (#1117), Weg nach Umschalt+Klick, gewählte Unit oder Hinweis.
/// </summary>
function InfoText(AFrame: TArchFrame): string;
var
  mModel: TAtlasArchitectureModel;
  mPath: TAtlasArchitectureMapPath;
  mItem: TAtlasArchUnit;
begin
  mModel := AFrame.State^.Model;
  mPath := AFrame.Parts^.Map.State.Path;
  if Length(mPath.Route) > 0 then
  begin
    Exit(TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureRoute, [Length(mPath.Route),
      mModel.RouteText(mPath.Route)]));
  end;
  if (mPath.From >= 0) and mPath.Found then
  begin
    Exit(TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitecturePath, [Length(mPath.Edges),
      mModel.PathText(mPath.From, mPath.Edges)]));
  end;
  if mPath.From >= 0 then
  begin
    Exit(TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureNoPath,
      [TArchTexts.UnitCaption(mModel, mPath.From), TArchTexts.UnitCaption(mModel, mPath.To_)]));
  end;
  Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureMapHint);
  if (AFrame.Parts^.Map.State.Selected >= 0) and (AFrame.Parts^.Map.State.Selected <= High(mModel.Units)) then
  begin
    mItem := mModel.Units[AFrame.Parts^.Map.State.Selected];
    Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureUnitInfo, [mItem.Name,
      mModel.SubsystemName(mItem.Subsystem), mItem.Direct, mItem.Total, mItem.Uses_]);
  end;
end;

procedure UpdateInfo(AFrame: TArchFrame);
begin
  UpdateAssignment(AFrame);
  AFrame.Parts^.Info.Caption := InfoText(AFrame);
end;

/// <summary>Listen und Bäume nach Daten und Filter neu füllen.</summary>
procedure FillLists(AFrame: TArchFrame);
begin
  FillCentral(AFrame);
  FillSubsystems(AFrame);
  AFrame.State^.Links := nil;
  FillCycles(AFrame);
  FillCrossLinks(AFrame);
  FillComparison(AFrame);
end;

procedure FillAll(AFrame: TArchFrame);
begin
  AFrame.Parts^.SubsystemsBar.Visible := AFrame.State^.Model.HasAssignment;
  AFrame.Parts^.Explanation.Caption := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureExplainHint);
  FillLists(AFrame);
  UpdateStatus(AFrame);
  UpdateInfo(AFrame);
end;

{ Text der Listen }

/// <summary>Überschrift der Teile eines nachgeteilten Teilsystems (#1364), nicht wählbar.</summary>

function NodesText(ATree: TTreeView): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ATree.Items.Count - 1 do
  begin
    Result := Result + [StringOfChar(' ', 2 * ATree.Items[mIndex].Level) + ATree.Items[mIndex].Text];
  end;
end;

{ TAtlasArchFrameFill }

class procedure TAtlasArchFrameFill.Scope(AFrame: TAtlasArchFrameData);
begin
  FillScope(AFrame);
end;

class procedure TAtlasArchFrameFill.All(AFrame: TAtlasArchFrameData);
begin
  FillAll(AFrame);
end;

class procedure TAtlasArchFrameFill.Central(AFrame: TAtlasArchFrameData);
begin
  FillCentral(AFrame);
end;

class procedure TAtlasArchFrameFill.Lists(AFrame: TAtlasArchFrameData);
begin
  FillLists(AFrame);
end;

class procedure TAtlasArchFrameFill.Status(AFrame: TAtlasArchFrameData);
begin
  UpdateStatus(AFrame);
end;

class procedure TAtlasArchFrameFill.Info(AFrame: TAtlasArchFrameData);
begin
  UpdateInfo(AFrame);
end;

class procedure TAtlasArchFrameFill.ResolutionInfo(AFrame: TAtlasArchFrameData; AValue: Double);
begin
  UpdateResolutionInfo(AFrame, AValue);
end;

class function TAtlasArchFrameFill.TreeText(ATree: TTreeView): TArray<string>;
begin
  Result := NodesText(ATree);
end;

end.
