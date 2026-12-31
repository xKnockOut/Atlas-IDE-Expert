/// <summary>Assistenten-Kopplung: Vorschlag des verbundenen Assistenten als nicht modales Vergleichsfenster.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377): Vorschlag des verbundenen Assistenten als Vergleich (openDiff). Ein nicht modales
/// Fenster zeigt den vereinigten Unterschied zwischen dem jetzigen Stand der Datei und dem Vorschlag in fester
/// Schrift; „Annehmen“, „Ablehnen“ und „Annehmen und öffnen“ melden die Entscheidung über OnDecide. Schließen über
/// das Kreuz oder Esc gilt als Ablehnen. Das Fenster entscheidet nur einmal; was dann geschieht (Anwenden, Antwort
/// an den Assistenten, Freigeben), macht die Kopplung. Titel, Zeilen und die Sperre nach der Entscheidung kommen aus
/// Atlas.IDE.Assistants.Access.Hosting.LinkDiffModel. TAtlasLinkDiffWindow gibt es der Kopplung als
/// IAtlasLinkDiffWindow.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LinkDiffView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Access.Hosting.LinkDiffModel,
  Atlas.Text.TestSeam;

type
  TAtlasLinkDiffView = class(TAtlasDialog)
  private
    FId: Integer;
    FLines: TMemo;
    FAccept: TButton;
    FReject: TButton;
    FEdit: TButton;
    FGate: TAtlasLinkDecisionGate;
    FOnDecide: TAtlasLinkDecided;
    /// <summary>Ist schon entschieden?</summary>
    function GetDecided: Boolean;
    /// <summary>Entscheidung ADecision melden und die Knöpfe sperren; nur einmal bis zur Freigabe.</summary>
    procedure Decide(ADecision: TAtlasLinkDecision);
    /// <summary>Knopf „Annehmen“.</summary>
    procedure AcceptClick(Sender: TObject);
    /// <summary>Knopf „Ablehnen“.</summary>
    procedure RejectClick(Sender: TObject);
    /// <summary>Knopf „Annehmen und öffnen“.</summary>
    procedure EditClick(Sender: TObject);
    /// <summary>Schließen: nur verbergen und als Ablehnen werten.</summary>
    procedure ViewClose(Sender: TObject; var AAction: TCloseAction);
    /// <summary>Knopf an Stelle AIndex (0 = links) der unteren Leiste.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AIndex: Integer;
      const AOnClick: TNotifyEvent): TButton;
  public
    /// <summary>Vorschlag AId für AFileName mit den Zeilen ALines des Unterschieds.</summary>
    constructor CreateView(AOwner: TComponent; AId: Integer; const ATitle: string; const ALines: TArray<string>);
    /// <summary>Unterschied von AOld nach ANew für die Anzeige; ohne Unterschied ein Hinweis.</summary>
    class function DiffLines(const AFileName, AOld, ANew: string): TArray<string>; static;
    /// <summary>Entscheidung gilt nicht (Anwenden scheiterte): Knöpfe wieder frei.</summary>
    procedure Reopen;
    /// <summary>Zeilen des Unterschieds ersetzen (die Datei hat sich inzwischen geändert).</summary>
    procedure ShowLines(const ALines: TArray<string>);
    /// <summary>Nummer des Vorschlags.</summary>
    property Id: Integer read FId;
    /// <summary>Ist schon entschieden? (für Tests)</summary>
    [TestSeam]
    property Decided: Boolean read GetDecided;
    /// <summary>Entscheidung des Benutzers.</summary>
    property OnDecide: TAtlasLinkDecided read FOnDecide write FOnDecide;
    /// <summary>Zeilen des Unterschieds (für Tests).</summary>
    [TestSeam]
    property Lines: TMemo read FLines;
    /// <summary>Knopf „Annehmen“.</summary>
    property AcceptButton: TButton read FAccept;
    /// <summary>Knopf „Ablehnen“.</summary>
    property RejectButton: TButton read FReject;
    /// <summary>Knopf „Annehmen und öffnen“.</summary>
    property EditButton: TButton read FEdit;
  end;

  TAtlasLinkDiffWindow = class(TInterfacedObject, IAtlasLinkDiffWindow)
  private
    FView: TAtlasLinkDiffView;
    FFileName: string;
  public
    /// <summary>Fenster für den Vorschlag AId zur Datei AFileName mit altem und neuem Text; Entscheidungen gehen an
    /// AOnDecide.</summary>
    constructor Create(AId: Integer; const AFileName, AOld, ANew: string; const AOnDecide: TAtlasLinkDecided);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Present;
    /// <inheritdoc/>
    procedure Dismiss;
    /// <inheritdoc/>
    procedure Reopen;
    /// <inheritdoc/>
    procedure ShowDiff(const AOld, ANew: string);
    /// <summary>Fabrik für die Kopplung.</summary>
    class function Factory: TAtlasLinkDiffWindowFactory; static;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Hosting.Texts;

const
  cViewWidth = 860;
  cViewHeight = 520;
  cBottomHeight = 40;
  cGap = 8;
  cButtonWidth = 150;

{ TAtlasLinkDiffView }

constructor TAtlasLinkDiffView.CreateView(AOwner: TComponent; AId: Integer; const ATitle: string;
  const ALines: TArray<string>);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, ATitle, cViewWidth);
  FId := AId;
  BorderIcons := [biSystemMenu, biMaximize];
  BorderStyle := bsSizeable;
  Position := poScreenCenter;
  ClientHeight := ScaleValue(cViewHeight);
  KeyPreview := True;
  OnClose := ViewClose;
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.BevelOuter := bvNone;
  mBottom.Height := ScaleValue(cBottomHeight);
  FAccept := AddButton(mBottom, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffAccept), 0,
    AcceptClick);
  FAccept.Default := True;
  FReject := AddButton(mBottom, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffReject), 1,
    RejectClick);
  FReject.Cancel := True;
  FEdit := AddButton(mBottom, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffEdit), 2, EditClick);
  FLines := TMemo.Create(Self);
  FLines.Parent := Self;
  FLines.Align := alClient;
  FLines.AlignWithMargins := True;
  FLines.ReadOnly := True;
  FLines.WordWrap := False;
  FLines.ScrollBars := ssBoth;
  FLines.Font.Name := 'Consolas';
  ShowLines(ALines);
end;

procedure TAtlasLinkDiffView.ShowLines(const ALines: TArray<string>);
var
  mLine: string;
begin
  FLines.Lines.BeginUpdate;
  try
    FLines.Lines.Clear;
    for mLine in ALines do
    begin
      FLines.Lines.Add(mLine);
    end;
  finally
    FLines.Lines.EndUpdate;
  end;
end;

function TAtlasLinkDiffView.AddButton(AParent: TWinControl; const ACaption: string; AIndex: Integer;
  const AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Top := ScaleValue(cGap);
  Result.Left := ScaleValue(cGap + AIndex * (cGap + cButtonWidth));
  Result.Width := ScaleValue(cButtonWidth);
  Result.OnClick := AOnClick;
end;

class function TAtlasLinkDiffView.DiffLines(const AFileName, AOld, ANew: string): TArray<string>;
begin
  Result := TAtlasLinkDiffModel.Lines(AFileName, AOld, ANew);
end;

function TAtlasLinkDiffView.GetDecided: Boolean;
begin
  Result := FGate.Decided;
end;

procedure TAtlasLinkDiffView.Decide(ADecision: TAtlasLinkDecision);
begin
  if not FGate.TryDecide then
  begin
    Exit;
  end;
  FAccept.Enabled := False;
  FReject.Enabled := False;
  FEdit.Enabled := False;
  if Assigned(FOnDecide) then
  begin
    FOnDecide(FId, ADecision);
  end;
end;

procedure TAtlasLinkDiffView.Reopen;
begin
  FGate.Reopen;
  FAccept.Enabled := True;
  FReject.Enabled := True;
  FEdit.Enabled := True;
end;

procedure TAtlasLinkDiffView.AcceptClick(Sender: TObject);
begin
  Decide(TAtlasLinkDecision.Accept);
end;

procedure TAtlasLinkDiffView.RejectClick(Sender: TObject);
begin
  Decide(TAtlasLinkDecision.Reject);
end;

procedure TAtlasLinkDiffView.EditClick(Sender: TObject);
begin
  Decide(TAtlasLinkDecision.Edit);
end;

procedure TAtlasLinkDiffView.ViewClose(Sender: TObject; var AAction: TCloseAction);
begin
  // Freigeben macht die Kopplung; Schließen ohne Entscheidung lehnt ab.
  AAction := caHide;
  Decide(TAtlasLinkDecision.Reject);
end;

{ TAtlasLinkDiffWindow }

constructor TAtlasLinkDiffWindow.Create(AId: Integer; const AFileName, AOld, ANew: string;
  const AOnDecide: TAtlasLinkDecided);
begin
  inherited Create;
  FFileName := TAtlasLinkDiffModel.FileTitle(AFileName);
  FView := TAtlasLinkDiffView.CreateView(nil, AId, TAtlasLinkDiffModel.Caption(AFileName),
    TAtlasLinkDiffView.DiffLines(FFileName, AOld, ANew));
  FView.OnDecide := AOnDecide;
end;

destructor TAtlasLinkDiffWindow.Destroy;
begin
  if FView <> nil then
  begin
    FView.OnDecide := nil;
  end;
  FreeAndNil(FView);
  inherited Destroy;
end;

procedure TAtlasLinkDiffWindow.Present;
begin
  FView.Show;
end;

procedure TAtlasLinkDiffWindow.Dismiss;
begin
  FView.OnDecide := nil;
  FView.Hide;
end;

procedure TAtlasLinkDiffWindow.Reopen;
begin
  FView.Reopen;
end;

procedure TAtlasLinkDiffWindow.ShowDiff(const AOld, ANew: string);
begin
  FView.ShowLines(TAtlasLinkDiffView.DiffLines(FFileName, AOld, ANew));
end;

class function TAtlasLinkDiffWindow.Factory: TAtlasLinkDiffWindowFactory;
begin
  Result :=
    function(AId: Integer; const AFileName, AOld, ANew: string; const AOnDecide: TAtlasLinkDecided):
      IAtlasLinkDiffWindow
    begin
      Result := TAtlasLinkDiffWindow.Create(AId, AFileName, AOld, ANew, AOnDecide);
    end;
end;

end.
