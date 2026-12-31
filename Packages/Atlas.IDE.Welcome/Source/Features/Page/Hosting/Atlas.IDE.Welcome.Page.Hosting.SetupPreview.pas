/// <summary>Vorschau vor „atlas.json anlegen“: Ziel, Vorlage und Inhalt, geschrieben wird nur mit „Anlegen“.</summary>
/// <remarks>
/// Vorschau vor „atlas.json anlegen“ in der Einrichtungskarte der
/// Willkommensseite (#759), ohne Open Tools API: zeigt Ziel, Vorlage und den
/// vollständigen Inhalt der Datei. Geschrieben wird nur nach „Anlegen“; Esc
/// und „Abbrechen“ schreiben nichts. Der Inhalt ist nur lesbar: Wer ihn ändern
/// will, legt die Datei an und öffnet sie danach in den Projekteinstellungen.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.SetupPreview;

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
  TAtlasSetupPreviewDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 560;
    cContentHeight = 300;
  private
    FIntro: TLabel;
    FContent: TMemo;
    FCreate: TButton;
    FCancel: TButton;
  public
    /// <summary>AConfigName = Dateiname (atlas.json), AProjectName = Datei, neben der sie liegt, ATemplate =
    /// Name der Vorlage, AText = Inhalt.</summary>
    constructor CreateDialog(AOwner: TComponent; const AConfigName, AProjectName, ATemplate, AText: string);
    /// <summary>Modal fragen; True nur nach „Anlegen“. APrepare (darf nil sein) kann das Fenster vorher dem
    /// Thema der IDE anpassen.</summary>
    class function Confirm(const AConfigName, AProjectName, ATemplate, AText: string;
      const APrepare: TProc<TForm>): Boolean; static;
    /// <summary>Einleitung mit Ziel und Vorlage.</summary>
    property Intro: TLabel read FIntro;
    /// <summary>Inhalt der Datei, nur lesbar.</summary>
    property Content: TMemo read FContent;
    /// <summary>Knopf „Anlegen“.</summary>
    property CreateButton: TButton read FCreate;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;

{ TAtlasSetupPreviewDialog }

constructor TAtlasSetupPreviewDialog.CreateDialog(AOwner: TComponent; const AConfigName, AProjectName,
  ATemplate, AText: string);
var
  mButtons: TFlowPanel;
begin
  inherited CreateDialog(AOwner, TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeSetupPreviewTitle, [AConfigName]),
    cDialogWidth);

  FIntro := TAtlasWrapLabel.Create(Self);
  FIntro.Parent := Self;
  FIntro.Align := alTop;
  FIntro.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FIntro, cGap, cGap, cGap, 0);
  FIntro.ShowAccelChar := False;
  FIntro.Caption := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeSetupPreviewIntro, [AConfigName, AProjectName,
    ATemplate]);

  FContent := TMemo.Create(Self);
  FContent.Parent := Self;
  FContent.Align := alTop;
  FContent.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FContent, cGap, cGap, cGap, 0);
  FContent.Top := FIntro.Top + FIntro.Height + 1;
  FContent.Height := ScaleValue(cContentHeight);
  FContent.ReadOnly := True;
  FContent.ScrollBars := ssBoth;
  FContent.WordWrap := False;
  FContent.Font.Name := 'Consolas';
  FContent.Text := AText;

  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := FContent.Top + FContent.Height + 1;
  FCreate := NewTextButton(mButtons, TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSetupPreviewCreate),
    cButtonPadding, cGap);
  FCreate.ModalResult := mrOk;
  FCreate.Default := True;
  FCancel := NewTextButton(mButtons, TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSetupPreviewCancel),
    cButtonPadding, cGap);
  FCancel.ModalResult := mrCancel;
  FCancel.Cancel := True;
  ActiveControl := FCreate;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
end;

class function TAtlasSetupPreviewDialog.Confirm(const AConfigName, AProjectName, ATemplate, AText: string;
  const APrepare: TProc<TForm>): Boolean;
var
  mDialog: TAtlasSetupPreviewDialog;
begin
  mDialog := TAtlasSetupPreviewDialog.CreateDialog(nil, AConfigName, AProjectName, ATemplate, AText);
  try
    if Assigned(APrepare) then
    begin
      APrepare(mDialog);
    end;
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
