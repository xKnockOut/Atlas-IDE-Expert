/// <summary>Eingabefeld für den Namen eines benannten Lesezeichens bzw. für „Gehe zu Zeile …“, reine VCL.</summary>
/// <remarks>
/// Name eines benannten Lesezeichens (#622): kleines Eingabefeld mit dem
/// Vorschlag (kurzer Methodenname und Zeilenbeginn, ganz markiert, sodass
/// Tippen ihn ersetzt), „Setzen“ und „Abbrechen“. Enter setzt, Esc bricht ab;
/// ohne Namen bleibt „Setzen“ gesperrt. Reine VCL; gespeichert wird vom
/// Aufrufer. Auch zum Umbenennen aus der Befehlspalette nutzbar.
/// ExecuteLine: dasselbe Feld für „Gehe zu Zeile …“ im Menü der Spalte; nur
/// Ziffern, „Springen“ nur mit einer Zeile zwischen 1 und der Zeilenzahl.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasBookmarkDialog = class(TAtlasDialog)
  private
    FPrompt: TLabel;
    FEdit: TEdit;
    FOk: TButton;
    FCancel: TButton;
    /// <summary>> 0: Eingabe einer Zeile 1..FLineCount statt eines Namens (ExecuteLine).</summary>
    FLineCount: Integer;
    /// <summary>True, wenn die Eingabe gilt: eine Zeile im erlaubten Bereich bzw. ein nicht leerer Name.</summary>
    function Accepted: Boolean;
    /// <summary>Eingabe geändert: „Setzen“ bzw. „Springen“ nur mit gültiger Eingabe.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>„Setzen“ bzw. „Springen“: schließt mit mrOk, wenn die Eingabe gilt.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>„Abbrechen“: schließt mit mrCancel.</summary>
    procedure CancelClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog mit Titel ATitle und dem Vorschlag AName (ganz markiert).</summary>
    constructor CreateDialog(AOwner: TComponent; const ATitle, AName: string);
    /// <summary>Name ohne Leerraum am Rand.</summary>
    function BookmarkName: string;
    /// <summary>Eingabe einer Zeile 1..ALineCount statt eines Namens (Text, Knopf „Springen“, nur Ziffern).
    /// </summary>
    procedure UseForLine(ALineCount: Integer);
    /// <summary>Zeigt den Dialog modal; True mit Namen in AName, False bei Abbrechen.</summary>
    class function Execute(const ATitle: string; var AName: string): Boolean; static;
    /// <summary>„Gehe zu Zeile …“: Vorschlag ACurrentLine (0-basiert), Zeilen 1..ALineCount; True mit der
    /// 0-basierten Zeile in ALine, False bei Abbrechen.</summary>
    class function ExecuteLine(ACurrentLine, ALineCount: Integer; out ALine: Integer): Boolean; static;
    /// <summary>Hinweis über dem Eingabefeld.</summary>
    property Prompt: TLabel read FPrompt;
    /// <summary>Eingabefeld.</summary>
    property Edit: TEdit read FEdit;
    /// <summary>Knopf „Setzen“ bzw. „Springen“.</summary>
    property OkButton: TButton read FOk;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Höhe der Knopfleiste unten, logische Pixel.
  cBottomHeight = 44;
  cDialogWidth = 460;

{ TAtlasBookmarkDialog }

constructor TAtlasBookmarkDialog.CreateDialog(AOwner: TComponent; const ATitle, AName: string);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, ATitle, cDialogWidth);
  BorderIcons := [biSystemMenu];

  FPrompt := TLabel.Create(Self);
  FPrompt.Parent := Self;
  FPrompt.Align := alTop;
  FPrompt.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FPrompt, cGap, cGap, cGap, cGap div 2);
  FPrompt.ShowAccelChar := False;
  FPrompt.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksDialogPrompt);

  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.Align := alTop;
  FEdit.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FEdit, cGap, 0, cGap, 0);
  FEdit.Top := FPrompt.Top + FPrompt.Height + 1;
  FEdit.Text := AName;
  FEdit.OnChange := EditChange;
  FPrompt.FocusControl := FEdit;

  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  // Rechts „Abbrechen“, links davon „Setzen“.
  FCancel := NewFooterButton(mBottom, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksDialogCancel),
    CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := NewFooterButton(mBottom, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksDialogOk), OkClick);
  FOk.Default := True;
  FOk.Left := FCancel.Left - FOk.Width - ScaleValue(cGap);

  ClientHeight := FEdit.Top + FEdit.Height + ScaleValue(cGap) + mBottom.Height;
  // Vorschlag beim Öffnen ganz markiert (AutoSelect): Tippen ersetzt ihn, Enter übernimmt ihn.
  FEdit.AutoSelect := True;
  ActiveControl := FEdit;
  EditChange(FEdit);
end;

procedure TAtlasBookmarkDialog.UseForLine(ALineCount: Integer);
begin
  FLineCount := ALineCount;
  FPrompt.Caption := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.GoToLinePrompt, [ALineCount]);
  FOk.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.GoToLineOk);
  FEdit.NumbersOnly := True;
  EditChange(FEdit);
end;

function TAtlasBookmarkDialog.Accepted: Boolean;
var
  mLine: Integer;
begin
  if FLineCount > 0 then
  begin
    Result := TAtlasQuickInput.TryLineInput(FEdit.Text, FLineCount, mLine);
  end
  else
  begin
    Result := BookmarkName <> '';
  end;
end;

procedure TAtlasBookmarkDialog.EditChange(Sender: TObject);
begin
  FOk.Enabled := Accepted;
end;

procedure TAtlasBookmarkDialog.OkClick(Sender: TObject);
begin
  if not Accepted then
  begin
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasBookmarkDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TAtlasBookmarkDialog.BookmarkName: string;
begin
  Result := Trim(FEdit.Text);
end;

class function TAtlasBookmarkDialog.Execute(const ATitle: string; var AName: string): Boolean;
var
  mDialog: TAtlasBookmarkDialog;
begin
  mDialog := TAtlasBookmarkDialog.CreateDialog(nil, ATitle, AName);
  try
    Result := (mDialog.ShowModal = mrOk) and (mDialog.BookmarkName <> '');
    if Result then
    begin
      AName := mDialog.BookmarkName;
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasBookmarkDialog.ExecuteLine(ACurrentLine, ALineCount: Integer; out ALine: Integer): Boolean;
var
  mDialog: TAtlasBookmarkDialog;
begin
  ALine := -1;
  mDialog := TAtlasBookmarkDialog.CreateDialog(nil, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.GoToLineTitle),
    IntToStr(ACurrentLine + 1));
  try
    mDialog.UseForLine(ALineCount);
    Result := (mDialog.ShowModal = mrOk) and
      TAtlasQuickInput.TryLineInput(mDialog.Edit.Text, ALineCount, ALine);
  finally
    mDialog.Free;
  end;
end;

end.
