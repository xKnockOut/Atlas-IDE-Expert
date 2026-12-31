/// <summary>Dialog „Fehlalarm melden“, reine VCL und modal: Fall, Begründung und Wege zum Melden.</summary>
/// <remarks>
/// Dialog „Fehlalarm melden“ (#2604), reine VCL und modal:
///   Hinweis: Der Fall wurde auf diesem Rechner gebaut, nichts wird ohne Klick gesendet.
///   Regel, Größe des Falls, Prüfungen  (ohne Treffer im Fall: Hinweis, dass der Fall fehlt)
///   [x] Namen ersetzen
///   Minimalfall                                  [Memo, Festbreitenschrift, änderbar]
///   Warum ist das ein Fehlalarm?                 [Memo]
///   Meldung (Zwischenablage, Datei, Browser)
///   [Issue-Text kopieren] [Datei speichern …] [Im Browser öffnen]            [Schließen]
/// „Namen ersetzen“ baut den Fall neu (Server, nebenläufig); solange das läuft, sind die Eingaben gesperrt. Das
/// Ergebnis erreicht den Dialog nur, solange er offen ist (Ticket). Zwischenablage, Datei und Browser kommen über
/// TAtlasFalseAlarmActions von der Shell des Moduls (Tests setzen eigene); den Text des Issues baut
/// IAtlasFalseAlarmText der Sitzung. „Im Browser öffnen“ legt den vollen Text in die Zwischenablage und öffnet die
/// Seite mit title und body; was zu lang für eine Adresse ist, bleibt in der Zwischenablage.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog;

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
  private
    FDialog: TAtlasFalseAlarmDialog;
  public
    /// <summary>Dialog, der auf die Antwort wartet; nil, wenn er schon geschlossen ist.</summary>
    property Dialog: TAtlasFalseAlarmDialog read FDialog write FDialog;
  end;

  /// <summary>Die Steuerelemente des Dialogs; Tests lesen sie hier.</summary>
  TAtlasFalseAlarmView = record
    NoteLabel: TLabel;
    InfoLabel: TAtlasNoteLabel;
    NamesCheck: TCheckBox;
    CaseLabel: TLabel;
    CaseMemo: TMemo;
    ReasonLabel: TLabel;
    ReasonMemo: TMemo;
    StatusLabel: TLabel;
    CopyButton: TButton;
    SaveButton: TButton;
    BrowserButton: TButton;
    CloseButton: TButton;
  end;

  TAtlasFalseAlarmDialog = class(TAtlasDialog)
  private
    FSession: TAtlasFalseAlarmSession;
    FActions: TAtlasFalseAlarmActions;
    FTicket: TAtlasFalseAlarmTicket;
    FTicketKeep: IInterface;
    FView: TAtlasFalseAlarmView;
    FReplaced: Boolean;
    FBusy: Boolean;
    FUpdating: Boolean;
    /// <summary>Hinweis, Angaben zum Fall und Schalter „Namen ersetzen“ anlegen.</summary>
    procedure CreateHead;
    /// <summary>Felder für Minimalfall und Begründung anlegen.</summary>
    procedure CreateBody;
    /// <summary>Statuszeile und Knöpfe unten anlegen.</summary>
    procedure CreateFoot;
    /// <summary>Mehrzeiliges Feld an der Stelle anlegen (Maße vor dem Skalieren).</summary>
    function NewMemo(ALeft, ATop, AWidth, AHeight: Integer): TMemo;
    /// <summary>Fall anzeigen; ohne Fall bzw. bei einem Muster einen Hinweis.</summary>
    procedure ShowCase;
    /// <summary>Muster (#2614): kein Fall und keine Namen; der Grund nimmt den Platz des Falls.</summary>
    procedure ApplyPatternLayout;
    /// <summary>Während des Neubaus Knöpfe sperren und den Stand melden.</summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Text AText in die Statuszeile setzen.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Schalter „Namen ersetzen“ geändert: Fall neu bauen lassen.</summary>
    procedure NamesClick(Sender: TObject);
    /// <summary>Text des Issues in die Zwischenablage kopieren.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Text des Issues als Datei speichern und den Pfad melden.</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>Neues Issue im Browser öffnen; der volle Text liegt in der Zwischenablage.</summary>
    procedure BrowserClick(Sender: TObject);
    /// <summary>Der Server hat den Fall neu gebaut (oder nicht).</summary>
    procedure Rebuilt(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean);
  public
    /// <summary>Dialog zur Sitzung ASession mit den Aktionen AActions.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASession: TAtlasFalseAlarmSession;
      const AActions: TAtlasFalseAlarmActions);
    destructor Destroy; override;
    /// <summary>Was ins Issue kommt: der Fall (wie im Feld, auch geändert), der Grund und die Angaben.</summary>
    function Draft: TAtlasFalseAlarmDraft;
    /// <summary>Dialog modal zeigen und danach freigeben.</summary>
    class procedure Execute(const ASession: TAtlasFalseAlarmSession; const AActions: TAtlasFalseAlarmActions); static;
    /// <summary>Steuerelemente des Dialogs.</summary>
    property View: TAtlasFalseAlarmView read FView;
    /// <summary>Wird der Fall gerade neu gebaut?</summary>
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

/// <summary>Beschriftung eines Knopfes der Fußzeile.</summary>
function FootText(AId: TAtlasRulesFalseAlarmDialogTextId): string;
begin
  Result := TAtlasRulesFalseAlarmDialogStrings.Text(AId);
end;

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
  if FSession.Pattern then
  begin
    ApplyPatternLayout;
  end;
  ShowCase;
  ActiveControl := FView.ReasonMemo;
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
  FView.NoteLabel := TAtlasWrapLabel.Create(Self);
  FView.NoteLabel.Parent := Self;
  FView.NoteLabel.AutoSize := False;
  FView.NoteLabel.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(mWidth), ScaleValue(cNoteHeight));
  FView.NoteLabel.Anchors := [akLeft, akTop, akRight];
  FView.NoteLabel.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Note);
  FView.InfoLabel := TAtlasNoteLabel.Create(Self);
  FView.InfoLabel.Parent := Self;
  FView.InfoLabel.AutoSize := False;
  FView.InfoLabel.SetBounds(ScaleValue(cGap), ScaleValue(cGap + cNoteHeight), ScaleValue(mWidth),
    ScaleValue(cInfoHeight));
  FView.InfoLabel.Anchors := [akLeft, akTop, akRight];
  FView.NamesCheck := TCheckBox.Create(Self);
  FView.NamesCheck.Parent := Self;
  FView.NamesCheck.SetBounds(ScaleValue(cGap), ScaleValue(cGap + cNoteHeight + cInfoHeight), ScaleValue(mWidth),
    ScaleValue(cLineHeight));
  FView.NamesCheck.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.Names);
  FView.NamesCheck.Checked := FReplaced;
  // Ohne Neuanfrage lässt sich die Wahl nicht ändern.
  FView.NamesCheck.Enabled := Assigned(FSession.Rebuild);
  FView.NamesCheck.OnClick := NamesClick;
end;

/// <summary>Der Fall und der Grund; der Fall nimmt den Platz, der übrig bleibt.</summary>
procedure TAtlasFalseAlarmDialog.CreateBody;
var
  mCaseTop, mReasonLabelTop, mReasonTop, mWidth: Integer;
begin
  mWidth := cDialogWidth - 2 * cGap;
  mCaseTop := cGap + cNoteHeight + cInfoHeight + cLineHeight + cGap;
  mReasonTop := cDialogHeight - cGap - cButtonRowHeight - cGap - cStatusHeight - cGap - cReasonHeight;
  mReasonLabelTop := mReasonTop - cLabelHeight;
  FView.CaseLabel := TLabel.Create(Self);
  FView.CaseLabel.Parent := Self;
  FView.CaseLabel.SetBounds(ScaleValue(cGap), ScaleValue(mCaseTop), ScaleValue(mWidth), ScaleValue(cLabelHeight));
  FView.CaseLabel.ShowAccelChar := False;
  FView.CaseLabel.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.CaseLabel);
  FView.CaseMemo := NewMemo(cGap, mCaseTop + cLabelHeight, mWidth, mReasonLabelTop - cGap - mCaseTop - cLabelHeight);
  FView.CaseMemo.Font.Name := 'Consolas';
  FView.CaseMemo.Font.Size := cCaseFontSize;
  FView.CaseMemo.WordWrap := False;
  FView.CaseMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  FView.ReasonLabel := TLabel.Create(Self);
  FView.ReasonLabel.Parent := Self;
  FView.ReasonLabel.SetBounds(ScaleValue(cGap), ScaleValue(mReasonLabelTop), ScaleValue(mWidth),
    ScaleValue(cLabelHeight));
  FView.ReasonLabel.ShowAccelChar := False;
  FView.ReasonLabel.Anchors := [akLeft, akBottom];
  FView.ReasonLabel.Caption := TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.ReasonLabel);
  FView.ReasonMemo := NewMemo(cGap, mReasonTop, mWidth, cReasonHeight);
  FView.ReasonMemo.ScrollBars := ssVertical;
  FView.ReasonMemo.Anchors := [akLeft, akRight, akBottom];
  FView.ReasonMemo.Lines.Text := FSession.Reason;
end;

procedure TAtlasFalseAlarmDialog.ApplyPatternLayout;
var
  mTop: Integer;
begin
  mTop := FView.CaseLabel.Top;
  FView.NamesCheck.Visible := False;
  FView.CaseLabel.Visible := False;
  FView.CaseMemo.Visible := False;
  FView.ReasonLabel.Top := mTop;
  FView.ReasonLabel.Anchors := [akLeft, akTop];
  FView.ReasonMemo.SetBounds(FView.ReasonMemo.Left, mTop + FView.ReasonLabel.Height, FView.ReasonMemo.Width,
    FView.StatusLabel.Top - ScaleValue(cGap) - mTop - FView.ReasonLabel.Height);
  FView.ReasonMemo.Anchors := [akLeft, akTop, akRight, akBottom];
end;

/// <summary>Unten die Statuszeile und die Knöpfe.</summary>
procedure TAtlasFalseAlarmDialog.CreateFoot;
var
  mTop, mLeft: Integer;
  mButton: TButton;
begin
  mTop := cDialogHeight - cGap - cButtonRowHeight;
  FView.StatusLabel := TLabel.Create(Self);
  FView.StatusLabel.Parent := Self;
  FView.StatusLabel.AutoSize := False;
  FView.StatusLabel.ShowAccelChar := False;
  FView.StatusLabel.SetBounds(ScaleValue(cGap), ScaleValue(mTop - cGap - cStatusHeight),
    ScaleValue(cDialogWidth - 2 * cGap), ScaleValue(cStatusHeight));
  FView.StatusLabel.Anchors := [akLeft, akRight, akBottom];
  FView.CloseButton := NewFooterButton(Self, FootText(TAtlasRulesFalseAlarmDialogTextId.Close), nil);
  FView.BrowserButton := NewFooterButton(Self, FootText(TAtlasRulesFalseAlarmDialogTextId.Browser), BrowserClick);
  FView.SaveButton := NewFooterButton(Self, FootText(TAtlasRulesFalseAlarmDialogTextId.Save), SaveClick);
  FView.CopyButton := NewFooterButton(Self, FootText(TAtlasRulesFalseAlarmDialogTextId.Copy), CopyClick);
  FView.CloseButton.Cancel := True;
  FView.CloseButton.ModalResult := mrCancel;
  // Von rechts nach links: Schließen, Browser, Speichern, Kopieren.
  mLeft := ScaleValue(cDialogWidth - cGap);
  for mButton in TArray<TButton>.Create(FView.CloseButton, FView.BrowserButton, FView.SaveButton,
    FView.CopyButton) do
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
  if FSession.Pattern then
  begin
    FView.InfoLabel.ShowNote(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.PatternNote),
      TAtlasSignalKind.Info);
    Exit;
  end;
  if FSession.Text.HasCase(FSession.Found) then
  begin
    FView.CaseMemo.Lines.Text := FSession.Found.Text;
    FView.CaseMemo.Enabled := True;
    FView.InfoLabel.ShowNote(FSession.Text.Summary(FSession.Rule, FSession.Found), TAtlasSignalKind.Info);
  end
  else
  begin
    // Ein Fall ohne Treffer wäre die ganze Unit: nicht anbieten, nur der Grund bleibt.
    FView.CaseMemo.Lines.Text := '';
    FView.CaseMemo.Enabled := False;
    FView.InfoLabel.ShowNote(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.NoCase),
      TAtlasSignalKind.Warn);
  end;
end;

procedure TAtlasFalseAlarmDialog.SetStatus(const AText: string);
begin
  FView.StatusLabel.Caption := AText;
end;

procedure TAtlasFalseAlarmDialog.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  FView.NamesCheck.Enabled := not ABusy and Assigned(FSession.Rebuild);
  FView.CopyButton.Enabled := not ABusy;
  FView.SaveButton.Enabled := not ABusy;
  FView.BrowserButton.Enabled := not ABusy;
  FView.CaseMemo.ReadOnly := ABusy;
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
    Result.Found.Text := FView.CaseMemo.Lines.Text;
  end;
  Result.NamesReplaced := FReplaced;
  Result.Reason := FView.ReasonMemo.Lines.Text;
  Result.Version := FSession.Version;
  Result.Pattern := FSession.Pattern;
end;

procedure TAtlasFalseAlarmDialog.Rebuilt(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean);
begin
  SetBusy(False);
  FUpdating := True;
  try
    if ASucceeded then
    begin
      FSession.Found := AFound;
      FReplaced := FView.NamesCheck.Checked;
      ShowCase;
      SetStatus('');
    end
    else
    begin
      // Der alte Fall bleibt; die Wahl springt zurück.
      FView.NamesCheck.Checked := FReplaced;
      SetStatus(TAtlasRulesFalseAlarmDialogStrings.Text(TAtlasRulesFalseAlarmDialogTextId.RebuildFailed));
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasFalseAlarmDialog.NamesClick(Sender: TObject);
begin
  if FUpdating or FBusy or not Assigned(FSession.Rebuild) or (FView.NamesCheck.Checked = FReplaced) then
  begin
    Exit;
  end;
  SetBusy(True);
  FSession.Rebuild(FView.NamesCheck.Checked, RebuildAnswer(FTicket, FTicketKeep));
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
