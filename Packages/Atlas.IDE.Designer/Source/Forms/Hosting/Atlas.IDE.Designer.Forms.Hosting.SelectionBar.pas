/// <summary>Schnellleiste über einer Mehrfachauswahl im Designer in der IDE.</summary>
/// <remarks>
/// Schnellleiste über einer Mehrfachauswahl im Designer (#735,
/// designer.selectionBar) in der IDE:
/// - Ab zwei markierten Steuerelementen erscheint nach designer.selectionBar.
///   delayMs über dem umschließenden Rechteck (unten, wenn oben kein Platz
///   ist) ein Fenster ohne Fokus (TAtlasSelectionBarWindow). Mit mode =
///   shortcut nur auf die Taste designer.selectionBar.key.
/// - Ausgeblendet, solange die linke Maustaste über dem Designer gedrückt ist
///   oder sich Lage und Größe der Auswahl ändern (Ziehen), ohne Fokus im
///   Designer (Objektinspektor) und mit dem Knopf in der Designer-Leiste.
/// - Knöpfe nach designer.selectionBar.items. Werte liest und schreibt die
///   Leiste über RTTI (Font.Size, Font.Style, Font.Color, Enabled, Visible,
///   ParentFont, ParentColor, Anchors, Width, Height, Alignment vom Typ
///   TAlignment); gemeinsame und gemischte Werte bestimmt TAtlasSelectionBar.
///   Ein Knopf wirkt nur auf die Steuerelemente mit der Eigenschaft.
/// - Jeder Klick ist ein Schritt: Die alten Werte merkt sich die Leiste je
///   Formulardatei, „Letzte Änderung der Schnellleiste rückgängig“ im Menü
///   am Pfeil nimmt sie schrittweise zurück.
/// - Takt (#3431, #3504): Auswahl und Werte (RTTI je Knopf und Steuerelement,
///   TAtlasSelectionBarValues) liest die Leiste nur nach einer Meldung des
///   Designers (Auswahl, Komponente geändert) oder anderen Knöpfen, ohne
///   Rückfall nach Zeit; sonst rückt sie nur an die Lage der Auswahl
///   (Bildlauf).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.SelectionBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Contract.SelectionBar,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBarView,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.PropertyPainter,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBarValues,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeSelectionBar = class;

  /// <summary>Taste zum Einblenden im Modus shortcut, solange der Designer den Fokus hat.</summary>
  TAtlasSelectionBarKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeSelectionBar;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  /// <summary>Verfolgte Auswahl im Designer: Wurzel, Steuerelemente, Knöpfe und Stand (TAtlasBarTracking).</summary>
  TAtlasBarSelection = record
    Root: TComponent;
    Controls: TArray<TControl>;
    Items: TArray<TAtlasBarItem>;
    Tracking: TAtlasBarTracking;
  end;

  /// <summary>Menüs der Leiste: Pfeilmenü und Farbauswahl.</summary>
  TAtlasBarMenus = record
    Menu: TPopupMenu;
    ColorMenu: TPopupMenu;
  end;

  TAtlasIdeSelectionBar = class(TAtlasIdeDesignerTool)
  public const
    cId = 'selectionBar';
  private
    FPainter: TAtlasIdePropertyPainter;
    FActive: Boolean;
    FWindow: TAtlasSelectionBarWindow;
    FMenus: TAtlasBarMenus;
    FKeys: TAtlasSelectionBarKeys;
    FHistory: TAtlasBarHistory;
    FSelection: TAtlasBarSelection;
    /// <summary>Knöpfe mit den Werten der Auswahl, gemerkt bis zur nächsten Meldung des Designers.</summary>
    FValues: TAtlasSelectionBarValues;
    /// <summary>Legt das Fenster der Leiste an, wenn es fehlt.</summary>
    procedure EnsureWindow;
    /// <summary>Liest die markierten Steuerelemente; False ohne passende Auswahl.</summary>
    function FindControls: Boolean;
    /// <summary>Soll die Leiste stehen (eingeschaltet, Knopf gedrückt, Designer zu sehen)?</summary>
    function Wanted: Boolean;
    /// <summary>Umriss der Auswahl auf dem Bildschirm in AScreen und Bereich des Designers in AArea; False
    /// ohne.</summary>
    function SelectionBounds(out AScreen, AArea: TRect): Boolean;
    /// <summary>Knopf für AItem mit dem Zustand aus den Werten der Auswahl.</summary>
    function ButtonOf(AItem: TAtlasBarItem): TAtlasBarButton;
    /// <summary>Knopf an Stelle AIndex der Knöpfe, mit Abstand vor einer neuen Gruppe.</summary>
    function ButtonAt(AIndex: Integer): TAtlasBarButton;
    /// <summary>Format-Pinsel übertragen: grau, solange nichts aufgenommen ist.</summary>
    function TransferButton: TAtlasBarButton;
    /// <summary>Zeigt die Leiste über der Auswahl oder blendet sie aus.</summary>
    procedure ShowBar;
    /// <summary>Nach einer eigenen Änderung: Auswahl neu lesen und die Leiste gleich wieder zeigen.</summary>
    procedure Refresh;
    /// <summary>Klick auf den Knopf AIndex an AAt.</summary>
    procedure Click(AIndex: Integer; const AAt: TPoint);
    /// <summary>Führt AItem aus (AAt: Stelle für Menüs).</summary>
    procedure Run(AItem: TAtlasBarItem; const AAt: TPoint);
    /// <summary>Wert an allen Steuerelementen mit der Eigenschaft setzen; AValueOf: neuer Wert aus dem alten.</summary>
    procedure Change(const APath, AType: string; const AValueOf: TFunc<string, string>; const ALabel: string);
    /// <summary>Setzt APath vom Typ AType auf AValue in der Auswahl; ALabel: Text für Rückgängig.</summary>
    procedure ChangeTo(const APath, AType, AValue, ALabel: string);
    /// <summary>Schaltet den Umschalter AItem in der Auswahl um.</summary>
    procedure ToggleFlag(AItem: TAtlasBarItem; const ALabel: string);
    /// <summary>Schaltet das Element AItem der Menge in der Auswahl um.</summary>
    procedure ToggleSet(AItem: TAtlasBarItem; const ALabel: string);
    /// <summary>Fragt die Schriftgröße ab und setzt sie.</summary>
    procedure AskFontSize;
    /// <summary>Öffnet das Farbmenü an AAt.</summary>
    procedure PopupColors(const AAt: TPoint);
    /// <summary>Klick im Farbmenü: setzt die Farbe geschützt.</summary>
    procedure ColorClick(Sender: TObject);
    /// <summary>Klick in einem Menü der Leiste: führt den Befehl geschützt aus.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Stellt die Werte vor dem letzten Schritt wieder her.</summary>
    procedure Undo;
    /// <summary>Meldet die Taste im Modus shortcut an, sonst ab.</summary>
    procedure UpdateKeys;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; APainter: Format-Pinsel des Menüs „Anordnen“ (#726)
    /// für den Knopf transfer, gehört dem Aufrufer.</summary>
    constructor Create(const AOnMessage: TProc<string>; APainter: TAtlasIdePropertyPainter);
    destructor Destroy; override;
    /// <summary>Ist die Leiste eingeschaltet?</summary>
    class function Available(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Knopf der Designer-Leiste: gedrückt, solange die Schnellleiste erscheinen darf.</summary>
    function Button: TAtlasDesignerButton;
    /// <summary>Klick auf das Symbol: Schnellleiste ein- oder ausschalten.</summary>
    procedure Toggle;
    /// <summary>Menü am Pfeil an APoint (Bildschirm).</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Taste im Modus shortcut: Leiste sofort zeigen.</summary>
    procedure Request;
    /// <summary>Takt der Leiste: Auswahl verfolgen, ein- und ausblenden.</summary>
    procedure Tick;
    /// <summary>Blendet die Leiste aus.</summary>
    procedure Hide;
    procedure ApplyTheme; override;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.ToolTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.FitText,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.StateLogic,
  Atlas.IDE.Designer.Forms.Hosting.ToolLogic;

const
  cKeyPriority = 45;
  cGap = 6;
  /// <summary>Rand um das Formular, in dem die Leiste noch stehen darf.</summary>
  cAreaMargin = 4000;
  cMenuShow = 0;
  cMenuUndo = 1;
  cColorMore = -1;
  /// <summary>Größe der Farbfelder im Farbmenü in Pixeln.</summary>
  cSwatchSize = 14;
  /// <summary>Schriftgröße der VCL, wenn das Formular keine nennt.</summary>
  cDefaultFontSize = 8;
  // Werte für Font.Color der Komponenten im Formular, kein Zeichnen der Leiste: Systemfarben bleiben im Formular
  // Systemfarben und folgen dort dessen Stil.
  cStandardColors: array[0..9] of TColor = (clWindowText, clBlack, clGrayText, clGray, clMaroon, clRed, // window-ok
    clGreen, clNavy, clBlue, clHighlight); // window-ok
  cHints: array[TAtlasBarItem] of TAtlasDesignerToolTextId = (TAtlasDesignerToolTextId.BarFontSmaller,
    TAtlasDesignerToolTextId.BarFontSize, TAtlasDesignerToolTextId.BarFontLarger, TAtlasDesignerToolTextId.BarBold,
    TAtlasDesignerToolTextId.BarItalic, TAtlasDesignerToolTextId.BarFontColor, TAtlasDesignerToolTextId.BarFlag,
    TAtlasDesignerToolTextId.BarFlag, TAtlasDesignerToolTextId.BarFlag, TAtlasDesignerToolTextId.BarFlag,
    TAtlasDesignerToolTextId.BarAnchor, TAtlasDesignerToolTextId.BarAnchor, TAtlasDesignerToolTextId.BarAnchor,
    TAtlasDesignerToolTextId.BarAnchor, TAtlasDesignerToolTextId.BarSameWidth, TAtlasDesignerToolTextId.BarSameHeight,
    TAtlasDesignerToolTextId.BarAlignLeft, TAtlasDesignerToolTextId.BarAlignCenter,
    TAtlasDesignerToolTextId.BarAlignRight, TAtlasDesignerToolTextId.BarTransfer, TAtlasDesignerToolTextId.BarFitText);

procedure SetSwatch(AItem: TMenuItem; AColor: TColor);
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(cSwatchSize, cSwatchSize);
    mBitmap.Canvas.Brush.Color := clGray;
    mBitmap.Canvas.FillRect(Rect(0, 0, cSwatchSize, cSwatchSize));
    mBitmap.Canvas.Brush.Color := AColor;
    mBitmap.Canvas.FillRect(Rect(1, 1, cSwatchSize - 1, cSwatchSize - 1));
    AItem.Bitmap := mBitmap;
  finally
    mBitmap.Free;
  end;
end;

{ TAtlasSelectionBarKeys }

function TAtlasSelectionBarKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.DesignerSelectionBar and (FOwner <> nil) and FOwner.FActive and
    TAtlasToolLogic.SelectionBar.IsShortcut(TAtlasDesignerSettings.From(mSettings).DesignerSelectionBarMode) and
    (mSettings.DesignerSelectionBarKey <> 0) and
    (ShortCut(AKey, AShift) = TShortCut(mSettings.DesignerSelectionBarKey)) and TAtlasDesignerAccess.Focused;
end;

procedure TAtlasSelectionBarKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeSelectionBar;
begin
  mOwner := FOwner;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      mOwner.Request;
    end);
end;

{ TAtlasIdeSelectionBar }

constructor TAtlasIdeSelectionBar.Create(const AOnMessage: TProc<string>; APainter: TAtlasIdePropertyPainter);
begin
  inherited Create(AOnMessage);
  FPainter := APainter;
  FActive := TAtlasStateLogic.StoredButtons.Pressed(cId, True);
  FMenus.Menu := TPopupMenu.Create(nil);
  FMenus.ColorMenu := TPopupMenu.Create(nil);
  FKeys := TAtlasSelectionBarKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
  FValues := TAtlasSelectionBarValues.Create;
end;

destructor TAtlasIdeSelectionBar.Destroy;
begin
  TAtlasKeyHook.Remove(FKeys);
  FKeys.Free;
  FValues.Free;
  FWindow.Free;
  FMenus.ColorMenu.Free;
  FMenus.Menu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeSelectionBar.ApplyTheme;
begin
  inherited ApplyTheme;
  ThemeWindow(FWindow);
end;

procedure TAtlasIdeSelectionBar.EnsureWindow;
var
  mOwner: TAtlasIdeSelectionBar;
begin
  if FWindow <> nil then
  begin
    Exit;
  end;
  mOwner := Self;
  FWindow := TAtlasSelectionBarWindow.CreateBar(nil, Application.MainFormHandle, TAtlasIdeStyle.Colors);
  FWindow.OnClick :=
    procedure(AIndex: Integer; AAt: TPoint)
    var
      mIndex: Integer;
      mAt: TPoint;
    begin
      mIndex := AIndex;
      mAt := AAt;
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          mOwner.Click(mIndex, mAt);
        end);
    end;
end;

function TAtlasIdeSelectionBar.FindControls: Boolean;
var
  mEditor: IOTAFormEditor;
  mComponent: TComponent;
  mNames, mBounds: TArray<string>;
  mSelected: TArray<TComponent>;
  mCount: Integer;
begin
  FSelection.Controls := nil;
  FSelection.Root := nil;
  FValues.Forget;
  if not TAtlasDesignerAccess.Current(mEditor, FSelection.Root) or not (FSelection.Root is TWinControl) then
  begin
    FSelection.Tracking.Clear;
    Exit(False);
  end;
  // Vorab in voller Länge statt je Steuerelement anhängen (#3431: mit Strg+A quadratisch).
  mSelected := TAtlasDesignerAccess.Selection(mEditor, FSelection.Root);
  SetLength(FSelection.Controls, Length(mSelected));
  SetLength(mNames, Length(mSelected) + 1);
  SetLength(mBounds, Length(mSelected));
  mNames[0] := mEditor.FileName;
  mCount := 0;
  for mComponent in mSelected do
  begin
    if mComponent is TControl then
    begin
      FSelection.Controls[mCount] := TControl(mComponent);
      mNames[mCount + 1] := mComponent.Name;
      mBounds[mCount] := Format('%d,%d,%d,%d', [TControl(mComponent).Left, TControl(mComponent).Top,
        TControl(mComponent).Width, TControl(mComponent).Height]);
      Inc(mCount);
    end;
  end;
  SetLength(FSelection.Controls, mCount);
  SetLength(mNames, mCount + 1);
  SetLength(mBounds, mCount);
  Result := mCount >= 2;
  FSelection.Tracking.Update(string.Join('|', mNames), string.Join('|', mBounds), GetTickCount64);
end;

function TAtlasIdeSelectionBar.Wanted: Boolean;
begin
  Result := FActive and TAtlasSettings.Current.DesignerSelectionBar and TAtlasDesignerAccess.Shown;
end;

function TAtlasIdeSelectionBar.SelectionBounds(out AScreen, AArea: TRect): Boolean;
var
  mOrigin: TPoint;
  mControl: TControl;
  mRect: TRect;
  mFirst: Boolean;
begin
  AScreen := TRect.Empty;
  Result := TAtlasDesignerAccess.ClientArea(TWinControl(FSelection.Root), cAreaMargin, mOrigin, AArea);
  if not Result then
  begin
    Exit;
  end;
  mFirst := True;
  for mControl in FSelection.Controls do
  begin
    mRect := TAtlasDesignerAccess.BoundsInRoot(mControl, TWinControl(FSelection.Root));
    if mRect.IsEmpty then
    begin
      Continue;
    end;
    mRect.Offset(AArea.Left + mOrigin.X, AArea.Top + mOrigin.Y);
    if mFirst then
    begin
      AScreen := mRect;
      mFirst := False;
    end
    else
    begin
      AScreen.Union(mRect);
    end;
  end;
  Result := not mFirst;
end;

function TAtlasIdeSelectionBar.ButtonOf(AItem: TAtlasBarItem): TAtlasBarButton;
var
  mProps: TArray<TAtlasBarProp>;
  mValue: TAtlasBarValue;
  mArgument: string;
begin
  if AItem = TAtlasBarItem.Transfer then
  begin
    Exit(TransferButton);
  end;
  mProps := FValues.Props(FSelection.Controls, TAtlasToolLogic.BarItems.PathOf(AItem),
    TAtlasToolLogic.BarItems.PropTypeOf(AItem));
  mValue := TAtlasToolLogic.SelectionBar.Combine(mProps);
  mArgument := TAtlasToolLogic.BarItems.HintArgument(AItem, FSelection.Controls[0].Name);
  Result := TAtlasBarButton.Create(TAtlasToolLogic.BarItems.TextOf(AItem), TAtlasToolLogic.BarItems.StateOf(AItem,
    mProps),
    TAtlasDesignerToolStrings.Fmt(cHints[AItem], [mArgument]));
  if (AItem = TAtlasBarItem.FontSize) and (mValue.State = TAtlasBarState.On) then
  begin
    Result.Text := mValue.Value;
  end
  else if AItem = TAtlasBarItem.Bold then
  begin
    Result.Text := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarBoldShort);
    Result.Style := [fsBold];
  end
  else if AItem = TAtlasBarItem.Italic then
  begin
    Result.Text := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarItalicShort);
    Result.Style := [fsItalic];
  end
  else if (AItem = TAtlasBarItem.FontColor) and (mValue.State = TAtlasBarState.On) then
  begin
    Result.Swatch := TColor(StrToIntDef(mValue.Value, clNone));
  end;
  // Ohne die Eigenschaft bei allen: grau; bei einem Teil: Tooltip „für 2 von 4“.
  if mValue.State = TAtlasBarState.None then
  begin
    Result.State := TAtlasBarState.None;
  end
  else if mValue.Partial then
  begin
    Result.Hint := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.BarPartial,
      [Result.Hint, mValue.Count, mValue.Total]);
  end;
end;

function TAtlasIdeSelectionBar.TransferButton: TAtlasBarButton;
begin
  if not TAtlasDesignerSettings.Current.DesignerPropertyPainter then
  begin
    Result := TAtlasBarButton.Create(TAtlasToolLogic.BarItems.TextOf(TAtlasBarItem.Transfer), TAtlasBarState.None,
      TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarTransferOff));
  end
  else if Assigned(FPainter) and FPainter.CanApply then
  begin
    Result := TAtlasBarButton.Create(TAtlasToolLogic.BarItems.TextOf(TAtlasBarItem.Transfer), TAtlasBarState.Off,
      TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarTransfer));
  end
  else
  begin
    Result := TAtlasBarButton.Create(TAtlasToolLogic.BarItems.TextOf(TAtlasBarItem.Transfer), TAtlasBarState.None,
      TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarTransferNeeds));
  end;
end;

function TAtlasIdeSelectionBar.ButtonAt(AIndex: Integer): TAtlasBarButton;
begin
  Result := ButtonOf(FSelection.Items[AIndex]);
  Result.Separated := (AIndex > 0) and (TAtlasToolLogic.SelectionBar.GroupOf(FSelection.Items[AIndex]) <>
    TAtlasToolLogic.SelectionBar.GroupOf(FSelection.Items[AIndex - 1]));
end;

procedure TAtlasIdeSelectionBar.ShowBar;
var
  mIndex: Integer;
  mSelection, mArea: TRect;
  mSeparated: Boolean;
  mButton: TAtlasBarButton;
begin
  FSelection.Items := TAtlasToolLogic.SelectionBar.ParseItems(TAtlasDesignerSettings.Current.DesignerSelectionBarItems);
  if (Length(FSelection.Items) = 0) or not SelectionBounds(mSelection, mArea) then
  begin
    Hide;
    Exit;
  end;
  // Werte aller markierten Steuerelemente nur nach einer Änderung (FindControls vergisst die Knöpfe).
  FValues.Fill(Length(FSelection.Items), ButtonAt);
  // Der Format-Pinsel hängt nicht am Designer: dieser Knopf je Takt (billig).
  for mIndex := 0 to High(FSelection.Items) do
  begin
    if FSelection.Items[mIndex] = TAtlasBarItem.Transfer then
    begin
      mSeparated := FValues.Buttons[mIndex].Separated;
      mButton := TransferButton;
      mButton.Separated := mSeparated;
      FValues.SetButton(mIndex, mButton);
    end;
  end;
  EnsureWindow;
  FWindow.SetButtons(FValues.Buttons);
  FWindow.ShowAt(TAtlasToolLogic.SelectionBar.Place(mSelection, FWindow.BarSize, mArea, FWindow.ScalePx(cGap)));
end;

procedure TAtlasIdeSelectionBar.Refresh;
begin
  // Eigene Änderung: Der nächste Takt liest ohnehin neu; hier gleich.
  FValues.Reset;
  FValues.Found := FindControls;
  if FValues.Found then
  begin
    FSelection.Tracking.Since := 0;
    FSelection.Tracking.Requested := True;
    ShowBar;
  end
  else
  begin
    Hide;
  end;
end;

procedure TAtlasIdeSelectionBar.Click(AIndex: Integer; const AAt: TPoint);
begin
  if (AIndex < 0) or (AIndex > High(FSelection.Items)) or not FindControls then
  begin
    Exit;
  end;
  Run(FSelection.Items[AIndex], AAt);
end;

procedure TAtlasIdeSelectionBar.Run(AItem: TAtlasBarItem; const AAt: TPoint);
var
  mLabel: string;
  mStep: Integer;
begin
  mLabel := ButtonOf(AItem).Hint;
  case AItem of
    TAtlasBarItem.FontSmaller, TAtlasBarItem.FontLarger:
      begin
        mStep := IfThen(AItem = TAtlasBarItem.FontLarger, 1, -1);
        Change(TAtlasToolLogic.BarItems.PathOf(AItem), '',
          function(AOld: string): string
          begin
            Result := IntToStr(TAtlasToolLogic.SelectionBar.NextFontSize(StrToIntDef(AOld, cDefaultFontSize), mStep));
          end, mLabel);
      end;
    TAtlasBarItem.FontSize:
      AskFontSize;
    TAtlasBarItem.FontColor:
      PopupColors(AAt);
    TAtlasBarItem.Bold, TAtlasBarItem.Italic, TAtlasBarItem.AnchorLeft..TAtlasBarItem.AnchorBottom:
      ToggleSet(AItem, mLabel);
    TAtlasBarItem.Enabled..TAtlasBarItem.ParentColor:
      ToggleFlag(AItem, mLabel);
    TAtlasBarItem.SameWidth:
      ChangeTo(TAtlasToolLogic.BarItems.PathOf(AItem), '', IntToStr(FSelection.Controls[0].Width), mLabel);
    TAtlasBarItem.SameHeight:
      ChangeTo(TAtlasToolLogic.BarItems.PathOf(AItem), '', IntToStr(FSelection.Controls[0].Height), mLabel);
    TAtlasBarItem.AlignLeft..TAtlasBarItem.AlignRight:
      ChangeTo(TAtlasToolLogic.BarItems.PathOf(AItem), TAtlasToolLogic.BarItems.PropTypeOf(AItem),
      TAtlasToolLogic.BarItems.ElementOf(AItem),
        mLabel);
    TAtlasBarItem.FitText:
      TAtlasIdeFitText.Execute(OnMessage);
    TAtlasBarItem.Transfer:
      FPainter.Execute(TAtlasPaintCommand.Apply);
  end;
  Refresh;
end;

procedure TAtlasIdeSelectionBar.Change(const APath, AType: string; const AValueOf: TFunc<string, string>;
  const ALabel: string);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControl: TControl;
  mOld, mNew: string;
  mStep: TAtlasBarStep;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mStep.FileName := mEditor.FileName;
  mStep.Changes := nil;
  for mControl in FSelection.Controls do
  begin
    if not TAtlasSelectionBarValues.Read(mControl, APath, AType, mOld) then
    begin
      Continue;
    end;
    mNew := AValueOf(mOld);
    if mNew = mOld then
    begin
      Continue;
    end;
    mStep.Changes := mStep.Changes + [TAtlasBarChange.Create(mControl.Name, APath, mOld)];
    TAtlasSelectionBarValues.Write(mControl, APath, mNew);
  end;
  if Length(mStep.Changes) = 0 then
  begin
    Exit;
  end;
  FHistory.Push(mStep);
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  end;
  Say(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.BarDone, [ALabel, Length(mStep.Changes)]));
end;

procedure TAtlasIdeSelectionBar.ChangeTo(const APath, AType, AValue, ALabel: string);
var
  mValue: string;
begin
  mValue := AValue;
  Change(APath, AType,
    function(AOld: string): string
    begin
      // Gleicher Wert bleibt als Text des Steuerelements stehen (kein Schritt).
      Result := mValue;
      if SameText(AOld, mValue) then
      begin
        Result := AOld;
      end;
    end, ALabel);
end;

procedure TAtlasIdeSelectionBar.ToggleFlag(AItem: TAtlasBarItem; const ALabel: string);
var
  mTarget: Boolean;
begin
  mTarget := TAtlasToolLogic.SelectionBar.Target(TAtlasToolLogic.BarItems.StateOf(AItem,
    FValues.Props(FSelection.Controls, TAtlasToolLogic.BarItems.PathOf(AItem),
      TAtlasToolLogic.BarItems.PropTypeOf(AItem))));
  ChangeTo(TAtlasToolLogic.BarItems.PathOf(AItem), TAtlasToolLogic.BarItems.PropTypeOf(AItem), BoolToStr(mTarget, True),
    ALabel);
end;

procedure TAtlasIdeSelectionBar.ToggleSet(AItem: TAtlasBarItem; const ALabel: string);
var
  mTarget: Boolean;
  mElement: string;
begin
  mTarget := TAtlasToolLogic.SelectionBar.Target(TAtlasToolLogic.BarItems.StateOf(AItem,
    FValues.Props(FSelection.Controls, TAtlasToolLogic.BarItems.PathOf(AItem),
      TAtlasToolLogic.BarItems.PropTypeOf(AItem))));
  mElement := TAtlasToolLogic.BarItems.ElementOf(AItem);
  Change(TAtlasToolLogic.BarItems.PathOf(AItem), TAtlasToolLogic.BarItems.PropTypeOf(AItem),
    function(AOld: string): string
    begin
      Result := AOld;
      if TAtlasToolLogic.SelectionBar.SetHas(AOld, mElement) <> mTarget then
      begin
        Result := TAtlasToolLogic.SelectionBar.SetWith(AOld, mElement, mTarget);
      end;
    end, ALabel);
end;

procedure TAtlasIdeSelectionBar.AskFontSize;
var
  mText: string;
  mSize: Integer;
  mValue: TAtlasBarValue;
begin
  mValue := TAtlasToolLogic.SelectionBar.Combine(FValues.Props(FSelection.Controls, 'Font.Size', ''));
  mText := mValue.Value;
  if not InputQuery(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarSizeTitle),
    TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarSizePrompt), mText) then
  begin
    Exit;
  end;
  // Wie nach der Farbauswahl: Auswahl neu ermitteln, die gemerkten Controls können inzwischen freigegeben sein.
  if not FindControls then
  begin
    Exit;
  end;
  if not TAtlasToolLogic.SelectionBar.TryFontSize(mText, mSize) then
  begin
    Say(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.BarSizeInvalid,
      [mText, TAtlasSelectionBarConsts.cMinFontSize, TAtlasSelectionBarConsts.cMaxFontSize]));
    Exit;
  end;
  ChangeTo('Font.Size', '', IntToStr(mSize), TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarSizeTitle));
end;

procedure TAtlasIdeSelectionBar.PopupColors(const AAt: TPoint);
var
  mUsedColors, mStandard, mColors: TArray<Integer>;
  mIndex, mUsed: Integer;
  mValue: string;
  mItem: TMenuItem;
begin
  // Oben die im Formular verwendeten Schriftfarben, darunter die üblichen.
  mUsedColors := nil;
  for mIndex := 0 to FSelection.Root.ComponentCount - 1 do
  begin
    if TAtlasSelectionBarValues.Read(FSelection.Root.Components[mIndex], 'Font.Color', '', mValue) then
    begin
      // Vorgabe der VCL für Font.Color, wenn die DFM keine nennt.
      mUsedColors := mUsedColors + [Integer(StrToIntDef(mValue, clWindowText))]; // window-ok
    end;
  end;
  SetLength(mStandard, Length(cStandardColors));
  for mIndex := 0 to High(cStandardColors) do
  begin
    mStandard[mIndex] := cStandardColors[mIndex];
  end;
  mColors := TAtlasToolLogic.SelectionBar.ColorChoices(mUsedColors, mStandard, mUsed);
  FMenus.ColorMenu.Items.Clear;
  for mIndex := 0 to High(mColors) do
  begin
    if (mIndex = mUsed) and (mUsed > 0) then
    begin
      FMenus.ColorMenu.Items.Add(NewLine);
    end;
    mItem := TMenuItem.Create(FMenus.ColorMenu);
    mItem.Caption := ColorToString(TColor(mColors[mIndex]));
    mItem.Tag := mColors[mIndex];
    SetSwatch(mItem, TColor(mColors[mIndex]));
    mItem.OnClick := ColorClick;
    FMenus.ColorMenu.Items.Add(mItem);
  end;
  FMenus.ColorMenu.Items.Add(NewLine);
  mItem := TMenuItem.Create(FMenus.ColorMenu);
  mItem.Caption := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarColorMore);
  mItem.Tag := cColorMore;
  mItem.OnClick := ColorClick;
  FMenus.ColorMenu.Items.Add(mItem);
  FMenus.ColorMenu.Popup(AAt.X, AAt.Y);
end;

procedure TAtlasIdeSelectionBar.ColorClick(Sender: TObject);
var
  mTag: NativeInt;
  mOwner: TAtlasIdeSelectionBar;
begin
  mTag := TMenuItem(Sender).Tag;
  mOwner := Self;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    var
      mDialog: TColorDialog;
      mColor: TColor;
    begin
      mColor := TColor(mTag);
      if mTag = cColorMore then
      begin
        mDialog := TColorDialog.Create(nil);
        try
          mDialog.Options := [cdFullOpen];
          if not mDialog.Execute then
          begin
            Exit;
          end;
          mColor := mDialog.Color;
        finally
          mDialog.Free;
        end;
      end;
      if not mOwner.FindControls then
      begin
        Exit;
      end;
      mOwner.ChangeTo('Font.Color', '', IntToStr(mColor),
        TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarFontColor));
      mOwner.Refresh;
    end);
end;

procedure TAtlasIdeSelectionBar.MenuClick(Sender: TObject);
var
  mTag: NativeInt;
  mOwner: TAtlasIdeSelectionBar;
begin
  mTag := TMenuItem(Sender).Tag;
  mOwner := Self;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mTag = cMenuShow then
      begin
        mOwner.Toggle;
      end
      else
      begin
        mOwner.Undo;
      end;
    end);
end;

function TAtlasIdeSelectionBar.CanUndo: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := TAtlasDesignerAccess.Current(mEditor, mRoot) and FHistory.CanUndo(mEditor.FileName);
end;

procedure TAtlasIdeSelectionBar.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mStep: TAtlasBarStep;
  mIndex: Integer;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) or not FHistory.Pop(mStep) then
  begin
    Exit;
  end;
  for mIndex := High(mStep.Changes) downto 0 do
  begin
    mComponent := mRoot.FindComponent(mStep.Changes[mIndex].Name);
    if mComponent <> nil then
    begin
      TAtlasSelectionBarValues.Write(mComponent, mStep.Changes[mIndex].Path, mStep.Changes[mIndex].Value);
    end;
  end;
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  end;
  Say(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarUndone));
  if (FWindow <> nil) and FWindow.Shown then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeSelectionBar.UpdateKeys;
begin
  if Wanted and TAtlasToolLogic.SelectionBar.IsShortcut(TAtlasDesignerSettings.Current.DesignerSelectionBarMode) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
end;

class function TAtlasIdeSelectionBar.Available(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.DesignerSelectionBar;
end;

function TAtlasIdeSelectionBar.Button: TAtlasDesignerButton;
begin
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.SelectionBar,
    TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarHint));
  Result.Pressed := FActive;
  Result.Menu := True;
end;

procedure TAtlasIdeSelectionBar.Toggle;
begin
  FActive := not FActive;
  TAtlasStateLogic.StoredButtons.Remember(cId, FActive);
  if FActive then
  begin
    Tick;
  end
  else
  begin
    Hide;
    UpdateKeys;
  end;
end;

procedure TAtlasIdeSelectionBar.Popup(const APoint: TPoint);
var
  mItem: TMenuItem;
begin
  FMenus.Menu.Items.Clear;
  mItem := TMenuItem.Create(FMenus.Menu);
  mItem.Caption := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarShow);
  mItem.Checked := FActive;
  mItem.Tag := cMenuShow;
  mItem.OnClick := MenuClick;
  FMenus.Menu.Items.Add(mItem);
  mItem := TMenuItem.Create(FMenus.Menu);
  mItem.Caption := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.BarUndo);
  mItem.Enabled := CanUndo;
  mItem.Tag := cMenuUndo;
  mItem.OnClick := MenuClick;
  FMenus.Menu.Items.Add(mItem);
  FMenus.Menu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeSelectionBar.Request;
begin
  if Wanted then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeSelectionBar.Tick;
var
  mSettings: TAtlasDesignerValues;
  mShortcut: Boolean;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  UpdateKeys;
  if not Wanted or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    FValues.Reset;
    Hide;
    Exit;
  end;
  mSettings := TAtlasDesignerSettings.Current;
  // Auswahl nur nach einer Meldung des Designers oder mit anderen Knöpfen neu lesen (#3504).
  if FValues.Changed(mEditor.FileName + #1 + mRoot.Name + #1 + mSettings.DesignerSelectionBarItems) then
  begin
    FValues.Found := FindControls;
  end;
  if not FValues.Found then
  begin
    Hide;
    Exit;
  end;
  mShortcut := TAtlasToolLogic.SelectionBar.IsShortcut(mSettings.DesignerSelectionBarMode);
  // Ziehen oder Größe ändern im Designer, Fokus im Objektinspektor: weg.
  if ((FWindow = nil) or not FWindow.MouseOver) and (GetKeyState(VK_LBUTTON) < 0) then
  begin
    FSelection.Tracking.Since := GetTickCount64;
    Hide;
    Exit;
  end;
  if not TAtlasToolLogic.SelectionBar.Due(TAtlasDesignerAccess.Focused, mShortcut, FSelection.Tracking.Requested,
    GetTickCount64, FSelection.Tracking.Since, mSettings.DesignerSelectionBarDelayMs) then
  begin
    Hide;
    Exit;
  end;
  ShowBar;
end;

procedure TAtlasIdeSelectionBar.Hide;
begin
  if FWindow <> nil then
  begin
    FWindow.HideBar;
  end;
end;

end.
