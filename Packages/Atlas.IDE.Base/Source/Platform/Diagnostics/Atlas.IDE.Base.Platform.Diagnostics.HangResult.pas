/// <summary>Fenster mit dem Ergebnis von „Auswerten“: Issues der bekannten Ursachen als Links und der Text der
/// Auswertung.</summary>
/// <remarks>
/// Fenster mit dem Ergebnis von „Auswerten“ (#3636):
///   [Issues: #3603  #2604]            die Issues der bekannten Ursachen als Links zum Browser
///   Text der Auswertung               schreibgeschützt, umbrechend
///   [Kopieren] [Schließen]
/// Der Text kommt fertig aus TAtlasIdeHangAnalysis (ohne Markdown); ohne Auswertung steht der Grund dort. Atlas selbst
/// greift nicht aufs Netz zu: Eine Adresse öffnet nur der Klick auf einen Link, und zwar über OpenUrl des Aufrufers
/// (Dialog „Problem melden“) oder, ohne, den Browser (ShellExecute).</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.HangResult;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis;

type
  TAtlasHangResultDialog = class(TAtlasDialog)
  public const
    /// <summary>Größe bei 96 dpi.</summary>
    cWidth = 760;
    cHeight = 560;
    cGap = 8;
    cBarHeight = 44;
    cButtonWidth = 100;
  private
    FOpenUrl: TProc<string>;
    FText: string;
    FMemo: TMemo;
    FLinks: TArray<TLabel>;
    /// <summary>Legt die Knopfleiste zum Kopieren und Schließen an.</summary>
    procedure BuildBar;
    /// <summary>Legt je Issue aus AIssues einen Link an; ohne Issues nichts.</summary>
    procedure BuildLinks(const AIssues: TArray<Integer>);
    /// <summary>Legt das schreibgeschützte, umbrechende Textfeld an.</summary>
    procedure BuildMemo;
    /// <summary>Klick auf einen Link: öffnet das Issue im Browser.</summary>
    procedure LinkClick(Sender: TObject);
    /// <summary>Knopf zum Kopieren: kopiert den Text in die Zwischenablage.</summary>
    procedure CopyClick(Sender: TObject);
  public
    /// <summary>AOpenUrl öffnet die Adresse eines Issues; nil = Browser über ShellExecute.</summary>
    constructor CreateResult(AOwner: TComponent; const AOutcome: TAtlasHangOutcome; const AOpenUrl: TProc<string>);
    /// <summary>Der Text, den das Fenster zeigt: die Auswertung oder, ohne, der Grund.</summary>
    class function ShownText(const AOutcome: TAtlasHangOutcome): string; static;
    /// <summary>Adresse des Issues AIssue.</summary>
    class function IssueUrl(AIssue: Integer): string; static;
    /// <summary>Zeigt das Ergebnis und wartet, bis es geschlossen ist.</summary>
    class procedure Execute(const AOutcome: TAtlasHangOutcome; const AOpenUrl: TProc<string>); static;
    /// <summary>Öffnet das Issue AIssue (das tut der Klick auf einen Link).</summary>
    procedure OpenIssue(AIssue: Integer);
    /// <summary>Legt den Text in die Zwischenablage.</summary>
    procedure CopyText;
    /// <summary>Zahl der Links.</summary>
    function LinkCount: Integer;
    /// <summary>Link AIndex.</summary>
    function LinkAt(AIndex: Integer): TLabel;
    /// <summary>Textfeld mit dem Ergebnis.</summary>
    property Memo: TMemo read FMemo;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.Clipbrd,
  Atlas.Text.HangReport.Render,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Diagnostics.Strings;

{ TAtlasHangResultDialog }

constructor TAtlasHangResultDialog.CreateResult(AOwner: TComponent; const AOutcome: TAtlasHangOutcome;
  const AOpenUrl: TProc<string>);
begin
  inherited CreateDialog(AOwner, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalTitle), 0);
  FOpenUrl := AOpenUrl;
  FText := ShownText(AOutcome);
  BorderStyle := bsSizeable;
  Position := poMainFormCenter;
  Width := ScaleValue(cWidth);
  Height := ScaleValue(cHeight);
  // Unten, oben, Mitte: Die Leiste unten bekommt ihren Platz zuerst, dann folgen die Links und der Text.
  BuildBar;
  BuildLinks(AOutcome.Issues);
  BuildMemo;
end;

class function TAtlasHangResultDialog.ShownText(const AOutcome: TAtlasHangOutcome): string;
begin
  Result := AOutcome.Text;
  if AOutcome.Problem <> '' then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.HangEvalNothing, [AOutcome.Problem]);
  end;
end;

class function TAtlasHangResultDialog.IssueUrl(AIssue: Integer): string;
begin
  Result := THangRender.cIssueUrl + IntToStr(AIssue);
end;

class procedure TAtlasHangResultDialog.Execute(const AOutcome: TAtlasHangOutcome; const AOpenUrl: TProc<string>);
var
  mDialog: TAtlasHangResultDialog;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, AOutcome, AOpenUrl);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHangResultDialog.BuildBar;
var
  mBar: TPanel;
  mClose, mCopy: TButton;
begin
  mBar := TPanel.Create(Self);
  mBar.Parent := Self;
  mBar.Align := alBottom;
  mBar.Height := mBar.ScaleValue(cBarHeight);
  mBar.BevelOuter := bvNone;
  mBar.ShowCaption := False;
  // Der erste Knopf mit alRight steht ganz rechts.
  mClose := TButton.Create(Self);
  mClose.Parent := mBar;
  mClose.Align := alRight;
  mClose.Width := mClose.ScaleValue(cButtonWidth);
  mClose.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mClose, cGap);
  mClose.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ReportClose);
  mClose.Cancel := True;
  mClose.Default := True;
  mClose.ModalResult := mrOk;
  mCopy := TButton.Create(Self);
  mCopy.Parent := mBar;
  mCopy.Align := alRight;
  mCopy.Width := mCopy.ScaleValue(cButtonWidth);
  mCopy.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mCopy, cGap);
  mCopy.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalCopy);
  mCopy.OnClick := CopyClick;
end;

procedure TAtlasHangResultDialog.BuildLinks(const AIssues: TArray<Integer>);
var
  mRow: TFlowPanel;
  mCaption, mLink: TLabel;
  mIndex: Integer;
begin
  if Length(AIssues) = 0 then
  begin
    Exit;
  end;
  mRow := NewFlowRow(cGap);
  mCaption := TLabel.Create(mRow);
  mCaption.Parent := mRow;
  mCaption.ShowAccelChar := False;
  mCaption.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalIssues);
  SetLength(FLinks, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    mLink := TLabel.Create(mRow);
    mLink.Parent := mRow;
    mLink.ShowAccelChar := False;
    mLink.AlignWithMargins := True;
    TAtlasControlScaling.SetMargins(mLink, cGap, 0, 0, 0);
    mLink.Caption := '#' + IntToStr(AIssues[mIndex]);
    mLink.Hint := IssueUrl(AIssues[mIndex]);
    mLink.ShowHint := True;
    mLink.Tag := AIssues[mIndex];
    mLink.Cursor := crHandPoint;
    mLink.Font.Style := mLink.Font.Style + [fsUnderline];
    TAtlasUiTheme.UseFontColor(mLink, TColor(TAtlasUiTheme.Colors.Accent));
    mLink.OnClick := LinkClick;
    FLinks[mIndex] := mLink;
  end;
end;

procedure TAtlasHangResultDialog.BuildMemo;
begin
  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.Align := alClient;
  FMemo.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(FMemo, cGap);
  FMemo.ReadOnly := True;
  FMemo.ScrollBars := ssVertical;
  FMemo.Lines.Text := FText;
end;

procedure TAtlasHangResultDialog.LinkClick(Sender: TObject);
begin
  OpenIssue((Sender as TLabel).Tag);
end;

procedure TAtlasHangResultDialog.CopyClick(Sender: TObject);
begin
  CopyText;
end;

procedure TAtlasHangResultDialog.OpenIssue(AIssue: Integer);
begin
  if Assigned(FOpenUrl) then
  begin
    FOpenUrl(IssueUrl(AIssue));
  end
  else
  begin
    ShellExecute(0, 'open', PChar(IssueUrl(AIssue)), nil, nil, SW_SHOWNORMAL);
  end;
end;

procedure TAtlasHangResultDialog.CopyText;
begin
  Clipboard.AsText := FText;
end;

function TAtlasHangResultDialog.LinkCount: Integer;
begin
  Result := Length(FLinks);
end;

function TAtlasHangResultDialog.LinkAt(AIndex: Integer): TLabel;
begin
  Result := FLinks[AIndex];
end;

end.
