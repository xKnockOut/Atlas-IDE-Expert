/// <summary>Unterer Teil des Fensters „Atlas-Commits aufteilen“ (#2589): Nachricht der gewählten Gruppe zum Ändern bzw.
/// Zeilen des gewählten Blocks.</summary>
/// <remarks>
/// Umbenannt wird hier statt im Baum: EditTitle wählt die erste Zeile der Nachricht, Enter oder Esc darin führt zurück,
/// ohne eine Zeile einzufügen. Die Nachricht wird beim Tippen gemeldet. Kommt sie gleich zurück, bleibt der Text
/// stehen, damit die Schreibmarke nicht springt.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.MessageEdit;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells;

type
  /// <summary>Füllt Überschrift und Textfeld; gehört dem Textfeld.</summary>
  TAtlasCommitSplitMessageEdit = class(TComponent)
  private
    FCaption: TLabel;
    FMemo: TMemo;
    /// <summary>Neuer Text der Nachricht einer Gruppe.</summary>
    FOnWords: TProc<Integer, string>;
    /// <summary>Titel fertig: Fokus zurück in den Baum.</summary>
    FOnDone: TProc;
    /// <summary>Gruppe, deren Nachricht sich ändern lässt; cAtlasSplitSkipped ohne.</summary>
    FGroup: Integer;
    /// <summary>Der Titel wird geändert (EditTitle).</summary>
    FTitleOnly: Boolean;
    /// <summary>Das Textfeld wird gefüllt; Änderungen zählen nicht.</summary>
    FFilling: Boolean;
    /// <summary>Text AText (Zeilen mit LF) zeigen; AGroup ab 0 macht ihn änderbar.</summary>
    procedure SetText(const ACaption, AText: string; AGroup: Integer);
    /// <summary>Text geändert: melden.</summary>
    procedure MemoChange(Sender: TObject);
    /// <summary>Enter und Esc beenden das Umbenennen.</summary>
    procedure MemoKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Fokus verloren: Das Umbenennen ist vorbei.</summary>
    procedure MemoExit(Sender: TObject);
  public
    /// <summary>Hängt sich an ACaption und AMemo; Besitzer ist AMemo.</summary>
    constructor Create(ACaption: TLabel; AMemo: TMemo; const AOnWords: TProc<Integer, string>;
      const AOnDone: TProc); reintroduce;
    /// <summary>Löst sich vom Textfeld.</summary>
    destructor Destroy; override;
    /// <summary>Text zur Zeile ARow: Nachricht der Gruppe, mit AEditable änderbar, bzw. Zeilen des Blocks.</summary>
    procedure ShowRow(const AData: TAtlasCommitSplitData; const ARow: TAtlasSplitRow; AEditable: Boolean);
    /// <summary>Nichts zeigen.</summary>
    procedure Clear;
    /// <summary>Titel der gezeigten Gruppe zum Ändern auswählen; ohne änderbare Nachricht nichts.</summary>
    procedure EditTitle;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Lines,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

const
  /// <summary>Schrift für Codezeilen.</summary>
  cCodeFont = 'Consolas';
  cEnter = #13;
  cEscape = #27;

/// <summary>AText mit LF und ohne Leerzeilen am Ende, zum Vergleichen.</summary>
function Plain(const AText: string): string;
begin
  Result := TTextLines.NormalizeLineBreaks(AText, #10).TrimRight;
end;

/// <summary>Zeilen aller Blöcke von ARow, durch eine Leerzeile getrennt.</summary>
function LinesOf(const AData: TAtlasCommitSplitData; const ARow: TAtlasSplitRow): string;
var
  mBlock: Integer;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mBlock in ARow.Blocks do
  begin
    mParts := mParts + TArray<string>.Create(AData.Blocks[mBlock].Text.TrimRight([#13, #10]));
  end;
  Result := string.Join(#10#10, mParts);
end;

{ TAtlasCommitSplitMessageEdit }

constructor TAtlasCommitSplitMessageEdit.Create(ACaption: TLabel; AMemo: TMemo;
  const AOnWords: TProc<Integer, string>; const AOnDone: TProc);
begin
  inherited Create(AMemo);
  FCaption := ACaption;
  FMemo := AMemo;
  FOnWords := AOnWords;
  FOnDone := AOnDone;
  FGroup := cAtlasSplitSkipped;
  FMemo.OnChange := MemoChange;
  FMemo.OnKeyPress := MemoKeyPress;
  FMemo.OnExit := MemoExit;
  Clear;
end;

destructor TAtlasCommitSplitMessageEdit.Destroy;
begin
  FMemo.OnChange := nil;
  FMemo.OnKeyPress := nil;
  FMemo.OnExit := nil;
  inherited Destroy;
end;

procedure TAtlasCommitSplitMessageEdit.SetText(const ACaption, AText: string; AGroup: Integer);
var
  mStart, mLength: Integer;
  mSame: Boolean;
begin
  FCaption.Caption := ACaption;
  mSame := (AGroup = FGroup) and (AGroup >= 0);
  mStart := 0;
  mLength := 0;
  // SelStart legt sonst das Fenster an; im Konstruktor des Frames gibt es dafür noch kein übergeordnetes.
  if mSame and FMemo.HandleAllocated then
  begin
    mStart := FMemo.SelStart;
    mLength := FMemo.SelLength;
  end;
  FGroup := AGroup;
  FTitleOnly := FTitleOnly and mSame;
  FMemo.ReadOnly := AGroup < 0;
  if Plain(FMemo.Text) = Plain(AText) then
  begin
    Exit;
  end;
  FFilling := True;
  try
    FMemo.Text := TTextLines.NormalizeLineBreaks(AText, sLineBreak);
    if FMemo.HandleAllocated then
    begin
      FMemo.SelStart := Min(mStart, Length(FMemo.Text));
      FMemo.SelLength := mLength;
    end;
  finally
    FFilling := False;
  end;
end;

procedure TAtlasCommitSplitMessageEdit.ShowRow(const AData: TAtlasCommitSplitData; const ARow: TAtlasSplitRow;
  AEditable: Boolean);
var
  mGroup: Integer;
begin
  if ARow.Kind = TAtlasSplitRowKind.Block then
  begin
    FMemo.Font.Name := cCodeFont;
    SetText(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.LinesOf,
      [TAtlasCommitSplitCells.Place(AData, ARow.Blocks[0])]), LinesOf(AData, ARow), cAtlasSplitSkipped);
    Exit;
  end;
  FMemo.ParentFont := True;
  if ARow.Group = cAtlasSplitSkipped then
  begin
    SetText(TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Skipped), '', cAtlasSplitSkipped);
    Exit;
  end;
  mGroup := cAtlasSplitSkipped;
  if AEditable then
  begin
    mGroup := ARow.Group;
  end;
  SetText(TAtlasCommitSplitTexts.Fmt(TAtlasCommitSplitTextId.MessageOf,
    [TAtlasCommitSplitCells.PartName(AData.Kind, ARow.Group)]), AData.Groups[ARow.Group].Message, mGroup);
end;

procedure TAtlasCommitSplitMessageEdit.Clear;
begin
  SetText(TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.MessageCaption), '', cAtlasSplitSkipped);
end;

procedure TAtlasCommitSplitMessageEdit.EditTitle;
var
  mEnd: Integer;
begin
  if (FGroup < 0) or not TAtlasControls.CanFocusNow(FMemo) then
  begin
    Exit;
  end;
  FMemo.SetFocus;
  FMemo.SelStart := 0;
  mEnd := FMemo.Text.IndexOfAny([#13, #10]);
  FMemo.SelLength := IfThen(mEnd < 0, Length(FMemo.Text), mEnd);
  FTitleOnly := True;
end;

procedure TAtlasCommitSplitMessageEdit.MemoChange(Sender: TObject);
begin
  if not FFilling and (FGroup >= 0) and Assigned(FOnWords) then
  begin
    FOnWords(FGroup, FMemo.Text);
  end;
end;

procedure TAtlasCommitSplitMessageEdit.MemoKeyPress(Sender: TObject; var Key: Char);
begin
  if not FTitleOnly or not ((Key = cEnter) or (Key = cEscape)) then
  begin
    Exit;
  end;
  FTitleOnly := False;
  // In einer späteren Zeile fügt Enter wie sonst eine Zeile ein.
  if Pos(#10, Copy(FMemo.Text, 1, FMemo.SelStart)) = 0 then
  begin
    Key := #0;
    if Assigned(FOnDone) then
    begin
      FOnDone();
    end;
  end;
end;

procedure TAtlasCommitSplitMessageEdit.MemoExit(Sender: TObject);
begin
  FTitleOnly := False;
end;

end.
