/// <summary>Dialog „Leckprüfung einrichten …“: Stand des Projekts, Varianten, Bericht als Datei und
/// Einrichten.</summary>
/// <remarks>
/// Dialog „Leckprüfung einrichten …“ (#1880), reine VCL: oben der Stand des
/// Projekts (✓/✗ je Punkt), darunter die Varianten Einfach, FastMM4 und
/// FastMM5 (nur wählbar, was geht; fehlt FastMM, steht die Bezugsquelle da),
/// „Bericht als Datei“ und die Knöpfe „Einrichten …“ und „Schließen“. Daten
/// und Regeln in Atlas.IDE.Tests.Testing.Internals.LeakSetup.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.LeakSetupDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Hosting.LeakSetupModel;

type
  TAtlasLeakSetupDialog = class(TAtlasDialog)
  private const
    cWidth = 560;
    cLineHeight = 20;
  private
    FChoices: array[TAtlasLeakChoice] of TRadioButton;
    FFileReport: TCheckBox;
    FSetUp: TButton;
    /// <summary>Zeilen zum Stand des Projekts (Hauptdatei, Plattform, je Punkt ✓ oder ✗) anlegen.</summary>
    procedure AddStatus(const AInfo: TAtlasLeakSetupInfo);
    /// <summary>Auswahlknöpfe der Varianten in einem gemeinsamen Feld anlegen; nicht verfügbare gesperrt.</summary>
    procedure AddChoices(const AInfo: TAtlasLeakSetupInfo);
    /// <summary>Wahl geändert: „Bericht als Datei“ und „Einrichten …“ nachführen.</summary>
    procedure ChoiceClick(Sender: TObject);
    /// <summary>Angehakte Varianten.</summary>
    function Checks: TAtlasLeakChecks;
    /// <summary>Gewählte Variante.</summary>
    function Chosen: TAtlasLeakChoice;
  public
    /// <summary>Dialog für den Stand AInfo anlegen.</summary>
    constructor CreateFor(AOwner: TComponent; const AInfo: TAtlasLeakSetupInfo);
    /// <summary>Modal zeigen; True mit Variante und Wunsch „Bericht als Datei“, wenn „Einrichten …“.</summary>
    class function Execute(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
      out AFileReport: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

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
    mLabel := AddLabel(AddRow(cLineHeight), TAtlasLeakSetupModel.StatusText(mStatus));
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
  mInitial: TAtlasLeakChecks;
begin
  // Ein gemeinsames Feld für alle Varianten: Nur Auswahlknöpfe unter demselben Parent bilden für die VCL eine
  // Gruppe (Anhaken wählt die übrigen ab, Tabstopp nur am gewählten, Pfeiltasten wechseln die Variante).
  mGroup := AddRow(cLineHeight * (Ord(High(TAtlasLeakChoice)) + 1));
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    FChoices[mChoice] := TRadioButton.Create(Self);
    // Lage vor Align und Parent: alTop ordnet nach der vorläufigen Lage.
    FChoices[mChoice].Top := Ord(mChoice) * ScaleValue(cLineHeight);
    FChoices[mChoice].Height := ScaleValue(cLineHeight);
    FChoices[mChoice].Align := alTop;
    FChoices[mChoice].Parent := mGroup;
    FChoices[mChoice].Caption := TAtlasLeakSetupModel.ChoiceCaption(AInfo, mChoice);
    FChoices[mChoice].Enabled := AInfo.Available(mChoice);
  end;
  // Vorauswahl vor OnClick: Checked := True löst Click aus, und ChoiceClick braucht FFileReport und FSetUp, die
  // erst danach entstehen (Zugriffsverletzung im Konstruktor, der Dialog erschien nie).
  mInitial := TAtlasLeakSetupModel.Initial(AInfo);
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    if mInitial[mChoice] then
    begin
      FChoices[mChoice].Checked := True;
    end;
  end;
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    FChoices[mChoice].OnClick := ChoiceClick;
  end;
  if TAtlasLeakSetupModel.NeedsDownloadHint(AInfo) then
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
  mChecks: TAtlasLeakChecks;
begin
  mChecks := Checks;
  FFileReport.Enabled := TAtlasLeakSetupModel.FileReportEnabled(mChecks);
  FSetUp.Enabled := TAtlasLeakSetupModel.AnyChosen(mChecks);
end;

function TAtlasLeakSetupDialog.Checks: TAtlasLeakChecks;
var
  mChoice: TAtlasLeakChoice;
begin
  Result := Default(TAtlasLeakChecks);
  for mChoice := Low(TAtlasLeakChoice) to High(TAtlasLeakChoice) do
  begin
    Result[mChoice] := FChoices[mChoice].Checked;
  end;
end;

function TAtlasLeakSetupDialog.Chosen: TAtlasLeakChoice;
begin
  Result := TAtlasLeakSetupModel.Chosen(Checks);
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

end.
