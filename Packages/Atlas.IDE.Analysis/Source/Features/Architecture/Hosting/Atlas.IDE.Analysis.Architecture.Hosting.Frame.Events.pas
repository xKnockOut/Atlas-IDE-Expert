/// <summary>Ereignisse des Frames „Atlas-Architektur“: Knöpfe, Umfang, Filter, Karte, Sortieren, Öffnen und Menü
/// „Teilsysteme“.</summary>
/// <remarks>
/// Ereignisse des Frames „Atlas-Architektur“ (#1118, #3096): Knöpfe,
/// Umfang, Filter, Schalter der Karte, Sortieren, Doppelklick und Enter
/// (OpenUnit, OpenLink), die Zuordnung (#1368) und das Menü „Teilsysteme ▾“
/// (#1364, #1367). Bind hängt die Methoden in TAtlasArchFrameData.Events ein;
/// der Aufbau setzt sie an die Steuerelemente.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Frame.Events;

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Data;

type
  /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
  TAtlasArchFrameEvents = class(TComponent)
  private
    FData: TAtlasArchFrameData;
    /// <summary>Fügt dem Menü „Teilsysteme ▾“ einen Eintrag für die Familie AFamily (nachgeteiltes Teilsystem) mit
    /// Anzahl der Teile hinzu.</summary>
    procedure AddFamilyItem(const AFamily: string);
    procedure AddSubsystemItems;
    /// <summary>Hängt die Befehle unter die Teilsysteme im Menü: Fundament-Kanten, alle zeigen, Teilsysteme neu
    /// benennen.</summary>
    procedure AddMenuCommands;
      /// <summary>„Neu berechnen“: ruft OnRefresh.</summary>
      procedure RefreshClick(Sender: TObject);
    /// <summary>„Bericht speichern …“: fragt nach einer HTML-Datei und reicht sie an OnSave.</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>„Stand speichern …“: fragt nach einer JSON-Datei und reicht sie an OnSaveState.</summary>
    procedure SaveStateClick(Sender: TObject);
    /// <summary>„Vergleichen mit …“: fragt nach einem gespeicherten Stand und reicht ihn an OnCompare.</summary>
    procedure CompareClick(Sender: TObject);
    /// <summary>Vergleich aufheben: ruft OnClearComparison.</summary>
    procedure ClearCompareClick(Sender: TObject);
    /// <summary>Umfang gewechselt: merkt den Wert und meldet ihn (nicht während des Füllens).</summary>
    procedure ScopeChange(Sender: TObject);
    /// <summary>„Bibliotheks-Units“ umgeschaltet: merkt den Wert und meldet ihn an OnLibraryChanged (nicht während des
    /// Füllens).</summary>
    procedure LibraryClick(Sender: TObject);
    /// <summary>Filter geändert: gibt ihn an die Karte und füllt die Listen neu.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>„Einpassen“: passt die Karte in den sichtbaren Bereich ein.</summary>
    procedure FitClick(Sender: TObject);
    /// <summary>Schalter der Karte; Tag des Kästchens = Ord(TAtlasArchMapFlag).</summary>
    procedure FlagClick(Sender: TObject);
    /// <summary>Knopf „Teilsysteme ▾“: füllt das Menü und öffnet es unter dem Knopf.</summary>
    procedure SubsystemsClick(Sender: TObject);
    /// <summary>Menüeintrag eines Teilsystems: blendet es auf der Karte ein bzw. aus und aktualisiert die
    /// Angaben.</summary>
    procedure SubsystemItemClick(Sender: TObject);
    /// <summary>Schalter „Kanten zum Fundament“ im Menü umschalten.</summary>
    procedure FoundationEdgesClick(Sender: TObject);
    /// <summary>„Alle Teilsysteme zeigen“: blendet alle wieder ein und aktualisiert die Angaben.</summary>
    procedure ShowAllClick(Sender: TObject);
    /// <summary>„Teilsysteme neu benennen“: ruft OnRenameSubsystems.</summary>
    procedure RenameSubsystemsClick(Sender: TObject);
    /// <summary>Klick auf eine Spalte der Tabelle „Zentrale Units“: sortiert danach, ein zweiter Klick kehrt die
    /// Richtung um.</summary>
    procedure CentralColumnClick(Sender: TObject; Column: TListColumn);
    /// <summary>Doppelklick in „Zentrale Units“: öffnet die gewählte Unit.</summary>
    procedure CentralDblClick(Sender: TObject);
    /// <summary>Doppelklick in „Querverbindungen“: springt an die Fundstelle der gewählten Kante.</summary>
    procedure CrossDblClick(Sender: TObject);
    /// <summary>Doppelklick in einem Baum: öffnet die Unit bzw. Kante des gewählten Knotens.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Enter in einer Tabelle wirkt wie ein Doppelklick.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Enter in einem Baum wirkt wie ein Doppelklick.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichnet die Zuordnung der gewählten Unit in die Zeichenfläche des Steckbriefs.</summary>
    procedure AssignmentPaint(Sender: TObject);
    /// <summary>Knopf „?“: schaltet zwischen Hinweis und Erklärung der Teilsysteme um.</summary>
    procedure ExplainClick(Sender: TObject);
  public
    /// <summary>Erzeugt die Ereignisse für den Stand AData; AOwner gibt sie frei.</summary>
    constructor Create(AOwner: TComponent; AData: TAtlasArchFrameData); reintroduce;
    /// <summary>Ereignisse in AData.Events eintragen (vor dem Aufbau).</summary>
    procedure Bind;
    /// <summary>Unit öffnen (OnOpenUnit mit absolutem Pfad; mit Strg OnUnitRelations).</summary>
    procedure OpenUnit(AUnit: Integer);
    /// <summary>uses-Eintrag öffnen (OnOpenLocation), ohne Fundstelle die Unit, in der er steht.</summary>
    procedure OpenLink(const ALink: TAtlasArchLink);
    /// <summary>Menü „Teilsysteme ▾“ neu aufbauen.</summary>
    procedure FillSubsystemsMenu;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.Types,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.IDE.Analysis.Architecture.Hosting.Map,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.IDE.Analysis.Architecture.Hosting.MapState,
  Atlas.IDE.Analysis.Architecture.Hosting.Assignment,
  Atlas.IDE.Analysis.Architecture.Hosting.Captions,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.IDE.Analysis.Architecture.Hosting.FileDialogs,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Fill;

type
  TArchTexts = TAtlasArchitectureTexts;

{ Menü „Teilsysteme ▾“ }

/// <summary>Überschrift der Teile eines nachgeteilten Teilsystems (#1364), nicht wählbar.</summary>
procedure TAtlasArchFrameEvents.AddFamilyItem(const AFamily: string);
var
  mParts, mIndex: Integer;
begin
  mParts := 0;
  for mIndex := 0 to High(FData.State^.Model.Subsystems) do
  begin
    if SameText(FData.State^.Model.Subsystems[mIndex].Parent, AFamily) then
    begin
      Inc(mParts);
    end;
  end;
  TAtlasMenus.Add(FData.Parts^.SubsystemsMenu,
    TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureSubsystemFamily, [AFamily, mParts]), -1,
    nil).Enabled := False;
end;

/// <summary>Wie die Legende der HTML-Karte: die Teile eines nachgeteilten Teilsystems (#1364) eingerückt unter
/// seinem Namen.</summary>
procedure TAtlasArchFrameEvents.AddSubsystemItems;
var
  mIndex: Integer;
  mFamily, mParent, mCaption: string;
begin
  mFamily := '';
  for mIndex in FData.State^.Model.LegendOrder do
  begin
    mCaption := TArchTexts.SubsystemCaption(FData.State^.Model, mIndex);
    mParent := FData.State^.Model.Subsystems[mIndex].Parent;
    if (mParent <> '') and not SameText(mParent, mFamily) then
    begin
      AddFamilyItem(mParent);
    end;
    if mParent <> '' then
    begin
      mCaption := '      ' + mCaption;
    end;
    mFamily := mParent;
    TAtlasMenus.Add(FData.Parts^.SubsystemsMenu, mCaption, mIndex, SubsystemItemClick).Checked :=
      FData.Parts^.Map.State.SubsystemVisible[mIndex];
  end;
end;

procedure TAtlasArchFrameEvents.AddMenuCommands;
var
  mMenu: TPopupMenu;
begin
  mMenu := FData.Parts^.SubsystemsMenu;
  mMenu.Items.NewBottomLine;
  // Kanten zum Fundament (#1365) ein- und ausblenden.
  if FData.State^.Model.HasFoundation then
  begin
    TAtlasMenus.Add(mMenu, TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureFoundationEdges), -1,
      FoundationEdgesClick).Checked := FData.Parts^.Map.State.Has(TAtlasArchMapFlag.ShowFoundationEdges);
  end;
  TAtlasMenus.Add(mMenu, TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureShowAll), 0,
    ShowAllClick);
  // Farben und Namen neu vergeben (#1367), nur wenn der Dienst es anbietet.
  if Assigned(FData.Handlers^.OnRenameSubsystems) then
  begin
    TAtlasMenus.Add(mMenu, TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureRenameSubsystems), -1,
      RenameSubsystemsClick).Hint := TAtlasArchitectureStrings.Text(
        TAtlasArchitectureTextId.ArchitectureRenameHint);
  end;
end;



{ TAtlasArchFrameEvents }

constructor TAtlasArchFrameEvents.Create(AOwner: TComponent; AData: TAtlasArchFrameData);
begin
  inherited Create(AOwner);
  FData := AData;
end;

procedure TAtlasArchFrameEvents.RefreshClick(Sender: TObject);
begin
  TAtlasCalls.Call(FData.Handlers^.OnRefresh);
end;

procedure TAtlasArchFrameEvents.SaveClick(Sender: TObject);
var
  mFileName: string;
begin
  if TAtlasArchFileDialogs.ChooseTarget(TAtlasArchitectureTextId.ArchitectureSaveFilter, 'html',
    FData.State^.Model.Title, mFileName) and
    Assigned(FData.Handlers^.OnSave) then
  begin
    FData.Handlers^.OnSave(mFileName);
  end;
end;

procedure TAtlasArchFrameEvents.SaveStateClick(Sender: TObject);
var
  mFileName: string;
begin
  if TAtlasArchFileDialogs.ChooseTarget(TAtlasArchitectureTextId.ArchitectureStateFilter, 'json',
    FData.State^.Model.Title, mFileName) and
    Assigned(FData.Handlers^.OnSaveState) then
  begin
    FData.Handlers^.OnSaveState(mFileName);
  end;
end;

procedure TAtlasArchFrameEvents.CompareClick(Sender: TObject);
var
  mFileName: string;
begin
  if TAtlasArchFileDialogs.ChooseBaseline(FData.State^.Model.Comparison.Baseline, mFileName) and
    Assigned(FData.Handlers^.OnCompare) then
  begin
    FData.Handlers^.OnCompare(mFileName);
  end;
end;

procedure TAtlasArchFrameEvents.ClearCompareClick(Sender: TObject);
begin
  TAtlasCalls.Call(FData.Handlers^.OnClearComparison);
end;

procedure TAtlasArchFrameEvents.ScopeChange(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FData.Parts^.Scope.ItemIndex;
  if FData.State^.Updating or (mIndex < 0) or (mIndex > High(cScopeValues)) then
  begin
    Exit;
  end;
  FData.State^.ScopeValue := cScopeValues[mIndex];
  if Assigned(FData.Handlers^.OnScopeChanged) then
  begin
    FData.Handlers^.OnScopeChanged(FData.State^.ScopeValue);
  end;
end;

procedure TAtlasArchFrameEvents.LibraryClick(Sender: TObject);
begin
  FData.State^.IncludeLibrary := FData.Parts^.LibraryUnits.Checked;
  if not FData.State^.Updating and Assigned(FData.Handlers^.OnLibraryChanged) then
  begin
    FData.Handlers^.OnLibraryChanged(FData.State^.IncludeLibrary);
  end;
end;

procedure TAtlasArchFrameEvents.FilterChange(Sender: TObject);
begin
  FData.Parts^.Map.State.Filter := FData.Parts^.Filter.Text;
  TAtlasArchFrameFill.Lists(FData);
end;

procedure TAtlasArchFrameEvents.FitClick(Sender: TObject);
begin
  FData.Parts^.Map.FitView;
end;

procedure TAtlasArchFrameEvents.FlagClick(Sender: TObject);
var
  mCheck: TCheckBox;
begin
  mCheck := Sender as TCheckBox;
  FData.Parts^.Map.State.SetFlag(TAtlasArchMapFlag(mCheck.Tag), mCheck.Checked);
end;

procedure TAtlasArchFrameEvents.SubsystemsClick(Sender: TObject);
var
  mPoint: TPoint;
  mButton: TButton;
begin
  FillSubsystemsMenu;
  mButton := FData.Parts^.SubsystemsButton;
  mPoint := mButton.ClientToScreen(System.Types.Point(0, mButton.Height));
  FData.Parts^.SubsystemsMenu.Popup(mPoint.X, mPoint.Y);
end;

procedure TAtlasArchFrameEvents.SubsystemItemClick(Sender: TObject);
var
  mItem: TMenuItem;
  mState: TAtlasArchitectureMapState;
begin
  mItem := Sender as TMenuItem;
  mState := FData.Parts^.Map.State;
  mState.SubsystemVisible[mItem.Tag] := not mState.SubsystemVisible[mItem.Tag];
  mItem.Checked := mState.SubsystemVisible[mItem.Tag];
  TAtlasArchFrameFill.Info(FData);
end;

procedure TAtlasArchFrameEvents.FoundationEdgesClick(Sender: TObject);
var
  mState: TAtlasArchitectureMapState;
begin
  mState := FData.Parts^.Map.State;
  mState.SetFlag(TAtlasArchMapFlag.ShowFoundationEdges, not mState.Has(TAtlasArchMapFlag.ShowFoundationEdges));
  (Sender as TMenuItem).Checked := mState.Has(TAtlasArchMapFlag.ShowFoundationEdges);
end;

procedure TAtlasArchFrameEvents.ShowAllClick(Sender: TObject);
begin
  FData.Parts^.Map.State.ShowAllSubsystems;
  TAtlasArchFrameFill.Info(FData);
end;

procedure TAtlasArchFrameEvents.RenameSubsystemsClick(Sender: TObject);
begin
  TAtlasCalls.Call(FData.Handlers^.OnRenameSubsystems);
end;

procedure TAtlasArchFrameEvents.CentralColumnClick(Sender: TObject; Column: TListColumn);
var
  mNext: TAtlasArchColumn;
begin
  if (Column.Index < 0) or (Column.Index > High(cCentralColumns)) then
  begin
    Exit;
  end;
  mNext := cCentralColumns[Column.Index];
  if mNext = FData.State^.Sort.Column then
  begin
    FData.State^.Sort.Descending := not FData.State^.Sort.Descending;
  end
  else
  begin
    FData.State^.Sort.Column := mNext;
    // Zahlen zuerst die größten, Text alphabetisch.
    FData.State^.Sort.Descending := mNext in [TAtlasArchColumn.Direct, TAtlasArchColumn.Total, TAtlasArchColumn.Uses_];
  end;
  TAtlasArchFrameFill.Central(FData);
end;

procedure TAtlasArchFrameEvents.CentralDblClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FData.Parts^.Central.ItemIndex;
  if (mIndex >= 0) and (mIndex <= High(FData.State^.CentralRows)) then
  begin
    OpenUnit(FData.State^.CentralRows[mIndex]);
  end;
end;

procedure TAtlasArchFrameEvents.CrossDblClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FData.Parts^.CrossLinks.ItemIndex;
  if (mIndex >= 0) and (mIndex <= High(FData.State^.CrossRows)) then
  begin
    OpenLink(FData.State^.Model.CrossLinks[FData.State^.CrossRows[mIndex]]);
  end;
end;

procedure TAtlasArchFrameEvents.TreeDblClick(Sender: TObject);
var
  mNode: TTreeNode;
  mValue: NativeInt;
begin
  mNode := nil;
  if Sender is TTreeView then
  begin
    mNode := TTreeView(Sender).Selected;
  end;
  if (mNode = nil) or (mNode.Data = nil) then
  begin
    Exit;
  end;
  // Unit: −1 − Nummer, uses-Eintrag: Nummer in Links + 1.
  mValue := NativeInt(mNode.Data);
  if mValue < 0 then
  begin
    OpenUnit(-1 - mValue);
  end
  else if mValue <= Length(FData.State^.Links) then
  begin
    OpenLink(FData.State^.Links[mValue - 1]);
  end;
end;

procedure TAtlasArchFrameEvents.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
  begin
    Exit;
  end;
  if Sender = FData.Parts^.Central then
  begin
    CentralDblClick(Sender);
  end
  else if Sender = FData.Parts^.CrossLinks then
  begin
    CrossDblClick(Sender);
  end;
  Key := 0;
end;

procedure TAtlasArchFrameEvents.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    TreeDblClick(Sender);
    Key := 0;
  end;
end;

procedure TAtlasArchFrameEvents.AssignmentPaint(Sender: TObject);
var
  mSize: TSize;
  mBox: TPaintBox;
  mSelected, mPpi: Integer;
begin
  mSelected := FData.Parts^.Map.State.Selected;
  if not TAtlasArchitectureAssignment.Available(FData.State^.Model, mSelected) then
  begin
    Exit;
  end;
  mBox := FData.Parts^.Assignment;
  mPpi := FData.Frame.CurrentPPI;
  mBox.Canvas.Font.Assign(FData.Frame.Font);
  mSize := TAtlasArchitectureAssignment.Measure(mBox.Canvas, FData.State^.Model, mSelected, mPpi);
  TAtlasArchitectureAssignment.Draw(mBox.Canvas, Rect(0, 0, Min(mSize.cx, mBox.Width), mSize.cy),
    FData.State^.Model, mSelected, mPpi, TAtlasUiTheme.WindowColors(FData.Frame));
end;

procedure TAtlasArchFrameEvents.ExplainClick(Sender: TObject);
var
  mHint: string;
begin
  // Erneut: wieder nur der kurze Hinweis.
  mHint := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureExplainHint);
  if FData.Parts^.Explanation.Caption = mHint then
  begin
    FData.Parts^.Explanation.Caption := TAtlasArchitectureAssignment.Explanation(FData.State^.Model);
  end
  else
  begin
    FData.Parts^.Explanation.Caption := mHint;
  end;
end;



procedure TAtlasArchFrameEvents.Bind;
var
  mEvents: TAtlasArchEventHandlers;
begin
  mEvents := Default(TAtlasArchEventHandlers);
  mEvents.AssignmentPaint := AssignmentPaint;
  mEvents.CentralColumnClick := CentralColumnClick;
  mEvents.CentralDblClick := CentralDblClick;
  mEvents.ClearCompareClick := ClearCompareClick;
  mEvents.CompareClick := CompareClick;
  mEvents.CrossDblClick := CrossDblClick;
  mEvents.ExplainClick := ExplainClick;
  mEvents.FilterChange := FilterChange;
  mEvents.FitClick := FitClick;
  mEvents.FlagClick := FlagClick;
  mEvents.LibraryClick := LibraryClick;
  mEvents.ListKeyDown := ListKeyDown;
  mEvents.RefreshClick := RefreshClick;
  mEvents.SaveClick := SaveClick;
  mEvents.SaveStateClick := SaveStateClick;
  mEvents.ScopeChange := ScopeChange;
  mEvents.SubsystemsClick := SubsystemsClick;
  mEvents.TreeDblClick := TreeDblClick;
  mEvents.TreeKeyDown := TreeKeyDown;
  mEvents.OpenUnit :=
    procedure(AUnit: Integer)
    begin
      OpenUnit(AUnit);
    end;
  FData.Events := mEvents;
end;

procedure TAtlasArchFrameEvents.OpenUnit(AUnit: Integer);
var
  mFileName: string;
begin
  if (AUnit < 0) or (AUnit > High(FData.State^.Model.Units)) or (FData.State^.Model.Units[AUnit].FileName = '') then
  begin
    Exit;
  end;
  mFileName := FData.State^.Model.FullPath(FData.State^.Model.Units[AUnit].FileName);
  if (GetKeyState(VK_CONTROL) < 0) and Assigned(FData.Handlers^.OnUnitRelations) then
  begin
    FData.Handlers^.OnUnitRelations(mFileName);
  end
  else if Assigned(FData.Handlers^.OnOpenUnit) then
  begin
    FData.Handlers^.OnOpenUnit(mFileName);
  end;
end;

procedure TAtlasArchFrameEvents.OpenLink(const ALink: TAtlasArchLink);
begin
  if (ALink.FileName = '') or (ALink.Line <= 0) then
  begin
    OpenUnit(ALink.Source);
  end
  else if Assigned(FData.Handlers^.OnOpenLocation) then
  begin
    FData.Handlers^.OnOpenLocation(FData.State^.Model.FullPath(ALink.FileName), ALink.Line, Max(1, ALink.Character));
  end;
end;

procedure TAtlasArchFrameEvents.FillSubsystemsMenu;
begin
  FData.Parts^.SubsystemsMenu.Items.Clear;
  AddSubsystemItems;
  if FData.Parts^.SubsystemsMenu.Items.Count > 0 then
  begin
    AddMenuCommands;
  end;
end;

end.
