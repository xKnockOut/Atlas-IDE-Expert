/// <summary>Gelernte Vorschläge: Texte und die Liste „Gelernte Vorschläge“ als Fenster (reine VCL).</summary>
/// <remarks>
/// Gelernte Vorschläge (#1890): Texte für Befehl und die Liste
/// „Gelernte Vorschläge“, deutsch und englisch (eigene Tabelle, weil
/// Atlas.Plugin.Localization.Strings über der Grenze der Unitlänge liegt), und die Liste selbst,
/// reine VCL: je Muster Auslöser, Folge, Anteil, Stellen, Herkunft (Projekt
/// oder atlas.json) und wie oft es übernommen bzw. verworfen wurde. Das
/// Kästchen schaltet ein Muster ab, „Vergessen“ löscht seine Lernzähler,
/// Doppelklick bzw. „Zum Beleg“ zeigt die erste Stelle. Die Liste kennt die
/// Ablage nicht; die IDE-Schicht reicht Zustand und Rückrufe herein.
/// Das Fenster ist ein TAtlasDialog (Dialogschrift, IDE-Thema), ziehbar; die
/// Liste füllt den Platz zwischen Einleitung und Knopfleiste, Spalten passen
/// sich dem Inhalt an („Folge“ nimmt den Rest), Klick auf den Kopf sortiert.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.LearnedList;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView;

type
{$SCOPEDENUMS ON}
  TAtlasLearnedText = (Title, Intro, Empty, NoServer, ColumnTrigger, ColumnFollow, ColumnShare, ColumnCount,
    ColumnOrigin, ColumnUsed, OriginProject, OriginTeam, Used, Forget, GoToExample, Close);
{$SCOPEDENUMS OFF}

  TAtlasLearnedTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasLearnedText): string; static;
  end;

  /// <summary>Zeile der Liste.</summary>
  TAtlasLearnedListItem = record
    Pattern: TAtlasLearnedPattern;
    /// <summary>Nicht abgeschaltet.</summary>
    On_: Boolean;
    Accepted: Integer;
    Rejected: Integer;
  end;

  /// <summary>Rückrufe der Liste; AIndex zählt in den übergebenen Zeilen.</summary>
  TAtlasLearnedListEvents = record
    /// <summary>Muster an- bzw. abschalten.</summary>
    Toggle: TProc<Integer, Boolean>;
    /// <summary>Lernzähler vergessen; liefert die Zeile danach.</summary>
    Forget: TFunc<Integer, TAtlasLearnedListItem>;
    /// <summary>Zum ersten Beleg springen.</summary>
    GoTo_: TProc<Integer>;
  end;

  /// <summary>Fenster der Liste mit seinen Ereignissen; Execute zeigt es modal.</summary>
  TAtlasLearnedListWindow = class(TAtlasDialog)
  private
    FItems: TArray<TAtlasLearnedListItem>;
    FEvents: TAtlasLearnedListEvents;
    FIntro: TLabel;
    FButtons: TPanel;
    FList: TAtlasListView;
    FForget: TButton;
    FGoTo: TButton;
    /// <summary>Beim Füllen keine Rückrufe für die Kästchen.</summary>
    FFilling: Boolean;
    /// <summary>Spalten von AItem aus ARow füllen.</summary>
    procedure Fill(AItem: TListItem; const ARow: TAtlasLearnedListItem);
    /// <summary>Fenster aufbauen: Leiste, Einleitung, Liste, Größe.</summary>
    procedure Build;
    /// <summary>Einleitung oben; ohne Zeilen mit dem Hinweis auf die leere Liste.</summary>
    procedure BuildIntro;
    /// <summary>Leiste unten mit den Knöpfen.</summary>
    procedure BuildButtons;
    /// <summary>Liste mit Kästchen und Spalten.</summary>
    procedure BuildList;
    /// <summary>Zeilen aus FItems eintragen, ohne Rückrufe.</summary>
    procedure FillList;
    /// <summary>Größe nach dem Inhalt, begrenzt auf die Arbeitsfläche.</summary>
    procedure FitToContent;
    /// <summary>Knopf ACaption in der Leiste, breit genug für die Beschriftung.</summary>
    function AddButton(const ACaption: string; AAlign: TAlign): TButton;
    /// <summary>Kästchen umgeschaltet: Muster an- bzw. abschalten.</summary>
    procedure ItemChecked(Sender: TObject; Item: TListItem);
    /// <summary>Auswahl geändert: Knöpfe anpassen.</summary>
    procedure ItemSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Lernzähler der gewählten Zeile vergessen und die Zeile neu füllen.</summary>
    procedure ForgetClick(Sender: TObject);
    /// <summary>Zum ersten Beleg der gewählten Zeile springen.</summary>
    procedure GoToClick(Sender: TObject);
    /// <summary>Knöpfe nur mit Auswahl; der Sprung zum Beispiel nur mit Beleg.</summary>
    procedure UpdateButtons;
  public
    /// <summary>Liste mit den Zeilen AItems (kopiert) und den Rückrufen AEvents bauen und füllen.</summary>
    constructor CreateList(AOwner: TComponent; const AItems: TArray<TAtlasLearnedListItem>;
      const AEvents: TAtlasLearnedListEvents);
  end;

  TAtlasLearnedList = class
  public
    /// <summary>Modal; kehrt mit „Schließen“ oder Esc zurück.</summary>
    class procedure Execute(const AItems: TArray<TAtlasLearnedListItem>; const AEvents: TAtlasLearnedListEvents);
      static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.CommCtrl,
  System.Types,
  System.Math,
  Vcl.Graphics,
  Atlas.Vcl.Controls.WrapLabel;

const
  cTexts: array[TAtlasLearnedText] of TAtlasUiText = (
    (De: 'Gelernte Vorschläge'; En: 'Learned suggestions'),
    (De: 'Was im Projekt meist auf einen Auslöser folgt. Das Kästchen schaltet ein Muster ab, „Vergessen“ löscht, ' +
      'wie ' + 'oft es übernommen oder verworfen wurde.';
     En: 'What usually follows a trigger in the project. The check box turns a pattern off, "Forget" clears how ' +
      'often ' + 'it was accepted or discarded.'),
    (De: 'Noch keine Muster ab zwei Stellen. Atlas lernt beim Indizieren aus dem Projekt und aus ' +
      'suggestions.patterns ' + 'in atlas.json.';
     En: 'No patterns with two or more places yet. Atlas learns while indexing the project and from ' +
      'suggestions.patterns in atlas.json.'),
    (De: 'Die Liste ist nicht verfügbar: Der Atlas-Server läuft nicht oder antwortet nicht.';
     En: 'The list is not available: the Atlas server is not running or does not answer.'),
    (De: 'Auslöser'; En: 'Trigger'),
    (De: 'Folge'; En: 'Follow-up'),
    (De: 'Anteil'; En: 'Share'),
    (De: 'Stellen'; En: 'Places'),
    (De: 'Herkunft'; En: 'Origin'),
    (De: 'Genutzt'; En: 'Used'),
    (De: 'Projekt'; En: 'Project'),
    (De: 'atlas.json'; En: 'atlas.json'),
    (De: '%d× übernommen, %d× verworfen'; En: '%d× accepted, %d× discarded'),
    (De: 'Vergessen'; En: 'Forget'),
    (De: 'Zum Beleg'; En: 'Go to example'),
    (De: 'Schließen'; En: 'Close'));

{ TAtlasLearnedTexts }

class function TAtlasLearnedTexts.Text(AId: TAtlasLearnedText): string;
begin
  Result := cTexts[AId].Text;
end;

function T(AId: TAtlasLearnedText): string;
begin
  Result := TAtlasLearnedTexts.Text(AId);
end;

const
  /// <summary>Maße in Pixeln bei 96 dpi.</summary>
  cWindowWidth = 860;
  cMinWidth = 520;
  cMinHeight = 280;
  cGap = 8;
  cButtonBarHeight = 44;
  cButtonPadding = 32;
  cButtonMinWidth = 90;
  /// <summary>Spalte „Folge“ füllt den Rest, mindestens so breit.</summary>
  cFollowMinWidth = 160;
  /// <summary>Übrige Spalten nach Inhalt, höchstens so breit.</summary>
  cColumnMaxWidth = 320;
  /// <summary>Anfangs so viele Zeilen sichtbar, mehr nur mit Rollen.</summary>
  cInitialRows = 18;
  cColumnFollow = 1;

{ TAtlasLearnedListWindow }

constructor TAtlasLearnedListWindow.CreateList(AOwner: TComponent; const AItems: TArray<TAtlasLearnedListItem>;
  const AEvents: TAtlasLearnedListEvents);
begin
  inherited CreateDialog(AOwner, T(TAtlasLearnedText.Title), cWindowWidth);
  FItems := Copy(AItems);
  FEvents := AEvents;
  Build;
end;

procedure TAtlasLearnedListWindow.Fill(AItem: TListItem; const ARow: TAtlasLearnedListItem);
var
  mOrigin: string;
begin
  mOrigin := T(TAtlasLearnedText.OriginProject);
  if ARow.Pattern.Team then
  begin
    mOrigin := T(TAtlasLearnedText.OriginTeam);
  end;
  AItem.Caption := ARow.Pattern.Trigger;
  AItem.SubItems.Clear;
  AItem.SubItems.Add(ARow.Pattern.Text);
  AItem.SubItems.Add(Format('%d %%', [ARow.Pattern.Share]));
  AItem.SubItems.Add(Format('%d / %d', [ARow.Pattern.Count, ARow.Pattern.Total]));
  AItem.SubItems.Add(mOrigin);
  AItem.SubItems.Add(Format(T(TAtlasLearnedText.Used), [ARow.Accepted, ARow.Rejected]));
  AItem.Checked := ARow.On_;
end;

procedure TAtlasLearnedListWindow.Build;
begin
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  // Reihenfolge: Leiste unten und Einleitung oben vor der Liste, die den Rest füllt.
  BuildButtons;
  BuildIntro;
  BuildList;
  FillList;
  FitToContent;
  FList.OnItemChecked := ItemChecked;
  FList.OnSelectItem := ItemSelected;
  FList.OnDblClick := GoToClick;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    ActiveControl := FList;
  end;
  UpdateButtons;
end;

procedure TAtlasLearnedListWindow.BuildIntro;
begin
  // Umbrechende Beschriftung: Ein TLabel behielte die Höhe, die es bei seiner Anfangsbreite (65 Pixel) hatte.
  FIntro := TAtlasWrapLabel.Create(Self);
  FIntro.Top := 0;
  FIntro.AlignWithMargins := True;
  FIntro.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap));
  FIntro.Caption := T(TAtlasLearnedText.Intro);
  if Length(FItems) = 0 then
  begin
    FIntro.Caption := FIntro.Caption + sLineBreak + sLineBreak + T(TAtlasLearnedText.Empty);
  end;
  FIntro.Align := alTop;
  FIntro.Parent := Self;
end;

procedure TAtlasLearnedListWindow.BuildButtons;
var
  mClose: TButton;
begin
  FButtons := TPanel.Create(Self);
  // Lage vor Align und Parent: Sonst kann die VCL die Reihenfolge beim Anlegen des Fensters vertauschen.
  FButtons.Top := ClientHeight;
  FButtons.Height := ScaleValue(cButtonBarHeight);
  FButtons.BevelOuter := bvNone;
  FButtons.ShowCaption := False;
  FButtons.Align := alBottom;
  FButtons.Parent := Self;
  FForget := AddButton(T(TAtlasLearnedText.Forget), alLeft);
  FForget.OnClick := ForgetClick;
  FGoTo := AddButton(T(TAtlasLearnedText.GoToExample), alLeft);
  FGoTo.Left := FForget.Left + FForget.Width + 1;
  FGoTo.OnClick := GoToClick;
  mClose := AddButton(T(TAtlasLearnedText.Close), alRight);
  mClose.ModalResult := mrOk;
  mClose.Cancel := True;
  mClose.Default := True;
end;

procedure TAtlasLearnedListWindow.BuildList;
begin
  FList := TAtlasListView.Create(Self);
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(ScaleValue(cGap), 0, ScaleValue(cGap), 0);
  FList.Align := alClient;
  FList.Parent := Self;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Sortable := True;
  // Breiten setzt FitToContent nach dem Inhalt; hier nur die Spalten.
  FList.AddColumn(T(TAtlasLearnedText.ColumnTrigger), 0);
  FList.AddColumn(T(TAtlasLearnedText.ColumnFollow), 0);
  FList.AddColumn(T(TAtlasLearnedText.ColumnShare), 0, taRightJustify);
  FList.AddColumn(T(TAtlasLearnedText.ColumnCount), 0, taRightJustify);
  FList.AddColumn(T(TAtlasLearnedText.ColumnOrigin), 0);
  FList.AddColumn(T(TAtlasLearnedText.ColumnUsed), 0);
end;

procedure TAtlasLearnedListWindow.FillList;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  // Ohne Fenster nimmt die Liste keine Zeilen an (Items braucht ein Handle).
  FList.HandleNeeded;
  FFilling := True;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FItems) do
    begin
      mItem := FList.Items.Add;
      mItem.Data := Pointer(mIndex);
      Fill(mItem, FItems[mIndex]);
    end;
  finally
    FList.Items.EndUpdate;
    FFilling := False;
  end;
end;

procedure TAtlasLearnedListWindow.FitToContent;
var
  mArea, mRow: TRect;
  mWidth, mIndex, mRows, mRowHeight, mHeight: Integer;
begin
  mArea := MainFormWorkArea;
  FList.FillColumn(cColumnFollow, cFollowMinWidth);
  FList.FitColumnsToContent(cColumnMaxWidth);
  // Breit genug für alle Spalten samt ganzer Folge, Rand und senkrechter Rollleiste.
  mWidth := FList.ContentWidth(cColumnFollow) + 2 * ScaleValue(cGap) +
    MulDiv(GetSystemMetrics(SM_CXVSCROLL), CurrentPPI, Screen.PixelsPerInch) + ScaleValue(cGap);
  for mIndex := 0 to FList.Columns.Count - 1 do
  begin
    if mIndex <> cColumnFollow then
    begin
      Inc(mWidth, FList.Columns[mIndex].Width);
    end;
  end;
  ClientWidth := Max(Min(mWidth, mArea.Width * cMaxScreenShare div 100), ScaleValue(cMinWidth));
  // Ohne Fenster ordnet die VCL nicht an: Breite der Einleitung und damit ihre Höhe wären die vorläufigen.
  HandleNeeded;
  Realign;
  // Ohne Zeile: Schrifthöhe plus Rand.
  mRowHeight := Abs(FList.Font.Height) + ScaleValue(cGap);
  if (FList.Items.Count > 0) and ListView_GetItemRect(FList.Handle, 0, mRow, LVIR_BOUNDS) then
  begin
    mRowHeight := mRow.Height;
  end;
  mRows := Max(Min(FList.Items.Count, cInitialRows), 1);
  // Kopfzeile etwa so hoch wie eine Zeile, dazu Rahmen der Liste.
  mHeight := FIntro.Top + FIntro.Height + FIntro.Margins.Bottom + (mRows + 2) * mRowHeight + FButtons.Height;
  ClientHeight := Max(Min(mHeight, mArea.Height * cMaxScreenShare div 100), ScaleValue(cMinHeight));
  Constraints.MinWidth := Width - ClientWidth + ScaleValue(cMinWidth);
  Constraints.MinHeight := Height - ClientHeight + ScaleValue(cMinHeight);
end;

function TAtlasLearnedListWindow.AddButton(const ACaption: string; AAlign: TAlign): TButton;
var
  mBitmap: TBitmap;
begin
  Result := TButton.Create(Self);
  Result.Caption := ACaption;
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font.Assign(Font);
    Result.Width := Max(mBitmap.Canvas.TextWidth(ACaption) + ScaleValue(cButtonPadding), ScaleValue(cButtonMinWidth));
  finally
    mBitmap.Free;
  end;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap), 0, ScaleValue(cGap));
  if AAlign = alRight then
  begin
    Result.Margins.SetBounds(0, ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap));
  end;
  Result.Align := AAlign;
  Result.Parent := FButtons;
end;

procedure TAtlasLearnedListWindow.ItemChecked(Sender: TObject; Item: TListItem);
var
  mIndex: Integer;
begin
  if FFilling or (Item = nil) then
  begin
    Exit;
  end;
  mIndex := NativeInt(Item.Data);
  FItems[mIndex].On_ := Item.Checked;
  if Assigned(FEvents.Toggle) then
  begin
    FEvents.Toggle(mIndex, Item.Checked);
  end;
end;

procedure TAtlasLearnedListWindow.ItemSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateButtons;
end;

procedure TAtlasLearnedListWindow.ForgetClick(Sender: TObject);
var
  mIndex: Integer;
begin
  if (FList.Selected = nil) or not Assigned(FEvents.Forget) then
  begin
    Exit;
  end;
  mIndex := NativeInt(FList.Selected.Data);
  FItems[mIndex] := FEvents.Forget(mIndex);
  FFilling := True;
  try
    Fill(FList.Selected, FItems[mIndex]);
  finally
    FFilling := False;
  end;
end;

procedure TAtlasLearnedListWindow.GoToClick(Sender: TObject);
begin
  if (FList.Selected <> nil) and Assigned(FEvents.GoTo_) and
    (Length(FItems[NativeInt(FList.Selected.Data)].Pattern.Evidence) > 0) then
  begin
    FEvents.GoTo_(NativeInt(FList.Selected.Data));
  end;
end;

procedure TAtlasLearnedListWindow.UpdateButtons;
var
  mSelected: Boolean;
begin
  mSelected := FList.Selected <> nil;
  FForget.Enabled := mSelected;
  FGoTo.Enabled := mSelected and (Length(FItems[NativeInt(FList.Selected.Data)].Pattern.Evidence) > 0);
end;

{ TAtlasLearnedList }

class procedure TAtlasLearnedList.Execute(const AItems: TArray<TAtlasLearnedListItem>;
  const AEvents: TAtlasLearnedListEvents);
var
  mWindow: TAtlasLearnedListWindow;
begin
  mWindow := TAtlasLearnedListWindow.CreateList(nil, AItems, AEvents);
  try
    mWindow.ShowModal;
  finally
    mWindow.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Typing.Hosting.LearnedList', cTexts);

end.
