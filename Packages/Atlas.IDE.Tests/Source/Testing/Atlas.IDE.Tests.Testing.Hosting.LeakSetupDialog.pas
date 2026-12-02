unit Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog;

// Dialog „Leckprüfung einrichten …“ (#1880), reine VCL: oben der Stand des
// Projekts (✓/✗ je Punkt), darunter die Varianten Einfach, FastMM4 und
// FastMM5 (nur wählbar, was geht; fehlt FastMM, steht die Bezugsquelle da),
// „Bericht als Datei“ und die Knöpfe „Einrichten …“ und „Schließen“. Daten
// und Regeln in Atlas.IDE.Tests.Testing.LeakSetup.

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup;

type
  TAtlasLeakSetupDialog = class(TAtlasDialog)
  private const
    cWidth = 560;
    cLineHeight = 20;
  private
    FChoices: array[TAtlasLeakChoice] of TRadioButton;
    FFileReport: TCheckBox;
    FSetUp: TButton;
    procedure AddStatus(const AInfo: TAtlasLeakSetupInfo);
    procedure AddChoices(const AInfo: TAtlasLeakSetupInfo);
    procedure ChoiceClick(Sender: TObject);
    function Chosen: TAtlasLeakChoice;
  public
    constructor CreateFor(AOwner: TComponent; const AInfo: TAtlasLeakSetupInfo);
    /// <summary>Modal zeigen; True mit Variante und Wunsch „Bericht als Datei“, wenn „Einrichten …“.</summary>
    class function Execute(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
      out AFileReport: Boolean): Boolean; static;
    /// <summary>Text einer Zeile des Stands mit ✓ bzw. ✗ davor.</summary>
    class function StatusText(const AStatus: TAtlasLeakStatus): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

const
  cOkMark = #$2713;
  cMissingMark = #$2717;

type
  TLeakTexts = array[Boolean] of TAtlasTestsHostingTextId;

const
  // Je Zeilenart: [nicht erfüllt, erfüllt].
  cStatusTexts: array[TAtlasLeakLine] of TLeakTexts = (
    (TAtlasTestsHostingTextId.LeakPackage, TAtlasTestsHostingTextId.LeakPackage),
    (TAtlasTestsHostingTextId.LeakSource4Missing, TAtlasTestsHostingTextId.LeakSource4Found),
    (TAtlasTestsHostingTextId.LeakSource5Missing, TAtlasTestsHostingTextId.LeakSource5Found),
    (TAtlasTestsHostingTextId.LeakUsesMissing, TAtlasTestsHostingTextId.LeakUsesFound),
    (TAtlasTestsHostingTextId.LeakUsesNotFirst, TAtlasTestsHostingTextId.LeakUsesNotFirst),
    (TAtlasTestsHostingTextId.LeakUsesNotDebug, TAtlasTestsHostingTextId.LeakUsesNotDebug),
    (TAtlasTestsHostingTextId.LeakReportMissing, TAtlasTestsHostingTextId.LeakReportFound),
    (TAtlasTestsHostingTextId.LeakReportNotDebug, TAtlasTestsHostingTextId.LeakReportNotDebug),
    (TAtlasTestsHostingTextId.LeakDefineMissing, TAtlasTestsHostingTextId.LeakDefineFound),
    (TAtlasTestsHostingTextId.LeakFileReportOff, TAtlasTestsHostingTextId.LeakFileReportOn),
    (TAtlasTestsHostingTextId.LeakDllMissing, TAtlasTestsHostingTextId.LeakDllFound),
    (TAtlasTestsHostingTextId.LeakMonitorMissing, TAtlasTestsHostingTextId.LeakMonitorFound),
    (TAtlasTestsHostingTextId.LeakMonitorMissing, TAtlasTestsHostingTextId.LeakMonitorFound));

  cChoiceTexts: array[TAtlasLeakChoice] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.LeakChoiceSimple,
    TAtlasTestsHostingTextId.LeakChoiceFastMM4, TAtlasTestsHostingTextId.LeakChoiceFastMM5);

{ TAtlasLeakSetupDialog }

constructor TAtlasLeakSetupDialog.CreateFor(AOwner: TComponent; const AInfo: TAtlasLeakSetupInfo);
var
  mRow: TAtlasButtonRow;
  mClose: TButton;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakSetupTitle,
    [ExtractFileName(AInfo.Project)]), cWidth);
  AddStatus(AInfo);
  AddChoices(AInfo);
  mRow := AddButtonRow;
  FSetUp := mRow.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakSetupButton),
    TAtlasButtonKind.Default);
  FSetUp.ModalResult := mrOk;
  mClose := mRow.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakCloseButton),
    TAtlasButtonKind.Cancel);
  mClose.ModalResult := mrCancel;
  ChoiceClick(nil);
  FitHeight;
end;

procedure TAtlasLeakSetupDialog.AddStatus(const AInfo: TAtlasLeakSetupInfo);
var
  mStatus: TAtlasLeakStatus;
  mLabel: TLabel;
begin
  AddLabel(AddRow(cLineHeight), TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakStatusCaption,
    [ExtractFileName(AInfo.MainSource), AInfo.Platform]));
  for mStatus in AInfo.Status do
  begin
    mLabel := AddLabel(AddRow(cLineHeight), StatusText(mStatus));
    // Lange Pfade: abgeschnitten, ganz im Hinweis.
    mLabel.AutoSize := False;
    mLabel.Width := ScaleValue(cWidth);
    mLabel.EllipsisPosition := epPathEllipsis;
    mLabel.Hint := mLabel.Caption;
    mLabel.ShowHint := True;
  end;
end;

procedure TAtlasLeakSetupDialog.AddChoices(const AInfo: TAtlasLeakSetupInfo);
var
  mGroup: TWinControl;
  mChoice: TAtlasLeakChoice;
  mCaption: string;
begin
  // Ein gemeinsames Feld für alle Varianten: Nur Auswahlknöpfe unter demselben Parent bilden für die VCL eine
  // Gruppe (Anhaken wählt die übrigen ab, Tabstopp nur am gewählten, Pfeiltasten wechseln die Variante).
  mGroup := AddRow(cLineHeight * (Ord(High(TAtlasLeakChoice)) + 1));
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    mCaption := TAtlasTestsHostingTexts.Text(cChoiceTexts[mChoice]);
    if not AInfo.Available(mChoice) then
    begin
      mCaption := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakChoiceUnavailable, [mCaption]);
    end;
    FChoices[mChoice] := TRadioButton.Create(Self);
    // Lage vor Align und Parent: alTop ordnet nach der vorläufigen Lage.
    FChoices[mChoice].Top := Ord(mChoice) * ScaleValue(cLineHeight);
    FChoices[mChoice].Height := ScaleValue(cLineHeight);
    FChoices[mChoice].Align := alTop;
    FChoices[mChoice].Parent := mGroup;
    FChoices[mChoice].Caption := mCaption;
    FChoices[mChoice].Enabled := AInfo.Available(mChoice);
  end;
  // Vorauswahl vor OnClick: Checked := True löst Click aus, und ChoiceClick braucht FFileReport und FSetUp, die
  // erst danach entstehen (Zugriffsverletzung im Konstruktor, der Dialog erschien nie).
  if AInfo.Available(AInfo.Preselect) then
  begin
    FChoices[AInfo.Preselect].Checked := True;
  end;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    FChoices[mChoice].OnClick := ChoiceClick;
  end;
  if (AInfo.Sources[TAtlasLeakChoice.FastMM4].FileName = '') or
    (AInfo.Sources[TAtlasLeakChoice.FastMM5].FileName = '') then
  begin
    AddLabel(AddRow(cLineHeight), TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakDownloadHint));
  end;
  FFileReport := TCheckBox.Create(Self);
  FFileReport.Parent := AddRow(cLineHeight);
  FFileReport.Align := alClient;
  FFileReport.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakFileReportOption);
  FFileReport.Checked := AInfo.FileReport;
end;

procedure TAtlasLeakSetupDialog.ChoiceClick(Sender: TObject);
var
  mAny: Boolean;
  mChoice: TAtlasLeakChoice;
begin
  mAny := False;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    mAny := mAny or FChoices[mChoice].Checked;
  end;
  // Bericht als Datei gibt es nur mit FastMM; der Speichermanager der RTL zeigt immer ein Meldungsfenster.
  FFileReport.Enabled := mAny and (Chosen <> TAtlasLeakChoice.Simple);
  FSetUp.Enabled := mAny;
end;

function TAtlasLeakSetupDialog.Chosen: TAtlasLeakChoice;
var
  mChoice: TAtlasLeakChoice;
begin
  Result := TAtlasLeakChoice.Simple;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    if FChoices[mChoice].Checked then
    begin
      Result := mChoice;
    end;
  end;
end;

class function TAtlasLeakSetupDialog.Execute(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
  out AFileReport: Boolean): Boolean;
var
  mDialog: TAtlasLeakSetupDialog;
begin
  AChoice := TAtlasLeakChoice.Simple;
  AFileReport := False;
  mDialog := TAtlasLeakSetupDialog.CreateFor(Application, AInfo);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AChoice := mDialog.Chosen;
      AFileReport := mDialog.FFileReport.Enabled and mDialog.FFileReport.Checked;
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasLeakSetupDialog.StatusText(const AStatus: TAtlasLeakStatus): string;
var
  mMark: string;
begin
  if AStatus.Ok then
  begin
    mMark := cOkMark;
  end
  else
  begin
    mMark := cMissingMark;
  end;
  Result := mMark + ' ' + TAtlasTestsHostingTexts.Fmt(cStatusTexts[AStatus.Line][AStatus.Ok], [AStatus.Value]);
end;

end.
