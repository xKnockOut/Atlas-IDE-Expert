/// <summary>Hinweis des abgesicherten Starts: kleines, nicht modales Fenster unten rechts im Hauptfenster.</summary>
/// <remarks>
/// Hinweis des abgesicherten Starts (#722): ein kleines, nicht modales Fenster
/// unten rechts im Hauptfenster, das den Start der IDE nie blockiert.
/// - Rückfrage nach einem Absturz: „Abgesichert starten“, „Normal starten“,
///   „Details“.
/// - Abgesichert gestartet: „Normal weiterarbeiten“, „Schnellschalter…“,
///   „Einstellungen auf den Stand vor … zurücksetzen“ (nur mit gemerktem
///   Stand), „Details“.
/// „Details“ klappt die Angaben zur abgestürzten Sitzung und ihr anonymes
/// Protokoll auf, dazu „Diagnoselog exportieren…“ und „Fehlerbericht…“ (nur,
/// wenn der Aufrufer OnBugReport setzt); beide lassen das Fenster offen. Die
/// Knöpfe der Knopfreihe außer „Details“ schließen es und führen die Aktion
/// danach aus. Das Fenster kennt weder
/// Einstellungen noch Dateien: Text, Vorschlag und Details kommen vom Aufrufer.</remarks>
unit Atlas.Vcl.Diagnostics.SafeModeNotice;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog;

type
{$SCOPEDENUMS ON}
  TAtlasSafeNoticeKind = (Ask, Safe);
{$SCOPEDENUMS OFF}

  TAtlasSafeModeNotice = class(TAtlasAnswerDialog)
  private type
    /// <summary>Steuerelemente des Fensters.</summary>
    TParts = record
      Text: TLabel;
      Suggestion: TLabel;
      Buttons: TFlowPanel;
      PrimaryButton: TButton;
      SecondaryButton: TButton;
      RestoreButton: TButton;
      DetailsButton: TButton;
      DetailsPanel: TPanel;
      Details: TMemo;
      ExportButton: TButton;
      BugButton: TButton;
    end;

    /// <summary>Aktionen der Knöpfe, gesetzt vom Aufrufer.</summary>
    THandlers = record
      OnSafe: TProc;
      OnNormal: TProc;
      OnToggles: TProc;
      OnRestore: TProc;
      OnExportLog: TProc;
      OnBugReport: TProc;
    end;
  private
    FKind: TAtlasSafeNoticeKind;
    FParts: TParts;
    FHandlers: THandlers;
    /// <summary>Text und Vorschlag oben.</summary>
    procedure CreateTexts(const AText, ASuggestion: string);
    /// <summary>Knopfreihe je nach Art; ARestore = '' blendet „Zurücksetzen“ aus.</summary>
    procedure CreateButtons(const ARestore: string; AHasDetails: Boolean);
    /// <summary>Aufklappbare Details mit Export und Fehlerbericht.</summary>
    procedure CreateDetails(const ADetails: TArray<string>);
    /// <summary>Neuer Knopf ACaption in AParent, der AClick auslöst.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Erster Knopf: bei der Rückfrage abgesichert starten, sonst normal weiterarbeiten.</summary>
    procedure PrimaryClick(Sender: TObject);
    /// <summary>Zweiter Knopf: bei der Rückfrage normal starten, sonst die Schalter zeigen.</summary>
    procedure SecondaryClick(Sender: TObject);
    /// <summary>Knopf zum Wiederherstellen: antwortet mit OnRestore.</summary>
    procedure RestoreClick(Sender: TObject);
    /// <summary>Knopf für die Details: blendet sie ein oder aus.</summary>
    procedure DetailsClick(Sender: TObject);
    /// <summary>Knopf zum Exportieren des Protokolls: löst OnExportLog aus.</summary>
    procedure ExportClick(Sender: TObject);
    /// <summary>Knopf für den Fehlerbericht: löst OnBugReport aus.</summary>
    procedure BugClick(Sender: TObject);
    /// <summary>Gibt das Fenster beim Schließen frei.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    /// <summary>Höhe nach dem tatsächlichen Umbruch von Text und Knöpfen (erst mit Fenster bekannt).</summary>
    procedure FitNoticeHeight;
  public
    /// <summary>ARestore: Beschriftung von „Einstellungen auf den Stand vor … zurücksetzen“; '' blendet den Knopf
    /// aus (nur im abgesicherten Fenster). ADetails: Zeilen für „Details“.</summary>
    constructor CreateNotice(AOwner: TComponent; AKind: TAtlasSafeNoticeKind; const AText, ASuggestion,
      ARestore: string; const ADetails: TArray<string>);
    /// <summary>Unten rechts in AArea (Bildschirm) zeigen, nicht modal.</summary>
    procedure ShowIn(const AArea: TRect);
    /// <summary>Details auf- bzw. zuklappen.</summary>
    procedure ToggleDetails;
    /// <summary>True, wenn die Details zu sehen sind.</summary>
    function DetailsVisible: Boolean;
    /// <summary>Rückfrage nach Absturz oder Hinweis auf den abgesicherten Start.</summary>
    property Kind: TAtlasSafeNoticeKind read FKind;
    /// <summary>Text des Hinweises.</summary>
    property TextLabel: TLabel read FParts.Text;
    /// <summary>Vorschlag unter dem Text.</summary>
    property SuggestionLabel: TLabel read FParts.Suggestion;
    /// <summary>Erster Knopf.</summary>
    property PrimaryButton: TButton read FParts.PrimaryButton;
    /// <summary>Zweiter Knopf.</summary>
    property SecondaryButton: TButton read FParts.SecondaryButton;
    /// <summary>Knopf zum Wiederherstellen.</summary>
    property RestoreButton: TButton read FParts.RestoreButton;
    /// <summary>Knopf für die Details.</summary>
    property DetailsButton: TButton read FParts.DetailsButton;
    /// <summary>Knopf zum Exportieren des Protokolls.</summary>
    property ExportButton: TButton read FParts.ExportButton;
    /// <summary>Knopf für den Fehlerbericht.</summary>
    property BugButton: TButton read FParts.BugButton;
    /// <summary>Textfeld mit den Details.</summary>
    property Details: TMemo read FParts.Details;
    /// <summary>Rückfrage: „Abgesichert starten“.</summary>
    property OnSafe: TProc read FHandlers.OnSafe write FHandlers.OnSafe;
    /// <summary>„Normal starten“ bzw. „Normal weiterarbeiten“.</summary>
    property OnNormal: TProc read FHandlers.OnNormal write FHandlers.OnNormal;
    /// <summary>Die Schnellschalter zeigen.</summary>
    property OnToggles: TProc read FHandlers.OnToggles write FHandlers.OnToggles;
    /// <summary>Wiederherstellen gewählt.</summary>
    property OnRestore: TProc read FHandlers.OnRestore write FHandlers.OnRestore;
    /// <summary>Protokoll exportieren gewählt.</summary>
    property OnExportLog: TProc read FHandlers.OnExportLog write FHandlers.OnExportLog;
    /// <summary>Fehlerbericht (#108); ohne Zuweisung kein Knopf.</summary>
    property OnBugReport: TProc read FHandlers.OnBugReport write FHandlers.OnBugReport;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 24;
  cNoticeWidth = 460;
  cDetailsHeight = 220;
  // Vorläufige Höhe der Knopfreihe, bevor der unterste Knopf sie festlegt.
  cButtonsInitialHeight = 200;

{ TAtlasSafeModeNotice }

constructor TAtlasSafeModeNotice.CreateNotice(AOwner: TComponent; AKind: TAtlasSafeNoticeKind; const AText,
  ASuggestion, ARestore: string; const ADetails: TArray<string>);
begin
  inherited CreateDialog(AOwner, '', cNoticeWidth);
  FKind := AKind;
  Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeTitle);
  BorderStyle := bsToolWindow;
  BorderIcons := [biSystemMenu];
  Position := poDesigned;
  OnClose := FormClose;
  CreateTexts(AText, ASuggestion);
  CreateButtons(ARestore, Length(ADetails) > 0);
  CreateDetails(ADetails);
  ClientHeight := FParts.Buttons.Top + FParts.Buttons.Height + ScaleValue(cGap);
end;

procedure TAtlasSafeModeNotice.CreateTexts(const AText, ASuggestion: string);
begin
  FParts.Text := TAtlasWrapLabel.Create(Self);
  FParts.Text.Parent := Self;
  FParts.Text.Align := alTop;
  FParts.Text.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Text, cGap, cGap, cGap, 0);
  FParts.Text.Caption := AText;

  FParts.Suggestion := TAtlasWrapLabel.Create(Self);
  FParts.Suggestion.Parent := Self;
  FParts.Suggestion.Align := alTop;
  FParts.Suggestion.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Suggestion, cGap, cGap, cGap, 0);
  FParts.Suggestion.Caption := ASuggestion;
  FParts.Suggestion.Visible := ASuggestion <> '';
  FParts.Suggestion.Top := FParts.Text.Top + FParts.Text.Height + 1;
end;

procedure TAtlasSafeModeNotice.CreateButtons(const ARestore: string; AHasDetails: Boolean);
var
  mButtons: TFlowPanel;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := FParts.Suggestion.Top + FParts.Suggestion.Height + 1;
  FParts.Buttons := mButtons;
  if FKind = TAtlasSafeNoticeKind.Ask then
  begin
    FParts.PrimaryButton := AddButton(mButtons, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeAskSafe),
      PrimaryClick);
    FParts.SecondaryButton := AddButton(mButtons, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeAskNormal),
      SecondaryClick);
  end
  else
  begin
    FParts.PrimaryButton := AddButton(mButtons,
      TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeContinueNormal), PrimaryClick);
    FParts.SecondaryButton := AddButton(mButtons,
      TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeOpenToggles),
      SecondaryClick);
  end;
  FParts.RestoreButton := AddButton(mButtons, ARestore, RestoreClick);
  FParts.RestoreButton.Visible := (FKind = TAtlasSafeNoticeKind.Safe) and (ARestore <> '');
  FParts.DetailsButton := AddButton(mButtons, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeDetails),
    DetailsClick);
  FParts.DetailsButton.Visible := AHasDetails;
end;

procedure TAtlasSafeModeNotice.CreateDetails(const ADetails: TArray<string>);
var
  mLine: string;
  mPanel: TPanel;
begin
  mPanel := TPanel.Create(Self);
  mPanel.Parent := Self;
  mPanel.Align := alClient;
  mPanel.BevelOuter := bvNone;
  mPanel.Visible := False;
  FParts.DetailsPanel := mPanel;

  FParts.Details := TMemo.Create(Self);
  FParts.Details.Parent := mPanel;
  FParts.Details.Align := alClient;
  FParts.Details.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Details, cGap, 0, cGap, 0);
  FParts.Details.ReadOnly := True;
  FParts.Details.ScrollBars := ssBoth;
  FParts.Details.WordWrap := False;
  FParts.Details.Font.Name := 'Consolas';
  FParts.Details.Lines.BeginUpdate;
  try
    for mLine in ADetails do
    begin
      FParts.Details.Lines.Add(mLine);
    end;
  finally
    FParts.Details.Lines.EndUpdate;
  end;

  FParts.ExportButton := AddButton(mPanel, TAtlasStrings.Text(TAtlasTextId.DiagExportMenu), ExportClick);
  FParts.ExportButton.Align := alBottom;
  FParts.ExportButton.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(FParts.ExportButton, cGap);
  FParts.BugButton := AddButton(mPanel, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeBugReport), BugClick);
  FParts.BugButton.Align := alBottom;
  FParts.BugButton.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.BugButton, cGap, 0, cGap, 0);
  FParts.BugButton.Visible := False;
end;

function TAtlasSafeModeNotice.AddButton(AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := NewTextButton(AParent, ACaption, cButtonPadding, cGap);
  Result.OnClick := AClick;
end;

procedure TAtlasSafeModeNotice.PrimaryClick(Sender: TObject);
begin
  if FKind = TAtlasSafeNoticeKind.Ask then
  begin
    Answer(FHandlers.OnSafe);
  end
  else
  begin
    Answer(FHandlers.OnNormal);
  end;
end;

procedure TAtlasSafeModeNotice.SecondaryClick(Sender: TObject);
begin
  if FKind = TAtlasSafeNoticeKind.Ask then
  begin
    Answer(FHandlers.OnNormal);
  end
  else
  begin
    Answer(FHandlers.OnToggles);
  end;
end;

procedure TAtlasSafeModeNotice.RestoreClick(Sender: TObject);
begin
  Answer(FHandlers.OnRestore);
end;

procedure TAtlasSafeModeNotice.DetailsClick(Sender: TObject);
begin
  ToggleDetails;
end;

procedure TAtlasSafeModeNotice.ExportClick(Sender: TObject);
begin
  if Assigned(FHandlers.OnExportLog) then
  begin
    FHandlers.OnExportLog();
  end;
end;

procedure TAtlasSafeModeNotice.BugClick(Sender: TObject);
begin
  if Assigned(FHandlers.OnBugReport) then
  begin
    FHandlers.OnBugReport();
  end;
end;

procedure TAtlasSafeModeNotice.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
end;

procedure TAtlasSafeModeNotice.FitNoticeHeight;
var
  mIndex, mBottom, mExtra: Integer;
  mControl: TControl;
begin
  HandleNeeded;
  // Umbrechende Beschriftungen messen erst mit Fenster richtig.
  FParts.Text.AutoSize := False;
  FParts.Text.AutoSize := True;
  FParts.Suggestion.AutoSize := False;
  FParts.Suggestion.AutoSize := True;
  // Knopfreihe: AutoSize des TFlowPanel rechnet umgebrochene Reihen nicht zuverlässig mit;
  // die Höhe ergibt sich aus dem untersten sichtbaren Knopf.
  FParts.Buttons.AutoSize := False;
  FParts.Buttons.Height := ScaleValue(cButtonsInitialHeight);
  FParts.Buttons.Realign;
  mBottom := 0;
  for mIndex := 0 to FParts.Buttons.ControlCount - 1 do
  begin
    mControl := FParts.Buttons.Controls[mIndex];
    if mControl.Visible then
    begin
      mBottom := Max(mBottom, mControl.Top + mControl.Height + mControl.Margins.Bottom);
    end;
  end;
  FParts.Buttons.Height := mBottom;
  Realign;
  mExtra := 0;
  if FParts.DetailsPanel.Visible then
  begin
    mExtra := ScaleValue(cDetailsHeight);
  end;
  ClientHeight := FParts.Buttons.Top + FParts.Buttons.Height + ScaleValue(cGap) + mExtra;
end;

procedure TAtlasSafeModeNotice.ShowIn(const AArea: TRect);
begin
  FitNoticeHeight;
  Left := AArea.Right - Width - ScaleValue(cGap);
  Top := AArea.Bottom - Height - ScaleValue(cGap);
  // Nicht modal: Die IDE startet weiter, während der Hinweis offen ist.
  Show;
  // Beim Zeigen kann das Fenster auf die Skalierung des Bildschirms umgerechnet werden: neu messen,
  // unten bleibt unten.
  FitNoticeHeight;
  Top := AArea.Bottom - Height - ScaleValue(cGap);
end;

procedure TAtlasSafeModeNotice.ToggleDetails;
var
  mBottom: Integer;
begin
  mBottom := Top + Height;
  FParts.BugButton.Visible := Assigned(FHandlers.OnBugReport);
  FParts.ExportButton.Visible := Assigned(FHandlers.OnExportLog);
  FParts.DetailsPanel.Visible := not FParts.DetailsPanel.Visible;
  FitNoticeHeight;
  // Unten bleibt unten: das Fenster wächst nach oben.
  if Visible then
  begin
    Top := mBottom - Height;
  end;
end;

function TAtlasSafeModeNotice.DetailsVisible: Boolean;
begin
  Result := FParts.DetailsPanel.Visible;
end;

end.
