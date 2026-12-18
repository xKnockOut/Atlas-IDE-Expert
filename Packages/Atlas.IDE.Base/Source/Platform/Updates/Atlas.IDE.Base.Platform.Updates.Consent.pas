/// <summary>Rückfrage zur Update-Prüfung beim ersten Start: nicht modales Fenster unten rechts.</summary>
/// <remarks>
/// Rückfrage zur Update-Prüfung beim ersten Start (#495): ein kleines, nicht
/// modales Fenster unten rechts im Hauptfenster wie beim abgesicherten Start
/// (#722), damit der Start der IDE nie wartet. „Ja, prüfen“ und „Nein“
/// schließen das Fenster und führen die Aktion danach aus; Schließen über das
/// Kreuz entscheidet nichts (der Aufrufer fragt beim nächsten Start wieder).</remarks>
unit Atlas.IDE.Base.Platform.Updates.Consent;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Images.Symbol,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasUpdateConsent = class(TAtlasAnswerDialog)
  private
    FText: TLabel;
    FSymbol: TAtlasSymbolImage;
    FYes: TButton;
    FNo: TButton;
    FOnYes: TProc;
    FOnNo: TProc;
    /// <summary>Neuer Knopf ACaption auf AParent, der AClick auslöst.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Knopf „Ja, prüfen“: ruft OnYes.</summary>
    procedure YesClick(Sender: TObject);
    /// <summary>Knopf „Nein“: ruft OnNo.</summary>
    procedure NoClick(Sender: TObject);
    /// <summary>Fenster gibt sich beim Schließen frei.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  public
    /// <summary>Fenster mit Text, Atlas-Symbol und beiden Knöpfen.</summary>
    constructor CreateConsent(AOwner: TComponent);
    /// <summary>Unten rechts in AArea (Bildschirm) zeigen, nicht modal.</summary>
    procedure ShowIn(const AArea: TRect);
    /// <summary>Text der Frage.</summary>
    property TextLabel: TLabel read FText;
    /// <summary>Atlas-Symbol.</summary>
    property Symbol: TAtlasSymbolImage read FSymbol;
    /// <summary>Knopf „Ja, prüfen“.</summary>
    property YesButton: TButton read FYes;
    /// <summary>Knopf „Nein“.</summary>
    property NoButton: TButton read FNo;
    /// <summary>Antwort ja.</summary>
    property OnYes: TProc read FOnYes write FOnYes;
    /// <summary>Antwort nein.</summary>
    property OnNo: TProc read FOnNo write FOnNo;
  end;

implementation

uses
  Atlas.Plugin.Style.Symbol,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Plugin.Updates.Strings;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 24;
  cConsentWidth = 420;

{ TAtlasUpdateConsent }

constructor TAtlasUpdateConsent.CreateConsent(AOwner: TComponent);
var
  mButtons: TFlowPanel;
begin
  inherited CreateDialog(AOwner, TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesConsentTitle), cConsentWidth);
  BorderStyle := bsToolWindow;
  BorderIcons := [biSystemMenu];
  Position := poDesigned;
  OnClose := FormClose;

  // Atlas-Symbol (#751) links neben dem Text.
  FSymbol := TAtlasSymbolImage.Create(Self);
  FSymbol.Parent := Self;
  FSymbol.LogicalSize := TAtlasSymbol.cHeaderSize;
  FSymbol.Left := FSymbol.ScaleValue(cGap);
  FSymbol.Top := FSymbol.ScaleValue(cGap);
  FText := TAtlasWrapLabel.Create(Self);
  FText.Parent := Self;
  FText.Align := alTop;
  FText.AlignWithMargins := True;
  FText.Margins.SetBounds(2 * cGap + FSymbol.Width, FText.ScaleValue(cGap), FText.ScaleValue(cGap), 0);
  FText.Caption := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesConsentText);

  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := FText.Top + FText.Height + 1;
  FYes := AddButton(mButtons, TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesConsentYes), YesClick);
  FNo := AddButton(mButtons, TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesConsentNo), NoClick);
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
  if ClientHeight < FSymbol.Top + FSymbol.Height + cGap then
  begin
    ClientHeight := FSymbol.Top + FSymbol.Height + ScaleValue(cGap);
  end;
end;

function TAtlasUpdateConsent.AddButton(AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := NewTextButton(AParent, ACaption, cButtonPadding, cGap);
  Result.OnClick := AClick;
end;

procedure TAtlasUpdateConsent.YesClick(Sender: TObject);
begin
  Answer(FOnYes);
end;

procedure TAtlasUpdateConsent.NoClick(Sender: TObject);
begin
  Answer(FOnNo);
end;

procedure TAtlasUpdateConsent.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
end;

procedure TAtlasUpdateConsent.ShowIn(const AArea: TRect);
begin
  Left := AArea.Right - Width - ScaleValue(cGap);
  Top := AArea.Bottom - Height - ScaleValue(cGap);
  // Nicht modal: Die IDE arbeitet weiter, während die Frage offen ist.
  Show;
end;

end.
