/// <summary>Eingabedialog für „Herkunft einer Ausgabe“ mit mehrzeiligem Textfeld.</summary>
/// <remarks>
/// Eingabe für „Herkunft einer Ausgabe“ (#2613): Hinweis, mehrzeiliges Textfeld für die eingefügte Ausgabe
/// (Logzeilen, Fehlermeldung) und die Knöpfe „Suchen“ und „Abbrechen“. Enter beginnt eine neue Zeile, Strg+Enter
/// sucht, Esc bricht ab; ohne Text sucht „Suchen“ nicht. Reine VCL; die Texte reicht der Aufrufer herein, die
/// Suche macht er selbst.</remarks>
unit Atlas.IDE.Search.OutputSource.Hosting.Dialog;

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
  /// <summary>Texte des Dialogs in der Sprache von Base.</summary>
  TAtlasOutputDialogTexts = record
    Title: string;
    Hint: string;
    Search: string;
    Cancel: string;
  end;

  TAtlasOutputDialog = class(TAtlasDialog)
  private
    FHint: TLabel;
    FMemo: TMemo;
    FSearch: TButton;
    FCancel: TButton;
    /// <summary>Klick auf „Suchen“: übernimmt den Text.</summary>
    procedure SearchClick(Sender: TObject);
    /// <summary>Klick auf „Abbrechen“: schließt den Dialog.</summary>
    procedure CancelClick(Sender: TObject);
  public
    /// <summary>Legt den Dialog mit den Texten ATexts und dem Anfangstext AText an.</summary>
    constructor CreateDialog(AOwner: TComponent; const ATexts: TAtlasOutputDialogTexts; const AText: string);
    /// <summary>Wie „Suchen“: schließt mit mrOk, solange Text da ist.</summary>
    procedure Accept;
    /// <summary>Eingefügter Text ohne Leerraum am Rand, Zeilen mit #10 getrennt.</summary>
    function OutputText: string;
    /// <summary>Zeigt den Dialog modal, vorbelegt mit AText; True mit dem Text in AText, False bei Abbrechen.
    /// </summary>
    class function Execute(const ATexts: TAtlasOutputDialogTexts; var AText: string): Boolean; static;
    /// <summary>Mehrzeiliges Feld für die eingefügte Ausgabe.</summary>
    property Memo: TMemo read FMemo;
    /// <summary>Hinweis über dem Feld.</summary>
    property HintLabel: TLabel read FHint;
    /// <summary>Knopf „Suchen“.</summary>
    property SearchButton: TButton read FSearch;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Höhe der Knopfleiste unten, logische Pixel.
  cBottomHeight = 44;
  cDialogWidth = 600;
  cDialogHeight = 320;

{ TAtlasOutputDialog }

constructor TAtlasOutputDialog.CreateDialog(AOwner: TComponent; const ATexts: TAtlasOutputDialogTexts;
  const AText: string);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  Caption := ATexts.Title;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  ClientHeight := ScaleValue(cDialogHeight);
  KeyPreview := False;

  FHint := TAtlasWrapLabel.Create(Self);
  FHint.Parent := Self;
  FHint.Align := alTop;
  FHint.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FHint, cGap, cGap, cGap, cGap div 2);
  FHint.ShowAccelChar := False;
  FHint.Caption := ATexts.Hint;

  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  // Rechts „Abbrechen“, links davon „Suchen“.
  FCancel := NewFooterButton(mBottom, ATexts.Cancel, CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FSearch := NewFooterButton(mBottom, ATexts.Search, SearchClick);
  FSearch.Left := FCancel.Left - FSearch.Width - ScaleValue(cGap);

  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.Align := alClient;
  FMemo.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FMemo, cGap, 0, cGap, 0);
  FMemo.ScrollBars := ssBoth;
  FMemo.WordWrap := False;
  FMemo.WantReturns := True;
  FMemo.WantTabs := False;
  AcceptOnCtrlEnter(FMemo, Accept);
  FMemo.Lines.Text := AText.Replace(#13#10, #10).Replace(#10, #13#10);
  FHint.FocusControl := FMemo;
  ActiveControl := FMemo;
end;

procedure TAtlasOutputDialog.SearchClick(Sender: TObject);
begin
  Accept;
end;

procedure TAtlasOutputDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TAtlasOutputDialog.Accept;
begin
  if OutputText <> '' then
  begin
    ModalResult := mrOk;
  end;
end;

function TAtlasOutputDialog.OutputText: string;
begin
  Result := FMemo.Lines.Text.Replace(#13#10, #10).Replace(#13, #10).Trim;
end;

class function TAtlasOutputDialog.Execute(const ATexts: TAtlasOutputDialogTexts; var AText: string): Boolean;
var
  mDialog: TAtlasOutputDialog;
begin
  mDialog := TAtlasOutputDialog.CreateDialog(nil, ATexts, AText);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AText := mDialog.OutputText;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
