unit Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog;

// Dialog „Fehlalarm melden“ (#2604), reine VCL und modal:
//   Hinweis: Der Fall wurde auf diesem Rechner gebaut, nichts wird ohne Klick gesendet.
//   Regel, Größe des Falls, Prüfungen  (ohne Treffer im Fall: Hinweis, dass der Fall fehlt)
//   [x] Namen ersetzen
//   Minimalfall                                  [Memo, Festbreitenschrift, änderbar]
//   Warum ist das ein Fehlalarm?                 [Memo]
//   Meldung (Zwischenablage, Datei, Browser)
//   [Issue-Text kopieren] [Datei speichern …] [Im Browser öffnen]            [Schließen]
// „Namen ersetzen“ baut den Fall neu (Server, nebenläufig); solange das läuft, sind die Eingaben gesperrt. Das
// Ergebnis erreicht den Dialog nur, solange er offen ist (Ticket). Zwischenablage, Datei und Browser kommen über
// TAtlasFalseAlarmActions von der Shell des Moduls (Tests setzen eigene); den Text des Issues baut
// IAtlasFalseAlarmText der Sitzung. „Im Browser öffnen“ legt den vollen Text in die Zwischenablage und öffnet die Seite mit
// title und body; was zu lang für eine Adresse ist, bleibt in der Zwischenablage.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  TAtlasFalseAlarmDialog = class;

  /// <summary>Lebenszeichen des Dialogs: Antworten des Servers, die nach dem Schließen eintreffen, finden Dialog nil.
  /// </summary>
  TAtlasFalseAlarmTicket = class(TInterfacedObject)
  public
    Dialog: TAtlasFalseAlarmDialog;
  end;

  TAtlasFalseAlarmDialog = class(TAtlasDialog)
  private
    FSession: TAtlasFalseAlarmSession;
    FActions: TAtlasFalseAlarmActions;
    FTicket: TAtlasFalseAlarmTicket;
    FTicketKeep: IInterface;
    FNote: TLabel;
    FInfo: TAtlasNoteLabel;
    FNames: TCheckBox;
    FCase: TMemo;
    FReason: TMemo;
    FStatus: TLabel;
    FCopy: TButton;
    FSave: TButton;
    FBrowser: TButton;
    FClose: TButton;
    FReplaced: Boolean;
    FBusy: Boolean;
    FUpdating: Boolean;
    procedure CreateHead;
    procedure CreateBody;
    procedure CreateFoot;
    function NewMemo(ALeft, ATop, AWidth, AHeight: Integer): TMemo;
    procedure ShowCase;
    procedure SetBusy(ABusy: Boolean);
    procedure SetStatus(const AText: string);
    procedure NamesClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure BrowserClick(Sender: TObject);
    /// <summary>Der Server hat den Fall neu gebaut (oder nicht).</summary>
    procedure Rebuilt(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean);
  public
    constructor CreateDialog(AOwner: TComponent; const ASession: TAtlasFalseAlarmSession;
      const AActions: TAtlasFalseAlarmActions);
    destructor Destroy; override;
    /// <summary>Was ins Issue kommt: der Fall (wie im Feld, auch geändert), der Grund und die Angaben.</summary>
    function Draft: TAtlasFalseAlarmDraft;
    class procedure Execute(const ASession: TAtlasFalseAlarmSession; const AActions: TAtlasFalseAlarmActions); static;
    property NoteLabel: TLabel read FNote;
    property InfoLabel: TAtlasNoteLabel read FInfo;
    property NamesCheck: TCheckBox read FNames;
    property CaseMemo: TMemo read FCase;
    property ReasonMemo: TMemo read FReason;
    property StatusLabel: TLabel read FStatus;
    property CopyButton: TButton read FCopy;
    property SaveButton: TButton read FSave;
    property BrowserButton: TButton read FBrowser;
    property Busy: Boolean read FBusy;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Texts;

const
  // Maße in logischen Pixeln (96 dpi).
  cDialogWidth = 780;
  cDialogHeight = 600;
  cGap = 8;
  cNoteHeight = 34;
  cInfoHeight = 34;
  cLineHeight = 22;
  cLabelHeight = 18;
  cReasonHeight = 84;
  cStatusHeight = 20;
  cButtonRowHeight = 28;
  // Schriftgröße des Falls in Punkt.
  cCaseFontSize = 9;

/// <summary>Antwort auf die Neuanfrage: nur, solange der Dialog noch offen ist.</summary>
function RebuildAnswer(const ATicket: TAtlasFalseAlarmTicket; const AKeep: IInterface): TAtlasFalseAlarmDone;
var
  mTicket: TAtlasFalseAlarmTicket;
  mKeep: IInterface;
begin
  mTicket := ATicket;
  mKeep := AKeep;
  Result :=
    procedure(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean)
    begin
      if (mKeep <> nil) and (mTicket.Dialog <> nil) then
      begin
        mTicket.Dialog.Rebuilt(AFound, ASucceeded);
      end;
    end;
end;

{ TAtlasFalseAlarmDialog }

constructor TAtlasFalseAlarmDialog.CreateDialog(AOwner: TComponent; const ASession: TAtlasFalseAlarmSession;
  const AActions: TAtlasFalseAlarmActions);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FSession := ASession;
  FActions := AActions;
  FReplaced := ASession.NamesReplaced;
  FTicket := TAtlasFalseAlarmTicket.Create;
  FTicketKeep := FTicket;
  FTicket.Dialog := Self;
  Caption := TAtlasRulesFalseAlarmDialogStrings.Fmt(TAtlasRulesFalseAlarmDialogTextId.Title, [ASession.Rule]);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  ClientHeight := ScaleValue(cDialogHeight);
  CreateHead;
  CreateBody;
  CreateFoot;
  ShowCase;
  ActiveControl := FReason;
end;

destructor TAtlasFalseAlarmDialog.Destroy;
begin
  // Eine späte Antwort des Servers findet den Dialog nicht mehr.
  FTicket.Dialog := nil;
  FTicketKeep := nil;
  FSession := Default(TAtlasFalseAlarmSession);
  FActions := Default(TAtlasFalseAlarmActions);
  inherited Destroy;
end;

function TAtlasFalseAlarmDialog.NewMemo(ALeft, ATop, AWidth, AHeight: Integer): TMemo;
begin
  Result := TMemo.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(ScaleValue(ALeft), ScaleValue(ATop), ScaleValue(AWidth), ScaleValue(AHeight));
  Result.ScrollBars := ssBoth;
  Result.WantTabs := False;
end;

/// <summary>Oben der Hinweis, die Zeile zum Fall und „Namen ersetzen“.</summary>
procedure TAtlasFalseAlarmDialog.CreateHead;
var
  mWidth: Integer;
begin
  mWidth := cDialogWidth - 2 * cGap;
  FNote := TAtlasWrapLabel.Create(Self);
  FNote.Parent := Self;
  FNote.AutoSize := False;
  FNote.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(mWidth), ScaleValue(cNoteHeight));
  FNote.Anchors := [akLeft, akTop, akRight];
  FNote.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Note);
  FInfo := TAtlasNoteLabel.Create(Self);
  FInfo.Parent := Self;
  FInfo.AutoSize := False;
  FInfo.SetBounds(ScaleValue(cGap), ScaleValue(cGap + cNoteHeight), ScaleValue(mWidth), ScaleValue(cInfoHeight));
  FInfo.Anchors := [akLeft, akTop, akRight];
  FNames := TCheckBox.Create(Self);
  FNames.Parent := Self;
  FNames.SetBounds(ScaleValue(cGap), ScaleValue(cGap + cNoteHeight + cInfoHeight), ScaleValue(mWidth),
    ScaleValue(cLineHeight));
  FNames.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Names);
  FNames.Checked := FReplaced;
  // Ohne Neuanfrage lässt sich die Wahl nicht ändern.
  FNames.Enabled := Assigned(FSession.Rebuild);
  FNames.OnClick := NamesClick;
end;

/// <summary>Der Fall und der Grund; der Fall nimmt den Platz, der übrig bleibt.</summary>
procedure TAtlasFalseAlarmDialog.CreateBody;
var
  mCaseLabel, mReasonLabel: TLabel;
  mCaseTop, mReasonLabelTop, mReasonTop, mWidth: Integer;
begin
  mWidth := cDialogWidth - 2 * cGap;
  mCaseTop := cGap + cNoteHeight + cInfoHeight + cLineHeight + cGap;
  mReasonTop := cDialogHeight - cGap - cButtonRowHeight - cGap - cStatusHeight - cGap - cReasonHeight;
  mReasonLabelTop := mReasonTop - cLabelHeight;
  mCaseLabel := TLabel.Create(Self);
  mCaseLabel.Parent := Self;
  mCaseLabel.SetBounds(ScaleValue(cGap), ScaleValue(mCaseTop), ScaleValue(mWidth), ScaleValue(cLabelHeight));
  mCaseLabel.ShowAccelChar := False;
  mCaseLabel.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.CaseLabel);
  FCase := NewMemo(cGap, mCaseTop + cLabelHeight, mWidth, mReasonLabelTop - cGap - mCaseTop - cLabelHeight);
  FCase.Font.Name := 'Consolas';
  FCase.Font.Size := cCaseFontSize;
  FCase.WordWrap := False;
  FCase.Anchors := [akLeft, akTop, akRight, akBottom];
  mReasonLabel := TLabel.Create(Self);
  mReasonLabel.Parent := Self;
  mReasonLabel.SetBounds(ScaleValue(cGap), ScaleValue(mReasonLabelTop), ScaleValue(mWidth), ScaleValue(cLabelHeight));
  mReasonLabel.ShowAccelChar := False;
  mReasonLabel.Anchors := [akLeft, akBottom];
  mReasonLabel.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.ReasonLabel);
  FReason := NewMemo(cGap, mReasonTop, mWidth, cReasonHeight);
  FReason.ScrollBars := ssVertical;
  FReason.Anchors := [akLeft, akRight, akBottom];
end;

/// <summary>Unten die Statuszeile und die Knöpfe.</summary>
procedure TAtlasFalseAlarmDialog.CreateFoot;
var
  mTop, mLeft: Integer;
  mButton: TButton;
begin
  mTop := cDialogHeight - cGap - cButtonRowHeight;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.ShowAccelChar := False;
  FStatus.SetBounds(ScaleValue(cGap), ScaleValue(mTop - cGap - cStatusHeight),
    ScaleValue(cDialogWidth - 2 * cGap), ScaleValue(cStatusHeight));
  FStatus.Anchors := [akLeft, akRight, akBottom];
  FClose := NewFooterButton(Self, TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Close), nil);
  FBrowser := NewFooterButton(Self, TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Browser),
    BrowserClick);
  FSave := NewFooterButton(Self, TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Save),
    SaveClick);
  FCopy := NewFooterButton(Self, TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Copy), CopyClick);
  FClose.Cancel := True;
  FClose.ModalResult := mrCancel;
  // Von rechts nach links: Schließen, Browser, Speichern, Kopieren.
  mLeft := ScaleValue(cDialogWidth - cGap);
  for mButton in TArray<TButton>.Create(FClose, FBrowser, FSave, FCopy) do
  begin
    Dec(mLeft, mButton.Width);
    mButton.Left := mLeft;
    mButton.Top := ScaleValue(mTop);
    mButton.Height := ScaleValue(cButtonRowHeight);
    mButton.Anchors := [akRight, akBottom];
    Dec(mLeft, ScaleValue(cGap));
  end;
end;

/// <summary>Fall, Zeile zum Fall und Knöpfe nach dem Stand von FSession.Found zeigen.</summary>
procedure TAtlasFalseAlarmDialog.ShowCase;
begin
  if FSession.Text.HasCase(FSession.Found) then
  begin
    FCase.Lines.Text := FSession.Found.Text;
    FCase.Enabled := True;
    FInfo.ShowNote(FSession.Text.Summary(FSession.Rule, FSession.Found), TAtlasSignalKind.Info);
  end
  else
  begin
    // Ein Fall ohne Treffer wäre die ganze Unit: nicht anbieten, nur der Grund bleibt.
    FCase.Lines.Text := '';
    FCase.Enabled := False;
    FInfo.ShowNote(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.NoCase),
      TAtlasSignalKind.Warn);
  end;
end;

procedure TAtlasFalseAlarmDialog.SetStatus(const AText: string);
begin
  FStatus.Caption := AText;
end;

procedure TAtlasFalseAlarmDialog.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  FNames.Enabled := not ABusy and Assigned(FSession.Rebuild);
  FCopy.Enabled := not ABusy;
  FSave.Enabled := not ABusy;
  FBrowser.Enabled := not ABusy;
  FCase.ReadOnly := ABusy;
  if ABusy then
  begin
    SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Rebuilding));
  end;
end;

function TAtlasFalseAlarmDialog.Draft: TAtlasFalseAlarmDraft;
begin
  Result := Default(TAtlasFalseAlarmDraft);
  Result.Rule := FSession.Rule;
  Result.Found := FSession.Found;
  if FSession.Text.HasCase(FSession.Found) then
  begin
    // Der Nutzer darf den Fall vor dem Melden kürzen oder ergänzen.
    Result.Found.Text := FCase.Lines.Text;
  end;
  Result.NamesReplaced := FReplaced;
  Result.Reason := FReason.Lines.Text;
  Result.Version := FSession.Version;
end;

procedure TAtlasFalseAlarmDialog.Rebuilt(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean);
begin
  SetBusy(False);
  FUpdating := True;
  try
    if ASucceeded then
    begin
      FSession.Found := AFound;
      FReplaced := FNames.Checked;
      ShowCase;
      SetStatus('');
    end
    else
    begin
      // Der alte Fall bleibt; die Wahl springt zurück.
      FNames.Checked := FReplaced;
      SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.RebuildFailed));
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasFalseAlarmDialog.NamesClick(Sender: TObject);
begin
  if FUpdating or FBusy or not Assigned(FSession.Rebuild) or (FNames.Checked = FReplaced) then
  begin
    Exit;
  end;
  SetBusy(True);
  FSession.Rebuild(FNames.Checked, RebuildAnswer(FTicket, FTicketKeep));
end;

procedure TAtlasFalseAlarmDialog.CopyClick(Sender: TObject);
begin
  if Assigned(FActions.CopyText) then
  begin
    FActions.CopyText(FSession.Text.Body(Draft));
    SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Copied));
  end;
end;

procedure TAtlasFalseAlarmDialog.SaveClick(Sender: TObject);
var
  mPath: string;
begin
  if not Assigned(FActions.SaveText) then
  begin
    Exit;
  end;
  try
    mPath := FActions.SaveText(FSession.Text.FileName(FSession.Rule), FSession.Text.Body(Draft));
  except
    on E: Exception do
    begin
      SetStatus(TAtlasRulesFalseAlarmDialogStrings.Fmt(TAtlasRulesFalseAlarmDialogTextId.SaveFailed, [E.Message]));
      Exit;
    end;
  end;
  if mPath <> '' then
  begin
    SetStatus(TAtlasRulesFalseAlarmDialogStrings.Fmt(TAtlasRulesFalseAlarmDialogTextId.Saved, [mPath]));
  end;
end;

procedure TAtlasFalseAlarmDialog.BrowserClick(Sender: TObject);
var
  mDraft: TAtlasFalseAlarmDraft;
begin
  if not TAtlasDiagnosticPackage.IsWebUrl(FSession.ReportUrl) then
  begin
    SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.NoUrl));
    Exit;
  end;
  mDraft := Draft;
  // Der volle Text liegt immer in der Zwischenablage; die Adresse trägt ihn, soweit sie nicht zu lang wird.
  if Assigned(FActions.CopyText) then
  begin
    FActions.CopyText(FSession.Text.Body(mDraft));
  end;
  if Assigned(FActions.OpenUrl) then
  begin
    FActions.OpenUrl(FSession.Text.IssueUrl(FSession.ReportUrl, mDraft));
    SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Opened));
  end;
end;

class procedure TAtlasFalseAlarmDialog.Execute(const ASession: TAtlasFalseAlarmSession;
  const AActions: TAtlasFalseAlarmActions);
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, ASession, AActions);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
