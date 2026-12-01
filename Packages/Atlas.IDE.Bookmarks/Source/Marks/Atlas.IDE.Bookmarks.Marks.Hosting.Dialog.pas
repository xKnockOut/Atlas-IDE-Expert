unit Atlas.IDE.Bookmarks.Marks.Hosting.Dialog;

// Name eines benannten Lesezeichens (#622): kleines Eingabefeld mit dem
// Vorschlag (kurzer Methodenname und Zeilenbeginn, ganz markiert, sodass
// Tippen ihn ersetzt), „Setzen“ und „Abbrechen“. Enter setzt, Esc bricht ab;
// ohne Namen bleibt „Setzen“ gesperrt. Reine VCL; gespeichert wird vom
// Aufrufer. Auch zum Umbenennen aus der Befehlspalette nutzbar.
// ExecuteLine: dasselbe Feld für „Gehe zu Zeile …“ im Menü der Spalte; nur
// Ziffern, „Springen“ nur mit einer Zeile zwischen 1 und der Zeilenzahl.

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
    function Accepted: Boolean;
    procedure EditChange(Sender: TObject);
    procedure OkClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  public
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
    property Prompt: TLabel read FPrompt;
    property Edit: TEdit read FEdit;
    property OkButton: TButton read FOk;
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Quick,
  Atlas.IDE.Bookmarks.Marks.Hosting.Strings,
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
  FPrompt.Caption := TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.BookmarksDialogPrompt);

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
  FCancel := NewFooterButton(mBottom, TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.BookmarksDialogCancel),
    CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := NewFooterButton(mBottom, TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.BookmarksDialogOk), OkClick);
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
  FPrompt.Caption := TAtlasBookmarksStrings.Fmt(TAtlasBookmarksTextId.GoToLinePrompt, [ALineCount]);
  FOk.Caption := TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.GoToLineOk);
  FEdit.NumbersOnly := True;
  EditChange(FEdit);
end;

function TAtlasBookmarkDialog.Accepted: Boolean;
var
  mLine: Integer;
begin
  if FLineCount > 0 then
  begin
    Result := TAtlasQuickBookmarks.TryLineInput(FEdit.Text, FLineCount, mLine);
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
  mDialog := TAtlasBookmarkDialog.CreateDialog(nil, TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.GoToLineTitle),
    IntToStr(ACurrentLine + 1));
  try
    mDialog.UseForLine(ALineCount);
    Result := (mDialog.ShowModal = mrOk) and
      TAtlasQuickBookmarks.TryLineInput(mDialog.Edit.Text, ALineCount, ALine);
  finally
    mDialog.Free;
  end;
end;

end.
