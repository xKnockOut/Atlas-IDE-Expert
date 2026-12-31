/// <summary>Modaler Dialog „Interner Compilerfehler“ (VCL, im Code gebaut): Erklärung, ein Knopf je hilfreichem Schritt
/// und Fehlerbericht.</summary>
/// <remarks>
/// Modaler Dialog „Interner Compilerfehler“ (#566), reine VCL, im Code gebaut: oben eine Erklärung mit der betroffenen
/// Unit, darunter je Schritt, der meist hilft, ein Knopf (DCUs löschen und neu bauen, bereinigen und neu bauen, IDE neu
/// starten); der Schritt, der bei diesem Projekt zuletzt geholfen hat, steht oben und trägt den Zusatz. Darunter
/// „Fehlerbericht vorbereiten …“ und „Schließen“. Ein Schritt oder der Bericht schließt den Dialog; ausgeführt wird
/// danach vom Dienst, der Dialog ändert nichts.</remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasInternalDialog = class(TAtlasDialog)
  private
    FError: TAtlasInternalError;
    FSteps: TArray<TAtlasFixStep>;
    FButtons: TArray<TButton>;
    FNote: TAtlasNoteLabel;
    FChosen: Integer;
    FReportWanted: Boolean;
    /// <summary>Beschriftung des Schritts AStep; AIsLast hängt den Zusatz „hat zuletzt geholfen“ an.</summary>
    function StepCaption(AStep: TAtlasFixStep; AIsLast: Boolean): string;
    /// <summary>Legt je Schritt einen Knopf an, den ersten als Vorgabe.</summary>
    procedure AddStepButtons(AHasLast: Boolean; ALast: TAtlasFixStep);
    /// <summary>Wählt den Schritt des gedrückten Knopfs.</summary>
    procedure StepClick(Sender: TObject);
    /// <summary>Wählt „Fehlerbericht vorbereiten …“.</summary>
    procedure ReportClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog für den Fehler AError mit den Schritten ASteps; AHasLast und ALast nennen den Schritt,
    /// der zuletzt half.</summary>
    constructor CreateDialog(AOwner: TComponent; const AError: TAtlasInternalError;
      const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean; ALast: TAtlasFixStep);
    /// <summary>Knopf des Schritts AIndex drücken (wie ein Klick); schließt den Dialog.</summary>
    procedure PressStep(AIndex: Integer);
    /// <summary>„Fehlerbericht vorbereiten …“ drücken; schließt den Dialog.</summary>
    procedure PressReport;
    /// <summary>Zahl der angebotenen Schritte.</summary>
    function StepCount: Integer;
    /// <summary>Schritt an der Stelle AIndex.</summary>
    function StepAt(AIndex: Integer): TAtlasFixStep;
    /// <summary>Beschriftung des Knopfs für den Schritt AIndex.</summary>
    function CaptionAt(AIndex: Integer): string;
    /// <summary>Ist der Knopf des Schritts AIndex freigegeben?</summary>
    function StepEnabled(AIndex: Integer): Boolean;
    /// <summary>Hat der Benutzer einen Schritt gewählt?</summary>
    function HasChoice: Boolean;
    /// <summary>Der gewählte Schritt; nur mit HasChoice.</summary>
    function Chosen: TAtlasFixStep;
    /// <summary>Wurde der Fehlerbericht gewählt?</summary>
    function ReportWanted: Boolean;
    /// <summary>Text der Erklärung oben.</summary>
    function NoteText: string;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

const
  cNoChoice = -1;
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 640;
  cNoteHeight = 120;

{ TAtlasInternalDialog }

constructor TAtlasInternalDialog.CreateDialog(AOwner: TComponent; const AError: TAtlasInternalError;
  const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean; ALast: TAtlasFixStep);
var
  mButtons: TAtlasButtonRow;
  mReport: TButton;
begin
  FError := AError;
  FSteps := ASteps;
  FChosen := cNoChoice;
  inherited CreateDialog(AOwner, TAtlasInternalStrings.Text(TAtlasInternalTextId.Title), cDialogWidth);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FNote.ShowNote(NoteText, TAtlasSignalKind.Info);
  AddStepButtons(AHasLast, ALast);
  mButtons := AddButtonRow;
  mReport := mButtons.AddButton(TAtlasInternalStrings.Text(TAtlasInternalTextId.Report), TAtlasButtonKind.Plain);
  mReport.OnClick := ReportClick;
  mButtons.AddButton(TAtlasInternalStrings.Text(TAtlasInternalTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
end;

function TAtlasInternalDialog.StepCaption(AStep: TAtlasFixStep; AIsLast: Boolean): string;
begin
  Result := '';
  case AStep of
    TAtlasFixStep.DeleteDcus:
      if FError.UnitName <> '' then
      begin
        Result := TAtlasInternalStrings.Fmt(TAtlasInternalTextId.StepDelete, [FError.UnitName]);
      end
      else
      begin
        Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.StepDeleteNoUnit);
      end;
    TAtlasFixStep.CleanBuild:
      Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.StepClean);
    TAtlasFixStep.RestartIde:
      Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.StepRestart);
  end;
  if AIsLast then
  begin
    Result := Result + TAtlasInternalStrings.Text(TAtlasInternalTextId.LastHelped);
  end;
end;

procedure TAtlasInternalDialog.AddStepButtons(AHasLast: Boolean; ALast: TAtlasFixStep);
var
  mIndex: Integer;
  mRow: TAtlasButtonRow;
  mButton: TButton;
  mKind: TAtlasButtonKind;
begin
  SetLength(FButtons, Length(FSteps));
  for mIndex := 0 to High(FSteps) do
  begin
    mRow := AddButtonRow;
    // Der erste Schritt ist der Standardknopf: Die Eingabetaste führt ihn aus.
    mKind := TAtlasButtonKind.Plain;
    if mIndex = 0 then
    begin
      mKind := TAtlasButtonKind.Default;
    end;
    mButton := mRow.AddButton(StepCaption(FSteps[mIndex], AHasLast and (FSteps[mIndex] = ALast)), mKind);
    mButton.Tag := mIndex;
    mButton.OnClick := StepClick;
    mButton.Enabled := (FSteps[mIndex] <> TAtlasFixStep.DeleteDcus) or (FError.FileName <> '');
    FButtons[mIndex] := mButton;
  end;
end;

function TAtlasInternalDialog.NoteText: string;
begin
  if FError.Kind = TAtlasInternalErrorKind.OutOfMemory then
  begin
    Result := TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteMemory, [FError.Text]);
  end
  else
  begin
    Result := TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteInternal, [FError.Text]);
  end;
  if FError.UnitName <> '' then
  begin
    Result := Result + ' ' + TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteUnit, [FError.UnitName]);
  end;
end;

procedure TAtlasInternalDialog.PressStep(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FSteps)) or not FButtons[AIndex].Enabled then
  begin
    Exit;
  end;
  FChosen := AIndex;
  ModalResult := mrOk;
end;

procedure TAtlasInternalDialog.PressReport;
begin
  FReportWanted := True;
  ModalResult := mrOk;
end;

function TAtlasInternalDialog.StepCount: Integer;
begin
  Result := Length(FSteps);
end;

function TAtlasInternalDialog.StepAt(AIndex: Integer): TAtlasFixStep;
begin
  Result := FSteps[AIndex];
end;

function TAtlasInternalDialog.CaptionAt(AIndex: Integer): string;
begin
  Result := FButtons[AIndex].Caption;
end;

function TAtlasInternalDialog.StepEnabled(AIndex: Integer): Boolean;
begin
  Result := FButtons[AIndex].Enabled;
end;

function TAtlasInternalDialog.HasChoice: Boolean;
begin
  Result := (FChosen >= 0) and (FChosen <= High(FSteps));
end;

function TAtlasInternalDialog.Chosen: TAtlasFixStep;
begin
  Result := FSteps[FChosen];
end;

function TAtlasInternalDialog.ReportWanted: Boolean;
begin
  Result := FReportWanted;
end;

procedure TAtlasInternalDialog.StepClick(Sender: TObject);
begin
  PressStep((Sender as TButton).Tag);
end;

procedure TAtlasInternalDialog.ReportClick(Sender: TObject);
begin
  PressReport;
end;

end.
