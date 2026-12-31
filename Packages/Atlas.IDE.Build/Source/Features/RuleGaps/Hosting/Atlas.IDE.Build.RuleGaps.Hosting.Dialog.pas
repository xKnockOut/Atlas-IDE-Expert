/// <summary>Modaler Dialog „Atlas-Regellücken“ (VCL, im Code gebaut): Compilercodes ohne passenden Befund, ihre
/// Stellen, Issue-Entwurf und Minimalfall.</summary>
/// <remarks>
/// Modaler Dialog „Atlas-Regellücken“ (#3933), reine VCL, im Code gebaut. Von oben:
/// - Hinweis: Zahl der Lücken und Stand des Abgleichs zum letzten Bau.
/// - Codes, Stellen und Quellzeile (TAtlasRuleGapLists).
/// - „Minimalfall erzeugen …“ (Server), „Als Issue-Entwurf kopieren“, „Leeren“, „Schließen“.
/// Enter in den Stellen springt, Entf entfernt eine Stelle bzw. alle Stellen eines Codes, Esc schließt. Lesen,
/// Entfernen und Leeren laufen im Hintergrund, eines nach dem anderen; solange sind die Knöpfe gesperrt. Antworten
/// nach dem Schließen finden den Dialog nicht mehr (Ticket). Die Größe merkt sich die Shell (SaveSize). Der Dialog
/// sendet nichts.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.Lists;

type
  TAtlasRuleGapDialog = class;

  /// <summary>Lebenszeichen des Dialogs: Antworten des Servers, die nach dem Schließen eintreffen, finden Dialog nil.
  /// </summary>
  TAtlasRuleGapTicket = class(TInterfacedObject)
  private
    FDialog: TAtlasRuleGapDialog;
  public
    /// <summary>Dialog, der auf die Antwort wartet; nil, wenn er schon geschlossen ist.</summary>
    property Dialog: TAtlasRuleGapDialog read FDialog write FDialog;
  end;

  /// <summary>Die Steuerelemente des Dialogs; Tests lesen sie hier.</summary>
  TAtlasRuleGapControls = record
    Note: TAtlasNoteLabel;
    /// <summary>Leertext anstelle der Listen.</summary>
    Empty: TAtlasEmptyNote;
    CaseButton: TButton;
    CopyButton: TButton;
    ClearButton: TButton;
    CloseButton: TButton;
  end;

  TAtlasRuleGapDialog = class(TAtlasDialog)
  private
    FServices: TAtlasRuleGapServices;
    FOnCase: TAtlasRuleGapShowCase;
    FTicket: TAtlasRuleGapTicket;
    FTicketKeep: IInterface;
    FView: TAtlasRuleGapControls;
    /// <summary>Zeile des Dialogs mit den Listen; sie nimmt zusätzliche Höhe auf.</summary>
    FMiddle: TPanel;
    FLists: TAtlasRuleGapLists;
    /// <summary>Anfragen an den Server ohne Antwort: Nach einem Bau lädt der Dialog neu, auch während ein Minimalfall
    /// entsteht.</summary>
    FPending: Integer;
    /// <summary>Auf die Liste wartet schon eine Anfrage. Der Server arbeitet nebenläufig: Eine zweite dürfte er zuerst
    /// beantworten, der Dialog zeigte dann einen überholten Stand.</summary>
    FListPending: Boolean;
    /// <summary>Argumente der Anfrage, die nach der offenen folgt; '' ohne.</summary>
    FNextList: string;
    /// <summary>Die letzte Antwort war keine Liste (Zeitgrenze, unlesbarer Speicher): Leeren bleibt möglich, sonst käme
    /// man nur von Hand aus diesem Stand.</summary>
    FListFailed: Boolean;
    /// <summary>Listen und Leertext anlegen.</summary>
    procedure BuildMiddle;
    /// <summary>Knopfzeile anlegen.</summary>
    procedure BuildButtons;
    /// <summary>Mindestgröße festlegen und die gemerkte Größe herstellen, höchstens so groß wie der Bildschirm.
    /// </summary>
    procedure ApplySize;
    /// <summary>APixels (Gerätepixel) in logischen Pixeln.</summary>
    function Logical(APixels: Integer): Integer;
    /// <summary>Zeile oben: Zahl der Lücken und Stand des Abgleichs.</summary>
    procedure ShowSummary;
    /// <summary>Die Anfrage ging nicht: Grund anstelle der leeren Listen, sonst in der Zeile oben.</summary>
    procedure ShowFailure(const AReason: string);
    /// <summary>Knöpfe nach Auswahl und offenen Anfragen freigeben oder sperren.</summary>
    procedure UpdateButtons;
    /// <summary>Steht noch eine Antwort des Servers aus?</summary>
    function IsBusy: Boolean;
    /// <summary>Anfrage gestellt (1) oder beantwortet (-1).</summary>
    procedure Await(ARequests: Integer);
    /// <summary>„list“, „remove“ oder „clear“ an den Server; die Antwort ersetzt die Listen. Ist schon eine Anfrage
    /// offen, folgt diese danach.</summary>
    procedure RequestList(const AArguments: string);
    /// <summary>Antwort auf RequestList: zeigen und die wartende Anfrage stellen.</summary>
    procedure ListArrived(const AText: string);
    /// <summary>Listen aus AText neu füllen; ist er unlesbar oder nennt einen Fehler, bleibt der alte Stand.</summary>
    procedure ShowAnswer(const AText: string);
    /// <summary>Minimalfall zu AGroup ist da: zeigen oder sagen, warum es keinen gibt.</summary>
    procedure CaseArrived(const AGroup: TAtlasRuleGapGroup; const AText: string);
    /// <summary>Enter gehört in den Stellen dem Sprung, sonst dem Vorgabeknopf.</summary>
    procedure SitesEnter(Sender: TObject);
    /// <summary>Enter gehört wieder dem Vorgabeknopf.</summary>
    procedure SitesExit(Sender: TObject);
    /// <summary>Minimalfall zur gewählten Stelle anfordern.</summary>
    procedure CaseClick(Sender: TObject);
    /// <summary>Issue-Entwurf der gewählten Gruppe kopieren.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Nach einer Rückfrage alle Lücken löschen.</summary>
    procedure ClearClick(Sender: TObject);
  protected
    /// <summary>Beim Schließen die Größe merken.</summary>
    procedure DoClose(var Action: TCloseAction); override;
  public
    /// <summary>Leerer Dialog mit den Diensten AServices; Reload füllt ihn.</summary>
    constructor CreateDialog(AOwner: TComponent; const AServices: TAtlasRuleGapServices);
    /// <summary>Meldet den Dialog beim Ticket ab, damit ihn keine späte Antwort mehr erreicht.</summary>
    destructor Destroy; override;
    /// <summary>Lücken vom Server lesen; die Auswahl bleibt.</summary>
    procedure Reload;
    /// <summary>Zur gewählten Stelle springen wie Enter.</summary>
    procedure JumpSelected;
    /// <summary>Gewählte Stelle entfernen, mit AWholeGroup alle Stellen des Codes.</summary>
    procedure RemoveSelected(AWholeGroup: Boolean);
    /// <summary>Codes, Stellen und Quellzeile mit ihrer Auswahl.</summary>
    property Lists: TAtlasRuleGapLists read FLists;
    /// <summary>Steuerelemente des Dialogs.</summary>
    property View: TAtlasRuleGapControls read FView;
    /// <summary>Wartet der Dialog auf den Server?</summary>
    property Busy: Boolean read IsBusy;
    /// <summary>Zeigt den fertigen Minimalfall.</summary>
    property OnCase: TAtlasRuleGapShowCase read FOnCase write FOnCase;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.RuleGaps.Hosting.Layout,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

const
  /// <summary>Lesen und Entfernen gehen schnell; den Minimalfall baut der Server in höchstens 20 Sekunden. Die Grenzen
  /// gelten einer hängenden Verbindung.</summary>
  cListTimeoutMs = 30000;
  cCaseTimeoutMs = 120000;
  /// <summary>Erste Höhe des Mittelteils; ApplySize setzt die richtige.</summary>
  cMiddleHeight = 280;

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function DialogText(AId: TAtlasRuleGapTextId): string;
begin
  Result := TAtlasRuleGapStrings.Text(AId);
end;

/// <summary>Antwort auf „list“, „remove“ und „clear“: nur, solange der Dialog noch offen ist.</summary>
function ListAnswer(const ATicket: TAtlasRuleGapTicket; const AKeep: IInterface): TProc<string>;
var
  mTicket: TAtlasRuleGapTicket;
  mKeep: IInterface;
begin
  mTicket := ATicket;
  mKeep := AKeep;
  Result :=
    procedure(AText: string)
    begin
      if (mKeep <> nil) and (mTicket.Dialog <> nil) then
      begin
        mTicket.Dialog.ListArrived(AText);
      end;
    end;
end;

/// <summary>Antwort auf den Minimalfall zu AGroup: nur, solange der Dialog noch offen ist.</summary>
function CaseAnswer(const ATicket: TAtlasRuleGapTicket; const AKeep: IInterface;
  const AGroup: TAtlasRuleGapGroup): TProc<string>;
var
  mTicket: TAtlasRuleGapTicket;
  mKeep: IInterface;
  mGroup: TAtlasRuleGapGroup;
begin
  mTicket := ATicket;
  mKeep := AKeep;
  mGroup := AGroup;
  Result :=
    procedure(AText: string)
    begin
      if (mKeep <> nil) and (mTicket.Dialog <> nil) then
      begin
        mTicket.Dialog.CaseArrived(mGroup, AText);
      end;
    end;
end;

{ TAtlasRuleGapDialog }

constructor TAtlasRuleGapDialog.CreateDialog(AOwner: TComponent; const AServices: TAtlasRuleGapServices);
begin
  inherited CreateDialog(AOwner, DialogText(TAtlasRuleGapTextId.Title), TAtlasRuleGapLayout.cMinWidth);
  FServices := AServices;
  FTicket := TAtlasRuleGapTicket.Create;
  FTicketKeep := FTicket;
  FTicket.Dialog := Self;
  FView.Note := AddNote(TAtlasRuleGapLayout.cNote);
  FView.Note.ShowAccelChar := False;
  BuildMiddle;
  BuildButtons;
  ApplySize;
  FView.Empty.Caption := DialogText(TAtlasRuleGapTextId.Loading);
  FView.Empty.ShowIf(True);
  UpdateButtons;
  ActiveControl := FView.CloseButton;
end;

destructor TAtlasRuleGapDialog.Destroy;
begin
  // Eine späte Antwort des Servers findet den Dialog nicht mehr. Ohne FTicket scheiterte der Konstruktor vorher.
  if FTicket <> nil then
  begin
    FTicket.Dialog := nil;
  end;
  FTicketKeep := nil;
  inherited Destroy;
end;

procedure TAtlasRuleGapDialog.BuildMiddle;
var
  mEvents: TAtlasRuleGapListEvents;
begin
  FMiddle := AddRow(cMiddleHeight);
  mEvents.Changed := UpdateButtons;
  mEvents.Jump := JumpSelected;
  mEvents.Remove := RemoveSelected;
  FLists := TAtlasRuleGapLists.CreateLists(Self, FMiddle, FServices.Logic.Mark, mEvents);
  FLists.View.Sites.OnEnter := SitesEnter;
  FLists.View.Sites.OnExit := SitesExit;
  FView.Empty := TAtlasEmptyNote.Create(Self);
  FView.Empty.Parent := FMiddle;
  FView.Empty.ShowAccelChar := False;
  FView.Empty.List := FLists;
end;

procedure TAtlasRuleGapDialog.BuildButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FView.CaseButton := mButtons.AddButton(DialogText(TAtlasRuleGapTextId.MinimalCase), TAtlasButtonKind.Default);
  FView.CopyButton := mButtons.AddButton(DialogText(TAtlasRuleGapTextId.CopyDraft));
  FView.ClearButton := mButtons.AddButton(DialogText(TAtlasRuleGapTextId.Clear));
  FView.CloseButton := mButtons.AddButton(DialogText(TAtlasRuleGapTextId.Close), TAtlasButtonKind.Cancel);
  FView.CaseButton.OnClick := CaseClick;
  FView.CopyButton.OnClick := CopyClick;
  FView.ClearButton.OnClick := ClearClick;
end;

procedure TAtlasRuleGapDialog.ApplySize;
var
  mArea: TRect;
  mLimit, mSize: TSize;
begin
  FitHeight;
  FMiddle.Height := FMiddle.Height + ScaleValue(TAtlasRuleGapLayout.cMinHeight) - ClientHeight;
  FitHeight;
  AllowResize(FMiddle);
  // Auf einem kleinen Bildschirm darf der Dialog kleiner werden; sein Inhalt rollt dann.
  mArea := MainFormWorkArea;
  Constraints.MinWidth := Min(Constraints.MinWidth, mArea.Width);
  Constraints.MinHeight := Min(Constraints.MinHeight, mArea.Height);
  mSize := TSize.Create(TAtlasRuleGapLayout.cDefaultWidth, TAtlasRuleGapLayout.cDefaultHeight);
  if Assigned(FServices.Size) then
  begin
    mSize := FServices.Size();
  end;
  mLimit := MaxInitialSize;
  ClientWidth := Min(ScaleValue(mSize.cx), mLimit.cx);
  ClientHeight := Min(ScaleValue(mSize.cy), mLimit.cy);
end;

function TAtlasRuleGapDialog.Logical(APixels: Integer): Integer;
begin
  Result := MulDiv(APixels, 96, CurrentPPI);
end;

procedure TAtlasRuleGapDialog.DoClose(var Action: TCloseAction);
begin
  if Assigned(FServices.SaveSize) then
  begin
    FServices.SaveSize(TSize.Create(Logical(ClientWidth), Logical(ClientHeight)));
  end;
  inherited DoClose(Action);
end;

{ Stand }

/// <summary>Zeile und Farbe zum Stand AState des Abgleichs; False, wenn es nichts zu sagen gibt.</summary>
function StateNote(AState: TAtlasRuleGapState; out AId: TAtlasRuleGapTextId; out AKind: TAtlasSignalKind): Boolean;
begin
  Result := AState in [TAtlasRuleGapState.Running, TAtlasRuleGapState.Unchecked, TAtlasRuleGapState.Failed];
  AId := TAtlasRuleGapTextId.Comparing;
  AKind := TAtlasSignalKind.Info;
  if AState = TAtlasRuleGapState.Unchecked then
  begin
    AId := TAtlasRuleGapTextId.NotCompared;
    AKind := TAtlasSignalKind.Warn;
  end
  else if AState = TAtlasRuleGapState.Failed then
  begin
    AId := TAtlasRuleGapTextId.CompareFailed;
    AKind := TAtlasSignalKind.Warn;
  end;
end;

procedure TAtlasRuleGapDialog.ShowSummary;
var
  mText: string;
  mId: TAtlasRuleGapTextId;
  mKind: TAtlasSignalKind;
begin
  mText := '';
  if FLists.List.Groups <> nil then
  begin
    mText := TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Summary, [FLists.List.Count, FLists.List.Builds,
      Integer(Length(FLists.List.Groups))]);
  end;
  mKind := TAtlasSignalKind.Info;
  if Assigned(FServices.State) and StateNote(FServices.State(), mId, mKind) then
  begin
    mText := mText + sLineBreak + DialogText(mId);
  end;
  FView.Note.ShowNote(Trim(mText), mKind);
end;

procedure TAtlasRuleGapDialog.ShowFailure(const AReason: string);
begin
  if FLists.List.Groups = nil then
  begin
    FView.Empty.Caption := AReason;
    FView.Empty.ShowIf(True);
  end
  else
  begin
    FView.Note.ShowNote(AReason, TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasRuleGapDialog.UpdateButtons;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  FView.CaseButton.Enabled := not IsBusy and FLists.SelectedSite(mSite) and (mSite.FileName <> '') and (mSite.Line > 0);
  FView.CopyButton.Enabled := not IsBusy and FLists.SelectedGroup(mGroup);
  FView.ClearButton.Enabled := not IsBusy and (FListFailed or (FLists.List.Groups <> nil));
end;

function TAtlasRuleGapDialog.IsBusy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TAtlasRuleGapDialog.Await(ARequests: Integer);
begin
  Inc(FPending, ARequests);
  UpdateButtons;
end;

{ Server }

procedure TAtlasRuleGapDialog.Reload;
begin
  // Eine wartende Anfrage liest den Stand ohnehin neu.
  if FNextList = '' then
  begin
    RequestList(FServices.Logic.ListArguments());
  end;
end;

procedure TAtlasRuleGapDialog.RequestList(const AArguments: string);
begin
  if FListPending then
  begin
    FNextList := AArguments;
    Exit;
  end;
  FListPending := True;
  Await(1);
  if not FServices.Run(FServices.Logic.Command, AArguments, cListTimeoutMs, ListAnswer(FTicket, FTicketKeep)) then
  begin
    FListPending := False;
    Await(-1);
    ShowFailure(DialogText(TAtlasRuleGapTextId.NoServer));
  end;
end;

procedure TAtlasRuleGapDialog.ListArrived(const AText: string);
var
  mNext: string;
begin
  FListPending := False;
  Await(-1);
  ShowAnswer(AText);
  if FNextList <> '' then
  begin
    mNext := FNextList;
    FNextList := '';
    RequestList(mNext);
  end;
end;

procedure TAtlasRuleGapDialog.ShowAnswer(const AText: string);
var
  mList: TAtlasRuleGapList;
  mFirst: Boolean;
begin
  FListFailed := not FServices.Logic.ReadList(AText, mList);
  if FListFailed then
  begin
    UpdateButtons;
    if mList.Error = '' then
    begin
      mList.Error := DialogText(TAtlasRuleGapTextId.NoAnswer);
    end;
    ShowFailure(mList.Error);
    Exit;
  end;
  mFirst := (FLists.List.Groups = nil) and (mList.Groups <> nil);
  FView.Empty.Caption := DialogText(TAtlasRuleGapTextId.Empty);
  FView.Empty.ShowIf(mList.Groups = nil);
  FLists.ShowList(mList);
  // Entsteht noch ein Minimalfall, bleibt sein Hinweis stehen.
  if not IsBusy then
  begin
    ShowSummary;
  end;
  if mFirst and (not Visible or FLists.View.Groups.CanFocus) then
  begin
    ActiveControl := FLists.View.Groups;
  end;
end;

procedure TAtlasRuleGapDialog.RemoveSelected(AWholeGroup: Boolean);
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  // Ohne Datei löscht der Server alle Stellen des Codes.
  mSite := Default(TAtlasRuleGapSite);
  if not IsBusy and FLists.SelectedGroup(mGroup) and (AWholeGroup or FLists.SelectedSite(mSite)) then
  begin
    RequestList(FServices.Logic.RemoveArguments(mGroup.Code, mSite));
  end;
end;

procedure TAtlasRuleGapDialog.ClearClick(Sender: TObject);
begin
  if Confirmed(FServices.Confirm, DialogText(TAtlasRuleGapTextId.ClearQuestion)) then
  begin
    RequestList(FServices.Logic.ClearArguments());
  end;
end;

procedure TAtlasRuleGapDialog.CopyClick(Sender: TObject);
var
  mGroup: TAtlasRuleGapGroup;
begin
  if FLists.SelectedGroup(mGroup) and Assigned(FServices.CopyText) then
  begin
    FServices.CopyText(mGroup.Draft);
    FView.Note.ShowNote(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Copied, [mGroup.Code]), TAtlasSignalKind.Ok);
  end;
end;

procedure TAtlasRuleGapDialog.CaseClick(Sender: TObject);
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  if not FLists.SelectedGroup(mGroup) or not FLists.SelectedSite(mSite) then
  begin
    Exit;
  end;
  if Assigned(FServices.Prepare) then
  begin
    FServices.Prepare();
  end;
  Await(1);
  FView.Note.ShowNote(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseBuilding, [mGroup.Code]),
    TAtlasSignalKind.Info);
  if not FServices.Run(FServices.Logic.CaseCommand, FServices.Logic.CaseArguments(mGroup.Code, mSite), cCaseTimeoutMs,
    CaseAnswer(FTicket, FTicketKeep, mGroup)) then
  begin
    Await(-1);
    ShowFailure(DialogText(TAtlasRuleGapTextId.NoServer));
  end;
end;

procedure TAtlasRuleGapDialog.CaseArrived(const AGroup: TAtlasRuleGapGroup; const AText: string);
var
  mCase: TAtlasRuleGapCase;
begin
  Await(-1);
  if not FServices.Logic.ReadCase(AText, mCase) then
  begin
    FView.Note.ShowNote(DialogText(TAtlasRuleGapTextId.CaseFailed), TAtlasSignalKind.Error);
    Exit;
  end;
  if not mCase.Holds then
  begin
    FView.Note.ShowNote(DialogText(TAtlasRuleGapTextId.CaseNone), TAtlasSignalKind.Warn);
    Exit;
  end;
  ShowSummary;
  if Assigned(FOnCase) then
  begin
    FOnCase(AGroup, mCase);
  end;
end;

{ Tastatur }

procedure TAtlasRuleGapDialog.JumpSelected;
var
  mSite: TAtlasRuleGapSite;
begin
  if FLists.SelectedSite(mSite) and (mSite.FileName <> '') and Assigned(FServices.Jump) then
  begin
    FServices.Jump(mSite.FileName, mSite.Line);
  end;
end;

procedure TAtlasRuleGapDialog.SitesEnter(Sender: TObject);
begin
  FView.CaseButton.Default := False;
end;

procedure TAtlasRuleGapDialog.SitesExit(Sender: TObject);
begin
  FView.CaseButton.Default := True;
end;

end.
